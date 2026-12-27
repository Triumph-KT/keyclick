import Foundation

/// Key groups that sound different from each other.
public enum KeyKind: CaseIterable {
  case regular, wide, space

  public init(keyCode: Int) {
    switch keyCode {
    case 49: self = .space
    // return, tab, delete, keypad enter, both shifts
    case 36, 48, 51, 76, 56, 60: self = .wide
    default: self = .regular
    }
  }

  fileprivate var pitchScale: Double {
    switch self {
    case .regular: return 1
    case .wide: return 0.78
    case .space: return 0.65
    }
  }
}

/// Synthesizes short key sounds from a decaying two-partial tone and a burst of bright noise.
public enum ClickSynth {
  private struct Voice {
    var pitch: Double
    var overtone: Double
    var overtoneGain: Double
    var toneDecay: Double
    var duration: Double
    var toneGain = 1.0
    var noiseGain = 0.0
    var noiseDecay = 0.002
    /// Final pitch relative to the starting pitch.
    var glide = 1.0
  }

  private static let attack = 0.0006
  private static let peak = 0.9

  private static func voice(_ style: SoundStyle) -> Voice {
    switch style {
    // `apple` is played from its file; the phone voice stands in if that is unreadable.
    case .phone, .apple:
      return Voice(
        pitch: 1750, overtone: 2.3, overtoneGain: 0.25, toneDecay: 0.0022, duration: 0.018)
    case .soft:
      return Voice(
        pitch: 850, overtone: 1.5, overtoneGain: 0.15, toneDecay: 0.004, duration: 0.025,
        noiseGain: 0.1)
    case .mechanical:
      return Voice(
        pitch: 2600, overtone: 0.35, overtoneGain: 0.9, toneDecay: 0.004, duration: 0.035,
        toneGain: 0.45, noiseGain: 1, noiseDecay: 0.0025)
    case .typewriter:
      return Voice(
        pitch: 2100, overtone: 1.71, overtoneGain: 0.7, toneDecay: 0.011, duration: 0.06,
        toneGain: 0.5, noiseGain: 0.9, noiseDecay: 0.006)
    case .wood:
      return Voice(
        pitch: 820, overtone: 2.76, overtoneGain: 0.45, toneDecay: 0.007, duration: 0.04,
        noiseGain: 0.15, noiseDecay: 0.001)
    case .bubble:
      return Voice(
        pitch: 420, overtone: 2, overtoneGain: 0.08, toneDecay: 0.012, duration: 0.05, glide: 2.4)
    }
  }

  /// Mono samples in -1...1. The same arguments always give the same samples.
  public static func samples(style: SoundStyle, kind: KeyKind, sampleRate: Double) -> [Float] {
    guard sampleRate > 0, sampleRate.isFinite else { return [] }
    let voice = voice(style)
    let count = Int(voice.duration * sampleRate)
    guard count > 1 else { return [] }
    var random = SplitMix64(seed: 1)
    var previousNoise = 0.0
    var phase = 0.0
    let pitch = voice.pitch * kind.pitchScale
    let raw = (0..<count).map { index -> Double in
      let time = Double(index) / sampleRate
      // Fade the tail to exact silence so the buffer end never pops.
      let progress = Double(index) / Double(count - 1)
      let white = Double.random(in: -1...1, using: &random)
      // A first difference keeps only the bright part of the noise.
      let noise = (white - previousNoise) / 2
      previousNoise = white
      let tone = sin(phase) + voice.overtoneGain * sin(phase * voice.overtone)
      phase += 2 * Double.pi * pitch * (1 + (voice.glide - 1) * progress) / sampleRate
      return min(time / attack, 1) * (1 - progress)
        * (voice.toneGain * tone * exp(-time / voice.toneDecay)
          + voice.noiseGain * noise * exp(-time / voice.noiseDecay))
    }
    return normalized(raw.map { Float($0) })
  }

  /// Scales to a common peak so every sound is equally loud at the same volume.
  static func normalized(_ samples: [Float]) -> [Float] {
    let loudest = samples.reduce(0) { max($0, abs($1)) }
    guard loudest > 0 else { return samples }
    let scale = Float(peak) / loudest
    return samples.map { $0 * scale }
  }
}

private struct SplitMix64: RandomNumberGenerator {
  private var state: UInt64

  init(seed: UInt64) { state = seed }

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
