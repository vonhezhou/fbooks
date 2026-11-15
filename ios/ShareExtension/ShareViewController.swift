import Social
import UniformTypeIdentifiers
import UIKit

final class ShareViewController: SLComposeServiceViewController {
  private var importing = false
  private var importTask: Task<Void, Never>?

  override func viewDidLoad() {
    super.viewDidLoad()
    placeholder = NSLocalizedString("Open fBooks after sharing to finish importing these files.", comment: "")
  }

  override func isContentValid() -> Bool {
    !importing && !(extensionContext?.inputItems.isEmpty ?? true)
  }

  override func didSelectPost() {
    guard !importing else { return }
    importing = true
    validateContent()
    importTask = Task { @MainActor in
      var batch: URL?
      var inbox: ShareInbox?
      do {
        let store = try ShareInbox.shared()
        inbox = store
        let staging = try store.begin()
        batch = staging
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
          .flatMap { $0.attachments ?? [] }
        var files = [String]()
        for provider in providers {
          guard let type = provider.registeredTypeIdentifiers.first(where: {
            UTType($0)?.conforms(to: .data) == true
          }) else { throw CocoaError(.fileReadUnsupportedScheme) }
          let index = files.count
          let file: String = try await withCheckedThrowingContinuation { continuation in
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
              provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, error in
                do {
                  guard let url = item as? URL else { throw error ?? CocoaError(.fileReadUnknown) }
                  continuation.resume(returning: try store.copy(url, into: staging, index: index))
                } catch { continuation.resume(throwing: error) }
              }
            } else {
              provider.loadFileRepresentation(forTypeIdentifier: type) { url, error in
                do {
                  guard let url = url else { throw error ?? CocoaError(.fileReadUnknown) }
                  // 回调结束后系统可以删除临时文件，必须在回调内完成复制。
                  continuation.resume(returning: try store.copy(url, into: staging, index: index))
                } catch { continuation.resume(throwing: error) }
              }
            }
          }
          try Task.checkCancellation()
          files.append(file)
        }
        try Task.checkCancellation()
        try store.commit(staging, files: files)
        extensionContext?.completeRequest(returningItems: nil)
      } catch {
        if let batch = batch { inbox?.cancel(batch) }
        if Task.isCancelled { return }
        importing = false
        validateContent()
        let alert = UIAlertController(
          title: NSLocalizedString("Import failed", comment: ""),
          message: error.localizedDescription, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default))
        present(alert, animated: true)
      }
    }
  }

  override func didSelectCancel() {
    importTask?.cancel()
    super.didSelectCancel()
  }

  override func configurationItems() -> [Any]! { [] }
}
