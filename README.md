# NotchClip

A clipboard manager for macOS that lives in the MacBook notch. Click the notch to see what you copied recently, then click a card to copy it again.

## Requirements

- A MacBook with a notch, with its lid open
- macOS 26 or later
- Xcode 26 or later, to build it

## Build

1. In Xcode, choose **Clone Git Repository** and enter this repository's address.
2. Open `NotchClip.xcodeproj` if Xcode doesn't open it for you.
3. Press **Cmd+R**.

The project is signed to run locally, so you don't need an Apple Developer account. macOS may forget permissions after each rebuild; choosing your own team under **Signing & Capabilities** should prevent that.

To keep the app, choose **Product > Archive**, export it and move it to Applications. Do this before turning on **Open at login**.

## Use

| Action | Result |
| --- | --- |
| Click the notch | Open or close the history |
| Click a card | Copy it, then paste with Cmd+V |
| Option+click a rich text card | Copy it without formatting |
| Drag a card | Drop a copy into another app or Finder |
| Right-click a card | Copy or delete |
| Esc, or click elsewhere | Close |

The header has buttons to pause capture, clear the history and open Settings. NotchClip has no Dock or menu bar icon: quit it from Settings. If no notch is available, open the app again to reach Settings.

If macOS asks whether NotchClip may paste from other apps, allow it. Otherwise nothing can be captured.

The first time you drag a file from a protected place, such as the desktop, Documents or iCloud Drive, macOS asks whether NotchClip may access it. Allow it, then drag the card again. If you refused earlier, change it in **System Settings > Privacy & Security > Files & Folders**.

## Privacy

- **Everything you copy is recorded, including passwords.** NotchClip does not skip clips that password managers mark as confidential.
- History is stored **unencrypted** in `~/Library/Application Support/NotchClip`, in a folder only your user account can open.
- By default it keeps 100 clips for up to 7 days. You can change both limits in Settings.
- NotchClip makes no network connections and has no third-party dependencies.

Copied files are stored as references. If you move or delete the original, its card stops working.

## Code

| Folder | Contents |
| --- | --- |
| `NotchClip/App` | Start-up, and the wiring between the parts |
| `NotchClip/Model` | Clips and the history on disk |
| `NotchClip/Clipboard` | Watching, reading and writing the clipboard |
| `NotchClip/Island` | The notch window and its views |
| `NotchClip/Settings` | Preferences and the settings window |

Run the tests with **Cmd+U**.

## Licence

[MIT](LICENSE)
