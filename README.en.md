<img src="Resources/AppIconPreview.png" alt="JAiPad icon" width="88" align="right">

# JAiPad

[繁體中文](README.md) · English

Choose how to use your iPad from the Mac menu bar. View and control iPad apps on your Mac, let an Agent work on the iPad in the background, or turn the iPad into a second Mac display.

**macOS 14 or later · Apple silicon and Intel · USB first with automatic Wi-Fi fallback · Eight interface languages**

[Installation](#install-and-open-jaipad) · [Quick start](#quick-start) · [Preview and Agent](#preview-and-agent) · [Universal Control](#universal-control) · [Extend or mirror](#extend-or-mirror) · [Troubleshooting](#troubleshooting) · [Agent commands](#agent-commands) · [Build and verify](#build-and-verify)

## Versions and downloads

**[v0.7.0 (build 20)](https://github.com/jamisonwen07/ipad-usb-modes/releases/tag/v0.7.0)** bundles [idevice](https://github.com/jkcoxson/idevice). Install JAiPad on your Mac. Xcode and Rust are only needed to [build from source](#build-and-verify).

- **View or control your iPad from the Mac** using the iPad’s built-in services. Compatibility preview, Wi-Fi preview and touch or Agent input require [Developer Mode and a developer image](#set-up-input-for-the-first-time).
- **Extend or mirror the Mac desktop to your iPad** by installing the [OpenDisplay receiver](https://apps.apple.com/app/id6780264891) on the iPad.

USB preview defaults to **Compatibility** to keep sound on the iPad. For faster updates or viewing without Developer Mode, choose **Smooth** in **Settings → Device & Connection → USB Preview Mode**.

[Download v0.7.0 Universal DMG](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/JAiPad-v0.7.0-universal.dmg) · [Matching source ZIP](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/JAiPad-v0.7.0-source.zip) · [SHA-256 checksums](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/SHA256SUMS.txt)

**Source for build 20** · Use the JAiPad source ZIP linked above. The v0.7.0 tag and GitHub’s automatic source archives still point to build 19.

## Install and open JAiPad

The public build is ad hoc signed and has no Apple notarization. Download the DMG from the GitHub release above and verify it first. macOS may ask for permissions again after an update.

<details>
<summary>How do I check the DMG’s SHA-256?</summary>

If the file is in Downloads with its original name, run this command in Terminal.

```sh
shasum -a 256 "$HOME/Downloads/JAiPad-v0.7.0-universal.dmg"
```

Compare all 64 characters with the **.dmg** entry in [SHA256SUMS.txt](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/SHA256SUMS.txt) from the same release. A match confirms the file is identical to the release asset. It does not guarantee the software is safe.

</details>

1. Open the DMG, drag **JAiPad.app** to **Applications**, then open it from Applications. If the JAiPad icon appears in the Mac menu bar, go straight to [iPad registration](#install-and-register).
2. **Only if Apple can’t verify the app or developer**, click **Done** to keep the app. Continue only if you trust the source, the checksum matches and you accept the risk.
3. Go to **System Settings → Privacy & Security → Security**. Find **JAiPad**, click **Open Anyway**, authenticate if prompted and confirm **Open**. Some versions show **Open** first. This exception applies only to JAiPad.

![Drag JAiPad to Applications. If Apple can’t verify it, click Done, then find Open Anyway for JAiPad in Privacy & Security.](.github/assets/first-launch-en.png)

**Can’t find the button?** [Apple’s guide](https://support.apple.com/en-us/guide/mac-help/mh40616/mac) says it’s available for about an hour after an attempted launch. Try opening JAiPad from Applications again, then return to Settings.

**Stop if the checksum differs or macOS reports damage, malware or harm to your Mac.** Leave Gatekeeper enabled and avoid overriding these alerts. See [Apple’s guide to security warnings](https://support.apple.com/en-us/102445).

## Quick start

### Choose what you want to do

| Goal | Menu bar action | Requirements for v0.7.0 |
| --- | --- | --- |
| Watch the iPad screen on Mac | Universal Control → ⋯ → Open Preview Only | A trusted, unlocked iPad. USB Compatibility and Wi-Fi require Developer Mode and a developer image. Smooth USB viewing works without them. No QuickTime needed. |
| Click inside the preview | Open Preview Only → hand icon in the title bar | Developer Mode and a developer image on the iPad. |
| Let an Agent operate iPad | Universal Control → Allow Agent to control iPad | An Agent that can run local commands. Input needs Developer Mode and a developer image. |
| Move the Mac keyboard and pointer to iPad | Universal Control | iPadOS 15.4 or later and devices that meet [Apple’s Universal Control requirements](https://support.apple.com/en-us/102459). |
| Extend or mirror the Mac desktop | Extend Display | Screen Recording on Mac, iPadOS 15 or later and the [OpenDisplay receiver](https://apps.apple.com/app/id6780264891). |

### Install and register

1. Quit any previous version and the standalone Mac OpenDisplay sender to avoid competing connections. For a new installation, follow the [illustrated guide](#install-and-open-jaipad). When upgrading, use the same installation folder and launch JAiPad. Device registration and preferences carry over. Update the [executable path](#agent-commands) in any Agent scripts.
2. Connect the iPad with a USB data cable. Keep just one mobile device attached during registration. Unlock the iPad and trust this Mac.
3. Click the menu bar icon and choose **More Actions (⋯) → Register iPad…**. Once you see **USB · Unlocked**, select a mode from the table.
4. For a quick check, choose **Universal Control → More Actions (⋯) → Open Preview Only**. You should see the iPad screen with Agent access off.

In the top-right corner of the **JAiPad** menu panel, use the gear for **Settings…** and the waveform for **Connection Details**. Hover over an icon or the connection status for more information. Click ⓘ next to Agent to show or hide its access details.

**Settings… → General → Language** defaults to **Follow System** and falls back to English. Switch between 繁體中文, 简体中文, English, 日本語, 한국어, Español, Русский and Français without interrupting the connection.

### USB first, automatic Wi-Fi fallback

1. Connect and unlock the registered iPad over USB. Join the same trusted private network on both devices. Turn on **Settings… → Device & Connection → Allow automatic Wi-Fi connection**. Confirming the prompt also enables **Show this iPad when on Wi-Fi** in Finder.
2. USB takes priority. Unplug the cable to switch to the same paired iPad over Wi-Fi. Plug it back in to return to USB. Check the current connection in the menu bar or in **Connection Details**. A short pause is normal. The selected mode stays in place.
3. For wireless preview, touch and Agent access, [set up developer services](#set-up-input-for-the-first-time) over USB first. Wi-Fi always retrieves individual frames. Plugging the cable back in restores your selected USB preview mode. The foreground or background choice survives a handoff. Read the screen again to get a fresh ticket. macOS manages the Universal Control pointer and keyboard link separately. USB wake still needs a cable.

**Use only on trusted private networks.** OpenDisplay’s LAN stream lacks encryption and authentication. Turn off automatic connections before leaving a trusted network. To disable Wi-Fi visibility in Finder, uncheck the Finder option separately. Registering a different iPad clears the app’s opt-in.

## Preview and Agent

### Choose a USB preview mode

Open **Settings… → Device & Connection → USB Preview Mode**. New installations and first upgrades default to **Compatibility**. The app remembers your choice.

| Mode | Best for | Requirements and tradeoffs |
| --- | --- | --- |
| **Compatibility** | Keeping sound on the iPad while using preview or Agent | idevice retrieves individual frames. Refreshes are slower. Requires [Developer Mode and a developer image](#set-up-input-for-the-first-time). |
| **Smooth** | Faster updates or viewing without Developer Mode | USB system capture can divert audio from the iPad speakers. The Mac app does not play that audio. |

On builds with Hardened Runtime, macOS may ask for camera access the first time you use **Smooth**. JAiPad uses the system video capture interface to read the registered iPad’s screen over USB. You can keep using **Compatibility** if you prefer not to grant access. If the preview times out during authorization, reopen the preview or turn Agent access back on.

Changing modes briefly pauses an active USB preview. Standalone viewing, Agent access and window visibility are preserved while the app waits for a new frame. Read the screen again before sending commands. If Compatibility fails, the app will not automatically switch to Smooth. The choice leaves Wi-Fi preview, Universal Control input and display streaming unchanged.

### Watch or control the iPad yourself

In **Universal Control** mode, select **More Actions (⋯) → Open Preview Only**. Drag a window edge to resize the preview or click the pin to keep it on top. Select **Smooth** first to view over USB without Developer Mode.

Click the **hand icon** in the preview title bar and complete the setup below. When **iPad · Touch on** appears, click, press and hold, or drag to swipe. A single touch lasts up to 4 seconds. Click a text field before typing lowercase English letters, digits or spaces. The active iPad keyboard determines the resulting characters.

Click the hand icon again to stop manual input. If Agent access is also on, this button affects only your manual input.

### Set up input for the first time

USB Compatibility preview, Wi-Fi preview, manual touch, Agent input and automatic OpenDisplay launch share this setup. These experimental features target iPadOS 17 or later and have been tested on iPadOS 17.7.12.

1. On the iPad, open **Settings → Privacy & Security → Developer Mode**, enable it, restart and confirm when prompted. If the option is missing, choose **Show Switch** in the Mac prompt, then enable it on the iPad yourself.
2. Unlock the iPad, keep it connected over USB and retry the action. The app uses the existing developer image if one is already mounted.
3. If asked **Prepare the developer image for this iPad?**, review [how downloads and signing work](#privacy-and-storage) before choosing **Prepare Image**. Initial setup may require internet access. If you decline or setup fails, you can still use Smooth USB preview and open the receiver manually for display mode.

### Give an Agent access

1. In **Universal Control** mode, turn on **Allow Agent to control iPad**. This opens the [local command interface](#agent-commands). Give the task to your own Agent. The switch alone does not start an AI agent or perform actions.
2. Select **Show Preview** or **Run in Background**. The preview is visible by default on first use. The app remembers your last choice. Both options use the same screen source, so you can switch without reconnecting. Enabling access from a standalone preview keeps the window visible.
3. When the panel shows **Ready**, the Agent can read the screen and send input. **View only** still allows screen access while touch and keyboard input are unavailable.

> [!IMPORTANT]
> **Closing the preview window leaves the Agent running in the background with access to the real iPad.** Other programs running under the same Mac user account can also retrieve the screen, read recognized text and use available controls. Turn off Agent access before handling sensitive content.

| Goal | Action |
| --- | --- |
| Hide the preview and keep access on | Select **Run in Background** or close the preview window. |
| Watch the Agent again | Select **Show Preview**. |
| Revoke access and keep watching | Choose **More Actions (⋯) → Stop Agent and Show Preview Only**. |
| Stop capture and revoke access | Turn off **Allow Agent to control iPad** or choose **More Actions (⋯) → Stop All**. |

Switching to Extend Display, detecting a locked iPad, losing the connection without a handoff, failing source verification, or putting the Mac to sleep stops both preview and Agent access. Start them manually after reconnecting or relaunching the app.

**Try it with Clock**. Open Clock → World Clock on your iPad, choose Show Preview and give this task to an Agent that can run commands on the Mac.

> Use the Agent commands in the README to read the iPad screen. If World Clock is visible, switch to Stopwatch and then back to World Clock. Read the screen after each step to verify the result. Do not start the stopwatch or save screenshots. Stop if you cannot identify the target.

## Universal Control

Select **Universal Control** and move the pointer past the edge of the Mac display next to your iPad. You can now use the physical Mac keyboard and mouse in iPad apps. macOS manages this link, which can run alongside either preview connection.

Click the waveform icon to open **Connection Details**. It shows the keyboard and mouse status reported by macOS, the app’s connection to the iPad, the preview and Agent status. USB or Wi-Fi describes the app’s connection. The keyboard and mouse may use a different route. Resolution, codec and live transfer statistics appear only while streaming an extended or mirrored display. **Copy Diagnostics** uses the fields currently shown.

| Panel status | Meaning and next step |
| --- | --- |
| Universal Control enabled | The system switch is on. Try moving the pointer to the iPad to confirm the link. |
| Keyboard and mouse not linked | The latest system list was empty. Click **Relink…**, then in Displays click **+** and choose the iPad under **Link Keyboard and Mouse to**. |
| Universal Control linked | macOS detected a connection. Click the chain icon (**Check Link**) to see the display layout. If several devices are nearby, move the pointer onto the intended iPad to verify it. |

The app manages Universal Control for your Mac account based on the selected mode, device connection and lock state. This can affect other nearby devices. Use **More Actions (⋯) → Quit JAiPad** to restore the previous setting while respecting manual changes. After a force quit, check **System Settings → Displays → Advanced**.

## Extend or mirror

1. Install [OpenDisplay](https://apps.apple.com/app/id6780264891) on the iPad and keep it in the foreground. The Mac app includes the [OpenDisplay v1.37.1 sender](https://github.com/peetzweg/opendisplay/tree/v1.37.1).
2. On Mac, choose **Settings… → Permissions → Screen Recording → Allow…**. Grant access to JAiPad and relaunch if prompted. **Accessibility** is only needed to control the extended Mac desktop by touching the iPad.
3. Select **Extend Display**. After the first frame is sent, hover over the connection status to see resolution, codec and quality. Open **Connection Details** to check sent frame rate, throughput and reconnections. A static desktop can have a very low frame rate.
4. In **Settings… → Displays**, adjust desktop size and placement, or choose **Mirror Display** and select a source. Mirroring shares that display’s contents. If the selected display goes offline, choose a new source. Switching back to **Universal Control** stops transmission.

**Automatic receiver launch** is off by default. After [setting up input](#set-up-input-for-the-first-time), enable **Settings… → Automation → Open OpenDisplay on iPad automatically**. When you select Extend Display and unlock the registered iPad, the app tries to open OpenDisplay on it. Enable this option again if you register a different device.

<details>
<summary>Quality, USB connection actions, retries and shortcuts</summary>

- **Displays** lets you choose a neighboring display and a free edge, undo the last move or open **Arrange Displays…** for finer adjustments. The extended desktop can follow iPad rotation.
- **Quality & Performance** offers Best Quality, Balanced and Low Latency. Changing quality or display mode rebuilds the connection.
- **Automation** lets you launch at login, restore the extension reminder and choose what happens on attachment. Resume the last mode, extend the desktop, use Universal Control or wait for a manual choice. Changes apply at the next connection or launch. Unlocking keeps your manual choice.
- **Automatic Retries** allows 1 to 5 retries at a chosen interval, with an optional return to Universal Control when exhausted. Retries begin after a failure or 35 seconds of preparation. The app skips forced retries if sharing was stopped, recording permission is missing, a mirror source is offline or the iPad is locked.
- **Shortcut** can switch modes with `Control + Option + Command` and `I`, `D`, `U` or `M`. Launch at login, the global shortcut and extra retries are off by default. Use `Tab`, `Shift + Tab` and `Esc` to navigate the panel.

</details>

<details>
<summary>Optional USB wake (requires a compatible hub and uhubctl)</summary>

**Testing and waking briefly interrupt power and data on the selected USB port. Avoid using this during backups, syncs or updates.** This feature is off by default. It wakes the Lock Screen, and you unlock the iPad yourself.

1. The hub must support per-port power switching and uniquely paired USB 2 and USB 3 controllers with matching serial numbers. The corresponding port on the other controller must be empty. See [uhubctl compatibility notes](https://github.com/mvp/uhubctl#usb-30-duality-note).
2. Install [uhubctl](https://github.com/mvp/uhubctl#installing) in a standard Homebrew or MacPorts location. With Homebrew, run `brew install uhubctl`.
3. Choose **Settings… → Device & Connection → Automatic USB Wake → Test and Enable…**. Confirm the physical port, keep the cable in place, lock the iPad and wait for the screen to go dark. Click **Test**.
4. The app checks the device and physical port, briefly cuts power, then verifies power on both controllers. Choose **Yes, Enable** only if you see the Lock Screen light up on its own.

Selecting a mode from the panel or using a shortcut while the iPad is locked can now wake it. Plugging in alone does not trigger wake. Retest after changing ports or hubs, or after a failed power cycle. Select **Off** in the same row to disable it.

</details>

## Troubleshooting

| Symptom | What to try |
| --- | --- |
| Apple can’t verify JAiPad or its developer | Check the download source and SHA-256, then follow the [illustrated installation guide](#install-and-open-jaipad). |
| No handoff after unplugging | Use the same trusted private network. Reconnect over USB, unlock the iPad and check both Finder Wi-Fi visibility and automatic Wi-Fi connection in the app. If only wireless preview fails, check Developer Mode and the developer image over USB. |
| No iPad or preview image | Unlock the registered iPad and confirm it trusts this Mac. Disconnect other mobile devices, check the USB data cable and reopen the preview. |
| iPad speakers go silent during USB preview | Choose **Compatibility** in **USB Preview Mode**, or stop both preview and Agent. Closing the window alone keeps Agent capture running in the background. |
| You can see the screen but cannot tap | For a standalone preview, click the hand icon. If the title says **View only**, check Developer Mode and the image, then click the warning icon to reconnect. |
| Taps miss after rotation | Release the mouse and wait for the preview to settle. Check Rotation Lock in iPad Control Center. Touch mapping supports all four interface orientations and pauses when orientation and frame dimensions disagree. |
| Preview works but the pointer cannot cross | Preview video and the physical keyboard and mouse link work independently. Follow the [Universal Control](#universal-control) steps to relink and check display placement. |
| The extended desktop does not appear | Check Screen Recording on the Mac, open OpenDisplay in the foreground on iPad and click **Reconnect** in the panel. |
| You want Chinese text or handwriting | `text` supports lowercase English letters, digits and spaces. You can select a handwriting keyboard on the iPad and drag in the preview. The iPad handles recognition. |

## Agent commands

Turn on **Allow Agent to control iPad** first. These commands only check status and recognize text. If you installed the app in the system Applications folder, replace `$HOME/Applications` with `/Applications`.

```sh
app="$HOME/Applications/JAiPad.app/Contents/MacOS/JAiPad"
"$app" --agent status
"$app" --agent ocr
```

| Command after `--agent` | Input and output |
| --- | --- |
| `status` | Returns display mode, window visibility, frame number, dimensions and `input` availability. |
| `ocr` | Runs Vision locally on the latest frame. JSON includes text and center points in `items`, plus `width`, `height`, `processingMs` and a single-use `ticket`. |
| `frame` | Writes a full-size JPEG to stdout and JSON with a `ticket` to stderr. Use a client that accepts binary output. |
| `tap TICKET X Y` | Taps a point. |
| `swipe TICKET X Y X2 Y2` | Swipes from the first point to the second. |
| `text TICKET` | Focus a text field first. Reads 1 to 16 supported characters from stdin without a trailing newline. |
| `home TICKET` | Returns to the iPad Home Screen. Read the screen again before tapping another app. |

**Read the screen, confirm the target, send one action and read again to verify the result.** Coordinates are pixels from the top-left corner of the current iPad image. Resizing the preview leaves these coordinates unchanged. A response of `sent: true` confirms dispatch. Check the iPad screen for the outcome.

Replace `TICKET` with the value from the most recent `ocr` or `frame`. Each ticket is valid once for up to 20 seconds. Reading a new image, sending manual input, changing frame dimensions or revoking access invalidates the old ticket. Screen content can still change within that time. If you receive `read a fresh frame` or `interrupted`, check the screen before trying again to avoid repeating an action.

## Privacy and storage

- **Screen and controls**. The app requires a single matching, unlocked iPad. It verifies the USB port for wired preview and the pairing identity for Wi-Fi. It processes preview frames in memory, records no audio and saves neither images nor recognized text. Agents connect through a local Unix socket for the same Mac account. The app opens no network control port. A client can save or transmit the output it receives.
- **Downloads and signing**. With your approval, the app downloads missing files for `27C47` from [DeveloperDiskImage](https://github.com/doronz88/DeveloperDiskImage) on GitHub. It verifies all three files against pinned SHA-256 digests and caches them under `~/Library/Caches/io.github.jamisonwen07.ipad-usb-modes/DDI`. If the device lacks a matching signing ticket, the app sends the chip identifier (ECID), hardware details, a one-time nonce and image digests to Apple over HTTPS for signing. Screen images and pairing files stay local during setup.
- **Local records**. Device registration, the verified USB port, language and display settings are stored locally. Link status reads peer-list events from the current Universal Control service within the last 30 minutes without saving events or names. The app sends no telemetry. **Copy Diagnostics** excludes device identifiers, screen contents and logs.
- **Uninstall**. Quit the app normally and remove it. To also erase registration and preferences, run `defaults delete io.github.jamisonwen07.ipad-usb-modes` after quitting. The developer image cache can be removed separately.

## Build and verify

[USBPreview.swift](Sources/USBPreview.swift) manages handoffs and USB video, [DeviceFrameStream.swift](Sources/DeviceFrameStream.swift) reads individual frames for USB Compatibility and Wi-Fi, [PreviewAgent.swift](Sources/PreviewAgent.swift) handles local commands and [InputBridge](InputBridge/) sends input through idevice. The [bundled OpenDisplay sender](Vendor/OpenDisplay/README.md) streams the Mac desktop to the iPad. OS updates may affect virtual displays, Universal Control and developer services.

**Test coverage**. Hardware tests on an Apple silicon Mac and a sixth-generation iPad with iPadOS 17.7.12 covered foreground and background input, switching iPad apps, launching OpenDisplay automatically, extending the desktop and returning to Universal Control. The helper connected with access to Xcode restricted. The developer image downloads were verified separately. The integrated first-run flow still needs testing on a Mac that has never had Xcode installed with an iPad that has no cached signing ticket. The Intel build passed compilation and signature checks but has not been tested on Intel hardware.

<details>
<summary>Build from source and pin a signing identity</summary>

Building requires Xcode with the macOS SDK, Swift and Clang, plus Python 3, stable Rust and Cargo. The first build needs internet access for pinned dependencies. If you use rustup, add both targets. Run these commands from the source root without a personal signing identity.

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
make binary
make test
make test-input
```

Run `make release` from a clean Git checkout to test, package and verify the DMG, matching source ZIP and SHA-256 checksums locally. It never submits to Apple or publishes to GitHub. Notarization uses a separate command. See [Automated releases and standalone builds](BUILD-PUBLIC.md). For personal builds, follow the steps below. Personal signatures can reveal the developer’s name and email address. Keep these builds private.

1. Create an Apple Development certificate in **Xcode → Settings → Apple Accounts → Manage Certificates**. Check it with `security find-identity -v -p codesigning`. See [Apple’s certificate guide](https://developer.apple.com/documentation/xcode/sharing-your-teams-signing-certificates).
2. Run `make pin-signing` once. For multiple identities, use `make pin-signing IDENTITY=FULL_FINGERPRINT`. The local `.signing-identity` file contains only the public fingerprint. The private key stays in Keychain.
3. Run `make check-signing`, then `make universal`. The output is `build/JAiPad.app`. Installation is a separate step. Use `make` for a main executable targeting the current architecture.
4. Before upgrading, run `make verify-update` and `make test-signing`. The reference app defaults to `~/Applications/JAiPad.app`. For a different location, pass `INSTALLED_APP="/Applications/JAiPad.app"` to both build and verification commands, adjusting the path as needed.

Local and public packaging enable Hardened Runtime for the main executable and `PreviewInput` and verify each architecture. You can upgrade from an older build without Hardened Runtime. Local packaging also checks the certificate chain, fingerprint, bundle identifier and designated requirements in both directions. When migrating from an ad hoc signature or changing certificates, verify the original, keep a recoverable copy and test with a separately signed copy. See [Apple’s code signing requirements](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/).

After an in-place upgrade, check the GUI app’s first startup log for `screenRecording=allowed`, review Permissions and confirm that frames are actually sent. `--status` cannot confirm the GUI app’s recording permission. If macOS prompts again, check the signature and installation path and follow the prompt.

</details>

<details>
<summary>Tests, diagnostics and manual upstream comparison</summary>

| Command | Coverage |
| --- | --- |
| `make check-localizations` | Translation keys, format arguments and app names across eight languages. |
| `make test` | USB, localization, coordinates, Agent tickets, modes, display layout, stream lifecycle and retries. |
| `make test-input` | Rust tests for input and developer image handling. |
| `make check-image-source` | Downloads and verifies all three files without contacting an iPad or requesting a signing ticket. |
| `make test-video` | Synthetic video encoding, handshake, frames and disconnection with a local receiver. |
| `make test-ui` | Checks menus, settings and keyboard focus in a graphical session. Outputs `build/panel*.png` and `build/settings*.png`. |
| `make check-opendisplay` | Manually refreshes and compares upstream references. With an existing checkout, use `./Scripts/check-opendisplay.sh --offline`. No automatic merges. |

The executable supports read-only `--status` and `--usb-wake-check` diagnostics. Use `--status` for connection and auto-connect settings. The `transport` field in `--agent status` reports the active Agent source as `usb` or `wifi`. The `capture` field reports `idevice` for individual frames or `system` for Smooth. On hardware, verify orientation and touch, actual frame transmission, physical keyboard and mouse movement between devices, and USB reconnection. Test automatic launch and USB wake separately.

</details>

## License and support

This integrated app uses [GPL version 3](LICENSE). The original code retains its [MIT notice](LICENSE-MIT). OpenDisplay © 2026 Philip Poloczek. idevice uses the MIT license. See [third-party notices](ThirdPartyNotices.txt). Include complete corresponding source and build files when distributing binaries.

If the tool helps you, consider [buying me a coffee via PayPal](https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C) to support development and maintenance.

<a href="https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C"><img src=".github/assets/paypal-qr.png" alt="Scan the QR code to support JAiPad via PayPal" width="156"></a>
