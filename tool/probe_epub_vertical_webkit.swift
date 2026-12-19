// macOS 离线排版对照。默认使用合成章节，运行 swift -swift-version 6 tool/probe_epub_vertical_webkit.swift。
// 可追加《草枕》样章目录，目录内需有解包后的 one.xhtml、vertical.css 和 horizontal.css。
import AppKit
import WebKit

@MainActor
final class VerticalProbe: NSObject, WKURLSchemeHandler, WKNavigationDelegate {
  private let chapter = URL(string: "epub-local://current/xhtml/chapter.xhtml")!
  private let image = URL(string: "epub-local://current/xhtml/cover.svg")!
  private let other = URL(string: "epub-local://other/cover.svg")!
  private var deniedOther = false
  private var servedImage = false
  private var view: WKWebView!
  private var sample = [URL: String]()

  func loadSample(_ directory: URL) throws {
    // 只读取固定样本清单，不将网页请求路径传给文件系统。
    for (url, name) in [
      (chapter, "one.xhtml"), (vertical, "vertical.css"), (horizontal, "horizontal.css"),
    ] {
      sample[url] = try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
    }
  }

  private let vertical = URL(string: "epub-local://current/css/vertical.css")!
  private let horizontal = URL(string: "epub-local://current/css/horizontal.css")!

  func run() {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    config.defaultWebpagePreferences.allowsContentJavaScript = false
    // 需要收到实际策略拦截事件，不能将域名解析失败误判为网络隔离。
    config.userContentController.addUserScript(
      WKUserScript(
        source: """
          document.addEventListener('securitypolicyviolation', e => {
            if (e.effectiveDirective === 'img-src' && e.blockedURI.startsWith('https://example.invalid'))
              globalThis.blockedRemoteImage = true;
          });
          """, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))
    config.setURLSchemeHandler(self, forURLScheme: chapter.scheme!)
    view = WKWebView(frame: NSRect(x: 0, y: 0, width: 390, height: 844), configuration: config)
    view.navigationDelegate = self
    view.load(URLRequest(url: chapter))
  }

  func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
    guard let url = task.request.url else {
      task.didFailWithError(URLError(.badURL))
      return
    }
    let body: String
    let type: String
    if let resource = sample[url] {
      type = url == chapter ? "application/xhtml+xml" : "text/css"
      body = resource
    } else {
      switch url {
      case chapter:
        type = "application/xhtml+xml"
        body = """
          <html xmlns="http://www.w3.org/1999/xhtml" lang="ja">
          <head><title>竖排对照</title>
          <style>body {writing-mode:vertical-rl;font:22px serif}
          #date {text-combine-upright:all} #note {display:inline-block;writing-mode:horizontal-tb}
          #gloss {display:inline-block;font-size:11px;line-height:1}</style>
          </head><body>
          <script>document.body.id='executed'</script>
          <p id="first">甲乙丙丁戊《書中自有玉》</p>
          <p id="second"><ruby><span id="base">𠮷野</span><rt>よしの</rt></ruby>を登る。<span id="date">12</span>月
          <span id="note">EPUB 3</span></p>
          <p><ruby><span id="east">東</span><rt id="tou">とう</rt><span id="capital">京</span><rt id="kyo">きょう</rt></ruby>
          <span id="gloss"><span id="upper">割注</span><br/><span id="lower">二行</span></span></p>
          <img id="local" src="cover.svg"/><img id="other" src="\(other.absoluteString)"/>
          <img id="remote" src="https://example.invalid/cover.svg"/>
          </body></html>
          """
      case image where sample.isEmpty:
        servedImage = true
        type = "image/svg+xml"
        body =
          #"<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><circle cx="12" cy="12" r="10"/></svg>"#
      default:
        deniedOther = deniedOther || url == other
        task.didFailWithError(URLError(.noPermissionsToReadFile))
        return
      }
    }
    let policy =
      "default-src 'none'; img-src epub-local:; style-src epub-local: 'unsafe-inline'; base-uri 'none'; form-action 'none'"
    let response = HTTPURLResponse(
      url: url, statusCode: 200, httpVersion: nil,
      headerFields: ["Content-Type": type + "; charset=utf-8", "Content-Security-Policy": policy])!
    task.didReceive(response)
    task.didReceive(Data(body.utf8))
    task.didFinish()
  }

  func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
  ) {
    decisionHandler(
      action.targetFrame?.isMainFrame == true && action.request.url == chapter ? .allow : .cancel)
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    // 仅由宿主在独立环境读回布局，书籍自身脚本始终禁用。
    let script =
      sample.isEmpty
      ? """
      (() => {
        const get = id => document.getElementById(id);
        const box = id => get(id).getBoundingClientRect();
        const rt = document.querySelector('rt');
        return {
          vertical: box('first').right > box('second').right && box('first').height > box('first').width,
          ruby: rt.textContent === 'よしの' && rt.offsetHeight > 0 &&
            rt.getBoundingClientRect().left >= box('base').right - 1,
          pairedRuby: box('tou').top < box('kyo').top &&
            box('tou').left >= box('east').right - 1 && box('kyo').left >= box('capital').right - 1,
          splitNote: box('upper').left > box('lower').left && Math.abs(box('upper').top - box('lower').top) < 1,
          combined: box('date').height <= 24 && box('date').height > 0,
          horizontal: box('note').width > box('note').height,
          scriptsDisabled: document.body.id === '',
          imageLoaded: get('local').naturalWidth === 24,
          otherBlocked: get('other').naturalWidth === 0,
          remoteBlocked: get('remote').naturalWidth === 0 &&
            globalThis.blockedRemoteImage === true
        };
      })()
      """
      : """
      (() => {
        const root = document.documentElement;
        const notes = Array.from(document.querySelectorAll('rt'));
        return {
          vertical: getComputedStyle(root).writingMode === 'vertical-rl',
          columns: root.scrollWidth > root.clientWidth && root.scrollHeight <= root.clientHeight,
          ruby: notes.length === 394 && notes.every(n => n.getBoundingClientRect().height > 0)
        };
      })()
      """
    webView.evaluateJavaScript(script, in: nil, in: .defaultClient) { result in
      do {
        guard var checks = try result.get() as? [String: Bool] else { exit(1) }
        if self.sample.isEmpty { checks["isolated"] = self.deniedOther && self.servedImage }
        for key in checks.keys.sorted() { print(key, checks[key]!) }
        exit(checks.values.allSatisfy { $0 } ? 0 : 1)
      } catch {
        print(error)
        exit(1)
      }
    }
  }

  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: Error
  ) {
    print(error)
    exit(1)
  }
}

let app = NSApplication.shared
let probe = VerticalProbe()
if CommandLine.arguments.count == 2 {
  try probe.loadSample(URL(fileURLWithPath: CommandLine.arguments[1]))
}
probe.run()
DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
  print("WebKit probe timed out")
  exit(1)
}
app.run()
