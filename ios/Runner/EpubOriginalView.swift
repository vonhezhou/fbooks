import WebKit

#if os(iOS)
  import Flutter
  import UIKit
#else
  import FlutterMacOS
  import Cocoa
#endif

final class EpubOriginalFactory: NSObject, FlutterPlatformViewFactory {
  static let name = "fbooks/epub-original"
  private let messenger: FlutterBinaryMessenger

  init(_ messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  #if os(iOS)
    func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?)
      -> FlutterPlatformView
    {
      OriginalContainer(OriginalBridge(messenger, id).makeView(frame))
    }
  #else
    func create(withViewIdentifier id: Int64, arguments args: Any?) -> NSView {
      OriginalBridge(messenger, id).makeView(.zero)
    }
  #endif
}

#if os(iOS)
  private final class OriginalContainer: NSObject, FlutterPlatformView {
    let content: WKWebView
    init(_ view: WKWebView) { content = view }
    func view() -> UIView { content }
  }
#endif

// 每个 WKWebView 的配置强持有自己的 scheme handler，不跨书复用缓存或通道。
private final class OriginalBridge: NSObject, WKURLSchemeHandler, WKNavigationDelegate {
  private let channel: FlutterMethodChannel
  private weak var view: WKWebView?
  private var page: URL?
  private var fixed = false
  private var pending = Set<ObjectIdentifier>()

  init(_ messenger: FlutterBinaryMessenger, _ id: Int64) {
    channel = FlutterMethodChannel(
      name: "\(EpubOriginalFactory.name)/\(id)", binaryMessenger: messenger)
  }

  func makeView(_ frame: CGRect) -> WKWebView {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    config.defaultWebpagePreferences.allowsContentJavaScript = false
    config.preferences.javaScriptCanOpenWindowsAutomatically = false
    config.setURLSchemeHandler(self, forURLScheme: "epub-local")
    let web = WKWebView(frame: frame, configuration: config)
    web.navigationDelegate = self
    #if os(iOS)
      web.allowsLinkPreview = false
    #endif
    view = web
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let self else {
        reply(false)
        return
      }
      if ["position", "selection", "highlights"].contains(call.method) {
        guard self.page != nil, !self.fixed, let web = self.view, let script = Self.measure else {
          reply(nil)
          return
        }
        let argument: String
        switch call.method {
        case "selection": argument = "-2"
        case "position":
          guard let seek = call.arguments as? Int, (-1...262144).contains(seek) else {
            reply(nil)
            return
          }
          argument = String(seek)
        default:
          guard let values = call.arguments as? [Int], values.count <= 12288,
            values.count % 3 == 0, values.allSatisfy({ (0...262144).contains($0) })
          else {
            reply(nil)
            return
          }
          argument = values.description
        }
        web.evaluateJavaScript("\(script)(\(argument))", in: nil, in: .defaultClient) { result in
          reply(try? result.get() as? [Any])
        }
        return
      }
      if call.method == "close" {
        self.page = nil
        self.pending.removeAll()
        self.view?.stopLoading()
        self.channel.setMethodCallHandler(nil)
        reply(true)
        return
      }
      guard call.method == "open", self.page == nil,
        let params = call.arguments as? [String: Any],
        let value = params["url"] as? String, let url = URL(string: value),
        url.scheme == "epub-local", url.host != nil, let view = self.view
      else {
        reply(false)
        return
      }
      self.page = url
      self.fixed = params["fixed"] as? Bool == true
      view.load(URLRequest(url: url))
      reply(true)
    }
    return web
  }

  func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
    guard let url = task.request.url, let page, url.host == page.host else {
      task.didFailWithError(URLError(.noPermissionsToReadFile))
      return
    }
    let id = ObjectIdentifier(task)
    pending.insert(id)
    channel.invokeMethod("read", arguments: url.absoluteString) { [weak self] result in
      guard let self, self.pending.remove(id) != nil else { return }
      let policy =
        "default-src 'none'; img-src epub-local:; font-src epub-local:; style-src epub-local: 'unsafe-inline'; base-uri 'none'; form-action 'none'"
      guard let response = result as? [String: Any], let mime = response["type"] as? String,
        let bytes = response["bytes"] as? FlutterStandardTypedData,
        let header = HTTPURLResponse(
          url: url, statusCode: 200, httpVersion: nil,
          headerFields: [
            "Content-Security-Policy": policy, "X-Content-Type-Options": "nosniff",
            "Content-Type": mime.hasPrefix("text/") ? mime + "; charset=utf-8" : mime,
          ])
      else {
        task.didFailWithError(URLError(.resourceUnavailable))
        return
      }
      task.didReceive(header)
      task.didReceive(bytes.data)
      task.didFinish()
    }
  }

  func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
    pending.remove(ObjectIdentifier(task))
  }

  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
  ) {
    decisionHandler(
      action.targetFrame?.isMainFrame == true && page != nil && action.request.url == page
        ? .allow : .cancel)
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    // 仅读回布局数据，页面脚本始终禁用。固定版式整页缩放，可重排正文保持列宽。
    let script = """
      (() => {
        const root = document.documentElement;
        if (!document.body || Array.from(document.images).some(i=>!i.naturalWidth)) return null;
        return [root.scrollWidth, root.scrollHeight];
      })()
      """
    webView.evaluateJavaScript(script, in: nil, in: .defaultClient) { [weak self] result in
      guard let self, self.page != nil, let web = self.view else { return }
      guard let size = try? result.get() as? [Double], size.count == 2,
        size[0] > 0, size[1] > 0
      else {
        self.fail()
        return
      }
      if self.fixed && web.bounds.width > 0 && web.bounds.height > 0 {
        web.pageZoom = min(1, web.bounds.width / size[0], web.bounds.height / size[1])
      }
      self.channel.invokeMethod("ready", arguments: nil)
    }
  }

  // 从应用包读取，绝不从出版物或通道接收可执行文本。
  private static let measure: String? = {
    guard let path = Bundle.main.privateFrameworksURL?.appendingPathComponent("App.framework"),
      let resources = Bundle(url: path)?.resourceURL
    else { return nil }
    let script = resources.appendingPathComponent("flutter_assets/assets/reader/epub_position.js")
    return try? String(contentsOf: script, encoding: .utf8)
  }()

  private func fail() {
    if page != nil { channel.invokeMethod("failed", arguments: nil) }
  }
  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    fail()
  }
  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: Error
  ) { fail() }
  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { fail() }
}
