import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func application(_ application: NSApplication, open urls: [URL]) {
    SystemFileOpenBridge.shared.enqueue(urls)
    NSApp.activate(ignoringOtherApps: true)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}

final class SystemFileOpenBridge {
  static let shared = SystemFileOpenBridge()
  private var channel: FlutterMethodChannel?
  private var pending = [[String: Any]]()
  private var access = [String: [URL]]()
  private var delivered = Set<String>()

  func attach(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "fbooks/system_file_open", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "connect":
        self.delivered.removeAll()
        result(nil)
      case "takePending":
        let requests = self.pending.filter { !self.delivered.contains($0["id"] as! String) }
        for request in requests { self.delivered.insert(request["id"] as! String) }
        result(requests)
      case "retryPending":
        result(nil)
      case "finish", "defer":
        guard let id = call.arguments as? String else {
          result(FlutterError(code: "invalid_request", message: "A request ID is required", details: nil))
          return
        }
        self.pending.removeAll { $0["id"] as? String == id }
        self.delivered.remove(id)
        for url in self.access.removeValue(forKey: id) ?? [] {
          url.stopAccessingSecurityScopedResource()
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func enqueue(_ urls: [URL]) {
    let files = urls.filter { $0.isFileURL }
    guard !files.isEmpty else { return }
    let id = UUID().uuidString
    // 从系统回调接到文件起持有访问权，直到 Dart 完成托管复制或取消。
    access[id] = files.filter { $0.startAccessingSecurityScopedResource() }
    pending.append(["id": id, "urls": files.map { $0.standardizedFileURL.absoluteString }])
    channel?.invokeMethod("filesAvailable", arguments: nil)
  }
}
