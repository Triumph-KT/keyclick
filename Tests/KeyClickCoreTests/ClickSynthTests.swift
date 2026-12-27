import XCTest

@testable import KeyClickCore

final class ClickSynthTests: XCTestCase {
  private let rate = 44_100.0

  func testEveryClickIsShortAudibleAndBounded() {
    for kind in KeyKind.allCases {
      for stroke in Stroke.allCases {
        let samples = ClickSynth.samples(kind: kind, stroke: stroke, variant: 0, sampleRate: rate)
        let loudest = samples.map(abs).max() ?? 0
        XCTAssertGreaterThan(loudest, 0.2)
        XCTAssertLessThanOrEqual(loudest, 1)
        XCTAssertLessThan(Double(samples.count) / rate, 0.05)
        XCTAssertEqual(samples.first, 0)
        XCTAssertEqual(samples.last, 0)
      }
    }
  }

  func testReleaseIsQuieterAndVariantsDiffer() {
    let press = ClickSynth.samples(kind: .regular, stroke: .press, variant: 0, sampleRate: rate)
    let release = ClickSynth.samples(kind: .regular, stroke: .release, variant: 0, sampleRate: rate)
    let other = ClickSynth.samples(kind: .regular, stroke: .press, variant: 1, sampleRate: rate)
    XCTAssertLessThan(release.map(abs).max() ?? 1, press.map(abs).max() ?? 0)
    XCTAssertNotEqual(press, other)
    XCTAssertEqual(
      press, ClickSynth.samples(kind: .regular, stroke: .press, variant: 0, sampleRate: rate))
  }

  func testBadSampleRateGivesNoSamples() {
    for bad in [0, -1, Double.infinity, Double.nan] {
      XCTAssertTrue(
        ClickSynth.samples(kind: .space, stroke: .press, variant: 0, sampleRate: bad).isEmpty)
    }
  }

  func testKeyCodesMapToKinds() {
    XCTAssertEqual(KeyKind(keyCode: 49), .space)
    XCTAssertEqual(KeyKind(keyCode: 36), .wide)
    XCTAssertEqual(KeyKind(keyCode: 0), .regular)
  }
}
