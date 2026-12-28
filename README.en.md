# iPad USB Modes

[繁體中文](README.md) · English

<img src="Resources/AppIconPreview.png" alt="iPad USB Modes icon" width="104">

Use a USB-connected iPad as an extra Mac display, or use the Mac keyboard and mouse with iPad apps via Universal Control. Switch modes from the menu bar. The icon shows the selected mode. The app waits for the registered iPad to be unlocked before connecting.

**v0.5.0** includes the Mac sender from [OpenDisplay v1.37.1](https://github.com/peetzweg/opendisplay/tree/v1.37.1). Install just one app on the Mac and the official [OpenDisplay receiver](https://apps.apple.com/app/id6780264891) on the iPad.

## Change language

Open **Settings… → General → Language**. **Follow System** is the default. If the primary system language is unsupported, the app uses English. To choose a language manually, look for its native name in the menu.

| Language | Menu entry |
| --- | --- |
| Traditional Chinese | 繁體中文 |
| Simplified Chinese | 简体中文 |
| English | English |
| Japanese | 日本語 |
| Korean | 한국어 |
| Spanish | Español |
| Russian | Русский |
| French | Français |

All eight languages are included in the app and work offline.

Switching languages updates the Mac menu, settings, connection status, prompts and diagnostic labels immediately. Your current session stays connected. The selection is saved locally. macOS manages system dialogs, and the iPad receiver controls its own language.

## Install or upgrade

**v0.5.0 (build 16)** adds USB preview and optional Agent control. Use preview on its own or enable Agent to choose between a visible window and background operation. See the [v0.5.0 release notes](https://github.com/jamisonwen07/ipad-usb-modes/releases/tag/v0.5.0).

[Download the v0.5.0 Universal DMG](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.5.0/iPad-USB-Mode-Switch-v0.5.0-public-universal.dmg) · [Matching source and build instructions](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.5.0/iPad-USB-Mode-Switch-v0.5.0-public-source.zip) · [SHA-256 checksums](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.5.0/SHA256SUMS.txt)

The public preview uses ad hoc signing and has no Apple notarization. macOS may restrict launch or ask for permission again after an update. If you use a personal build, keep using the same signing identity for updates. See [Apple’s instructions for opening apps](https://support.apple.com/en-us/102445).

1. Quit the previous version and any standalone OpenDisplay Mac sender so only one sender contacts the iPad.
2. Open the DMG, copy **iPad USB 模式切換.app** to your Applications folder and launch it from there. For upgrades, replace the app at its previous location. The bundle ID, device registration, USB wake settings, mode and reminders are preserved.
3. Open **Settings… → Permissions**. If **Screen Recording** is already allowed, leave it as is. Otherwise click **Allow…** and grant access to this app. Restart if prompted. **Accessibility** is optional for touch input on the extended desktop.
4. Connect one iPad with a USB data cable, trust the Mac and unlock the iPad. Select **More Actions (⋯) → Register iPad…**. Choose **Extend Display** and keep OpenDisplay in the foreground on the iPad. Basic use requires no Xcode installation.

## Compatibility

| Component | Requirements |
| --- | --- |
| Mac | macOS 14 Sonoma or later. The Universal build contains arm64 and x86_64. |
| Extended display | iPadOS 15 or later with the [OpenDisplay receiver](https://github.com/peetzweg/opendisplay#install). |
| Universal Control | iPadOS 15.4 or later and compatible devices meeting [Apple’s Universal Control requirements](https://support.apple.com/en-us/102459). |
| Earlier hardware tests | v0.1.3 was tested with an M4 Mac mini running macOS 27.3.1 and a sixth-generation iPad running iPadOS 17.7.12. Tests covered automatic receiver launch with Xcode 27.3, extended display, Universal Control and USB wake. |

## Menu bar and settings

Use Tab and Shift-Tab to move through the panel and Esc to close it. A badge indicates when action is required. **Connection Details** shows statistics for the current session. **Settings…** opens the settings sidebar.

- **Extend Display** streams to the registered, unlocked USB iPad. The panel shows the resolution, codec and quality after the first frame is sent. Rotation on the receiver updates desktop orientation. Switching modes, locking the iPad or unplugging USB stops the stream. Select **Reconnect** after stopping screen sharing.
- **Universal Control** lets macOS reconnect the keyboard and mouse. Turn on automatic reconnection in **System Settings → Displays → Advanced**. “Enabled” means the switch is on and the link is unconfirmed. “Keyboard and mouse not linked” means the latest peer list was empty. “Linked” indicates a Mac-wide Universal Control connection. Move the pointer onto the intended iPad to verify the device.
- **Relink…** opens Displays with a short guide. Click **+** and select your iPad under **Link Keyboard and Mouse to**. The app checks for a new connection for up to one minute. No Accessibility permission is needed. When linked, **Check Link** opens Displays to review the arrangement.
- **iPad USB Preview**. In Universal Control mode, connect only the registered, unlocked iPad and choose **More Actions (⋯) → Open Preview Only**. Neither QuickTime nor the iPad receiver needs to be open. Drag an edge to resize the window or click the pin to toggle always-on-top. If the first frame times out, the app rechecks the device and retries once.
- **Displays** lets you resize the extended desktop, position the iPad beside a display, undo the last move, or open macOS display arrangement. Occupied sides are disabled. Mirroring sends the contents of the selected Mac display. The default source is the main display. Select another if your source goes offline.
- **Quality & Performance** offers Best Quality, Balanced and Low Latency. Check the capture scale and target bitrate here. Changing the quality or display mode restarts streaming.
- **Connection Details** shows the frame rate limit, frames sent per second, throughput, duration and reconnect count. Actual receiver playback can differ. A still desktop can lower the rate. A dash indicates no samples in the last three seconds. Copied diagnostics omit device identifiers, desktop content and logs.
- **Device & USB** manages registration and optional USB wake.
- **Automation** controls opening at login, automatic receiver launch, reminders and what happens on connection. Use Last Mode is the default. You can choose a specific mode or wait for manual selection. Changes apply on the next USB connection or launch. Unlocking preserves your manual choice. Connecting the cable alone does not trigger USB wake.
- **Automatic Retries** in Automation adds one to five retries with a configurable delay and optional fallback to Universal Control. The timer starts after failure or 35 seconds of waiting. The next eligible USB check triggers the retry. A locked iPad, missing permission, an offline mirror source or manually stopped sharing prevents forced retries. OpenDisplay also handles short interruptions internally.
- **Shortcut** switches modes with Control + Option + Command and I, D, U or M. It uses the same mode-switching path as the panel, including optional USB wake. The app registers only the selected shortcut.
- **Permissions** shows Screen Recording and Accessibility status. **About** shows the app version, embedded OpenDisplay version and license notices.

Opening at login, the global shortcut and extra retries are off by default. To restore a dismissed reminder, select **Automation → Show a reminder when extending the display**.

While running, the app manages this Mac user’s Universal Control setting based on USB connection and lock state. If USB is present but a lock check is inconclusive, the app stops preview and briefly preserves the existing keyboard and mouse setting until it can check again. A confirmed lock or unplug skips this grace period. The Universal Control switch also affects nearby devices. Quit via **More Actions → Quit iPad USB Modes** to restore the previous setting. After a force quit, you may need to turn it back on in **System Settings → Displays → Advanced**.

### Interact with the iPad in USB Preview

Click the **hand icon** in the preview title bar to enable touch for this session. When **iPad · Touch on** appears, click, hold or drag inside the image. Click a text field on iPad before typing lowercase English letters, digits or spaces. The iPad keyboard layout determines the resulting text. Click the icon again or close the window to stop manual touch. Agent access stays unchanged.

- Touch coordinates follow the visible image and the orientation reported by the iPad. All four orientations are supported. When the iPad lies flat, the app uses its last non-flat orientation. Each contact lasts at most four seconds.
- Release the mouse before rotating the iPad and wait for the preview to settle. If the image stays in its previous orientation, swipe down from the top-right corner of the iPad and check Rotation Lock in Control Center. The app leaves this setting unchanged. If the orientation is unknown or conflicts with the video dimensions, touch pauses. Click again once the image is stable.
- Experimental input requires Apple silicon, a matching Xcode CoreDevice version, and a trusted, paired, unlocked USB iPad with Developer Mode enabled. The helper uses private Xcode 27 interfaces. You may need to rebuild after an Xcode update. Ordinary preview remains available without the helper.
- If the title changes to **View only**, check that USB is connected and the iPad is unlocked. Click the warning icon in the title bar to reconnect. Check the screen before repeating an action to avoid duplicate taps.
- The helper runs inside the Mac app bundle only when enabled. It connects to the registered USB iPad, opens no network control port and needs no iPad agent installation. An agent capable of interacting with Mac windows can operate the preview. Clicks affect the real iPad.

### Allow Agent to control iPad

In **Universal Control**, turn on **Allow Agent to control iPad** to reveal the display options. **Show Preview** is the initial default. The app remembers your last display choice. Agent access and preview both start off every time you launch the app.

- **Show Preview** lets you watch Agent actions. Closing the window switches to **Run in Background** and keeps Agent access on.
- **Run in Background** hides the window. Both modes share the live USB stream and use original frame coordinates for recognition and input.
- **More Actions (⋯) → Open Preview Only** lets you watch or use manual touch with Agent access off. Enabling Agent from this state keeps the window visible. Choose **Stop Agent and Show Preview Only** to revoke access while keeping the preview.

**Turn off the main switch** or choose **More Actions (⋯) → Stop All** to stop capture, close the window and revoke Agent access. Switching to the extended display, disconnecting or locking iPad, or sleeping the Mac stops both without automatically restarting them. A hand in the menu bar indicates an open Agent channel. Check the panel for touch availability. “Ready” means the app can receive input commands.

While access is enabled, other programs running under the same Mac account can also access images, recognized text and controls through a local Unix socket. Enable this only in a trusted environment and turn it off before handling sensitive information. Touch has the Xcode requirements above. View-only mode still supports image access. The app does not save images or recognized text. Clients can save the output.

```sh
app="$HOME/Applications/iPad USB 模式切換.app/Contents/MacOS/iPad USB Modes"
"$app" --agent status
"$app" --agent ocr
```

- `ocr` runs Vision locally and returns JSON containing image dimensions, text centers, processing time and a single-use `ticket`. `frame` writes a full-resolution JPEG to stdout and JSON including the ticket to stderr. Coordinates are pixels from the top-left of the USB image.
- Check the target before using `--agent tap TICKET X Y`, `--agent swipe TICKET X Y X2 Y2` or `--agent text TICKET` (read 1–16 lowercase English letters, digits or spaces from stdin without a trailing newline). Reading a new image, revoking Agent access, interacting manually or changing image dimensions invalidates previous tickets. Tickets expire after 20 seconds. Content can change in the meantime. Read the screen again to verify the result after dispatch.

## Optional receiver launch

Install and open the full Xcode app. Pair the registered iPad over USB in Device Hub, enable Developer Mode on the iPad and install OpenDisplay. Allow Screen Recording on the Mac. Turn on **Settings… → Automation → Open OpenDisplay on iPad automatically**.

Select **Extend Display**, keep USB connected and unlock the iPad. The app checks pairing and lock state before using Xcode’s [device tools](https://developer.apple.com/documentation/xcode/interacting-with-devices-using-the-command-line) to launch the receiver. You can always open it manually. Registering a different iPad requires opting in again.

## Optional USB wake

This feature is off by default. Install [uhubctl](https://github.com/mvp/uhubctl#installing) with `brew install uhubctl` or use a standard MacPorts installation. It runs as the current user.

**Testing and waking briefly interrupt USB power and data. Avoid backups, syncs and updates.** The hub must support per-port power switching and uniquely paired USB 2 and USB 3 controllers with matching serial numbers. The corresponding port on the other controller must be unused. Some hubs report a power change without physically switching power.

1. Choose **Settings… → Device & USB → Automatic USB Wake → Test and Enable…**.
2. Confirm the physical port and leave the cable in place. Lock the iPad, wait until the screen turns off and click **Test**.
3. The app checks the registered device, both controllers and the single physical port. It briefly cuts power to that port and verifies that power returns on both controllers.
4. Select **Yes, Enable** only if you see the Lock Screen light up by itself.

Choosing a mode while the iPad is locked can now wake its screen. You still unlock it yourself. Choose **Off** to disable wake. Retest after moving ports, changing hubs or a failed power cycle. See [uhubctl’s USB 3 notes](https://github.com/mvp/uhubctl#usb-30-duality-note).

## Build and verify

For the public preview, follow [Building the public app](BUILD-PUBLIC.md). For a personal build with a pinned signing identity, use Xcode with the macOS SDK, Swift, Clang and Python 3. The project uses Swift 5 language mode. The embedded sender has existing Swift concurrency warnings.

1. Create an Apple Development certificate in **Xcode → Settings → Apple Accounts → Manage Certificates**. Check available identities with `security find-identity -v -p codesigning`. See [Apple’s certificate guide](https://developer.apple.com/documentation/xcode/sharing-your-teams-signing-certificates).
2. Run `make pin-signing` once, or `make pin-signing IDENTITY=FULL_FINGERPRINT` when multiple identities exist. Only the public fingerprint is stored in the ignored `.signing-identity` file. The private key stays in Keychain. Personal builds can reveal the developer name and email in the signature. Keep them private.
3. Run `make` for the current architecture or `make universal` for both. The output is `build/iPad USB 模式切換.app`. Use `make binary` to compile without signing.
4. Run `make verify-update` before replacing an installed version. The default reference is `~/Applications/iPad USB 模式切換.app`. If installed elsewhere, pass `INSTALLED_APP="/Applications/iPad USB 模式切換.app"` to both build and verification commands.

Packaging verifies the certificate, bundle identifier, fingerprint and the designated requirements in both directions. Failed checks stop the build. When migrating from an ad hoc build, verify its origin, keep a recoverable copy and use a separately signed test copy as your reference. A change of identity can require new permission. Test certificate changes separately. See [Apple’s code signing requirements](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/).

After upgrading in place, check the GUI app’s startup log for `screenRecording=allowed`, then verify the Permissions page and actual frame transmission. The command-line status check cannot confirm GUI recording access. If prompted, check the installation path and signature and follow macOS guidance.

| Command | Coverage |
| --- | --- |
| `make check-localizations` | All language tables, key coverage, format arguments and localized app names. Also runs during packaging. |
| `make test` | Language selection and persistence, live switching, USB, protocol, display layout, mirroring, quality, metrics, retries and cancellation. |
| `make test-video` | Synthetic H.264 and HEVC encoding and a local Python receiver test for handshake, frames and disconnect. |
| `make test-ui` | Renders every supported language in a graphical session and checks panel actions and keyboard order. Images are saved to `build/panel*.png` and `build/settings*.png`. |
| `make check-signing` | Availability of the pinned identity. |
| `make verify-update` | Installed and candidate signature compatibility. |
| `make test-signing` | Valid update and rejection of invalid fingerprints, altered files, ad hoc signing and mismatched identifiers. |
| `make check-opendisplay` | Manual upstream comparison. No scheduled checks or automatic merges. |

The executable supports read-only `--status` and `--usb-wake-check` diagnostics. Test rotation, touch, switching back to Universal Control, cable removal and reconnection on hardware. Test automatic launch and USB wake separately.

## Privacy and licensing

Preview matches the registered USB device to a single wired iOS video source. It refuses ambiguous or multiple mobile devices, displays frames in memory and records neither audio nor video. Before displaying a frame or enabling Agent access, the app rechecks that the same device is unlocked on the same USB port. It briefly retries an inconclusive lock check at startup. A confirmed lock, disconnect or port change stops the session. Link status only queries local peer-list events from the current Universal Control service within the last 30 minutes. The app saves neither these events nor device names. If access is restricted or the system log format changes, verify the connection in Displays.

The registered iPad identifier, verified USB port, language, display quality, size and arrangement are saved locally. The app sends no telemetry. It relies on private macOS interfaces for virtual displays, device lock status and Universal Control. Retest after system updates.

To uninstall, quit the menu bar app and remove it. Optionally remove its saved preferences with `defaults delete io.github.jamisonwen07.ipad-usb-modes` after quitting.

See the [upstream maintenance notes](Vendor/OpenDisplay/README.md). The integrated app is distributed under [GPL version 3](LICENSE). OpenDisplay © 2026 Philip Poloczek. The original code retains its [MIT notice](LICENSE-MIT). See [third-party notices](ThirdPartyNotices.txt). Include the complete corresponding source and build files when distributing binaries.

## Support this project

If you find this tool helpful, consider [buying me a coffee via PayPal](https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C) to support ongoing development and maintenance.

<a href="https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C"><img src=".github/assets/paypal-qr.png" alt="Scan the QR code to support iPad USB Modes via PayPal" width="172"></a>
