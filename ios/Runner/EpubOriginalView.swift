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
      if call.method == "position", self.page != nil, !self.fixed,
        let seek = call.arguments as? Int, (-1...262144).contains(seek), let web = self.view
      {
        web.evaluateJavaScript(Self.measure(seek), in: nil, in: .defaultClient) { result in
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

  // 仅在宿主隔离环境运行固定代码。按 DOM 顺序查找首个可见字符，像素不作为进度。
  private static func measure(_ seek: Int) -> String {
    #"""
    ((seek) => {
      const body = document.body;
      if (!body || body.querySelector('input,textarea,select,[contenteditable]')) return null;
      const walker = document.createTreeWalker(body, NodeFilter.SHOW_TEXT);
      const nodes = [];
      let text = '';
      for (let n = walker.nextNode(); n; n = walker.nextNode()) {
        if (nodes.length >= 4096 || text.length + n.length > 262144) return null;
        nodes.push([n, text.length]);
        text += n.data;
      }
      const range = document.createRange();
      const viewport = window.visualViewport;
      if (!viewport || viewport.offsetLeft !== 0 || viewport.offsetTop !== 0) return null;
      const w = viewport.width, h = viewport.height;
      function box(n, start, end) {
        range.setStart(n,start);
        range.setEnd(n,end);
        return range.getBoundingClientRect();
      }
      function visible(r) {
        return r.width > 0 && r.height > 0 && r.right > 0 && r.left < w &&
               r.bottom > 0 && r.top < h;
      }
      if (seek >= 0) {
        const entry = nodes.find(([n, base]) => seek >= base && seek < base + n.length);
        if (!entry) return null;
        const [n, base] = entry;
        const r = box(n, seek-base, seek-base+1);
        if (!r.width || !r.height) return null;
        const mode = getComputedStyle(n.parentElement).writingMode;
        const dx = mode === 'vertical-rl' ? r.right - w : mode === 'vertical-lr' ? r.left : 0;
        window.scrollBy({left:dx,top:mode === 'horizontal-tb' ? r.top : 0,behavior:'instant'});
        if (!visible(box(n, seek-base, seek-base+1))) return null;
      }
      let budget = 8192;
      function first(n, lo, hi) {
        if (--budget < 0 || lo >= hi || !visible(box(n,lo,hi))) return -1;
        if (hi-lo === 1) {
          if (/[\s\uFFFC\uDC00-\uDFFF]/.test(n.data[lo])) return -1;
          return getComputedStyle(n.parentElement).visibility === 'visible' ? lo : -1;
        }
        const mid = (lo+hi) >> 1;
        const left = first(n,lo,mid);
        return left >= 0 ? left : first(n,mid,hi);
      }
      for (const [n,base] of nodes) {
        const i = first(n,0,n.length);
        if (i >= 0) return [text,base+i,window.scrollX,window.scrollY,w,h];
      }
      return null;
    })(\#(seek))
    """#
  }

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
