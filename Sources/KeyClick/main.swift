import AppKit
import KeyClickCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
  private static let enabledKey = "enabled"
  private static let volumeKey = "volume"
  private static let permissionRetrySeconds = 2.0

  private let defaults = UserDefaults.standard
  private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let enabledItem = NSMenuItem(title: "Clicks on", action: nil, keyEquivalent: "")
  private let permissionItem = NSMenuItem(
    title: "Allow Input Monitoring…", action: nil, keyEquivalent: "")
  private let loginItem = NSMenuItem(title: "Open at login", action: nil, keyEquivalent: "")
  private var player: ClickPlayer?
  private var listener: KeyListener?

  func applicationDidFinishLaunching(_ notification: Notification) {
    defaults.register(defaults: [Self.enabledKey: true, Self.volumeKey: 0.6])
    player = ClickPlayer()
    player?.volume = defaults.float(forKey: Self.volumeKey)
    listener = KeyListener { [weak self] kind, stroke in
      guard let self, self.defaults.bool(forKey: Self.enabledKey) else { return }
      self.player?.play(kind: kind, stroke: stroke)
    }
    buildMenu()
    startListening()
  }

  private func startListening() {
    if listener?.start() == true { return }
    CGRequestListenEventAccess()
    Timer.scheduledTimer(withTimeInterval: Self.permissionRetrySeconds, repeats: true) {
      [weak self] timer in
      if self?.listener?.start() == true { timer.invalidate() }
    }
  }

  private func buildMenu() {
    statusItem.button?.image = NSImage(
      systemSymbolName: "keyboard", accessibilityDescription: "KeyClick")
    let menu = NSMenu()
    menu.delegate = self

    enabledItem.target = self
    enabledItem.action = #selector(toggleEnabled)
    menu.addItem(enabledItem)

    let slider = NSSlider(
      value: defaults.double(forKey: Self.volumeKey), minValue: 0, maxValue: 1,
      target: self, action: #selector(changeVolume))
    slider.frame = NSRect(x: 16, y: 4, width: 168, height: 24)
    let holder = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 32))
    holder.addSubview(slider)
    let volumeItem = NSMenuItem()
    volumeItem.view = holder
    menu.addItem(volumeItem)

    permissionItem.target = self
    permissionItem.action = #selector(openPrivacySettings)
    menu.addItem(permissionItem)

    if #available(macOS 13, *) {
      loginItem.target = self
      loginItem.action = #selector(toggleLogin)
      menu.addItem(loginItem)
    }

    menu.addItem(.separator())
    menu.addItem(
      NSMenuItem(
        title: "Quit KeyClick", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
    statusItem.menu = menu
  }

  func menuWillOpen(_ menu: NSMenu) {
    enabledItem.state = defaults.bool(forKey: Self.enabledKey) ? .on : .off
    permissionItem.isHidden = listener?.isRunning == true
    if #available(macOS 13, *) {
      loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
  }

  @objc private func toggleEnabled() {
    defaults.set(!defaults.bool(forKey: Self.enabledKey), forKey: Self.enabledKey)
  }

  @objc private func changeVolume(_ slider: NSSlider) {
    defaults.set(slider.floatValue, forKey: Self.volumeKey)
    player?.volume = slider.floatValue
    // Preview once, when the drag ends.
    if NSApp.currentEvent?.type == .leftMouseUp {
      player?.play(kind: .regular, stroke: .press)
    }
  }

  @objc private func openPrivacySettings() {
    let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
    if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
  }

  @available(macOS 13, *)
  @objc private func toggleLogin() {
    do {
      if SMAppService.mainApp.status == .enabled {
        try SMAppService.mainApp.unregister()
      } else {
        try SMAppService.mainApp.register()
      }
    } catch {
      NSAlert(error: error).runModal()
    }
  }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
