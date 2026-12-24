# NotchClip

A clipboard manager for macOS that lives in the MacBook notch. Click the notch to see what you copied recently, then click a card to copy it again.

## Requirements

- A MacBook with a notch, with its lid open
- macOS 26 or later
- Xcode 26 or later, to build it

## Get the code in Xcode

1. Open Xcode and click **Clone…** in the welcome window. If you don't see that window, choose **Window > Welcome to Xcode**.
2. Paste this address and choose where to save the folder. The commands below assume your home folder.

   ```
   https://github.com/dennisgroenveld/clipboard-manager.git
   ```

   If Xcode asks you to sign in to GitHub, use a personal access token instead of your password.
3. If Xcode doesn't open the project for you, double-click `NotchClip.xcodeproj` in the folder.
4. Check that the bar at the top says **NotchClip** and **My Mac**, then press **Cmd+R** to try it.

No window or Dock icon appears. Copy some text and the notch widens briefly; click the notch to see your clips.

You don't need an Apple Developer account, because the project is signed to run locally. You can ignore messages about `com.apple.linkd.autoShortcut` in Xcode's console.

## Install it as an app

This puts NotchClip in your Applications folder, so you can use it without Xcode.

1. Quit any copy that is already running: click the notch, then the gear, then **Quit NotchClip**.
2. Open the **Terminal** app and go to the folder with the code. If you saved it somewhere else, change the path.

   ```bash
   cd ~/clipboard-manager
   ```

3. Build the app and copy it to Applications:

   ```bash
   xcodebuild -project NotchClip.xcodeproj -scheme NotchClip -configuration Release -derivedDataPath /tmp/NotchClipBuild build && ditto /tmp/NotchClipBuild/Build/Products/Release/NotchClip.app /Applications/NotchClip.app
   ```

   It should end with **BUILD SUCCEEDED**. If it says `xcodebuild` requires Xcode, run `sudo xcode-select -s /Applications/Xcode.app` and try again.
4. Open it:

   ```bash
   open /Applications/NotchClip.app
   ```

5. To start it when you log in, click the notch, then the gear, and turn on **Open at login**. Do this in the installed copy, not the one run from Xcode.

Run only one copy at a time. The installed app and the one run from Xcode share the same history and would overwrite each other's changes.

### Update

Go to the folder with the code, as in step 2, and run:

```bash
git pull && xcodebuild -project NotchClip.xcodeproj -scheme NotchClip -configuration Release -derivedDataPath /tmp/NotchClipBuild build && { pkill -x NotchClip; ditto /tmp/NotchClipBuild/Build/Products/Release/NotchClip.app /Applications/NotchClip.app && open /Applications/NotchClip.app; }
```

This replaces the installed app only if the build succeeds. macOS may ask for permissions again after an update. Choosing your own team in Xcode under **Signing & Capabilities** should prevent that.

### Uninstall

Turn off **Open at login**, quit NotchClip, then delete `/Applications/NotchClip.app` and `~/Library/Application Support/NotchClip`. The second folder holds your saved clips.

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
