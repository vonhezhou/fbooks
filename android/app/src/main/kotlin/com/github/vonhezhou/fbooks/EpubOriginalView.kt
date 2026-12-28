package com.github.vonhezhou.fbooks

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.View
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.ByteArrayInputStream
import java.io.IOException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

internal class EpubOriginalFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    companion object { const val NAME = "fbooks/epub-original" }

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        EpubOriginalView(context, MethodChannel(messenger, "$NAME/$viewId"))
}

private class EpubOriginalView(context: Context, private val channel: MethodChannel) : PlatformView {
    private val root = FrameLayout(context)
    private val main = Handler(Looper.getMainLooper())
    private var web: WebView? = null
    private var fixedZoom: String? = null
    private var measure: String? = null
    @Volatile private var origin: String? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    val uri = Uri.parse(call.argument<String>("url").orEmpty())
                    if (uri.scheme != "epub-local" || uri.host == null || web != null) {
                        result.success(false)
                    } else {
                        // 部分设备未安装系统 WebView，保留 Flutter 原位置。
                        try {
                            val fixed = call.argument<Boolean>("fixed") == true
                            if (fixed) {
                                fixedZoom = script(context, "epub_fixed_zoom")
                            } else if (call.argument<Boolean>("measure") == true) {
                                measure = script(context, "epub_position")
                            }
                            open(context, uri, fixed)
                            result.success(true)
                        } catch (_: RuntimeException) {
                            result.success(false)
                        }
                    }
                }
                "fixedZoom" -> {
                    val view = web
                    val script = fixedZoom
                    val args = call.arguments as? List<*>
                    if (view == null || script == null || args == null ||
                        !(args.isEmpty() || (args.size == 6 && args.all { it is Int && it > 0 }))) {
                        result.success(null)
                    } else {
                        view.evaluateJavascript("$script($args)") { value ->
                            if (web === view && value == "[1]") view.settings.setSupportZoom(false)
                            result.success(if (web === view) value else null)
                        }
                    }
                }
                "position", "selection", "highlights", "hit", "theme", "fontScale", "pagination" -> {
                    val argument = when (call.method) {
                        "selection" -> "-2"
                        "pagination" -> (call.arguments as? Int)?.takeIf { it in -2..2 }
                            ?.let { "{page:$it}" }
                        "fontScale" -> (call.arguments as? Int)?.takeIf { it in 80..200 }
                            ?.let { "{fontScale:$it}" }
                        "theme" -> (call.arguments as? Int)?.takeIf { it in 0..4 }?.let { "[$it]" }
                        "hit" -> (call.arguments as? List<*>)?.takeIf { point ->
                            point.size == 2 && point.all { it is Int && it in 0..100000 }
                        }?.joinToString(prefix = "[", postfix = "]")
                        "position" -> (call.arguments as? Int)?.takeIf { it in -1..262144 }?.toString()
                        else -> (call.arguments as? List<*>)?.takeIf { values ->
                            values.size <= 12288 && values.size % 3 == 0 &&
                                values.all { it is Int && it in 0..262144 }
                        }?.joinToString(prefix = "[", postfix = "]")
                    }
                    val view = web
                    val script = measure
                    if (view == null || script == null || argument == null) {
                        result.success(null)
                    } else {
                        // 只运行打包的固定函数，通道参数只能是数字，不向页面暴露原生接口。
                        view.evaluateJavascript("$script($argument)") { value ->
                            result.success(if (web === view) value else null)
                        }
                    }
                }
                "close" -> {
                    dispose()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun script(context: Context, name: String): String? = try {
        context.assets.open("flutter_assets/assets/reader/$name.js").bufferedReader().use { it.readText() }
    } catch (_: IOException) {
        null
    }

    private fun open(context: Context, uri: Uri, fixed: Boolean) {
        val host = "${uri.host}.invalid"
        val url = "https://$host${uri.encodedPath}"
        origin = host
        val content = WebView(context)
        web = content
        content.settings.apply {
            // Android 的宿主求值也依赖此开关。所有书籍响应统一禁止页面脚本。
            javaScriptEnabled = measure != null || fixedZoom != null
            allowFileAccess = false
            allowContentAccess = false
            blockNetworkLoads = true
            cacheMode = WebSettings.LOAD_NO_CACHE
            domStorageEnabled = false
            useWideViewPort = fixed
            loadWithOverviewMode = fixed
            builtInZoomControls = true
            displayZoomControls = false
        }
        content.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                val prefix = "$url?fbooks-link="
                val address = request.url.toString()
                if (origin == host && request.isForMainFrame && request.hasGesture() &&
                    request.method == "GET" && address.startsWith(prefix)) {
                    val id = address.substring(prefix.length).toIntOrNull()
                    if (id != null && id in 0..4095) channel.invokeMethod("link", id)
                }
                return true
            }

            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse {
                val target = request.url
                if (origin != host || target.scheme != "https" || target.encodedAuthority != host ||
                    target.query != null || request.method != "GET" ||
                    (request.isForMainFrame && target.toString() != url)) return denied()
                val response = read("epub-local://${uri.host}${target.encodedPath}")
                if (response == null && target.encodedPath != "/favicon.ico") {
                    main.post { if (origin == host) channel.invokeMethod("failed", null) }
                }
                return response ?: denied()
            }

            override fun onPageFinished(view: WebView, address: String) {
                if (origin == host && address == url) channel.invokeMethod("ready", null)
            }

            override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                if (request.isForMainFrame && origin == host) channel.invokeMethod("failed", null)
            }

            override fun onReceivedHttpError(view: WebView, request: WebResourceRequest, response: WebResourceResponse) {
                if (request.isForMainFrame && origin == host) channel.invokeMethod("failed", null)
            }
        }
        root.addView(content)
        content.loadUrl(url)
    }

    private fun denied() = WebResourceResponse(
        "text/plain", "utf-8", 403, "Forbidden", emptyMap(), ByteArrayInputStream(byteArrayOf())
    )

    // shouldInterceptRequest 在 WebView 工作线程调用。主线程只转交通道消息，不等待解压。
    private fun read(address: String): WebResourceResponse? {
        if (Looper.myLooper() == Looper.getMainLooper()) return null
        val done = CountDownLatch(1)
        var response: WebResourceResponse? = null
        main.post {
            if (origin == null) {
                done.countDown()
                return@post
            }
            channel.invokeMethod("read", address, object : MethodChannel.Result {
                override fun success(result: Any?) {
                    val data = result as? Map<*, *>
                    val type = data?.get("type") as? String
                    val bytes = data?.get("bytes") as? ByteArray
                    if (origin != null && type != null && bytes != null) {
                        response = WebResourceResponse(type, if (type.startsWith("text/")) "utf-8" else null,
                            200, "OK", mapOf(
                                "Cache-Control" to "no-store",
                                "X-Content-Type-Options" to "nosniff",
                                "Content-Security-Policy" to (
                                    "default-src 'none'; script-src 'none'; object-src 'none'; " +
                                        "connect-src 'none'; frame-src 'none'; base-uri 'none'; " +
                                        "form-action 'none'; img-src 'self'; font-src 'self'; " +
                                        "style-src 'self' 'unsafe-inline'"
                                )
                            ), ByteArrayInputStream(bytes))
                    }
                    done.countDown()
                }
                override fun error(code: String, message: String?, details: Any?) = done.countDown()
                override fun notImplemented() = done.countDown()
            })
        }
        return if (done.await(10, TimeUnit.SECONDS) && origin != null) response else null
    }

    override fun getView(): View = root

    override fun dispose() {
        origin = null
        measure = null
        fixedZoom = null
        channel.setMethodCallHandler(null)
        root.removeAllViews()
        web?.destroy()
        web = null
    }
}
