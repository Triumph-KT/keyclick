import AVFoundation
import XCTest

@testable import KeyClickCore

final class ClickPlayerTests: XCTestCase {
  /// Loudest sample the engine outputs after one click.
  private func render(kind: KeyKind, volume: Float) throws -> Float {
    let player = try XCTUnwrap(ClickPlayer(offline: true))
    player.volume = volume
    player.play(kind: kind)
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
      XCTAssertGreaterThan(try render(kind: kind, volume: 1), 0.1)
    }
  }

  func testZeroVolumeIsSilent() throws {
    XCTAssertEqual(try render(kind: .regular, volume: 0), 0)
  }

  func testLoudnessFollowsTheSlider() throws {
    let full = try render(kind: .regular, volume: 1)
    XCTAssertEqual(try render(kind: .regular, volume: 0.5), full / 4, accuracy: full / 50)
    XCTAssertEqual(try render(kind: .regular, volume: 0.25), full / 16, accuracy: full / 50)
    XCTAssertEqual(try render(kind: .regular, volume: 7), full, accuracy: full / 50)
  }

  func testVolumeChangesApplyWhileRunning() throws {
    let player = try XCTUnwrap(ClickPlayer(offline: true))
    player.volume = 1
    player.play(kind: .regular)
    let full = try loudest(of: player)
    player.volume = 0.5
    player.play(kind: .regular)
    XCTAssertEqual(try loudest(of: player), full / 4, accuracy: full / 50)
  }

  func testEveryAvailableStylePlays() throws {
    let player = try XCTUnwrap(ClickPlayer(offline: true))
    for style in SoundStyle.available {
      player.style = style
      player.play(kind: .regular)
      XCTAssertGreaterThan(try loudest(of: player), 0.3, style.rawValue)
    }
  }

  func testTheSystemKeySoundIsReadable() throws {
    let url = try XCTUnwrap(SoundStyle.apple.systemFile)
    guard SoundStyle.available.contains(.apple) else { throw XCTSkip("not on this Mac") }
    let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1))
    let samples = try XCTUnwrap(ClickPlayer.read(url, as: format))
    XCTAssertEqual(samples.map(abs).max() ?? 0, 0.9, accuracy: 0.001)
    print("system key sound seconds:", Double(samples.count) / format.sampleRate)
  }

  func testClicksReturnAfterTheEngineStops() throws {
    let player = try XCTUnwrap(ClickPlayer(offline: true))
    // More rounds than voices, so every player node is reused after a restart.
    for round in 0..<20 {
      player.play(kind: .regular)
      XCTAssertGreaterThan(try loudest(of: player), 0.1, "round \(round)")
      player.engine.stop()
    }
  }
}
