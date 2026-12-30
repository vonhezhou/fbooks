#include "epub_view.h"

#include <flutter/method_channel.h>
#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <wrl.h>
#include <WebView2.h>
#include <memory>
#include <string>
#include "utils.h"

namespace {
using Microsoft::WRL::Callback;
using Microsoft::WRL::ComPtr;
using Value = flutter::EncodableValue;
using Map = flutter::EncodableMap;
using List = flutter::EncodableList;
using Channel = flutter::MethodChannel<Value>;
using Reply = flutter::MethodResult<Value>;

// 与 macOS 一样只转发可信短按。坐标与定位脚本都按扣除滚动条后的可见视口换算。
constexpr wchar_t kTapScript[] = LR"JS(
  (() => {
    let down;
    document.addEventListener('mousedown', e => {
      down = e.isTrusted && e.button === 0 ? e : null;
    }, true);
    document.addEventListener('click', e => {
      const start = down;
      down = null;
      const viewport = window.visualViewport;
      if (!viewport?.width || !viewport.height || !start ||
          !e.isTrusted || e.button !== 0 || e.detail !== 1 ||
          e.timeStamp - start.timeStamp > 350 || e.target.closest('a,button') ||
          Math.hypot(e.clientX - start.clientX, e.clientY - start.clientY) > 8 ||
          !window.getSelection()?.isCollapsed) return;
      chrome.webview.postMessage(
        Math.round(e.clientX * 100000 / viewport.width) + ',' +
        Math.round(e.clientY * 100000 / viewport.height));
    }, true);
  })()
)JS";

std::wstring Wide(const std::string& s) {
  int len = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s.c_str(), -1,
                                nullptr, 0);
  if (!len) return {};
  std::wstring out(len, L'\0');
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s.c_str(), -1, out.data(),
                      len);
  out.pop_back();
  return out;
}

const Value* Field(const Value* args, const char* name) {
  auto* map = args ? std::get_if<Map>(args) : nullptr;
  if (!map) return nullptr;
  auto it = map->find(Value(name));
  return it == map->end() ? nullptr : &it->second;
}

// 定位回执包含整章正文，可能超过命令行字符串转换的 32767 字符上限。
std::string ScriptResult(LPCWSTR json) {
  int len = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, json, -1,
                                nullptr, 0, nullptr, nullptr);
  if (!len) return {};
  std::string result(len, '\0');
  if (!WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, json, -1,
                           result.data(), len, nullptr, nullptr)) return {};
  result.pop_back();
  return result;
}

struct Chapter : std::enable_shared_from_this<Chapter> {
  Chapter(flutter::BinaryMessenger* messenger, HWND parent, int id)
      : channel(messenger, "fbooks/epub-original/" + std::to_string(id),
                &flutter::StandardMethodCodec::GetInstance()),
        window(parent) {}
  Channel channel;
  HWND window;
  RECT rect{};
  bool started = false;
  bool measure = false;
  std::string origin, page;
  ComPtr<ICoreWebView2Environment> env;
  ComPtr<ICoreWebView2Controller> controller;
  ComPtr<ICoreWebView2> web;
  ~Chapter() {
    if (controller) controller->Close();
  }

  void Bounds() {
    if (!controller) return;
    bool show = rect.right > rect.left && rect.bottom > rect.top;
    if (show) controller->put_Bounds(rect);
    controller->put_IsVisible(show);
  }

  // WebView2 对受限虚拟域名的每个请求均直接响应，缺失资源也不回落到网络。
  void Resource(ICoreWebView2WebResourceRequestedEventArgs* args) {
    ComPtr<ICoreWebView2WebResourceRequest> request;
    args->get_Request(&request);
    LPWSTR raw = nullptr;
    request->get_Uri(&raw);
    auto url = Utf8FromUtf16(raw);
    CoTaskMemFree(raw);
    ComPtr<ICoreWebView2Deferral> deferral;
    args->GetDeferral(&deferral);
    auto finish = [environment = env,
                   event =
                       ComPtr<ICoreWebView2WebResourceRequestedEventArgs>(args),
                   deferral](const Value* result) {
      auto* bytes = std::get_if<std::vector<uint8_t>>(Field(result, "bytes"));
      auto* mime = std::get_if<std::string>(Field(result, "type"));
      ComPtr<IStream> stream;
      std::wstring headers =
          L"Cache-Control: no-store\r\nX-Content-Type-Options: "
          L"nosniff\r\nContent-Security-Policy: default-src 'none'; "
          L"script-src 'none'; img-src 'self'; style-src 'self' 'unsafe-inline'; "
          L"font-src 'self'; base-uri 'none'; form-action 'none'\r\n";
      if (bytes && mime && bytes->size() <= UINT_MAX) {
        stream.Attach(
            SHCreateMemStream(bytes->data(), static_cast<UINT>(bytes->size())));
        headers += L"Content-Type: " + Wide(*mime);
        if (mime->rfind("text/", 0) == 0) headers += L"; charset=utf-8";
      }
      ComPtr<ICoreWebView2WebResourceResponse> response;
      environment->CreateWebResourceResponse(stream.Get(), stream ? 200 : 403,
                                             stream ? L"OK" : L"Denied",
                                             headers.c_str(), &response);
      event->put_Response(response.Get());
      deferral->Complete();
    };
    if (url.rfind("https://chapter.invalid/", 0) != 0) {
      finish(nullptr);
      return;
    }
    auto address = origin + url.substr(sizeof("https://chapter.invalid") - 1);
    channel.InvokeMethod(
        "read", std::make_unique<Value>(address),
        std::make_unique<flutter::MethodResultFunctions<Value>>(
            finish,
            [finish](const std::string&, const std::string&, const Value*) {
              finish(nullptr);
            },
            [finish]() { finish(nullptr); }));
  }

  void Failed() { channel.InvokeMethod("failed", nullptr); }

  void Attach(ICoreWebView2Controller* view) {
    controller = view;
    controller->get_CoreWebView2(&web);
    Bounds();
    ComPtr<ICoreWebView2Settings> settings;
    // WebView2 关闭脚本也会阻止宿主注册的点击和 resize 回调。
    // 仅可测量的整章需要这些回调。书内脚本和事件属性由解析器清除，响应 CSP 再次禁止执行。
    if (FAILED(web->get_Settings(&settings)) ||
        FAILED(settings->put_IsScriptEnabled(measure)) ||
        FAILED(settings->put_IsWebMessageEnabled(measure)) ||
        FAILED(settings->put_AreHostObjectsAllowed(FALSE)))
      return Failed();
    settings->put_AreDevToolsEnabled(FALSE);
    settings->put_AreDefaultContextMenusEnabled(FALSE);
    settings->put_IsStatusBarEnabled(FALSE);
    settings->put_IsZoomControlEnabled(FALSE);
    const auto weak = weak_from_this();
    EventRegistrationToken token{};
    if (FAILED(web->AddWebResourceRequestedFilter(
            L"*", COREWEBVIEW2_WEB_RESOURCE_CONTEXT_ALL)) ||
        FAILED(web->add_WebResourceRequested(
            Callback<ICoreWebView2WebResourceRequestedEventHandler>(
                [weak](ICoreWebView2*,
                       ICoreWebView2WebResourceRequestedEventArgs* args)
                    -> HRESULT {
                  if (auto c = weak.lock()) c->Resource(args);
                  return S_OK;
                })
                .Get(),
            &token)) ||
        FAILED(web->add_NavigationStarting(
            Callback<ICoreWebView2NavigationStartingEventHandler>(
                [weak](
                    ICoreWebView2*,
                    ICoreWebView2NavigationStartingEventArgs* args) -> HRESULT {
                  LPWSTR raw = nullptr;
                  args->get_Uri(&raw);
                  auto url = Utf8FromUtf16(raw);
                  CoTaskMemFree(raw);
                  auto c = weak.lock();
                  if (c && !c->started && url == c->page) {
                    c->started = true;
                  } else {
                    args->put_Cancel(TRUE);
                    BOOL user = FALSE;
                    args->get_IsUserInitiated(&user);
                    if (c && user &&
                        url.rfind(c->page + "?fbooks-link=", 0) == 0)
                      c->channel.InvokeMethod(
                          "navigate",
                          std::make_unique<Value>(
                              c->origin +
                              url.substr(sizeof("https://chapter.invalid") -
                                         1)));
                  }
                  return S_OK;
                })
                .Get(),
            &token)) ||
        FAILED(web->add_NewWindowRequested(
            Callback<ICoreWebView2NewWindowRequestedEventHandler>(
                [](ICoreWebView2*,
                   ICoreWebView2NewWindowRequestedEventArgs* args) -> HRESULT {
                  return args->put_Handled(TRUE);
                })
                .Get(),
            &token)))
      return Failed();
    web->add_WebMessageReceived(
        Callback<ICoreWebView2WebMessageReceivedEventHandler>(
            [weak](ICoreWebView2*,
                   ICoreWebView2WebMessageReceivedEventArgs* args) -> HRESULT {
              auto c = weak.lock();
              if (!c || !c->measure) return S_OK;
              LPWSTR source = nullptr;
              if (FAILED(args->get_Source(&source))) return S_OK;
              const bool current = Utf8FromUtf16(source) == c->page;
              CoTaskMemFree(source);
              LPWSTR msg = nullptr;
              if (current && SUCCEEDED(args->TryGetWebMessageAsString(&msg))) {
                unsigned x = 0, y = 0;
                if (swscanf_s(msg, L"%u,%u", &x, &y) == 2 && x <= 100000 &&
                    y <= 100000)
                  c->channel.InvokeMethod(
                      "tap", std::make_unique<Value>(List{
                                 Value(x / 100000.0), Value(y / 100000.0)}));
                CoTaskMemFree(msg);
              }
              return S_OK;
            })
            .Get(),
        &token);
    web->add_NavigationCompleted(
        Callback<ICoreWebView2NavigationCompletedEventHandler>(
            [weak](ICoreWebView2* browser,
                   ICoreWebView2NavigationCompletedEventArgs* args) -> HRESULT {
              if (auto c = weak.lock()) {
                BOOL success = FALSE;
                args->get_IsSuccess(&success);
                COREWEBVIEW2_WEB_ERROR_STATUS error;
                args->get_WebErrorStatus(&error);
                if (success) {
                  if (c->measure) browser->ExecuteScript(kTapScript, nullptr);
                  c->channel.InvokeMethod("ready", nullptr);
                } else if (error !=
                           COREWEBVIEW2_WEB_ERROR_STATUS_OPERATION_CANCELED)
                  c->Failed();
              }
              return S_OK;
            })
            .Get(),
        &token);
    if (FAILED(web->Navigate(Wide(page).c_str()))) Failed();
  }

  bool Open(const std::string& url) {
    auto path = url.find('/', sizeof("epub-local://") - 1);
    if (path == std::string::npos || url.rfind("epub-local://", 0) != 0)
      return false;
    origin = url.substr(0, path);
    page = "https://chapter.invalid" + url.substr(path);
    wchar_t folder[MAX_PATH];
    if (FAILED(
            SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, 0, folder)))
      return false;
    std::wstring profile = std::wstring(folder) + L"\\Fbooks\\OriginalWebView";
    const auto weak = weak_from_this();
    return SUCCEEDED(CreateCoreWebView2EnvironmentWithOptions(
        nullptr, profile.c_str(), nullptr,
        Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler>(
            [weak](HRESULT hr,
                   ICoreWebView2Environment* environment) -> HRESULT {
              auto c = weak.lock();
              if (!c) return S_OK;
              c->env = environment;
              ComPtr<ICoreWebView2Environment10> modern;
              ComPtr<ICoreWebView2ControllerOptions> options;
              if (FAILED(hr) || !environment || FAILED(c->env.As(&modern)) ||
                  FAILED(
                      modern->CreateCoreWebView2ControllerOptions(&options)) ||
                  FAILED(options->put_IsInPrivateModeEnabled(TRUE)) ||
                  FAILED(modern->CreateCoreWebView2ControllerWithOptions(
                      c->window, options.Get(),
                      Callback<
                          ICoreWebView2CreateCoreWebView2ControllerCompletedHandler>(
                          [weak](HRESULT status,
                                 ICoreWebView2Controller* view) -> HRESULT {
                            if (auto chapter = weak.lock()) {
                              if (SUCCEEDED(status) && view)
                                chapter->Attach(view);
                              else
                                chapter->Failed();
                            }
                            return S_OK;
                          })
                          .Get())))
                c->Failed();
              return S_OK;
            })
            .Get()));
  }

  void Handle(const flutter::MethodCall<Value>& call,
              std::unique_ptr<Reply> reply) {
    auto method = call.method_name();
    if (method == "close") {
      channel.SetMethodCallHandler(nullptr);
      reply->Success();
    } else if (method == "open") {
      auto* url = std::get_if<std::string>(Field(call.arguments(), "url"));
      if (!url || !page.empty()) return reply->Success(Value(false));
      auto* enabled = std::get_if<bool>(Field(call.arguments(), "measure"));
      measure = enabled && *enabled;
      reply->Success(Value(Open(*url)));
    } else if (method == "bounds") {
      const auto& v = std::get<List>(*call.arguments());
      rect = {};
      if (v.size() == 4) {
        auto n = [&](size_t i) { return std::get<int32_t>(v[i]); };
        rect = {n(0), n(1), n(0) + n(2), n(1) + n(3)};
      }
      Bounds();
      reply->Success();
    } else if (method == "evaluate" && web) {
      std::shared_ptr<Reply> result(std::move(reply));
      if (FAILED(web->ExecuteScript(
              Wide(std::get<std::string>(*call.arguments())).c_str(),
              Callback<ICoreWebView2ExecuteScriptCompletedHandler>(
                  [result](HRESULT hr, LPCWSTR json) -> HRESULT {
                    if (SUCCEEDED(hr) && json)
                      result->Success(Value(ScriptResult(json)));
                    else
                      result->Success();
                    return S_OK;
                  })
                  .Get())))
        result->Success();
    } else
      reply->NotImplemented();
  }
};
}  // namespace

void RegisterEpubView(flutter::BinaryMessenger* messenger, HWND parent) {
  Channel factory(messenger, "fbooks/epub-desktop",
                  &flutter::StandardMethodCodec::GetInstance());
  factory.SetMethodCallHandler(
      [messenger, parent](const auto& call, auto reply) {
        auto c = std::make_shared<Chapter>(
            messenger, parent, std::get<int32_t>(*call.arguments()));
        c->channel.SetMethodCallHandler([c](const auto& request, auto result) {
          auto keep = c;
          keep->Handle(request, std::move(result));
        });
        reply->Success(Value(true));
      });
}
