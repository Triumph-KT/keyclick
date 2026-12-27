import AppKit

/// The main window: status, sound, volume, a field to try it in, and general settings.
public final class ControlWindow: NSObject {
  public struct State {
    let enabled: Bool
    let volume: Double
    let style: SoundStyle
    let listening: Bool
    /// `nil` where macOS has no login item support.
    let openAtLogin: Bool?
    let version: String

    public init(
      enabled: Bool, volume: Double, style: SoundStyle, listening: Bool, openAtLogin: Bool?,
      version: String
    ) {
      self.enabled = enabled
      self.volume = volume
      self.style = style
      self.listening = listening
      self.openAtLogin = openAtLogin
      self.version = version
    }
  }

  private static let width: CGFloat = 420
  private static let margin: CGFloat = 20
  private static let spacing: CGFloat = 10
  private static let iconSide: CGFloat = 56

  public var onToggleEnabled: () -> Void = {}
  public var onToggleLogin: () -> Void = {}
  public var onOpenPrivacy: () -> Void = {}
  public var onUpdate: () -> Void = {}
  public var onPreview: () -> Void = {}
  public var onStyle: (SoundStyle) -> Void = { _ in }
  public var onVolume: (Double) -> Void = { _ in }

  let window = NSWindow(
    contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable],
    backing: .buffered, defer: true)
  let statusLabel = NSTextField(labelWithString: "")
  let enabledBox = NSButton(checkboxWithTitle: "Clicks on", target: nil, action: nil)
  let loginBox = NSButton(checkboxWithTitle: "Open at login", target: nil, action: nil)
  let stylePicker = NSPopUpButton()
  let volumeSlider = NSSlider(value: 0, minValue: 0, maxValue: 1, target: nil, action: nil)
  let volumeLabel = NSTextField(labelWithString: "")
  let permissionNote = NSTextField(
    wrappingLabelWithString:
      "No sound until KeyClick is allowed under Input Monitoring. If it is already listed there, "
      + "remove it with − and add it again.")
  let permissionButton = NSButton(title: "Open Input Monitoring…", target: nil, action: nil)
  private let tryField = NSTextField()
  private let versionLabel = NSTextField(labelWithString: "")
  private let styles = SoundStyle.available
  private let stack = NSStackView()

  public override init() {
    super.init()
    stylePicker.addItems(withTitles: styles.map(\.title))
    let preview = NSButton(title: "Play", target: self, action: #selector(playPreview))
    let update = NSButton(
      title: "Check for updates", target: self, action: #selector(checkUpdate))
    let quit = NSButton(
      title: "Quit KeyClick", target: NSApp, action: #selector(NSApplication.terminate))
    for (control, action) in [
      (enabledBox, #selector(toggleEnabled)), (loginBox, #selector(toggleLogin)),
      (volumeSlider, #selector(changeVolume)), (permissionButton, #selector(openPrivacy)),
      (stylePicker, #selector(changeStyle)),
    ] as [(NSControl, Selector)] {
      control.target = self
      control.action = action
    }
    tryField.placeholderString = "Type here to hear it"
    volumeLabel.alignment = .right
    versionLabel.textColor = .secondaryLabelColor

    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = Self.spacing
    let margin = Self.margin
    stack.edgeInsets = NSEdgeInsets(top: margin, left: margin, bottom: margin, right: margin)
    let volumeRow = row([
      symbol("speaker.fill"), volumeSlider, symbol("speaker.wave.3.fill"), volumeLabel,
    ])
    let sections: [NSView] = [
      header(), permissionNote, permissionButton, separator(),
      heading("Sound"), row([stylePicker, preview]), volumeRow, tryField, separator(),
      heading("General"), enabledBox, loginBox, separator(),
      row([versionLabel, NSView(), update, quit]),
    ]
    let inner = Self.width - 2 * margin
    for view in sections {
      stack.addArrangedSubview(view)
      if view !== permissionButton && view !== enabledBox && view !== loginBox {
        view.widthAnchor.constraint(equalToConstant: inner).isActive = true
      }
    }
    stack.widthAnchor.constraint(equalToConstant: Self.width).isActive = true
    volumeLabel.widthAnchor.constraint(equalToConstant: Self.iconSide).isActive = true
    window.title = "KeyClick"
    window.isReleasedWhenClosed = false
    window.contentView = stack
  }

  public func update(_ state: State) {
    enabledBox.state = state.enabled ? .on : .off
    volumeSlider.doubleValue = state.volume
    volumeLabel.stringValue = "\(Int((state.volume * 100).rounded()))%"
    stylePicker.selectItem(at: styles.firstIndex(of: state.style) ?? 0)
    loginBox.isHidden = state.openAtLogin == nil
    loginBox.state = state.openAtLogin == true ? .on : .off
    permissionNote.isHidden = state.listening
    permissionButton.isHidden = state.listening
    versionLabel.stringValue = "Version \(state.version)"
    if !state.listening {
      statusLabel.stringValue = "● Waiting for permission"
      statusLabel.textColor = .systemOrange
    } else if state.enabled {
      statusLabel.stringValue = "● Clicking as you type"
      statusLabel.textColor = .systemGreen
    } else {
      statusLabel.stringValue = "● Paused"
      statusLabel.textColor = .secondaryLabelColor
    }
    window.setContentSize(stack.fittingSize)
  }

  public func show() {
    if !window.isVisible { window.center() }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  private func header() -> NSView {
    let icon = NSImageView(image: NSApplication.shared.applicationIconImage ?? NSImage())
    icon.widthAnchor.constraint(equalToConstant: Self.iconSide).isActive = true
    icon.heightAnchor.constraint(equalToConstant: Self.iconSide).isActive = true
    let name = NSTextField(labelWithString: "KeyClick")
    name.font = .boldSystemFont(ofSize: 22)
    let text = NSStackView(views: [name, statusLabel])
    text.orientation = .vertical
    text.alignment = .leading
    text.spacing = 2
    return row([icon, text, NSView()])
  }

  private func heading(_ title: String) -> NSTextField {
    let label = NSTextField(labelWithString: title)
    label.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
    return label
  }

  private func row(_ views: [NSView]) -> NSStackView {
    let row = NSStackView(views: views)
    row.spacing = Self.spacing
    return row
  }

  private func separator() -> NSBox {
    let line = NSBox()
    line.boxType = .separator
    return line
  }

  private func symbol(_ name: String) -> NSImageView {
    NSImageView(image: NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage())
  }

  @objc private func toggleEnabled() { onToggleEnabled() }
  @objc private func toggleLogin() { onToggleLogin() }
  @objc private func checkUpdate() { onUpdate() }
  @objc private func openPrivacy() { onOpenPrivacy() }
  @objc private func playPreview() { onPreview() }
  @objc private func changeVolume() { onVolume(volumeSlider.doubleValue) }
  @objc private func changeStyle() {
    let index = stylePicker.indexOfSelectedItem
    if styles.indices.contains(index) { onStyle(styles[index]) }
  }
}
