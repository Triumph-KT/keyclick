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
  private let window = ControlWindow()
  private var activity: NSObjectProtocol?
  private var player: ClickPlayer?
  private var listener: KeyListener?
  private var updating = false

  func applicationDidFinishLaunching(_ notification: Notification) {
    defaults.register(defaults: [Self.enabledKey: true, Self.volumeKey: 0.6])
    player = ClickPlayer()
    player?.volume = defaults.float(forKey: Self.volumeKey)
    listener = KeyListener { [weak self] kind in
      guard let self, self.defaults.bool(forKey: Self.enabledKey) else { return }
      self.player?.play(kind: kind)
    }
    // A napping app hears keys late, so opt out of App Nap (the Mac may still sleep).
    activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep, reason: "Playing key clicks")
    buildMainMenu()
    buildMenu()
    connectWindow()
    startListening()
    if !launchedAtLogin() { showWindow() }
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
    window.onVolume = { [weak self] in self?.setVolume($0) }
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
        listening: listener?.isRunning == true,
        openAtLogin: openAtLogin))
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

  private func buildMainMenu() {
    let appMenu = NSMenu()
    appMenu.addItem(
      NSMenuItem(
        title: "Close Window", action: #selector(NSWindow.performClose), keyEquivalent: "w"))
    appMenu.addItem(
      NSMenuItem(
        title: "Quit KeyClick", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
    let appItem = NSMenuItem()
    appItem.submenu = appMenu
    let mainMenu = NSMenu()
    mainMenu.addItem(appItem)
    NSApp.mainMenu = mainMenu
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

  @objc private func checkForUpdates() {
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

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
