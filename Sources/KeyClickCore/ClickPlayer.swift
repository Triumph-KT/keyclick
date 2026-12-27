import AVFoundation

/// Plays pre-rendered clicks with low latency and releases the audio device when typing stops.
public final class ClickPlayer {
  private struct Sound: Hashable {
    let kind: KeyKind
    let stroke: Stroke
  }

  private static let sampleRate = 44_100.0
  private static let variants = 6
  private static let voices = 8
  private static let idleSeconds = 30.0

  let engine = AVAudioEngine()
  private let players = (0..<voices).map { _ in AVAudioPlayerNode() }
  private var buffers: [Sound: [AVAudioPCMBuffer]] = [:]
  private var nextVoice = 0
  private var idleTimer: Timer?
  private var lastPlay = Date.distantPast

  public var volume: Float {
    get { engine.mainMixerNode.outputVolume }
    set { engine.mainMixerNode.outputVolume = newValue }
  }

  /// With `offline`, audio is rendered on request through `engine` instead of a device.
  public init?(offline: Bool = false) {
    guard let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1)
    else { return nil }
    if offline {
      do {
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
      } catch {
        return nil
      }
    }
    for kind in KeyKind.allCases {
      for stroke in Stroke.allCases {
        buffers[Sound(kind: kind, stroke: stroke)] = (0..<Self.variants).compactMap {
          Self.buffer(
            ClickSynth.samples(
              kind: kind, stroke: stroke, variant: $0, sampleRate: Self.sampleRate),
            format: format)
        }
      }
    }
    for player in players {
      engine.attach(player)
      engine.connect(player, to: engine.mainMixerNode, format: format)
    }
  }

  public func play(kind: KeyKind, stroke: Stroke) {
    guard let buffer = buffers[Sound(kind: kind, stroke: stroke)]?.randomElement(), start()
    else { return }
    let player = players[nextVoice]
    nextVoice = (nextVoice + 1) % players.count
    player.scheduleBuffer(buffer, at: nil, options: .interrupts)
    lastPlay = Date()
  }

  /// Starts the engine if it is stopped (first key, after idling, or an output device change).
  private func start() -> Bool {
    if engine.isRunning { return true }
    do {
      try engine.start()
    } catch {
      NSLog("KeyClick: audio start failed: %@", error.localizedDescription)
      return false
    }
    // Stopping the engine leaves a player claiming to play while it outputs nothing,
    // and `play()` alone is then ignored.
    for player in players {
      player.stop()
      player.play()
    }
    idleTimer?.invalidate()
    idleTimer = Timer.scheduledTimer(withTimeInterval: Self.idleSeconds, repeats: true) {
      [weak self] timer in
      guard let self, Date().timeIntervalSince(self.lastPlay) >= Self.idleSeconds else { return }
      self.engine.stop()
      timer.invalidate()
    }
    return true
  }

  private static func buffer(_ samples: [Float], format: AVAudioFormat) -> AVAudioPCMBuffer? {
    let frames = AVAudioFrameCount(samples.count)
    guard frames > 0,
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
      let channel = buffer.floatChannelData?[0]
    else { return nil }
    samples.withUnsafeBufferPointer { source in
      if let base = source.baseAddress { channel.update(from: base, count: source.count) }
    }
    buffer.frameLength = frames
    return buffer
  }
}
