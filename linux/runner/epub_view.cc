#include "epub_view.h"

#include <webkit2/webkit2.h>
#include <string>

namespace {
struct Chapter {
  FlMethodChannel* channel;
  GtkOverlay* overlay;
  FlBinaryMessenger* messenger;
  std::string name;
  WebKitWebView* web = nullptr;
  std::string page;
  bool started = false;
};

void reply(FlMethodCall* call, FlValue* value = nullptr) {
  fl_method_call_respond_success(call, value, nullptr);
}

void notify(Chapter* c, const char* event, FlValue* value = nullptr) {
  fl_method_channel_invoke_method(c->channel, event, value, nullptr, nullptr,
                                  nullptr);
}

// 不映射磁盘路径。每次读取仍由当前章节校验清单、来源和资源预算。
void resource(WebKitURISchemeRequest* request, gpointer data) {
  auto* channel = FL_METHOD_CHANNEL(data);
  g_autoptr(FlValue) uri =
      fl_value_new_string(webkit_uri_scheme_request_get_uri(request));
  fl_method_channel_invoke_method(
      channel, "read", uri, nullptr,
      [](GObject* sender, GAsyncResult* result, gpointer opaque) {
        g_autoptr(WebKitURISchemeRequest) task =
            WEBKIT_URI_SCHEME_REQUEST(opaque);
        g_autoptr(FlMethodResponse) response =
            fl_method_channel_invoke_method_finish(FL_METHOD_CHANNEL(sender),
                                                   result, nullptr);
        auto* value = response
                          ? fl_method_response_get_result(response, nullptr)
                          : nullptr;
        auto* bytes = value && fl_value_get_type(value) == FL_VALUE_TYPE_MAP
                          ? fl_value_lookup_string(value, "bytes")
                          : nullptr;
        auto* mime = bytes ? fl_value_lookup_string(value, "type") : nullptr;
        if (!mime || fl_value_get_type(bytes) != FL_VALUE_TYPE_UINT8_LIST ||
            fl_value_get_type(mime) != FL_VALUE_TYPE_STRING) {
          g_autoptr(GError) error = g_error_new_literal(
              G_IO_ERROR, G_IO_ERROR_PERMISSION_DENIED, "Unavailable");
          webkit_uri_scheme_request_finish_error(task, error);
          return;
        }
        auto size = fl_value_get_length(bytes);
        g_autoptr(GBytes) payload =
            g_bytes_new(fl_value_get_uint8_list(bytes), size);
        g_autoptr(GInputStream) stream =
            g_memory_input_stream_new_from_bytes(payload);
        g_autoptr(WebKitURISchemeResponse) resource =
            webkit_uri_scheme_response_new(stream, size);
        std::string type = fl_value_get_string(mime);
        if (type.rfind("text/", 0) == 0) type += "; charset=utf-8";
        auto* headers = soup_message_headers_new(SOUP_MESSAGE_HEADERS_RESPONSE);
        soup_message_headers_append(
            headers, "Content-Security-Policy",
            "default-src 'none'; img-src epub-local:; font-src epub-local:; "
            "style-src epub-local: 'unsafe-inline'; base-uri 'none'; "
            "form-action 'none'");
        soup_message_headers_append(headers, "X-Content-Type-Options",
                                    "nosniff");
        soup_message_headers_append(headers, "Content-Type", type.c_str());
        webkit_uri_scheme_response_set_http_headers(resource, headers);
        webkit_uri_scheme_response_set_content_type(resource,
                                                    fl_value_get_string(mime));
        webkit_uri_scheme_response_set_status(resource, 200, nullptr);
        webkit_uri_scheme_request_finish_with_response(task, resource);
      },
      g_object_ref(request));
}

gboolean policy(WebKitWebView*, WebKitPolicyDecision* decision,
                WebKitPolicyDecisionType type, gpointer data) {
  auto* c = static_cast<Chapter*>(data);
  if (type == WEBKIT_POLICY_DECISION_TYPE_RESPONSE) return FALSE;
  auto* action = webkit_navigation_policy_decision_get_navigation_action(
      WEBKIT_NAVIGATION_POLICY_DECISION(decision));
  std::string url =
      webkit_uri_request_get_uri(webkit_navigation_action_get_request(action));
  if (type == WEBKIT_POLICY_DECISION_TYPE_NAVIGATION_ACTION && !c->started &&
      url == c->page) {
    c->started = true;
    return FALSE;
  }
  webkit_policy_decision_ignore(decision);
  if (type == WEBKIT_POLICY_DECISION_TYPE_NAVIGATION_ACTION &&
      webkit_navigation_action_get_navigation_type(action) ==
          WEBKIT_NAVIGATION_TYPE_LINK_CLICKED) {
    g_autoptr(FlValue) target = fl_value_new_string(url.c_str());
    notify(c, "navigate", target);
  }
  return TRUE;
}

void loaded(WebKitWebView* web, WebKitLoadEvent event, gpointer data) {
  auto* c = static_cast<Chapter*>(data);
  if (event == WEBKIT_LOAD_FINISHED && c->started && webkit_web_view_get_uri(web) &&
      c->page == webkit_web_view_get_uri(web))
    notify(c, "ready");
}

void handle(FlMethodChannel* channel, FlMethodCall* call, gpointer data) {
  auto* c = static_cast<Chapter*>(data);
  std::string method = fl_method_call_get_name(call);
  auto* args = fl_method_call_get_args(call);
  if (method == "close") {
    if (c->web) {
      g_signal_handlers_disconnect_by_data(c->web, c);
      gtk_widget_destroy(GTK_WIDGET(c->web));
      c->web = nullptr;
    }
    reply(call);
    // 清空方法回调仍会留下二进制通道，旧请求没有回执。直接解除注册。
    fl_binary_messenger_set_message_handler_on_channel(
        c->messenger, c->name.c_str(), nullptr, nullptr, nullptr);
    return;
  }
  if (method == "open" && !c->web) {
    c->page = fl_value_get_string(fl_value_lookup_string(args, "url"));
    g_autoptr(WebKitWebContext) context = webkit_web_context_new_ephemeral();
    webkit_web_context_register_uri_scheme(
        context, "epub-local", resource, g_object_ref(channel), g_object_unref);
    auto* security = webkit_web_context_get_security_manager(context);
    webkit_security_manager_register_uri_scheme_as_secure(security,
                                                          "epub-local");
    webkit_security_manager_register_uri_scheme_as_cors_enabled(security,
                                                                "epub-local");
    auto* widget = webkit_web_view_new_with_context(context);
    c->web = WEBKIT_WEB_VIEW(widget);
    auto* settings = webkit_web_view_get_settings(c->web);
    // 自定义协议在部分 WebKitGTK 版本中忽略响应头中的字符集。
    webkit_settings_set_default_charset(settings, "UTF-8");
    webkit_settings_set_enable_javascript_markup(settings, FALSE);
    webkit_settings_set_enable_html5_local_storage(settings, FALSE);
    webkit_settings_set_enable_page_cache(settings, FALSE);
    g_signal_connect(c->web, "decide-policy", G_CALLBACK(policy), c);
    g_signal_connect(c->web, "load-changed", G_CALLBACK(loaded), c);
    g_signal_connect(c->web, "context-menu", G_CALLBACK(gtk_true), nullptr);
    g_signal_connect(
        c->web, "load-failed",
        G_CALLBACK(+[](WebKitWebView*, WebKitLoadEvent, const gchar*, GError*,
                       gpointer user) -> gboolean {
          notify(static_cast<Chapter*>(user), "failed");
          return TRUE;
        }),
        c);
    g_signal_connect(
        c->web, "button-release-event",
        G_CALLBACK(+[](GtkWidget* w, GdkEventButton* e,
                       gpointer user) -> gboolean {
          if (e->button == 1) {
            g_autoptr(FlValue) point = fl_value_new_list();
            fl_value_append_take(
                point,
                fl_value_new_float(e->x / gtk_widget_get_allocated_width(w)));
            fl_value_append_take(
                point,
                fl_value_new_float(e->y / gtk_widget_get_allocated_height(w)));
            notify(static_cast<Chapter*>(user), "tap", point);
          }
          return FALSE;
        }),
        c);
    gtk_overlay_add_overlay(c->overlay, widget);
    webkit_web_view_load_uri(c->web, c->page.c_str());
    g_autoptr(FlValue) ok = fl_value_new_bool(TRUE);
    reply(call, ok);
    return;
  }
  if (c->web && method == "bounds") {
    auto* w = GTK_WIDGET(c->web);
    if (fl_value_get_length(args) == 4) {
      auto get = [&](size_t index) {
        return static_cast<int>(
            fl_value_get_int(fl_value_get_list_value(args, index)));
      };
      auto* bounds = new GtkAllocation{get(0), get(1), get(2), get(3)};
      g_object_set_data_full(G_OBJECT(w), "epub-bounds", bounds, [](gpointer p) {
        delete static_cast<GtkAllocation*>(p);
      });
      gtk_widget_queue_resize(w);
      gtk_widget_show(w);
    } else
      gtk_widget_hide(w);
  } else if (c->web && method == "evaluate") {
    webkit_web_view_evaluate_javascript(
        c->web, fl_value_get_string(args), -1, nullptr, nullptr, nullptr,
        [](GObject* sender, GAsyncResult* result, gpointer opaque) {
          g_autoptr(FlMethodCall) pending = FL_METHOD_CALL(opaque);
          g_autoptr(JSCValue) value =
              webkit_web_view_evaluate_javascript_finish(
                  WEBKIT_WEB_VIEW(sender), result, nullptr);
          g_autofree gchar* json =
              value ? jsc_value_to_json(value, 0) : nullptr;
          g_autoptr(FlValue) response =
              json ? fl_value_new_string(json) : nullptr;
          reply(pending, response);
        },
        g_object_ref(call));
    return;
  }
  reply(call);
}
}  // namespace

void register_epub_view(FlView* view, GtkOverlay* overlay) {
  // size_request 只提供最小尺寸。重排后的网页可能要求更高的窗口，盖住底栏。
  g_signal_connect(
      overlay, "get-child-position",
      G_CALLBACK(+[](GtkOverlay*, GtkWidget* child, GtkAllocation* allocation,
                     gpointer) -> gboolean {
        auto* bounds = static_cast<GtkAllocation*>(
            g_object_get_data(G_OBJECT(child), "epub-bounds"));
        if (!bounds) return FALSE;
        *allocation = *bounds;
        return TRUE;
      }),
      nullptr);
  auto* messenger = fl_engine_get_binary_messenger(fl_view_get_engine(view));
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) factory = fl_method_channel_new(
      messenger, "fbooks/epub-desktop", FL_METHOD_CODEC(codec));
  g_object_set_data(G_OBJECT(overlay), "epub-messenger", messenger);
  fl_method_channel_set_method_call_handler(
      factory,
      [](FlMethodChannel*, FlMethodCall* call, gpointer data) {
        auto* messenger = FL_BINARY_MESSENGER(
            g_object_get_data(G_OBJECT(data), "epub-messenger"));
        auto name =
            "fbooks/epub-original/" +
            std::to_string(fl_value_get_int(fl_method_call_get_args(call)));
        g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
        g_autoptr(FlMethodChannel) channel = fl_method_channel_new(
            messenger, name.c_str(), FL_METHOD_CODEC(codec));
        auto* chapter = new Chapter{channel, GTK_OVERLAY(data), messenger,
                                    name,    nullptr,           {}};
        fl_method_channel_set_method_call_handler(
            channel, handle, chapter,
            [](gpointer ptr) { delete static_cast<Chapter*>(ptr); });
        g_autoptr(FlValue) ok = fl_value_new_bool(TRUE);
        reply(call, ok);
      },
      overlay, nullptr);
}
