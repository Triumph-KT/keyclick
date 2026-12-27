import AppKit
import KeyClickCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
  private static let enabledKey = "enabled"
  private static let volumeKey = "volume"
  private static let styleKey = "style"
  private static let permissionRetrySeconds = 2.0

  private let defaults = UserDefaults.standard
  private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let enabledItem = NSMenuItem(title: "Clicks on", action: nil, keyEquivalent: "")
  private let permissionItem = NSMenuItem(
    title: "Allow Input Monitoring…", action: nil, keyEquivalent: "")
  private let loginItem = NSMenuItem(title: "Open at login", action: nil, keyEquivalent: "")
  private lazy var window = ControlWindow()
  private let volumeSlider = NSSlider(value: 0, minValue: 0, maxValue: 1, target: nil, action: nil)
  private let styleMenu = NSMenu()
  private var activity: NSObjectProtocol?
  private var player: ClickPlayer?
  private var listener: KeyListener?
  private var updating = false

  func applicationDidFinishLaunching(_ notification: Notification) {
    defaults.register(defaults: [
      Self.enabledKey: true, Self.volumeKey: 0.7, Self.styleKey: SoundStyle.phone.rawValue,
    ])
    player = ClickPlayer()
    player?.volume = defaults.float(forKey: Self.volumeKey)
    player?.style = style
    listener = KeyListener { [weak self] kind in
      guard let self, self.defaults.bool(forKey: Self.enabledKey) else { return }
      self.player?.play(kind: kind)
    }
    // A napping app hears keys late, so opt out of App Nap (the Mac may still sleep).
    activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep, reason: "Playing key clicks")
    NSApp.mainMenu = MainMenu.make(updates: self)
    buildMenu()
    connectWindow()
    startListening()
    if !launchedAtLogin() { showWindow() }
  }

  private var style: SoundStyle {
    let saved = defaults.string(forKey: Self.styleKey).flatMap(SoundStyle.init)
    return saved.flatMap { SoundStyle.available.contains($0) ? $0 : nil } ?? .phone
  }

  private var version: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
  }

  private func setStyle(_ style: SoundStyle) {
    defaults.set(style.rawValue, forKey: Self.styleKey)
    player?.style = style
    player?.play(kind: .regular)
    refreshWindow()
  }

  /// Opening the app again (Finder, Dock, Spotlight) brings the window back.
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    showWindow()
    return false
  }

  private func launchedAtLogin() -> Bool {
    let event = NSAppleEventManager.shared().currentAppleEvent
    return event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue
      == keyAELaunchedAsLogInItem
  }

  private func showWindow() {
    refreshWindow()
    window.show()
  }

  private func connectWindow() {
    window.onToggleEnabled = { [weak self] in self?.toggleEnabled() }
    window.onVolume = { [weak self] in
      self?.setVolume($0)
      self?.refreshWindow()
    }
    window.onStyle = { [weak self] in self?.setStyle($0) }
    window.onPreview = { [weak self] in self?.player?.play(kind: .regular) }
    window.onOpenPrivacy = { [weak self] in self?.openPrivacySettings() }
    window.onUpdate = { [weak self] in self?.checkForUpdates() }
    if #available(macOS 13, *) {
      window.onToggleLogin = { [weak self] in self?.toggleLogin() }
    }
  }

  private func refreshWindow() {
    var openAtLogin: Bool?
    if #available(macOS 13, *) {
      openAtLogin = SMAppService.mainApp.status == .enabled
    }
    window.update(
      ControlWindow.State(
        enabled: defaults.bool(forKey: Self.enabledKey),
        volume: defaults.double(forKey: Self.volumeKey),
        style: style,
        listening: listener?.isRunning == true,
        openAtLogin: openAtLogin,
        version: version))
  }

  private func startListening() {
    if listener?.start() == true { return }
    CGRequestListenEventAccess()
    Timer.scheduledTimer(withTimeInterval: Self.permissionRetrySeconds, repeats: true) {
      [weak self] timer in
      if self?.listener?.start() == true {
        timer.invalidate()
        self?.refreshWindow()
      }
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

    let styleItem = NSMenuItem(title: "Sound", action: nil, keyEquivalent: "")
    for style in SoundStyle.available {
      let item = NSMenuItem(title: style.title, action: #selector(pickStyle), keyEquivalent: "")
      item.target = self
      item.representedObject = style.rawValue
      styleMenu.addItem(item)
    }
    styleItem.submenu = styleMenu
    menu.addItem(styleItem)

    volumeSlider.target = self
    volumeSlider.action = #selector(changeVolume)
    volumeSlider.frame = NSRect(x: 16, y: 4, width: 168, height: 24)
    let holder = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 32))
    holder.addSubview(volumeSlider)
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

    let updateItem = NSMenuItem(
      title: "Check for updates", action: #selector(checkForUpdates), keyEquivalent: "")
    updateItem.target = self
    menu.addItem(updateItem)

    menu.addItem(.separator())
    menu.addItem(
      NSMenuItem(
        title: "Quit KeyClick", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
    statusItem.menu = menu
  }

  func menuWillOpen(_ menu: NSMenu) {
    volumeSlider.doubleValue = defaults.double(forKey: Self.volumeKey)
    for item in styleMenu.items {
      item.state = item.representedObject as? String == style.rawValue ? .on : .off
    }
    enabledItem.state = defaults.bool(forKey: Self.enabledKey) ? .on : .off
    permissionItem.isHidden = listener?.isRunning == true
    if #available(macOS 13, *) {
      loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
  }

  @objc private func toggleEnabled() {
    defaults.set(!defaults.bool(forKey: Self.enabledKey), forKey: Self.enabledKey)
    refreshWindow()
  }

  @objc private func pickStyle(_ item: NSMenuItem) {
    if let style = (item.representedObject as? String).flatMap(SoundStyle.init) { setStyle(style) }
  }

  @objc private func changeVolume(_ slider: NSSlider) {
    setVolume(slider.doubleValue)
    refreshWindow()
  }

  private func setVolume(_ volume: Double) {
    defaults.set(volume, forKey: Self.volumeKey)
    player?.volume = Float(volume)
    // Preview once, when the drag ends.
    if NSApp.currentEvent?.type == .leftMouseUp {
      player?.play(kind: .regular)
    }
  }

  @objc func checkForUpdates() {
    guard !updating,
      let feed = (Bundle.main.object(forInfoDictionaryKey: "KeyClickUpdateFeed") as? String)
        .flatMap(URL.init)
    else { return }
    updating = true
    let updater = Updater(app: Bundle.main.bundleURL, feed: feed)
    Task { @MainActor in
      defer { updating = false }
      do {
        if try await updater.update() != nil {
          relaunch()
        } else {
          inform("KeyClick is up to date.")
        }
      } catch {
        NSAlert(error: error).runModal()
      }
    }
  }

  private func relaunch() {
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.createsNewApplicationInstance = true
    NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) {
      _, _ in
      DispatchQueue.main.async { NSApp.terminate(nil) }
    }
  }

  private func inform(_ message: String) {
    let alert = NSAlert()
    alert.messageText = message
    alert.runModal()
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
    refreshWindow()
  }
}
