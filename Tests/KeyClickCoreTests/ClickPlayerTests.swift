import AVFoundation
import XCTest

@testable import KeyClickCore

final class ClickPlayerTests: XCTestCase {
  /// Loudest sample the engine outputs after one click.
  private func render(kind: KeyKind, stroke: Stroke, volume: Float) throws -> Float {
    let player = try XCTUnwrap(ClickPlayer(offline: true))
    player.volume = volume
    player.play(kind: kind, stroke: stroke)
    return try loudest(of: player)
  }

  private func loudest(of player: ClickPlayer) throws -> Float {
    let format = player.engine.manualRenderingFormat
    let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512))
    var loudest: Float = 0
    // A player node may start a render cycle late, so listen across several cycles.
    for _ in 0..<16 {
      XCTAssertEqual(try player.engine.renderOffline(512, to: buffer), .success)
      let channel = try XCTUnwrap(buffer.floatChannelData?[0])
      let samples = UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength))
      loudest = max(loudest, samples.map(abs).max() ?? 0)
    }
    return loudest
  }

  func testEveryClickReachesTheEngineOutput() throws {
    for kind in KeyKind.allCases {
      for stroke in Stroke.allCases {
        XCTAssertGreaterThan(try render(kind: kind, stroke: stroke, volume: 1), 0.1)
      }
    }
  }

  func testZeroVolumeIsSilent() throws {
    XCTAssertEqual(try render(kind: .regular, stroke: .press, volume: 0), 0)
  }

  func testClicksReturnAfterTheEngineStops() throws {
    let player = try XCTUnwrap(ClickPlayer(offline: true))
    // More rounds than voices, so every player node is reused after a restart.
    for round in 0..<20 {
      player.play(kind: .regular, stroke: .press)
      XCTAssertGreaterThan(try loudest(of: player), 0.1, "round \(round)")
      player.engine.stop()
    }
  }
}
