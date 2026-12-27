import XCTest

@testable import KeyClickCore

final class UpdaterTests: XCTestCase {
  private func release(_ tag: String) throws -> Updater.Release {
    let json = """
      {"tag_name": "\(tag)", "assets": [
        {"name": "KeyClick.zip", "browser_download_url": "https://example.com/KeyClick.zip"}]}
      """
    return try JSONDecoder().decode(Updater.Release.self, from: Data(json.utf8))
  }

  func testOnlyHigherVersionsAreNewer() throws {
    XCTAssertTrue(try release("v1.10").isNewer(than: "1.9"))
    XCTAssertFalse(try release("v1.3").isNewer(than: "1.3"))
    XCTAssertFalse(try release("v1.2").isNewer(than: "1.3"))
  }

  func testDownloadSignedByAnotherKeyIsRejected() {
    let system = URL(fileURLWithPath: "/System/Applications")
    let updater = Updater(app: system.appendingPathComponent("Calculator.app"), feed: system)
    XCTAssertThrowsError(try updater.verify(system.appendingPathComponent("Chess.app")))
    XCTAssertNoThrow(try updater.verify(system.appendingPathComponent("Calculator.app")))
  }

  /// End to end against the real releases, on a disposable copy named by `KEYCLICK_UPDATE_APP`.
  func testUpdatesAnOlderCopyFromTheFeed() async throws {
    let environment = ProcessInfo.processInfo.environment
    guard let path = environment["KEYCLICK_UPDATE_APP"],
      let feed = environment["KEYCLICK_UPDATE_FEED"].flatMap(URL.init)
    else { throw XCTSkip("needs an app copy and a feed") }
    let updater = Updater(app: URL(fileURLWithPath: path), feed: feed)
    let installed = try await updater.update()
    XCTAssertNotNil(installed)
    let again = try await updater.update()
    XCTAssertNil(again)
  }
}
