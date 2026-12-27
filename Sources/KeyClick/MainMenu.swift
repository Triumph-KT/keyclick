import AppKit

/// The menu bar menus shown while KeyClick is the front app.
enum MainMenu {
  static func make(updates target: AppDelegate) -> NSMenu {
    let update = item("Check for Updates…", #selector(AppDelegate.checkForUpdates))
    update.target = target
    let main = NSMenu()
    main.addItem(
      submenu(
        "KeyClick",
        [
          item("About KeyClick", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
          update, .separator(),
          item("Quit KeyClick", #selector(NSApplication.terminate), "q"),
        ]))
    main.addItem(
      submenu(
        "Edit",
        [
          item("Cut", #selector(NSText.cut(_:)), "x"),
          item("Copy", #selector(NSText.copy(_:)), "c"),
          item("Paste", #selector(NSText.paste(_:)), "v"),
          item("Select All", #selector(NSText.selectAll(_:)), "a"),
        ]))
    main.addItem(
      submenu(
        "Window",
        [
          item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
          item("Close", #selector(NSWindow.performClose(_:)), "w"),
        ]))
    return main
  }

  private static func item(_ title: String, _ action: Selector, _ key: String = "") -> NSMenuItem {
    NSMenuItem(title: title, action: action, keyEquivalent: key)
  }

  private static func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
    let menu = NSMenu(title: title)
    for item in items { menu.addItem(item) }
    let holder = NSMenuItem()
    holder.submenu = menu
    return holder
  }
}
