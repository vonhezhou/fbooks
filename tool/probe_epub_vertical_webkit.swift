// macOS 离线排版对照。默认使用合成章节，运行 swift -swift-version 6 tool/probe_epub_vertical_webkit.swift。
// 可追加《草枕》样章目录，目录内需有解包后的 one.xhtml、vertical.css 和 horizontal.css。
import AppKit
import WebKit

@MainActor
final class VerticalProbe: NSObject, WKURLSchemeHandler, WKNavigationDelegate {
  private var chapter = URL(string: "epub-local://current/xhtml/chapter.xhtml")!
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

  private var archive = false
  private var fixed = false
  private var started = 0.0

  func useArchive(_ uri: String, fixed: Bool) {
    guard let url = URL(string: uri), url.scheme == "epub-local", url.host != nil else { exit(64) }
    chapter = url
    archive = true
    self.fixed = fixed
  }

  func run() {
    started = ProcessInfo.processInfo.systemUptime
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
    if archive {
      // 同步管道仅用于独立探针。应用内的资源读取须在后台会话中进行。
      FileHandle.standardOutput.write(Data("GET \(url.absoluteString)\n".utf8))
      guard let line = readLine(), let split = line.firstIndex(of: " "),
        let data = Data(base64Encoded: String(line[line.index(after: split)...]))
      else {
        task.didFailWithError(URLError(.resourceUnavailable))
        return
      }
      respond(task, url, String(line[..<split]), data)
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
    respond(task, url, type, Data(body.utf8))
  }

  private func respond(_ task: WKURLSchemeTask, _ url: URL, _ type: String, _ data: Data) {
    let policy =
      "default-src 'none'; img-src epub-local:; font-src epub-local:; style-src epub-local: 'unsafe-inline'; base-uri 'none'; form-action 'none'"
    let response = HTTPURLResponse(
      url: url, statusCode: 200, httpVersion: nil,
      headerFields: [
        "X-Content-Type-Options": "nosniff",
        "Content-Type": type.hasPrefix("text/") || type == "application/xhtml+xml"
          ? type + "; charset=utf-8" : type, "Content-Security-Policy": policy,
      ])!
    task.didReceive(response)
    task.didReceive(data)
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
    measure(webView, fitPage: fixed)
  }

  private func measure(_ webView: WKWebView, fitPage: Bool) {
    // 仅由宿主在独立环境读回布局，书籍自身脚本始终禁用。
    let script =
      archive
      ? """
      (() => {
        const root = document.documentElement, body = document.body;
        const notes = Array.from(body.querySelectorAll('rt'));
        const images = Array.from(document.images);
        const vertical = getComputedStyle(body).writingMode.startsWith('vertical');
        return {
          content: !!body.innerText.trim() || images.length > 0 || !!body.querySelector('svg,math') ||
            getComputedStyle(body).backgroundImage !== 'none',
          images: images.every(i => i.naturalWidth > 0),
          ruby: notes.every(n => n.getBoundingClientRect().height > 0),
          inactive: !document.querySelector('iframe,script,object,embed,base'),
          vertical, noteCount: notes.length, imageCount: images.length,
          width: root.scrollWidth, height: root.scrollHeight,
          fits: root.scrollWidth <= window.innerWidth + 1 && root.scrollHeight <= window.innerHeight + 1
        };
      })()
      """
      : sample.isEmpty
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
        if self.archive {
          guard let report = try result.get() as? [String: Any] else { exit(1) }
          if fitPage, let width = report["width"] as? Double,
            let height = report["height"] as? Double
          {
            let scale = min(webView.bounds.width / width, webView.bounds.height / height)
            guard scale.isFinite && scale > 0 else { exit(1) }
            if scale < 1 {
              webView.pageZoom = scale
              self.measure(webView, fitPage: false)
              return
            }
          }
          if self.fixed && report["fits"] as? Bool != true {
            print("fixed page overflow")
            exit(1)
          }
          let elapsed = ProcessInfo.processInfo.systemUptime - self.started
          print("loadToLayoutMs", Int(elapsed * 1000))
          for key in report.keys.sorted() { print(key, report[key]!) }
          guard
            ["content", "images", "ruby", "inactive"].allSatisfy({ report[$0] as? Bool == true })
          else { exit(1) }
          webView.takeSnapshot(with: nil) { image, error in
            guard let image, error == nil else { exit(1) }
            print(
              "loadToSnapshotMs", Int((ProcessInfo.processInfo.systemUptime - self.started) * 1000))
            var usage = rusage()
            guard getrusage(RUSAGE_SELF, &usage) == 0 else { exit(1) }
            // 不含独立的 WebContent、GPU 和 Dart 进程，不能据此比较两套引擎的整机成本。
            print("hostPeakRssBytes", usage.ru_maxrss)
            if let path = ProcessInfo.processInfo.environment["FBOOKS_EPUB_SNAPSHOT"],
              let raw = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: raw)?.representation(using: .png, properties: [:])
            {
              do {
                try png.write(to: URL(fileURLWithPath: path), options: .withoutOverwriting)
              } catch {
                print("snapshot write failed")
                exit(1)
              }
            }
            exit(0)
          }
          return
        }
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
if CommandLine.arguments.count == 3 && ["--archive", "--fixed"].contains(CommandLine.arguments[1]) {
  probe.useArchive(CommandLine.arguments[2], fixed: CommandLine.arguments[1] == "--fixed")
} else if CommandLine.arguments.count == 2 {
  try probe.loadSample(URL(fileURLWithPath: CommandLine.arguments[1]))
}
probe.run()
DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
  print("WebKit probe timed out")
  exit(1)
}
app.run()
