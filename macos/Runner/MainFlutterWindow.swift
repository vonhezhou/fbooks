import Cocoa
import CoreServices
import FlutterMacOS
import Security
import window_manager

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    flutterViewController.registrar(forPlugin: "EpubOriginal").register(
      EpubOriginalFactory(flutterViewController.engine.binaryMessenger), withId: EpubOriginalFactory.name)
    SystemFileOpenBridge.shared.attach(flutterViewController.engine.binaryMessenger)

    let dictionary = FlutterMethodChannel(
      name: "fbooks/dictionary", binaryMessenger: flutterViewController.engine.binaryMessenger)
    dictionary.setMethodCallHandler { call, result in
      guard call.method == "lookup" else { result(FlutterMethodNotImplemented); return }
      guard let term = call.arguments as? String, !term.isEmpty, term.count <= 64 else {
        result(nil)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let range = CFRange(location: 0, length: term.utf16.count)
        let definition = DCSCopyTextDefinition(nil, term as CFString, range)?.takeRetainedValue() as String?
        DispatchQueue.main.async { result(definition) }
      }
    }

    let files = FlutterMethodChannel(name: "fbooks/file_actions", binaryMessenger: flutterViewController.engine.binaryMessenger)
    files.setMethodCallHandler { call, result in
      guard call.method == "reveal" else { result(FlutterMethodNotImplemented); return }
      guard let value = call.arguments as? String, let url = URL(string: value), url.isFileURL,
        (url.host == nil || url.host == "" || url.host == "localhost"),
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
        attributes[.type] as? FileAttributeType == .typeRegular else {
        result(FlutterError(code: "missing_file", message: "A local file is required", details: nil)); return
      }
      NSWorkspace.shared.activateFileViewerSelecting([url])
      result(nil)
    }

    let credentials = FlutterMethodChannel(
      name: "fbooks/credentials", binaryMessenger: flutterViewController.engine.binaryMessenger)
    credentials.setMethodCallHandler(Self.handleCredentialCall)

    super.awakeFromNib()
  }

  override public func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    hiddenWindowAtLaunch()
  }
}

private extension MainFlutterWindow {
  static func handleCredentialCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let arguments = call.arguments as? [String: Any],
      let key = arguments["key"] as? String, !key.isEmpty
    else {
      result(FlutterError(code: "invalid_key", message: "A credential key is required.", details: nil))
      return
    }
    // 本地登录钥匙串适用于当前 ad-hoc 签名，凭据按应用账户隔离，不查询 iCloud 同步项。
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "flutter_secure_storage_service",
      kSecAttrAccount as String: key,
      kSecAttrSynchronizable as String: false,
    ]
    let status: OSStatus
    switch call.method {
    case "read":
      var lookup = query
      lookup[kSecReturnData as String] = true
      lookup[kSecMatchLimit as String] = kSecMatchLimitOne
      var value: CFTypeRef?
      let readStatus = SecItemCopyMatching(lookup as CFDictionary, &value)
      if readStatus == errSecItemNotFound {
        result(nil)
        return
      }
      if readStatus == errSecSuccess {
        guard let data = value as? Data, let text = String(data: data, encoding: .utf8) else {
          finishCredentialCall(errSecDecode, result: result)
          return
        }
        result(text)
        return
      }
      status = readStatus
    case "write":
      guard let value = arguments["value"] as? String else {
        result(FlutterError(code: "invalid_value", message: "A credential value is required.", details: nil))
        return
      }
      let attributes = [kSecValueData as String: Data(value.utf8)]
      let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
      if updateStatus == errSecItemNotFound {
        var item = query
        item[kSecValueData as String] = Data(value.utf8)
        let addStatus = SecItemAdd(item as CFDictionary, nil)
        // 并发创建同一账户时再次原子更新，避免删除旧凭据后再写入。
        status = addStatus == errSecDuplicateItem
          ? SecItemUpdate(query as CFDictionary, attributes as CFDictionary) : addStatus
      } else {
        status = updateStatus
      }
    case "delete":
      let deleteStatus = SecItemDelete(query as CFDictionary)
      status = deleteStatus == errSecItemNotFound ? errSecSuccess : deleteStatus
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    finishCredentialCall(status, result: result)
  }

  static func finishCredentialCall(_ status: OSStatus, result: @escaping FlutterResult) {
    if status == errSecSuccess {
      result(nil)
    } else {
      result(FlutterError(code: "\(status)", message: "Credential storage operation failed.", details: nil))
    }
  }
}
