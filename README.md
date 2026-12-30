# <img src="Resources/Camera.png" width="36" height="36" alt=""> SnapToClip

Capture a screenshot from the macOS menu bar and paste it straight into a chat. Click the floating preview if you want to sketch on it first. SnapToClip leaves your desktop free of screenshot files.

## Capture and edit

1. Click the camera in the menu bar. Drag to select an area, press **Space** to choose a window, or press **Esc** to cancel.
2. When the checkmark appears, press **⌘V** in any app that accepts pasted images.
3. To annotate before pasting, click the bottom-right preview and draw. Choose **Copy & Close**, then paste the edited image.

The preview fades after six seconds. Hover to keep it visible, or dismiss it with **×** or a right-click. Dismissing the thumbnail leaves the clipboard alone.

Click the thumbnail to open **Edit Screenshot**. Draw with the pen or highlighter, or add arrows, rectangles and ovals. Pick a color and a line width. Use **⌘Z** to undo and **⇧⌘Z** to redo.

**Copy & Close** replaces the clipboard with your edited PNG at the original pixel dimensions. **Cancel** or **Esc** closes the editor without changing the clipboard.

Hold **⌘** and drag the camera to reposition it. Right-click for **Open at Login** or **Quit SnapToClip**. Opening at login is optional.

## Build and install

SnapToClip targets macOS 13 or later. Building requires Swift 6 and the macOS Command Line Tools. The build targets the Mac you run it on.

```sh
git clone https://github.com/pankuprudhviraju1/SnapToClip.git
cd SnapToClip
./setup-signing.sh  # First build on a new Mac only
./build.sh
```

The setup script creates a 10-year, self-signed code signing certificate and imports its private key as non-exportable into your login Keychain. It saves the public fingerprint in `~/Library/Application Support/SnapToClip/signing-identity.txt`. It makes no changes to system trust or privacy settings. Each Mac uses its own signing identity.

Copy `build/SnapToClip.app` to your home folder’s `Applications` folder and open it there. Allow screen capture when macOS asks. Right-click the camera and choose **Open at Login** to start SnapToClip automatically.

## Privacy

SnapToClip uses the built-in macOS selector. It loads the PNG from a private temporary folder and removes the folder immediately after capture, before showing the preview. The app keeps no screenshot history, sends nothing, and never reads existing clipboard contents. The clipboard image remains available until you copy something else.

## Troubleshooting

### If the camera disappears

On a MacBook with a display notch, macOS can put neighboring icons on opposite sides of the notch. Click the double chevron **«** to reveal hidden items. To free up space, go to **System Settings → Menu Bar → Menu Bar Controls** and turn off an app icon you don’t need. Keep SnapToClip enabled. You can restore any hidden icon from the same panel.

### Screen access after an update

If macOS requests screen capture access, follow its prompt for SnapToClip. If another app’s windows are missing from a capture, check SnapToClip under **System Settings → Privacy & Security → Screen & System Audio Recording**, then reopen the app.

If you previously used an ad hoc build, the first update signed with the new local key may need one fresh approval. Subsequent builds use the same app ID and certificate so macOS can recognize them. macOS controls whether it asks for confirmation again.

If the new app says “Screenshots are not allowed” while its switch is already on, macOS may still have the old identity. In **Screen & System Audio Recording**, select only the SnapToClip row in the screen recording list and click **−**. Click **+** and choose the current app in `~/Applications/SnapToClip.app`. Confirm its switch is on, choose **Quit & Reopen** if prompted, then try a small capture. Skip this if screenshots work.

## Updates and tests

Keep the original **SnapToClip Local Code Signing** identity in your login Keychain. The build checks the bundle ID `local.snaptoclip.app`, the certificate fingerprint and the resulting [designated requirement](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements). A missing key or a failed signature check stops the build.

Run these commands from the project directory in a logged-in desktop session.

```sh
./build.sh
./test.sh
./Tests/SigningTests.sh
```

The build produces `build/SnapToClip.app` without installing or launching it. The tests use a substitute capture process and a private pasteboard. The signing test builds a temporary update, checks that both versions share the same identity and rejects a different signer. A Keychain prompt for `codesign` concerns the build key and is separate from screen capture permission.

To install a tested update, quit the running app, replace `~/Applications/SnapToClip.app` with the complete built bundle and reopen the installed copy. Keep the same installation path. Avoid manually re-signing the app.

If only the fingerprint file is missing, restore the original fingerprint from the certificate in Keychain Access after checking it against the last certificate-signed build. Creating a new key changes the identity and can require new screen access approval.

## Uninstall

Turn off **Open at Login** if enabled, quit from the camera’s right-click menu and move the installed app to the Trash.
