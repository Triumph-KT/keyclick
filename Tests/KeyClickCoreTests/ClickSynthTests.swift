import XCTest

@testable import KeyClickCore

final class ClickSynthTests: XCTestCase {
  private let rate = 44_100.0

  func testEveryClickIsShortSoftAndAudible() {
    for kind in KeyKind.allCases {
      let samples = ClickSynth.samples(kind: kind, sampleRate: rate)
      let loudest = samples.map(abs).max() ?? 0
      XCTAssertGreaterThan(loudest, 0.2)
      XCTAssertLessThanOrEqual(loudest, 0.5)
      XCTAssertLessThan(Double(samples.count) / rate, 0.02)
      XCTAssertEqual(samples.first, 0)
      XCTAssertEqual(samples.last, 0)
    }
  }

  func testBadSampleRateGivesNoSamples() {
    for bad in [0, -1, 1, Double.infinity, Double.nan] {
      XCTAssertTrue(ClickSynth.samples(kind: .space, sampleRate: bad).isEmpty)
    }
  }

  func testKeyCodesMapToKinds() {
    XCTAssertEqual(KeyKind(keyCode: 49), .space)
    XCTAssertEqual(KeyKind(keyCode: 36), .wide)
    XCTAssertEqual(KeyKind(keyCode: 0), .regular)
  }
}
