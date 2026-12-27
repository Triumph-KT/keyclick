import Foundation

/// The sounds the user can choose from. Raw values are saved in the settings.
public enum SoundStyle: String, CaseIterable {
  case phone, apple, soft, mechanical, typewriter, wood, bubble

  public var title: String {
    switch self {
    case .phone: return "Phone tick"
    case .apple: return "Apple key press (from this Mac)"
    case .soft: return "Soft tap"
    case .mechanical: return "Mechanical switch"
    case .typewriter: return "Typewriter"
    case .wood: return "Wood block"
    case .bubble: return "Bubble"
    }
  }

  /// A sound that macOS ships for its on-screen keyboard; it is read in place, never copied.
  var systemFile: URL? {
    guard self == .apple else { return nil }
    return URL(
      fileURLWithPath:
        "/System/Library/Input Methods/Assistive Control.app/Contents/Resources/SoundPressKey.aiff")
  }

  /// The styles this Mac can play.
  public static var available: [SoundStyle] {
    allCases.filter { style in
      style.systemFile.map { FileManager.default.fileExists(atPath: $0.path) } ?? true
    }
  }
}
