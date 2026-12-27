import CoreGraphics
import XCTest

@testable import KeyClickCore

final class KeyListenerTests: XCTestCase {
  private func clicks(keyCode: CGKeyCode, down: Bool, repeated: Bool = false) throws -> [String] {
    var heard: [String] = []
    let listener = KeyListener { heard.append("\($0)") }
    let event = try XCTUnwrap(
      CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: down))
    event.setIntegerValueField(.keyboardEventAutorepeat, value: repeated ? 1 : 0)
    listener.handle(down ? .keyDown : .keyUp, event)
    return heard
  }

  func testOnlyThePressClicks() throws {
    XCTAssertEqual(try clicks(keyCode: 0, down: true), ["regular"])
    XCTAssertEqual(try clicks(keyCode: 49, down: false), [])
  }

  func testHeldKeyDoesNotRepeatTheClick() throws {
    XCTAssertEqual(try clicks(keyCode: 0, down: true, repeated: true), [])
  }
}
