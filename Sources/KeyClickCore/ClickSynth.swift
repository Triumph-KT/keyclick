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
}

public enum Stroke: CaseIterable {
  case press, release
}

/// Synthesizes short laptop-style key clicks: a filtered noise snap over a damped low thump.
public enum ClickSynth {
  private struct Voice {
    let thumpHz: Double
    let snapHz: Double
    let thumpGain: Double
    let snapGain: Double
  }

  private static let duration = 0.035
  private static let snapDecay = 0.0022
  private static let thumpDecay = 0.0065
  private static let attack = 0.0004
  private static let snapQ = 1.1
  private static let releaseLevel = 0.45
  private static let releasePitch = 1.35
  private static let pitchSpread = 0.08
  private static let peak = 0.8

  private static func voice(_ kind: KeyKind) -> Voice {
    switch kind {
    case .regular: return Voice(thumpHz: 190, snapHz: 3400, thumpGain: 0.5, snapGain: 1.0)
    case .wide: return Voice(thumpHz: 150, snapHz: 2700, thumpGain: 0.7, snapGain: 0.9)
    case .space: return Voice(thumpHz: 115, snapHz: 2100, thumpGain: 0.9, snapGain: 0.8)
    }
  }

  /// Mono samples in -1...1. The same arguments always give the same samples.
  public static func samples(
    kind: KeyKind, stroke: Stroke, variant: Int, sampleRate: Double
  ) -> [Float] {
    guard sampleRate > 0, sampleRate.isFinite else { return [] }
    var random = SplitMix64(seed: UInt64(truncatingIfNeeded: variant) &+ 1)
    let base = voice(kind)
    let release = stroke == .release
    let pitch =
      (release ? releasePitch : 1) * (1 + pitchSpread * Double.random(in: -1...1, using: &random))

    // Band-pass biquad (RBJ cookbook, constant peak gain).
    let omega = 2 * Double.pi * min(base.snapHz * pitch, 0.45 * sampleRate) / sampleRate
    let alpha = sin(omega) / (2 * snapQ)
    let b0 = alpha / (1 + alpha)
    let a1 = -2 * cos(omega) / (1 + alpha)
    let a2 = (1 - alpha) / (1 + alpha)
    var x1 = 0.0
    var x2 = 0.0
    var y1 = 0.0
    var y2 = 0.0

    let count = Int(duration * sampleRate)
    var out = [Double](repeating: 0, count: count)
    var loudest = 0.0
    for index in 0..<count {
      let time = Double(index) / sampleRate
      let noise = Double.random(in: -1...1, using: &random)
      let snap = b0 * (noise - x2) - a1 * y1 - a2 * y2
      (x2, x1) = (x1, noise)
      (y2, y1) = (y1, snap)
      let thump = sin(2 * Double.pi * base.thumpHz * pitch * time)
      // Fade the tail to exact silence so the buffer end never pops.
      let fade = 1 - Double(index) / Double(count - 1 > 0 ? count - 1 : 1)
      let sample =
        min(time / attack, 1) * fade
        * (base.snapGain * snap * exp(-time / snapDecay)
          + base.thumpGain * thump * exp(-time / thumpDecay))
      out[index] = sample
      loudest = max(loudest, abs(sample))
    }
    guard loudest > 0 else { return out.map { Float($0) } }
    let scale = peak * (release ? releaseLevel : 1) / loudest
    return out.map { Float($0 * scale) }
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
