import AVFoundation

/// Plays pre-rendered clicks with low latency and releases the audio device when typing stops.
public final class ClickPlayer {
  private static let sampleRate = 44_100.0
  private static let voices = 8
  private static let idleSeconds = 30.0

  let engine = AVAudioEngine()
  private let players = (0..<voices).map { _ in AVAudioPlayerNode() }
  private let format: AVAudioFormat
  private var sounds: [KeyKind: [Float]] = [:]
  private var buffers: [KeyKind: AVAudioPCMBuffer] = [:]
  private var nextVoice = 0
  private var idleTimer: Timer?
  private var lastPlay = Date.distantPast

  /// Slider position, 0 to 1. Loudness is heard logarithmically, so the gain is its square.
  /// Applied to the samples: the mixer ignores volume changes made while it runs.
  public var volume: Float = 1 {
    didSet { if volume != oldValue { fillBuffers() } }
  }

  public var style = SoundStyle.phone {
    didSet { if style != oldValue { loadSounds() } }
  }

  /// With `offline`, audio is rendered on request through `engine` instead of a device.
  public init?(offline: Bool = false) {
    guard let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1)
    else { return nil }
    self.format = format
    if offline {
      do {
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
      } catch {
        return nil
      }
    }
    for player in players {
      engine.attach(player)
      engine.connect(player, to: engine.mainMixerNode, format: format)
    }
    loadSounds()
  }

  private func loadSounds() {
    let recorded = style.systemFile.flatMap { Self.read($0, as: format) }
    for kind in KeyKind.allCases {
      sounds[kind] =
        recorded ?? ClickSynth.samples(style: style, kind: kind, sampleRate: Self.sampleRate)
    }
    fillBuffers()
  }

  private func fillBuffers() {
    let level = volume.isFinite ? min(max(volume, 0), 1) : 0
    let gain = level * level
    buffers = sounds.compactMapValues { samples in
      Self.buffer(samples.map { $0 * gain }, format: format)
    }
  }

  /// A sound file as mono samples in the player's rate and at the common peak level.
  static func read(_ url: URL, as format: AVAudioFormat) -> [Float]? {
    guard let file = try? AVAudioFile(forReading: url),
      let source = AVAudioPCMBuffer(
        pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
      (try? file.read(into: source)) != nil,
      let converter = AVAudioConverter(from: file.processingFormat, to: format)
    else { return nil }
    let ratio = format.sampleRate / file.processingFormat.sampleRate
    let capacity = AVAudioFrameCount((Double(source.frameLength) * ratio).rounded(.up)) + 1
    guard let result = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
      return nil
    }
    var supplied = false
    var failure: NSError?
    converter.convert(to: result, error: &failure) { _, status in
      status.pointee = supplied ? .endOfStream : .haveData
      defer { supplied = true }
      return supplied ? nil : source
    }
    guard failure == nil, result.frameLength > 0, let channel = result.floatChannelData?[0] else {
      return nil
    }
    return ClickSynth.normalized(
      Array(UnsafeBufferPointer(start: channel, count: Int(result.frameLength))))
  }

  public func play(kind: KeyKind) {
    guard let buffer = buffers[kind], start()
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
