import AppKit
import XCTest

@testable import KeyClickCore

final class ControlWindowTests: XCTestCase {
  private func state(listening: Bool) -> ControlWindow.State {
    ControlWindow.State(
      enabled: true, volume: 0.5, style: .wood, listening: listening, openAtLogin: false,
      version: "1.4")
  }

  func testPermissionHelpShowsOnlyWhileNotListening() throws {
    let control = ControlWindow()
    control.update(state(listening: false))
    XCTAssertFalse(control.permissionButton.isHidden)
    let tall = control.window.frame.height
    try snapshot(control)
    control.update(state(listening: true))
    XCTAssertTrue(control.permissionNote.isHidden)
    XCTAssertLessThan(control.window.frame.height, tall)
  }

  func testControlsReportChanges() {
    let control = ControlWindow()
    var toggles = 0
    var volume = 0.0
    control.onToggleEnabled = { toggles += 1 }
    control.onVolume = { volume = $0 }
    control.update(state(listening: true))
    var style = SoundStyle.phone
    control.onStyle = { style = $0 }
    XCTAssertEqual(control.stylePicker.titleOfSelectedItem, SoundStyle.wood.title)
    XCTAssertEqual(control.volumeLabel.stringValue, "50%")
    control.stylePicker.selectItem(withTitle: SoundStyle.bubble.title)
    control.stylePicker.sendAction(control.stylePicker.action, to: control.stylePicker.target)
    XCTAssertEqual(style, .bubble)
    control.enabledBox.performClick(nil)
    control.volumeSlider.doubleValue = 0.8
    control.volumeSlider.sendAction(control.volumeSlider.action, to: control.volumeSlider.target)
    XCTAssertEqual(toggles, 1)
    XCTAssertEqual(volume, 0.8, accuracy: 0.001)
  }

  /// Writes a picture of the window when `KEYCLICK_SNAPSHOT` names a file, for visual review.
  private func snapshot(_ control: ControlWindow) throws {
    guard let path = ProcessInfo.processInfo.environment["KEYCLICK_SNAPSHOT"] else { return }
    let view = try XCTUnwrap(control.window.contentView)
    control.window.appearance = NSAppearance(named: .aqua)
    view.wantsLayer = true
    view.layer?.backgroundColor = NSColor.white.cgColor
    view.layoutSubtreeIfNeeded()
    print("content size", view.bounds.size)
    let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
    view.cacheDisplay(in: view.bounds, to: image)
    try XCTUnwrap(image.representation(using: .png, properties: [:]))
      .write(to: URL(fileURLWithPath: path))
  }
}
