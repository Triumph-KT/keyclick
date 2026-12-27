import AppKit

/// The window with every control, for when the menu bar icon is hidden.
public final class ControlWindow: NSObject {
  public struct State {
    let enabled: Bool
    let volume: Double
    let listening: Bool
    /// `nil` where macOS has no login item support.
    let openAtLogin: Bool?

    public init(enabled: Bool, volume: Double, listening: Bool, openAtLogin: Bool?) {
      self.enabled = enabled
      self.volume = volume
      self.listening = listening
      self.openAtLogin = openAtLogin
    }
  }

  private static let width: CGFloat = 320
  private static let margin: CGFloat = 20

  public var onToggleEnabled: () -> Void = {}
  public var onToggleLogin: () -> Void = {}
  public var onOpenPrivacy: () -> Void = {}
  public var onUpdate: () -> Void = {}
  public var onVolume: (Double) -> Void = { _ in }

  let window = NSWindow(
    contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable],
    backing: .buffered, defer: true)
  let enabledBox = NSButton(checkboxWithTitle: "Clicks on", target: nil, action: nil)
  let loginBox = NSButton(checkboxWithTitle: "Open at login", target: nil, action: nil)
  let volumeSlider = NSSlider(value: 0, minValue: 0, maxValue: 1, target: nil, action: nil)
  let permissionNote = NSTextField(
    wrappingLabelWithString:
      "No sound until KeyClick is allowed under Input Monitoring. If it is already listed there, "
      + "remove it with − and add it again.")
  let permissionButton = NSButton(title: "Open Input Monitoring…", target: nil, action: nil)
  private let stack = NSStackView()

  public override init() {
    super.init()
    for (control, action) in [
      (enabledBox, #selector(toggleEnabled)), (loginBox, #selector(toggleLogin)),
      (volumeSlider, #selector(changeVolume)), (permissionButton, #selector(openPrivacy)),
    ] as [(NSControl, Selector)] {
      control.target = self
      control.action = action
    }
    let update = NSButton(
      title: "Check for updates", target: self, action: #selector(checkUpdate))
    let quit = NSButton(
      title: "Quit KeyClick", target: NSApp, action: #selector(NSApplication.terminate))

    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 12
    let margin = Self.margin
    stack.edgeInsets = NSEdgeInsets(top: margin, left: margin, bottom: margin, right: margin)
    let volumeLabel = NSTextField(labelWithString: "Volume")
    for view in [
      enabledBox, volumeLabel, volumeSlider, loginBox, permissionNote, permissionButton, update,
      quit,
    ] {
      stack.addArrangedSubview(view)
    }
    let inner = Self.width - 2 * margin
    NSLayoutConstraint.activate([
      stack.widthAnchor.constraint(equalToConstant: Self.width),
      volumeSlider.widthAnchor.constraint(equalToConstant: inner),
      permissionNote.widthAnchor.constraint(equalToConstant: inner),
    ])
    window.title = "KeyClick"
    window.isReleasedWhenClosed = false
    window.contentView = stack
  }

  public func update(_ state: State) {
    enabledBox.state = state.enabled ? .on : .off
    volumeSlider.doubleValue = state.volume
    loginBox.isHidden = state.openAtLogin == nil
    loginBox.state = state.openAtLogin == true ? .on : .off
    permissionNote.isHidden = state.listening
    permissionButton.isHidden = state.listening
    window.setContentSize(stack.fittingSize)
  }

  public func show() {
    if !window.isVisible { window.center() }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  @objc private func toggleEnabled() { onToggleEnabled() }
  @objc private func toggleLogin() { onToggleLogin() }
  @objc private func checkUpdate() { onUpdate() }
  @objc private func openPrivacy() { onOpenPrivacy() }
  @objc private func changeVolume() { onVolume(volumeSlider.doubleValue) }
}
