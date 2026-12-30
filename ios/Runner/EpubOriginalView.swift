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
  #if os(iOS)
    // 部署目标包含 iOS 17 之前的系统，闭包仅在系统提供文本放大镜时持有会话。
    private var editMenu: ((CGPoint?, Bool) -> Void)?
    private var updateLoupe: ((CGPoint?) -> Void)?
    private func hideLoupe() {
      updateLoupe?(nil)
      updateLoupe = nil
    }
  #endif
  private var fixed = false
  private var canMeasure = false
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
    #if os(macOS)
      config.userContentController.add(self, contentWorld: .defaultClient, name: "originalTap")
    #else
      config.userContentController.add(self, contentWorld: .defaultClient, name: "fixedLoupe")
    #endif
    let web = WKWebView(frame: frame, configuration: config)
    web.navigationDelegate = self
    #if os(iOS)
      web.allowsLinkPreview = false
      config.userContentController.add(self, contentWorld: .defaultClient, name: "fixedMenu")
      if #available(iOS 16.0, *) {
        let menu = UIEditMenuInteraction(delegate: nil)
        editMenu = { [weak web] point, below in
          guard let web else { return }
          if point != nil && menu.view == nil { web.addInteraction(menu) }
          guard let point else { menu.dismissMenu(); return }
          let configuration = UIEditMenuConfiguration(identifier: nil, sourcePoint: point)
          configuration.preferredArrowDirection = below ? .up : .down
          menu.presentEditMenu(with: configuration)
        }
      } else {
        editMenu = { [weak web] point, _ in
          guard let web else { return }
          if let point {
            UIMenuController.shared.showMenu(from: web, rect: CGRect(origin: point, size: .zero))
          } else {
            UIMenuController.shared.hideMenu(from: web)
          }
        }
      }
    #endif
    view = web
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let self else {
        reply(false)
        return
      }
      #if os(iOS)
        if call.method == "fixedGrip" {
          guard self.page != nil, self.fixed, let web = self.view,
            let args = call.arguments as? [Any], args.count == 3,
            let phase = args[0] as? String, ["start", "move", "end", "cancel"].contains(phase),
            let x = args[1] as? Double, let y = args[2] as? Double, x.isFinite, y.isFinite
          else { reply(false); return }
          web.callAsyncJavaScript(
            "return window[Symbol.for('fbooks.fixedGrip')]?.(phase, x, y) ?? false",
            arguments: ["phase": phase, "x": x, "y": y], in: nil, in: .defaultClient
          ) { result in reply((try? result.get() as? Bool) ?? false) }
          return
        }
        if call.method == "fixedDoubleTap" {
          guard self.page != nil, self.fixed, let web = self.view,
            let point = call.arguments as? [Double], point.count == 2,
            point.allSatisfy({ $0.isFinite && $0 >= 0 })
          else { reply(false); return }
          web.callAsyncJavaScript(
            "window[Symbol.for('fbooks.fixedDoubleTap')]?.(x, y)",
            arguments: ["x": point[0], "y": point[1]], in: nil, in: .defaultClient
          ) { _ in reply(true) }
          return
        }
      #endif
      if call.method == "fixedZoom" {
        guard self.page != nil, self.fixed, let web = self.view, let script = Self.fixedZoom,
          let values = call.arguments as? [Int],
          values.isEmpty || (values.count == 6 && values.allSatisfy({ (1...2147483647).contains($0) }))
        else {
          reply(nil)
          return
        }
        // 只有确认作者视口后才接管缩放。缺少可靠尺寸时保留原有 WebKit 适配。
        let previous = web.pageZoom
        if !values.isEmpty { web.pageZoom = 1 }
        web.evaluateJavaScript("\(script)(\(values))", in: nil, in: .defaultClient) { result in
          let response = try? result.get() as? [Any]
          if response == nil { web.pageZoom = previous }
          reply(response)
        }
        return
      }
      if ["position", "selection", "highlights", "hit", "theme", "fontScale", "pagination"].contains(call.method) {
        guard self.page != nil, self.canMeasure, let web = self.view, let script = Self.measure else {
          reply(nil)
          return
        }
        let argument: String
        switch call.method {
        case "selection": argument = "-2"
        case "pagination":
          guard let action = call.arguments as? Int, (-2...2).contains(action) else {
            reply(nil)
            return
          }
          argument = "{page:\(action)}"
        case "fontScale":
          guard let percent = call.arguments as? Int, (80...200).contains(percent) else {
            reply(nil)
            return
          }
          argument = "{fontScale:\(percent)}"
        case "theme":
          guard let index = call.arguments as? Int, (0...4).contains(index) else {
            reply(nil)
            return
          }
          argument = [index].description
        case "hit":
          guard let point = call.arguments as? [Int], point.count == 2,
            point.allSatisfy({ (0...100000).contains($0) })
          else {
            reply(nil)
            return
          }
          argument = point.description
        case "position":
          guard let seek = call.arguments as? Int, (-1...262144).contains(seek) else {
            reply(nil)
            return
          }
          #if os(iOS)
            if seek >= 0 {
              // WKWebView 的异步滚动可能在合成时覆盖脚本刚读到的位置。
              // 等待上一帧提交，只移动一次，再核对后续帧实际显示的原文。
              let seekScript = """
                const locate = \(script);
                const frame = () => new Promise(done => requestAnimationFrame(done));
                const began = performance.now();
                await frame();
                if (performance.now() - began > 1000) return null;
                const beforeX = window.scrollX, beforeY = window.scrollY;
                const moved = locate(offset);
                if (!moved) return null;
                await frame();
                await frame();
                // 合成时滚动位置可能取整，上一行残边消失。只读复核目标和连续两帧的首字。
                const sameScroll = (x, y) =>
                  Math.abs(x - moved[2]) <= 1 && Math.abs(y - moved[3]) <= 1;
                const matches = v => v && v[0] === moved[0] && v[4] === moved[4] &&
                  v[5] === moved[5] && sameScroll(v[2], v[3]);
                let current = locate(offset, true);
                // 首次合成可能短暂读回移动前的坐标。只在缺帧且坐标属于移动前后
                // 两个已知位置时等待一帧，仍须连续两帧确认目标，绝不重新滚动。
                if (!current && (sameScroll(window.scrollX, window.scrollY) ||
                    (window.scrollX === beforeX && window.scrollY === beforeY))) {
                  await frame();
                  current = locate(offset, true);
                }
                if (!matches(current)) return null;
                await frame();
                const stable = locate(offset, true);
                return matches(stable) && current[1] === stable[1] ? stable : null;
                """
              web.callAsyncJavaScript(seekScript, arguments: ["offset": seek], in: nil, in: .defaultClient) { result in
                reply(try? result.get() as? [Any])
              }
              return
            }
          #endif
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
        #if os(iOS)
          self.editMenu?(nil, false)
          self.hideLoupe()
        #endif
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
      // 分窗章只展示原文，不能用整章 DOM 偏移定位局部正文。
      self.canMeasure = !self.fixed && params["measure"] as? Bool == true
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
    if let page, action.navigationType == .linkActivated,
      action.sourceFrame.isMainFrame, action.targetFrame?.isMainFrame == true,
      let address = action.request.url?.absoluteString {
      let prefix = page.absoluteString + "?fbooks-link="
      if address.hasPrefix(prefix), let id = Int(address.dropFirst(prefix.count)),
        (0..<4096).contains(id) {
        channel.invokeMethod("link", arguments: id)
      }
      decisionHandler(.cancel)
      return
    }
    decisionHandler(
      action.targetFrame?.isMainFrame == true && page != nil && action.request.url == page
        ? .allow : .cancel)
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    // 仅读回布局数据，页面脚本始终禁用。固定版式整页缩放，可重排正文保持列宽。
    var script = ""
    #if os(macOS)
      // WKWebView 会先消费 AppKit 点击。在隔离环境观察可信的短按，不阻止链接和原生选区。
      if canMeasure {
        script = """
          (() => {
            let down;
            document.addEventListener('mousedown', e => {
              down = e.isTrusted && e.button === 0 ? e : null;
            }, true);
            document.addEventListener('click', e => {
              const start = down;
              down = null;
              if (!start || !e.isTrusted || e.button !== 0 || e.detail !== 1 ||
                  e.timeStamp - start.timeStamp > 350 || e.target.closest('a,button') ||
                  Math.hypot(e.clientX - start.clientX, e.clientY - start.clientY) > 8) return;
              window.webkit.messageHandlers.originalTap.postMessage(
                [e.clientX / visualViewport.width, e.clientY / visualViewport.height]);
            }, true);
          })();
          """
      }
      script += "return "
    #endif
    script += """
      (() => {
        const root = document.documentElement;
        if (!document.body || Array.from(document.images).some(i=>!i.naturalWidth)) return null;
        return [root.scrollWidth, root.scrollHeight];
      })()
      """
    let finish: (Result<Any, Error>) -> Void = { [weak self] result in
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
    #if os(macOS)
      // AppKit 以零尺寸创建 WebView。文档可能已加载，首个可见字仍要等视口完成布局。
      let readyScript = """
        if (!window.innerWidth || !window.innerHeight) {
          await new Promise(resolve => {
            function laidOut() {
              if (!window.innerWidth || !window.innerHeight) return;
              window.removeEventListener('resize', laidOut);
              resolve();
            }
            window.addEventListener('resize', laidOut);
          });
        }
        \(script)
        """
      webView.callAsyncJavaScript(
        readyScript, arguments: [:], in: nil, in: .defaultClient, completionHandler: finish)
    #else
      webView.evaluateJavaScript(script, in: nil, in: .defaultClient, completionHandler: finish)
    #endif
  }

  // 从应用包读取，绝不从出版物或通道接收可执行文本。
  private static let measure = bundledScript("epub_position")
  private static let fixedZoom = bundledScript("epub_fixed_zoom")

  private static func bundledScript(_ name: String) -> String? {
    guard let path = Bundle.main.privateFrameworksURL?.appendingPathComponent("App.framework"),
      let resources = Bundle(url: path)?.resourceURL
    else { return nil }
    let script = resources.appendingPathComponent("flutter_assets/assets/reader/\(name).js")
    return try? String(contentsOf: script, encoding: .utf8)
  }

  private func fail() {
    #if os(iOS)
      hideLoupe()
    #endif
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

#if os(macOS)
  extension OriginalBridge: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
      guard page != nil, canMeasure, message.webView === view, message.frameInfo.isMainFrame,
        let point = message.body as? [Double], point.count == 2,
        point.allSatisfy({ (0...1).contains($0) })
      else { return }
      channel.invokeMethod("tap", arguments: point)
    }
  }
#else
  extension OriginalBridge: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
      guard fixed, page != nil, message.webView === view,
        message.frameInfo.isMainFrame, let web = view, let values = message.body as? [Double]
      else { return }
      if message.name == "fixedMenu" {
        guard values.count == 3, values.allSatisfy({ $0.isFinite }) else {
          editMenu?(nil, false)
          return
        }
        editMenu?(CGPoint(x: values[0], y: values[1]), values[2] == 1)
        return
      }
      guard (2...3).contains(values.count), values.allSatisfy({ $0.isFinite }) else {
        hideLoupe()
        return
      }
      if values.count == 3 { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
      guard #available(iOS 17.0, *) else { return }
      let point = CGPoint(x: values[0], y: values[1])
      if let updateLoupe {
        updateLoupe(point)
        return
      }
      if let session = UITextLoupeSession.begin(at: point, fromSelectionWidgetView: nil, in: web) {
        updateLoupe = { point in
          guard let point else { session.invalidate(); return }
          session.move(to: point, withCaretRect: .null, trackingCaret: false)
        }
      }
    }
  }
#endif
