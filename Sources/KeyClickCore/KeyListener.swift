import CoreGraphics

/// Listen-only system-wide key watcher. Reads key codes only; nothing is stored or sent.
public final class KeyListener {
  private let onKey: (KeyKind, Stroke) -> Void
  private var tap: CFMachPort?

  public init(onKey: @escaping (KeyKind, Stroke) -> Void) {
    self.onKey = onKey
  }

  public var isRunning: Bool { tap != nil }

  /// Fails until the user allows Input Monitoring.
  public func start() -> Bool {
    if isRunning { return true }
    guard CGPreflightListenEventAccess() else { return false }
    let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged]
    let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
    let callback: CGEventTapCallBack = { _, type, event, context in
      if let context {
        Unmanaged<KeyListener>.fromOpaque(context).takeUnretainedValue().handle(type, event)
      }
      return Unmanaged.passUnretained(event)
    }
    guard
      let port = CGEvent.tapCreate(
        tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
        eventsOfInterest: mask, callback: callback,
        userInfo: Unmanaged.passUnretained(self).toOpaque())
    else { return false }
    let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    tap = port
    return true
  }

  func handle(_ type: CGEventType, _ event: CGEvent) {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
      return
    }
    let code = event.getIntegerValueField(.keyboardEventKeycode)
    let stroke: Stroke
    switch type {
    case .keyDown:
      // Holding a key clicks once, like a physical switch.
      guard event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return }
      stroke = .press
    case .keyUp:
      stroke = .release
    case .flagsChanged:
      let down = CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(code))
      stroke = down ? .press : .release
    default:
      return
    }
    onKey(KeyKind(keyCode: Int(code)), stroke)
  }
}
