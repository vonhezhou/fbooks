import Foundation
import XCTest
@testable import Runner

final class ShareInboxTests: XCTestCase {
  private var root: URL!
  private var inbox: ShareInbox!

  override func setUpWithError() throws {
    root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    inbox = ShareInbox(root: root.appendingPathComponent("inbox"))
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: root)
  }

  private func source(_ text: String = "阅读正文") throws -> URL {
    let file = root.appendingPathComponent("中文 书籍.txt")
    try Data(text.utf8).write(to: file)
    return file
  }

  func testUncommittedCopyIsInvisibleAndCancellationRemovesOnlyStaging() throws {
    let batch = try inbox.begin()
    _ = try inbox.copy(source(), into: batch, index: 0)
    XCTAssertTrue(try inbox.requests().isEmpty)
    inbox.cancel(batch)
    XCTAssertFalse(FileManager.default.fileExists(atPath: batch.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: try source().path))
  }

  func testCommittedFilesSurviveNewStoreAndFinishIsIdempotent() throws {
    let batch = try inbox.begin()
    let file = try inbox.copy(source(), into: batch, index: 0)
    try inbox.commit(batch, files: [file])
    let reloaded = ShareInbox(root: inbox.root)
    let request = try XCTUnwrap(reloaded.requests().first)
    XCTAssertEqual(request["persistent"] as? Bool, true)
    let urls = try XCTUnwrap(request["urls"] as? [String])
    XCTAssertEqual(try String(contentsOf: XCTUnwrap(URL(string: urls[0])), encoding: .utf8), "阅读正文")
    let id = try XCTUnwrap(request["id"] as? String)
    try reloaded.finish(id)
    try reloaded.finish(id)
    XCTAssertTrue(try inbox.requests().isEmpty)
  }

  func testMultipleFilesWithSameNameRemainDistinct() throws {
    let batch = try inbox.begin()
    let first = try inbox.copy(source("first"), into: batch, index: 0)
    let second = try inbox.copy(source("second"), into: batch, index: 1)
    try inbox.commit(batch, files: [first, second])
    let request = try XCTUnwrap(inbox.requests().first)
    let urls = try XCTUnwrap(request["urls"] as? [String])
    XCTAssertEqual(try urls.map { try String(contentsOf: XCTUnwrap(URL(string: $0)), encoding: .utf8) }, ["first", "second"])
  }

  func testFailedCopyCanBeCancelledWithoutPublishingPartialBatch() throws {
    let batch = try inbox.begin()
    _ = try inbox.copy(source(), into: batch, index: 0)
    XCTAssertThrowsError(try inbox.copy(root.appendingPathComponent("missing.txt"), into: batch, index: 1))
    inbox.cancel(batch)
    XCTAssertTrue(try inbox.requests().isEmpty)
  }

  func testManifestCannotReadOutsideItsBatch() throws {
    let batch = try inbox.begin()
    try inbox.commit(batch, files: ["../中文 书籍.txt"])
    XCTAssertThrowsError(try inbox.requests())
  }

  func testFinishRejectsPathTraversal() throws {
    XCTAssertThrowsError(try inbox.finish("share-../outside"))
  }

  func testSymbolicLinkCannotBePublishedAsASharedFile() throws {
    let link = root.appendingPathComponent("linked.txt")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: source())
    let batch = try inbox.begin()
    XCTAssertThrowsError(try inbox.copy(link, into: batch, index: 0))
    inbox.cancel(batch)
    XCTAssertTrue(try inbox.requests().isEmpty)
  }

  func testCleanupRetainsLiveCopiesAndRemovesInterruptedCopies() throws {
    let active = try inbox.begin()
    var interrupted: ShareInbox? = ShareInbox(root: inbox.root)
    let abandoned = try XCTUnwrap(interrupted).begin()
    interrupted = nil
    let another = ShareInbox(root: inbox.root)
    let next = try another.begin()
    XCTAssertTrue(FileManager.default.fileExists(atPath: active.path))
    XCTAssertFalse(FileManager.default.fileExists(atPath: abandoned.path))
    inbox.cancel(active)
    another.cancel(next)
  }
}
