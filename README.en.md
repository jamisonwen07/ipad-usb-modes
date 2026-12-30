<img src="Resources/AppIconPreview.png" alt="JAiPad icon" width="88" align="right">

# JAiPad

[繁體中文](README.md) · English

Use the Mac menu bar to view and control your iPad, let an Agent work in the background, or turn the iPad into a second display for your Mac.

**[JAiPad v0.7.0 (build 20)](https://github.com/jamisonwen07/ipad-usb-modes/releases/tag/v0.7.0)** · macOS 14 or later · Apple silicon and Intel · Eight interface languages

[Download v0.7.0 Universal DMG](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/JAiPad-v0.7.0-universal.dmg) · [Matching source ZIP](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/JAiPad-v0.7.0-source.zip) · [SHA-256 checksums](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/SHA256SUMS.txt)

[Installation](#install-and-open-jaipad) · [Register iPad](#install-and-register) · [Preview and Agent](#preview-and-agent) · [Universal Control](#universal-control) · [Extend or mirror](#extend-or-mirror) · [Wi-Fi](#automatic-wi-fi-handoff) · [Troubleshooting](#troubleshooting) · [Privacy](#privacy-and-storage)

## Choose what you want to do

Install JAiPad on your Mac. No Xcode installation is required. Preview and input use services built into the iPad. **Only extending or mirroring your Mac desktop requires OpenDisplay on the iPad.**

| Goal | Menu bar action | What you need |
| --- | --- | --- |
| [See the iPad screen on Mac](#preview-and-agent) | Universal Control → ⋯ → Open Preview Only | The default Compatibility mode needs [developer setup](#developer-setup). For USB viewing without it, select Smooth first. |
| [Tap, swipe and type](#manual-control) | Preview window → hand icon | Developer setup. |
| [Let an Agent control the iPad](#give-an-agent-access) | Universal Control → Allow Agent to control iPad | An Agent that can run local Mac commands. Sending input requires developer setup. |
| [Share the Mac keyboard and mouse](#universal-control) | Universal Control | iPadOS 15.4 or later and devices that meet [Apple’s Universal Control requirements](https://support.apple.com/en-us/102459). |
| [Extend or mirror the Mac desktop](#extend-or-mirror) | Extend Display | Screen Recording on Mac, iPadOS 15 or later and the [OpenDisplay receiver](https://apps.apple.com/app/id6780264891). |

## Install and open JAiPad

The public build is ad hoc signed and has no Apple notarization. Download the DMG from the GitHub release above and verify it first. macOS may ask for permissions again after an update.

**Upgrading?** Quit the previous version and any standalone OpenDisplay sender on your Mac. Replace the app in its original location to keep registration and preferences. If you use scripts, check the [executable path](docs/AGENT.md#english).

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

### Install and register

1. Connect the iPad with a USB data cable. Keep just one mobile device attached during registration. Unlock the iPad and trust this Mac.
2. Click the JAiPad menu bar icon and choose **More Actions (⋯) → Register iPad…**. Look for **USB · Unlocked**.
3. To try viewing without Developer Mode, click the gear and select **Settings… → Device & Connection → USB Preview Mode → Smooth** first. Then choose **Universal Control → ⋯ → Open Preview Only**. This leaves Agent access off.

<details>
<summary>Menu icons and language settings</summary>

In the top-right corner of the **JAiPad** menu panel, use the gear for **Settings…** and the waveform for **Connection Details**. Hover over an icon or the connection status for more information. Click ⓘ next to Agent to show or hide its access details.

**Settings… → General → Language** defaults to **Follow System** and falls back to English. Switch between 繁體中文, 简体中文, English, 日本語, 한국어, Español, Русский and Français without interrupting the connection.

</details>

## Preview and Agent

### Choose a USB preview mode

Open **Settings… → Device & Connection → USB Preview Mode**. New installations and first upgrades default to **Compatibility**. The app remembers your choice.

| Mode | Best for | Requirements and tradeoffs |
| --- | --- | --- |
| **Compatibility** | Keeping sound on the iPad while using preview or Agent | idevice retrieves individual frames. Refreshes are slower. Requires [Developer Mode and a developer image](#developer-setup). |
| **Smooth** | Faster updates or viewing without Developer Mode | USB system capture can divert audio from the iPad speakers. The Mac app does not play that audio. |

Changing modes briefly pauses capture and preserves the window and Agent settings. Wait for a new frame before sending input. If Compatibility fails, the app will not switch to Smooth automatically. This setting only affects USB preview.

### Manual control

Choose **Universal Control → More Actions (⋯) → Open Preview Only**. Drag the window edges to resize it or pin the window to keep it on top. You can leave Agent access off.

Click the **hand icon** in the preview title bar and complete [developer setup](#developer-setup). When **iPad · Touch on** appears, click, press and hold, or drag to swipe. A single touch lasts up to 4 seconds. Click a text field before typing lowercase English letters, digits or spaces. The active iPad keyboard determines the resulting characters.

Click the hand icon again to stop manual input. If Agent access is also on, this button affects only your manual input.

### Give an Agent access

> [!IMPORTANT]
> **Closing the preview window leaves the Agent running in the background with access to the real iPad.** Other programs running under the same Mac user account can also retrieve the screen, read recognized text and use available controls. Turn off Agent access before handling sensitive content.

1. In **Universal Control**, turn on **Allow Agent to control iPad**. Give your Agent the [command guide](docs/AGENT.md#english) and the task. This switch allows local access. It does not launch an AI agent.
2. Choose **Show Preview** to watch or **Run in Background** to hide the window. Both use the same screen source, so you can switch at any time. The app shows the preview on first use and remembers your choice.
3. When the panel shows **Ready**, the Agent can read the screen and send input. **View only** still allows screen access while touch and keyboard input are unavailable.

| Goal | Action |
| --- | --- |
| Hide the preview and keep access on | Select **Run in Background** or close the preview window. |
| Watch the Agent again | Select **Show Preview**. |
| Revoke access and keep watching | Choose **More Actions (⋯) → Stop Agent and Show Preview Only**. |
| Stop capture and revoke access | Turn off **Allow Agent to control iPad** or choose **More Actions (⋯) → Stop All**. |

Switching to Extend Display, detecting a locked iPad, losing the connection without a handoff, failing source verification, or putting the Mac to sleep stops both preview and Agent access. Start them manually after reconnecting or relaunching the app.

### Developer setup

USB Compatibility preview, Wi-Fi preview, manual touch, Agent input and automatic OpenDisplay launch share this setup. These experimental features target iPadOS 17 or later. **Developer Mode reduces device security.** Read [Apple’s guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) and enable it only if you need these features.

1. On the iPad, open **Settings → Privacy & Security → Developer Mode**, enable it, restart and confirm when prompted. If the option is missing, choose **Show Switch** in the Mac prompt, then enable it on the iPad yourself.
2. Unlock the iPad, keep it connected over USB and retry the action. The app uses the existing developer image if one is already mounted.
3. If asked **Prepare the developer image for this iPad?**, review [how downloads and signing work](#privacy-and-storage) before choosing **Prepare Image**. Initial setup may require internet access. If you decline or setup fails, you can still use Smooth USB preview and open the receiver manually for display mode.

When you no longer need it, turn off **Settings → Privacy & Security → Developer Mode** on the iPad and follow the restart prompt.

## Universal Control

Select **Universal Control** and move the pointer past the edge of the Mac display next to your iPad. You can now use the physical Mac keyboard and mouse in iPad apps. macOS manages this link, which can run alongside either preview connection.

Click the waveform icon for **Connection Details**. USB or Wi-Fi describes JAiPad’s connection to the iPad. macOS manages keyboard and mouse traffic separately. Streaming statistics appear only when extending or mirroring a display.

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

**Automatic receiver launch** is off by default. After [developer setup](#developer-setup), enable **Settings… → Automation → Open OpenDisplay on iPad automatically**. When you select Extend Display and unlock the registered iPad, the app tries to open OpenDisplay on it. Enable this option again if you register a different device.

<details>
<summary>Quality, USB connection actions, retries and shortcuts</summary>

- **Displays** lets you choose a neighboring display and a free edge, undo the last move or open **Arrange Displays…** for finer adjustments. The extended desktop can follow iPad rotation.
- **Quality & Performance** offers Best Quality, Balanced and Low Latency. Changing quality or display mode rebuilds the connection.
- **Automation** lets you launch at login, restore the extension reminder and choose what happens on attachment. Resume the last mode, extend the desktop, use Universal Control or wait for a manual choice. Changes apply at the next connection or launch. Unlocking keeps your manual choice.
- **Automatic Retries** allows 1 to 5 retries at a chosen interval, with an optional return to Universal Control when exhausted. Retries begin after a failure or 35 seconds of preparation. The app skips forced retries if sharing was stopped, recording permission is missing, a mirror source is offline or the iPad is locked.
- **Shortcut** can switch modes with `Control + Option + Command` and `I`, `D`, `U` or `M`. Launch at login, the global shortcut and extra retries are off by default. Use `Tab`, `Shift + Tab` and `Esc` to navigate the panel.

</details>

## Automatic Wi-Fi handoff

> [!WARNING]
> **Use only on trusted private networks.** OpenDisplay’s LAN stream lacks encryption and authentication. Turn off automatic connections before leaving a trusted network.

1. Connect and unlock the registered iPad over USB. Join the same trusted private network on both devices. Turn on **Settings… → Device & Connection → Allow automatic Wi-Fi connection**. Confirming the prompt also enables **Show this iPad when on Wi-Fi** in Finder.
2. USB takes priority. Unplug the cable to switch to the same paired iPad over Wi-Fi. Plug it back in to return to USB. Check the current connection in the menu bar or in **Connection Details**. A short pause is normal. The selected mode stays in place.
3. Wi-Fi preview retrieves individual frames. Complete [developer setup](#developer-setup) over USB first. Reconnecting the cable restores the selected USB preview mode. Window visibility stays the same. The Agent must read a fresh frame after each switch. USB wake still requires a cable.

To stop showing the iPad in Finder, uncheck Finder’s Wi-Fi option separately after disabling automatic connections in JAiPad. Registering a different iPad clears the app’s opt-in.

### USB wake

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

<details>
<summary>Which devices have been tested?</summary>

Hardware tests on an Apple silicon Mac and a sixth-generation iPad with iPadOS 17.7.12 covered foreground and background input, switching iPad apps, launching OpenDisplay automatically, extending the desktop and returning to Universal Control. The helper connected with access to Xcode restricted. The developer image downloads were verified separately. The integrated first-run flow still needs testing on a Mac that has never had Xcode installed with an iPad that has no cached signing ticket. The Intel build passed compilation and signature checks but has not been tested on Intel hardware.

</details>

## Privacy and storage

- **Screen and input** — JAiPad connects only to a single matching, registered and unlocked device. It processes preview frames and recognizes text in memory on the Mac. It records no audio and saves neither images nor recognized text. Your Agent or another program with access may store or transmit that data.
- **Downloads and signing** — With your approval, JAiPad downloads any required developer image files from [DeveloperDiskImage](https://github.com/doronz88/DeveloperDiskImage) on GitHub and verifies them. If the device lacks a matching signing ticket, JAiPad sends its chip identifier (ECID), hardware details, a one-time nonce and image digests to Apple over HTTPS. Screen images and pairing files stay local during setup.
- **Local data** — The Mac stores the device identifier, verified USB port and preferences. JAiPad sends no telemetry. **Copy Diagnostics** excludes device identifiers, screen contents and logs.
- **Removal** — Choose **More Actions (⋯) → Quit JAiPad**, then remove the app. [Clearing registration, preferences and the cache](BUILD-PUBLIC.md#local-data-and-removal) is a separate step.

## Source and technical guides

For build 20, download **JAiPad-v0.7.0-source.zip** above. The original tag and GitHub’s automatic source archives point to build 19. The `main` branch adds Hardened Runtime, release automation and privacy checks. These changes are not included in the current download.

[Agent commands and examples](docs/AGENT.md#english) · [Development, testing and distribution](BUILD-PUBLIC.md#english) · [Release privacy checks](BUILD-PUBLIC.md#release-privacy-checks) · [OpenDisplay maintenance](Vendor/OpenDisplay/README.md#english)

## License and support

This integrated app uses [GPL version 3](LICENSE). The original code retains its [MIT notice](LICENSE-MIT). OpenDisplay © 2026 Philip Poloczek. [idevice](https://github.com/jkcoxson/idevice) uses the MIT license. See [third-party notices](ThirdPartyNotices.txt). Include complete corresponding source and build files when distributing binaries.

If the tool helps you, consider [buying me a coffee via PayPal](https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C) to support development and maintenance.

<a href="https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C"><img src=".github/assets/paypal-qr.png" alt="Scan the QR code to support JAiPad via PayPal" width="156"></a>
