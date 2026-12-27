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

/// Synthesizes soft phone-keyboard ticks: a very short high tone with no low thump.
public enum ClickSynth {
  private static let duration = 0.018
  private static let decay = 0.0022
  private static let attack = 0.0006
  private static let overtoneRatio = 2.3
  private static let overtoneGain = 0.25
  private static let peak = 0.45

  private static func pitch(_ kind: KeyKind) -> Double {
    switch kind {
    case .regular: return 1750
    case .wide: return 1350
    case .space: return 1150
    }
  }

  /// Mono samples in -1...1.
  public static func samples(kind: KeyKind, sampleRate: Double) -> [Float] {
    guard sampleRate > 0, sampleRate.isFinite else { return [] }
    let count = Int(duration * sampleRate)
    guard count > 1 else { return [] }
    let omega = 2 * Double.pi * pitch(kind)
    let raw = (0..<count).map { index -> Double in
      let time = Double(index) / sampleRate
      // Fade the tail to exact silence so the buffer end never pops.
      let fade = 1 - Double(index) / Double(count - 1)
      return min(time / attack, 1) * fade * exp(-time / decay)
        * (sin(omega * time) + overtoneGain * sin(omega * overtoneRatio * time))
    }
    let loudest = raw.reduce(0) { max($0, abs($1)) }
    guard loudest > 0 else { return raw.map { Float($0) } }
    return raw.map { Float($0 * peak / loudest) }
  }
}
