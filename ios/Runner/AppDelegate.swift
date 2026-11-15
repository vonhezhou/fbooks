import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.isFileURL {
      SystemFileOpenBridge.shared.enqueue([url])
      return true
    }
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    SystemFileOpenBridge.shared.attach(engineBridge.applicationRegistrar.messenger())
  }
}

final class SystemFileOpenBridge {
  static let shared = SystemFileOpenBridge()
  private var channel: FlutterMethodChannel?
  private var pending = [[String: Any]]()
  private var access = [String: [URL]]()
  private var delivered = Set<String>()
  private var deferred = Set<String>()
  private var activationObserver: NSObjectProtocol?

  func attach(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "fbooks/system_file_open", binaryMessenger: messenger)
    self.channel = channel
    if activationObserver == nil {
      activationObserver = NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.retryPending() }
    }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "connect":
        self.delivered.removeAll()
        result(nil)
      case "takePending":
        do {
          let shared = try ShareInbox.shared().requests()
          let requests = (self.pending + shared).filter { !self.delivered.contains($0["id"] as! String) }
          for request in requests { self.delivered.insert(request["id"] as! String) }
          result(requests)
        } catch {
          result(FlutterError(code: "share_queue", message: error.localizedDescription, details: nil))
        }
      case "retryPending":
        self.retryPending()
        result(nil)
      case "finish", "defer":
        guard let id = call.arguments as? String else {
          result(FlutterError(code: "invalid_request", message: "A request ID is required", details: nil))
          return
        }
        if id.hasPrefix("share-") {
          if call.method == "defer" {
            self.deferred.insert(id)
            result(nil)
            return
          }
          do { try ShareInbox.shared().finish(id) } catch {
            result(FlutterError(code: "share_cleanup", message: error.localizedDescription, details: nil))
            return
          }
        }
        self.deferred.remove(id)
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

  private func retryPending() {
    delivered.subtract(deferred)
    deferred.removeAll()
    channel?.invokeMethod("filesAvailable", arguments: nil)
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
