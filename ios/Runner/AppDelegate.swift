import Flutter
import UIKit
import UniformTypeIdentifiers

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
    engineBridge.applicationRegistrar.register(
      EpubOriginalFactory(engineBridge.applicationRegistrar.messenger()), withId: EpubOriginalFactory.name)
    SystemFileOpenBridge.shared.attach(engineBridge.applicationRegistrar.messenger())
    DocumentFolderBridge.shared.attach(engineBridge.applicationRegistrar.messenger())
    let dictionary = FlutterMethodChannel(
      name: "fbooks/dictionary", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    dictionary.setMethodCallHandler { call, result in
      guard call.method == "lookup" else { result(FlutterMethodNotImplemented); return }
      guard let term = call.arguments as? String, !term.isEmpty, term.count <= 64,
        UIReferenceLibraryViewController.dictionaryHasDefinition(forTerm: term) else {
        result(nil)
        return
      }
      guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
        .first(where: { $0.activationState == .foregroundActive }),
        let controller = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController,
        controller.presentedViewController == nil, controller.view.window != nil else {
        result(FlutterError(code: "unavailable", message: nil, details: nil))
        return
      }
      controller.present(UIReferenceLibraryViewController(term: term), animated: true)
      result(true)
    }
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

// 目录与入口均使用原位打开，访问权持有到 Dart 完成托管复制。
final class DocumentFolderBridge: NSObject, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
  static let shared = DocumentFolderBridge()
  private var channel: FlutterMethodChannel?
  private var result: FlutterResult?
  private var root: URL?
  private var fixedEntry: URL?
  private var extensions = [String]()
  private var imageFolder = false
  private var currentAccess = [URL]()
  private var leases = [String: [URL]]()

  func attach(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "fbooks/document_folder", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let self = self else { return }
      switch call.method {
      case "release":
        if let token = call.arguments as? String {
          for url in self.leases.removeValue(forKey: token) ?? [] { url.stopAccessingSecurityScopedResource() }
        }
        reply(nil)
      case "pick":
        guard self.result == nil else {
          reply(FlutterError(code: "folder_busy", message: "A folder selection is already active", details: nil))
          return
        }
        let args = call.arguments as? [String: Any] ?? [:]
        self.extensions = args["extensions"] as? [String] ?? []
        self.imageFolder = args["mode"] as? String == "imageFolder"
        self.fixedEntry = (args["entry"] as? String).flatMap(URL.init(string:))
        self.root = (args["directory"] as? String).flatMap(URL.init(string:))
        self.result = reply
        if let root = self.root {
          self.acquire(root)
          if self.imageFolder { self.completeFolder() } else { self.chooseEntry() }
        } else {
          self.present(types: [.folder], directory: nil)
        }
      default: reply(FlutterMethodNotImplemented)
      }
    }
  }

  private func acquire(_ url: URL) {
    if url.startAccessingSecurityScopedResource() { currentAccess.append(url) }
  }

  private func present(types: [UTType], directory: URL?) {
    guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
      .first(where: { $0.activationState == .foregroundActive }),
      var controller = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      finish(error: "No active window is available")
      return
    }
    while let presented = controller.presentedViewController { controller = presented }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
    picker.allowsMultipleSelection = false
    picker.directoryURL = directory
    picker.delegate = self
    picker.presentationController?.delegate = self
    controller.present(picker, animated: true) { picker.presentationController?.delegate = self }
  }

  private func chooseEntry() {
    if let entry = fixedEntry { complete(entry); return }
    let types = extensions.compactMap { UTType(filenameExtension: $0) }
    present(types: types.isEmpty ? [.data] : types, directory: root)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard result != nil else { return }
    guard let selected = urls.first, selected.isFileURL else { finish(error: "A local document is required"); return }
    acquire(selected)
    if root == nil {
      root = selected
      controller.dismiss(animated: true) {
        if self.imageFolder { self.completeFolder() } else { self.chooseEntry() }
      }
    } else {
      complete(selected)
    }
  }

  private func completeFolder() {
    guard let root = root, root.isFileURL else { finish(error: "A local directory is required"); return }
    let token = UUID().uuidString
    leases[token] = currentAccess; currentAccess = []
    let callback = result
    result = nil; self.root = nil; fixedEntry = nil; imageFolder = false
    callback?(["token": token, "directory": root.absoluteString, "name": root.lastPathComponent])
  }

  private func complete(_ entry: URL) {
    guard let root = root, entry.isFileURL, root.isFileURL else {
      finish(error: "A local directory and entry are required"); return
    }
    let base = root.resolvingSymlinksInPath().standardizedFileURL.path
    let file = entry.resolvingSymlinksInPath().standardizedFileURL.path
    guard file.hasPrefix(base + "/"), extensions.contains(entry.pathExtension.lowercased()) else {
      finish(error: "Choose an entry document within the selected directory"); return
    }
    let token = UUID().uuidString
    leases[token] = currentAccess
    currentAccess = []
    let callback = result
    result = nil; self.root = nil; fixedEntry = nil; imageFolder = false
    callback?(["token": token, "directory": root.absoluteString, "entry": entry.absoluteString])
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish() }
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { finish() }

  private func finish(error: String? = nil) {
    for url in currentAccess { url.stopAccessingSecurityScopedResource() }
    currentAccess = []
    let callback = result
    result = nil; root = nil; fixedEntry = nil; imageFolder = false
    if let error = error {
      callback?(FlutterError(code: "document_folder", message: error, details: nil))
    } else { callback?(nil) }
  }
}
