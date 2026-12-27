import XCTest

@testable import KeyClickCore

final class ClickSynthTests: XCTestCase {
  private let rate = 44_100.0

  func testEverySoundIsShortAudibleAndBounded() {
    for style in SoundStyle.allCases {
      for kind in KeyKind.allCases {
        let samples = ClickSynth.samples(style: style, kind: kind, sampleRate: rate)
        XCTAssertEqual(samples.map(abs).max() ?? 0, 0.9, accuracy: 0.001)
        XCTAssertLessThanOrEqual(Double(samples.count) / rate, 0.06)
        XCTAssertEqual(samples.first, 0)
        XCTAssertEqual(samples.last, 0)
      }
    }
  }

  func testStylesSoundDifferentAndRepeatably() {
    let styles = SoundStyle.allCases.filter { $0 != .apple }
    let sounds = styles.map { ClickSynth.samples(style: $0, kind: .regular, sampleRate: rate) }
    XCTAssertEqual(Set(sounds).count, styles.count)
    XCTAssertEqual(
      sounds.first, ClickSynth.samples(style: styles[0], kind: .regular, sampleRate: rate))
  }

  func testBadSampleRateGivesNoSamples() {
    for bad in [0, -1, 1, Double.infinity, Double.nan] {
      XCTAssertTrue(ClickSynth.samples(style: .phone, kind: .space, sampleRate: bad).isEmpty)
    }
  }

  func testKeyCodesMapToKinds() {
    XCTAssertEqual(KeyKind(keyCode: 49), .space)
    XCTAssertEqual(KeyKind(keyCode: 36), .wide)
    XCTAssertEqual(KeyKind(keyCode: 0), .regular)
  }
}
