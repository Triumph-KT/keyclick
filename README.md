# KeyClick

A tiny app that gives any Mac keyboard a key sound of your choice. It clicks on every key press, in every app.

## Download

**[Download KeyClick.zip](https://github.com/Triumph-KT/keyclick/releases/latest/download/KeyClick.zip)**

Works on macOS 12 or newer, on both Apple silicon and Intel Macs.

## Set up

1. Double-click `KeyClick.zip` in your Downloads folder to unzip it.
2. Drag **KeyClick** into your **Applications** folder.
3. Double-click KeyClick. macOS blocks it the first time because it is not signed with a paid Apple developer account:
   - **macOS 15 or newer:** close the warning, open **System Settings → Privacy & Security**, scroll down and click
     **Open Anyway**.
   - **macOS 12 to 14:** right-click KeyClick, choose **Open**, then **Open** again.
4. When macOS asks, allow KeyClick under **Privacy & Security → Input Monitoring** (switch it on).
5. Type. If you hear nothing, quit KeyClick from its menu and open it again.

## Use

Opening KeyClick shows its window, and it has an icon in the Dock. Closing the window keeps the clicks going; click the
Dock icon to get the window back. The same controls are under the keyboard icon in the menu bar. A MacBook with a full
menu bar can hide that icon behind the notch, so use the window then.

- **Sound** picks between Phone tick, Apple key press (the on-screen keyboard sound macOS ships), Soft tap,
  Mechanical switch, Typewriter, Wood block and Bubble.
- The **slider** sets the volume. It works on top of the Mac's own volume.
- **Clicks on** turns the sound on or off.
- **Open at login** starts KeyClick with your Mac (macOS 13 or newer).
- **Allow Input Monitoring…** appears only while the permission is missing.
- **Check for updates** installs the newest version.
- **Quit KeyClick** (or ⌘Q) stops it.

## macOS's own sounds

macOS is silent for normal typing, so KeyClick's sound does not double up with it. The exception is **Slow Keys**
(System Settings → Accessibility → Keyboard), which beeps on its own; turn it off to hear only KeyClick. Volume and
brightness keys keep their macOS behaviour and do not click.

## Privacy

macOS requires Input Monitoring for any app that reacts to typing. KeyClick uses only which key moved, to pick the
sound. It never records, saves or sends
anything you type. It goes online only when you click **Check for updates**, to read this page's releases.

## Troubleshooting

- **No sound:** check the Mac's volume and the slider, and that **Clicks on** is ticked.
- **No sound after replacing the app by hand:** in **Input Monitoring**, remove KeyClick with the **−** button, then
  open the app and allow it again.
- **No clicks in password fields:** expected. macOS hides typing there from all apps.

## Updating

Click **Check for updates** in the KeyClick window or menu. A newer version is installed and reopened, and the
permission stays.

Versions 1.2 and older have no such button: quit, delete the app, remove it from **Input Monitoring** with **−**, and
set up the latest download once.

## Uninstall

Turn off **Open at login** if you enabled it, quit KeyClick, and delete it from Applications. If macOS says it is still
open, quit it in **Activity Monitor** (search for KeyClick, select it, click **✕**, then **Force Quit**).

## Build from source

Needs a Mac with Xcode.

```sh
./build.sh
```

This lints, tests and creates `dist/KeyClick.zip`, signed with a certificate that [`sign.sh`](sign.sh) creates in
`~/.keyclick-signing` on first use. Installed copies only accept updates signed with the same certificate, so release
from the same Mac and keep that folder. The click sounds are synthesized in
[`ClickSynth.swift`](Sources/KeyClickCore/ClickSynth.swift); no recordings are used.
