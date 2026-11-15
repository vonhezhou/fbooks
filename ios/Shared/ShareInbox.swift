import Foundation
import Darwin

/// 扩展先原子提交整批文件，主应用成功导入后才删除。未提交目录不参与读取。
final class ShareInbox {
  static let appGroup = "group.com.github.vonhezhou.fbooks"
  let root: URL
  private let manager = FileManager.default
  private var locks = [String: Int32]()

  init(root: URL) { self.root = root }

  deinit { for descriptor in locks.values { close(descriptor) } }

  static func shared() throws -> ShareInbox {
    guard let root = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: appGroup
    ) else {
      throw NSError(domain: "FbooksShare", code: 1, userInfo: [
        NSLocalizedDescriptionKey: "Shared storage is unavailable. Check App Group signing."
      ])
    }
    return ShareInbox(root: root.appendingPathComponent("ShareInbox", isDirectory: true))
  }

  func begin() throws -> URL {
    try manager.createDirectory(at: root, withIntermediateDirectories: true)
    let guardFile = open(root.appendingPathComponent("staging.lock").path, O_CREAT | O_RDWR, 0o600)
    guard guardFile >= 0 else { throw CocoaError(.fileWriteUnknown) }
    defer { close(guardFile) }
    guard flock(guardFile, LOCK_EX) == 0 else { throw CocoaError(.fileWriteUnknown) }
    let staging = root.appendingPathComponent("staging", isDirectory: true)
    try manager.createDirectory(at: staging, withIntermediateDirectories: true)
    // 进程退出会自动释放锁，清理中断复制时保留其他扩展仍在写入的批次。
    for old in try manager.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil) {
      let descriptor = open(old.appendingPathComponent("copy.lock").path, O_CREAT | O_RDWR, 0o600)
      if descriptor >= 0 {
        if flock(descriptor, LOCK_EX | LOCK_NB) == 0 { try? manager.removeItem(at: old) }
        close(descriptor)
      }
    }
    let batch = staging.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try manager.createDirectory(at: batch, withIntermediateDirectories: false)
    let descriptor = open(batch.appendingPathComponent("copy.lock").path, O_CREAT | O_RDWR, 0o600)
    guard descriptor >= 0 else { throw CocoaError(.fileWriteUnknown) }
    guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
      close(descriptor)
      throw CocoaError(.fileWriteUnknown)
    }
    locks[batch.path] = descriptor
    return batch
  }

  func copy(_ source: URL, into batch: URL, index: Int) throws -> String {
    let name = source.lastPathComponent
    guard !name.isEmpty, name != ".", name != ".." else {
      throw CocoaError(.fileReadInvalidFileName)
    }
    let folder = batch.appendingPathComponent(String(index), isDirectory: true)
    try manager.createDirectory(at: folder, withIntermediateDirectories: false)
    let destination = folder.appendingPathComponent(name)
    let scoped = source.startAccessingSecurityScopedResource()
    defer { if scoped { source.stopAccessingSecurityScopedResource() } }
    let sourceValues = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
    guard sourceValues.isRegularFile == true, sourceValues.isSymbolicLink != true else {
      throw CocoaError(.fileReadUnsupportedScheme)
    }
    try manager.copyItem(at: source, to: destination)
    guard try destination.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
      throw CocoaError(.fileReadUnsupportedScheme)
    }
    return "\(index)/\(name)"
  }

  func commit(_ batch: URL, files: [String]) throws {
    guard !files.isEmpty else { throw CocoaError(.fileReadUnknown) }
    let manifest = try JSONSerialization.data(withJSONObject: ["version": 1, "files": files])
    try manifest.write(to: batch.appendingPathComponent("request.json"), options: .atomic)
    let requests = root.appendingPathComponent("requests", isDirectory: true)
    try manager.createDirectory(at: requests, withIntermediateDirectories: true)
    try manager.moveItem(at: batch, to: requests.appendingPathComponent(batch.lastPathComponent))
    release(batch)
  }

  func cancel(_ batch: URL) {
    try? manager.removeItem(at: batch)
    release(batch)
  }

  private func release(_ batch: URL) {
    if let descriptor = locks.removeValue(forKey: batch.path) { close(descriptor) }
  }

  func requests() throws -> [[String: Any]] {
    let requests = root.appendingPathComponent("requests", isDirectory: true)
    guard manager.fileExists(atPath: requests.path) else { return [] }
    return try manager.contentsOfDirectory(at: requests, includingPropertiesForKeys: nil)
      .sorted {
        let key: Set<URLResourceKey> = [.contentModificationDateKey]
        let left = try $0.appendingPathComponent("request.json").resourceValues(forKeys: key)
        let right = try $1.appendingPathComponent("request.json").resourceValues(forKeys: key)
        return (left.contentModificationDate ?? .distantPast) < (right.contentModificationDate ?? .distantPast)
      }.map { batch in
        let data = try Data(contentsOf: batch.appendingPathComponent("request.json"))
        guard UUID(uuidString: batch.lastPathComponent) != nil,
          let manifest = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          manifest["version"] as? Int == 1,
          let files = manifest["files"] as? [String], !files.isEmpty else {
          throw CocoaError(.fileReadCorruptFile)
        }
        let urls = try files.map { file -> String in
          let parts = file.split(separator: "/", omittingEmptySubsequences: false)
          guard parts.count == 2, Int(parts[0]) != nil,
            !parts[1].isEmpty, parts[1] != ".", parts[1] != ".." else {
            throw CocoaError(.fileReadCorruptFile)
          }
          let url = batch.appendingPathComponent(file)
          let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
          guard values.isRegularFile == true, values.isSymbolicLink != true else {
            throw CocoaError(.fileReadCorruptFile)
          }
          return url.absoluteString
        }
        return ["id": "share-\(batch.lastPathComponent)", "urls": urls, "persistent": true]
      }
  }

  func finish(_ id: String) throws {
    guard id.hasPrefix("share-"), UUID(uuidString: String(id.dropFirst(6))) != nil else {
      throw CocoaError(.fileReadInvalidFileName)
    }
    let batch = root.appendingPathComponent("requests", isDirectory: true)
      .appendingPathComponent(String(id.dropFirst(6)), isDirectory: true)
    if manager.fileExists(atPath: batch.path) { try manager.removeItem(at: batch) }
  }
}
