import Foundation
import VideoToolbox
import Network

@main
struct SenderTests {
    @MainActor static func main() async throws {
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--loopback",
           let port = NWEndpoint.Port(CommandLine.arguments[2]) {
            try await loopback(port)
            return
        }
        let locales: [String: AppLanguage] = [
            "zh-Hant-TW": .traditional, "zh-HK": .traditional, "zh-CN": .simplified,
            "zh-Hans-SG": .simplified, "ja-JP": .japanese, "ko-KR": .korean,
            "es-ES": .spanish, "es-MX": .spanish, "es-419": .spanish,
            "ru-RU": .russian, "ru-KZ": .russian, "fr-FR": .french, "fr-CA": .french,
            "en-GB": .english, "de-DE": .english, "system": .english
        ]
        for (id, expected) in locales { precondition(AppLanguage.system.resolved(for: id) == expected) }
        precondition(AppLanguage.system.resolved(for: nil) == .english)
        let suite = "tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("invalid", forKey: "AppLanguage")
        let languages = LanguageSettings(defaults: defaults)
        precondition(languages.selection == .system)
        var titles = Set<String>()
        for language in AppLanguage.allCases where language != .system {
            precondition(language.resolved(for: "en-US") == language)
            languages.choose(language)
            let loaded = LanguageSettings(defaults: defaults)
            precondition(loaded.current == language && loaded.selection == language)
            titles.insert(loaded.text("mode.extend"))
        }
        precondition(titles.count == AppLanguage.allCases.count - 1)
        precondition(titles.isSuperset(of: ["Extend Display", "Ampliar pantalla", "Расширить экран", "Étendre l’écran"]))
        print("Language resolution, persistence and bundle loading passed.")
        let portraitBounds = CGRect(x: 10, y: 25, width: 600, height: 800)
        let portraitSize = CGSize(width: 1200, height: 1600)
        let pt = PreviewOrientation.imagePoint(CGPoint(x: 160, y: 725), in: portraitBounds, frame: portraitSize)!
        precondition(pt == CGPoint(x: 0.25, y: 0.125))
        // Keep the four expectations independent from the production transform.
        let directions: [(PreviewOrientation, CGPoint, CGPoint)] = [
            (.portrait, CGPoint(x: 0.25, y: 0.125), CGPoint(x: 0.75, y: 0.125)),
            (.portraitUpsideDown, CGPoint(x: 0.75, y: 0.875), CGPoint(x: 0.25, y: 0.875)),
            (.landscapeLeft, CGPoint(x: 0.875, y: 0.25), CGPoint(x: 0.875, y: 0.75)),
            (.landscapeRight, CGPoint(x: 0.125, y: 0.75), CGPoint(x: 0.125, y: 0.25))
        ]
        precondition(PreviewOrientation(interfaceValue: 0) == nil)
        precondition(PreviewOrientation(interfaceValue: 5) == nil)
        for (index, tuple) in directions.enumerated() {
            precondition(PreviewOrientation(interfaceValue: Int32(index + 1)) == tuple.0)
            let (direction, start, end) = tuple
            let wide = index >= 2
            precondition(direction.native(pt, landscape: wide) == start)
            precondition(direction.native(CGPoint(x: 0.75, y: 0.125), landscape: wide) == end)
            let path = PreviewCommand.dragPath(from: start, to: end)
            precondition(path.count == 8 && path.last == end)
            precondition(path[3] == CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2))
            precondition(PreviewCommand.dragPath(from: start, to: start).isEmpty)
            precondition(direction.native(pt, landscape: !wide) == nil)
            precondition(direction.native(CGPoint(x: 1.01, y: 0), landscape: wide) == nil)
            precondition(direction.native(CGPoint(x: CGFloat.nan, y: 0), landscape: wide) == nil)
        }
        let square = CGRect(x: 0, y: 0, width: 400, height: 400)
        let wideSize = CGSize(width: 1600, height: 1200)
        precondition(PreviewOrientation.imagePoint(CGPoint(x: 100, y: 312.5), in: square, frame: wideSize) == pt)
        precondition(PreviewOrientation.imagePoint(CGPoint(x: 49, y: 100), in: square, frame: portraitSize) == nil)
        precondition(PreviewOrientation.imagePoint(CGPoint(x: 100, y: 351), in: square, frame: wideSize) == nil)
        precondition(PreviewOrientation.imagePoint(.zero, in: square, frame: .zero) == nil)
        let screen = CGRect(x: -200, y: 1080, width: 1920, height: 1000)
        let rotated = CGRect(x: screen.maxX - 369, y: 1100, width: 460, height: 377)
        let fitted = PreviewOrientation.visibleFrame(rotated, in: screen)
        precondition(screen.contains(fitted) && fitted.maxX == screen.maxX && fitted.size == rotated.size)
        precondition(PreviewOrientation.visibleFrame(fitted, in: screen) == fitted)
        let offscreen = CGRect(x: -230, y: 950, width: 345, height: 492)
        precondition(PreviewOrientation.visibleFrame(offscreen, in: screen).origin == screen.origin)
        precondition(PreviewCommand.usage(for: "a") == 4 && PreviewCommand.usage(for: "0") == 39)
        precondition(PreviewCommand.usage(for: "中文") == nil && PreviewCommand.usage(for: "\r") == nil)
        print("Four iPad directions, swipe endpoints, frame mismatch, letterboxing and key filters passed.")
        precondition(PreviewAction(["home", "id"], size: portraitSize)?.events.first?.action == .home)
        precondition(PreviewAction(["home"], size: portraitSize) == nil)
        precondition(PreviewAction(["home", ""], size: portraitSize) == nil)
        precondition(PreviewAction(["home", "id", "extra"], size: portraitSize) == nil)
        let tap = PreviewAction(["tap", "id", "300", "200"], size: portraitSize)!
        precondition(tap.events.count == 2 && tap.events.first?.point == pt && tap.events.last?.point == pt)
        let swipe = PreviewAction(["swipe", "id", "0", "0", "800", "600"], size: CGSize(width: 1600, height: 1200))!
        precondition(swipe.events.last?.point == CGPoint(x: 0.5, y: 0.5) && swipe.events[0].landscape)
        for bad in ["-1", "1200", "NaN", "inf", ""] {
            precondition(PreviewAction(["tap", "id", bad, "0"], size: portraitSize) == nil)
        }
        precondition(PreviewAction(["swipe", "id", "0", "0", "1"], size: portraitSize) == nil)
        precondition(PreviewAction(["text", "id", "a0 "], size: portraitSize)?.events.compactMap(\.key) == [4,39,44])
        for bad in ["", "a\n", "你好", "a!", String(repeating: "x", count: 17)] {
            precondition(PreviewAction(["text", "id", bad], size: portraitSize) == nil)
        }
        var ticket = PreviewTicket()
        let firstFrame = ticket.issue(at: 0)
        let newFrame = ticket.issue(at: 1)
        precondition(!ticket.consume(firstFrame, at: 2))
        precondition(ticket.consume(newFrame, at: 2))
        precondition(!ticket.consume(newFrame, at: 2))
        let expired = ticket.issue(at: 3)
        precondition(!ticket.consume(expired, at: 23))
        let cancelled = ticket.issue(at: 24)
        ticket.invalidate()
        precondition(!ticket.consume(cancelled, at: 25))
        print("Agent coordinates, single-use tickets and keyboard validation passed.")
        let source = PreviewSource(id: "source", name: "Test")
        precondition(PreviewSource.match([source], enrolledName: "Test") == source)
        precondition(PreviewSource.match([source, source], enrolledName: "Test") == nil)
        precondition(PreviewSource.match([source], enrolledName: "Unknown") == nil)
        precondition(PreviewSource.match([source], enrolledName: nil) == nil)
        precondition(PreviewSource.match([], enrolledName: "Test") == nil)
        var startup = PreviewStartup()
        precondition(startup.evaluate(elapsed: 10, receivedFrame: false, matches: true) == .wait)
        precondition(startup.evaluate(elapsed: 12, receivedFrame: false, matches: false) == .stop)
        precondition(startup.evaluate(elapsed: 12, receivedFrame: false, matches: true) == .retry)
        precondition(startup.evaluate(elapsed: 14, receivedFrame: false, matches: true) == .wait)
        precondition(startup.evaluate(elapsed: 18, receivedFrame: false, matches: true) == .stop)
        precondition(startup.evaluate(elapsed: 11, receivedFrame: true, matches: true) == .stop)
        precondition(ControlEvidence.status("Connected Devices IDS: []") == .disconnected)
        precondition(ControlEvidence.status("Connected Devices IDS: [abcd1234]") == .connected)
        precondition(ControlEvidence.status("Connected Devices IDS: [<private>]") == .unknown)
        precondition(ControlEvidence.status("Connected Devices IDS: ") == .unknown)
        precondition(ControlEvidence.status("enabled") == .unknown)
        let now = Date()
        let evidence = ControlEvidence(state: .connected, time: now)
        precondition(evidence.recent(at: now, since: now) == .connected)
        precondition(evidence.recent(at: now.addingTimeInterval(1801), since: now) == .unknown)
        precondition(evidence.recent(at: now, since: now.addingTimeInterval(1)) == .unknown)
        var grace = ControlGrace()
        precondition(!grace.hold(wasReady: false, temporarilyUnknown: true, now: 0))
        precondition(grace.hold(wasReady: true, temporarilyUnknown: true, now: 1))
        precondition(grace.hold(wasReady: false, temporarilyUnknown: true, now: 3))
        precondition(!grace.hold(wasReady: false, temporarilyUnknown: true, now: 4))
        precondition(!grace.hold(wasReady: false, temporarilyUnknown: false, now: 5))
        precondition(grace.hold(wasReady: true, temporarilyUnknown: true, now: 6))
        precondition(!grace.hold(wasReady: true, temporarilyUnknown: false, now: 7))
        await testPreviewModes(defaults)
        let preview = USBPreview(defaults: defaults)
        var pending: ((String?) -> Void)?
        var checks = 0
        preview.verify = { checks += 1; pending = $0 }
        preview.setAgentForeground(false)
        precondition(!preview.active && !preview.stopping && !preview.wantsAgent && !preview.wantsWindow)
        preview.setAgentAccess(true)
        precondition(preview.active && preview.wantsAgent && preview.wantsWindow && !preview.agentEnabled)
        preview.setAgentForeground(false)
        precondition(!preview.wantsWindow && preview.wantsAgent && checks == 1)
        preview.setAgentForeground(true)
        precondition(preview.wantsWindow && preview.wantsAgent && checks == 1)
        preview.setAgentAccess(false)
        pending?("Cancelled")
        precondition(!preview.active && !preview.failed && !preview.wantsAgent && !preview.wantsWindow)
        preview.setAgentAccess(true)
        precondition(!preview.active && checks == 1) // Still stopping
        let otherSession = USBPreview(defaults: defaults)
        otherSession.verify = { checks += 1; pending = $0 }
        otherSession.setAgentAccess(true)
        otherSession.setAgentForeground(false)
        otherSession.toggleStandalonePreview()
        precondition(otherSession.active && otherSession.wantsWindow && !otherSession.wantsAgent && checks == 2)
        otherSession.setAgentForeground(false)
        precondition(otherSession.wantsWindow)
        otherSession.toggleStandalonePreview()
        pending?("Cancelled")
        precondition(!otherSession.active && !otherSession.wantsWindow && !otherSession.wantsAgent)
        let restored = USBPreview(defaults: defaults)
        restored.verify = { checks += 1; pending = $0 }
        precondition(!restored.active && !restored.wantsAgent && !restored.wantsWindow)
        restored.setAgentAccess(true)
        precondition(restored.active && restored.wantsAgent && !restored.wantsWindow)
        restored.stop()
        let standalone = USBPreview(defaults: defaults)
        standalone.verify = { checks += 1; pending = $0 }
        standalone.toggleStandalonePreview()
        precondition(standalone.wantsWindow && !standalone.wantsAgent && !standalone.agentEnabled)
        standalone.setAgentAccess(true)
        precondition(standalone.wantsWindow && standalone.wantsAgent && checks == 4)
        standalone.setAgentAccess(false)
        precondition(!standalone.active && !standalone.wantsWindow && !standalone.wantsAgent)
        let rejected = USBPreview(defaults: defaults)
        rejected.verify = { $0(nil) }
        rejected.setAgentAccess(true)
        precondition(!rejected.active && rejected.failed && !rejected.wantsAgent && !rejected.agentEnabled)
        print("Agent master switch, foreground preference, standalone preview and cancellation passed.")
        print("USB preview matching, cancellation and Universal Control evidence passed.")
        let migrating = USBPreview(defaults: defaults)
        var requests: [((String?) -> Void)] = []
        migrating.verify = { requests.append($0) }
        migrating.setAgentAccess(true)
        migrating.setAgentForeground(false)
        migrating.useWireless(false, ready: false)
        precondition(migrating.active && migrating.transitioning && !migrating.agentEnabled)
        migrating.useWireless(true, ready: true)
        migrating.useWireless(true, ready: true)
        requests[0](nil) // A stale USB probe must not end the network session.
        precondition(requests.count == 2 && migrating.wireless && migrating.wantsAgent && !migrating.wantsWindow)
        migrating.useWireless(false, ready: true)
        requests[1](nil)
        precondition(requests.count == 3 && !migrating.wireless && !migrating.transitioning && migrating.active)
        migrating.useWireless(false, ready: false)
        migrating.stop()
        migrating.useWireless(true, ready: true)
        requests[2]("cancelled")
        precondition(!migrating.active && !migrating.wantsAgent && requests.count == 3)
        print("USB / Wi-Fi handoff, stale callbacks, presentation and stop passed.")
        let records: [[String: Any]] = [
            ["DeviceID": 1, "SerialNumber": "ab12", "ConnectionType": "Network"],
            ["DeviceID": 2, "SerialNumber": "another", "ConnectionType": "USB"],
            ["DeviceID": 3, "SerialNumber": "AB-12", "ConnectionType": "USB"]
        ]
        let usb = records.compactMap(Usbmux.device(fromProperties:))
        precondition(Usbmux.candidates(records, wireless: true).isEmpty)
        let wifi = Usbmux.candidates(Array(records.prefix(2)), wireless: true)
        precondition(Usbmux.candidates(records, wireless: false) == usb)
        precondition(wifi.count == 1 && Usbmux.enrolledDevice("AB-12", in: wifi)?.deviceID == 1)
        precondition(Usbmux.enrolledDevice("another", in: wifi) == nil)
        precondition(Usbmux.enrolledDevice("ab12", in: wifi + wifi) == nil)
        precondition(usb.count == 2)
        precondition(Usbmux.enrolledDevice("ab12", in: usb)?.deviceID == 3)
        precondition(Usbmux.enrolledDevice("missing", in: usb) == nil)
        precondition(Usbmux.enrolledDevice("", in: usb) == nil)
        precondition(Usbmux.enrolledDevice("ab12", in: usb + usb) == nil)

        let hello = Data(#"{"type":"hello","device":"iPad","pixelsWide":2048,"pixelsHigh":1536,"scale":2,"pv":3}"#.utf8)
        let info = try JSONDecoder().decode(PhoneInfo.self, from: hello)
        precondition(info.protocolVersion == WireProtocol.version)
        let plan = DesktopPolicy.plan(facts: info.facts)
        precondition(plan.desktop.pointsWide == 1024 && plan.desktop.pointsHigh == 768)
        let sizes = try StreamQuality.allCases.map {
            try VideoStreamConfiguration.make(source: info.facts.pixels, quality: $0).encodedSize.width
        }
        precondition(sizes == [2048, 1536, 1024])
        let sender = MacSender(transport: .usb(udid: "test", port: 9000), name: "iPad", mode: .extend)
        sender.stop()
        do {
            try await sender.start()
            fatalError("A cancelled sender must never begin dialing")
        } catch is CancellationError {}
        let settings = DeviceOptions()
        precondition(!settings.wirelessAllowed && !settings.savingWireless)
        settings.updateWireless(false, saving: true)
        precondition(!settings.wirelessAllowed && settings.savingWireless)
        settings.updateWireless(true, saving: false)
        precondition(settings.wirelessAllowed && !settings.savingWireless)
        settings.showConnection()
        precondition(settings.page == .details)
        settings.showPermissions()
        precondition(settings.page == .permissions)
        settings.showDevice()
        precondition(settings.page == .device)
        settings.showDisplays()
        precondition(settings.page == .display)
        settings.update(registered: false, canEnroll: true, wake: false, status: "已關閉",
                        autoOpen: false, reminders: true)
        precondition(!settings.canConfigure && settings.canEnroll && settings.reminders)
        settings.update(registered: true, canEnroll: false, wake: true, status: "正在驗證",
                        autoOpen: true, reminders: false)
        precondition(!settings.canConfigure && settings.wakeEnabled && settings.autoOpen && !settings.reminders)
        settings.update(registered: true, canEnroll: true, wake: false, status: "需重新驗證 USB 埠",
                        autoOpen: true, reminders: false)
        precondition(settings.canConfigure && !settings.wakeEnabled && settings.wakeStatus == "需重新驗證 USB 埠")
        print("USB settings eligibility and preference checks passed.")
        var metrics = StreamMetrics()
        metrics.connected(at: 30)
        metrics.record(total: 120, mbps: 6, at: 31)
        precondition(metrics.rates(at: 31) == nil)
        metrics.record(total: 210, mbps: 10, at: 33)
        precondition(metrics.rates(at: 34)?.fps == 45 && metrics.rates(at: 34)?.mbps == 10)
        precondition(metrics.rates(at: 36) == nil && metrics.duration(at: 3691) == "01:01:01")
        let main = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let other = CGRect(x: 1920, y: 0, width: 2560, height: 1440)
        let ipad = CGSize(width: 768, height: 1024)
        let both = [main, other]
        precondition(Placement.right.target(size: ipad, beside: main, screens: both) == nil)
        precondition(Placement.left.target(size: ipad, beside: main, screens: both) == CGPoint(x: -768, y: 28))
        precondition(Placement.right.target(size: ipad, beside: other, screens: both)?.x == 4480)
        precondition(Placement.above.target(size: ipad, beside: main, screens: both)?.y == -1024)
        precondition(Placement.below.target(size: ipad, beside: main, screens: both)?.y == 1080)
        let mac = [MacScreen(id: 2, key: "B", name: "Monitor", bounds: other),
                   MacScreen(id: 1, key: "A", name: "Monitor", bounds: main)]
        precondition(MacScreen.source(key: "", in: mac, main: 1)?.id == 1)
        precondition(MacScreen.source(key: "B", in: mac, main: 1)?.id == 2)
        precondition(MacScreen.source(key: "C", in: mac, main: 1) == nil)
        print("Placement, collision and mirror source checks passed.")
        precondition(ShortcutKey.i.matches(code: ShortcutKey.i.code, modifiers: [.command, .option, .control]))
        precondition(!ShortcutKey.none.matches(code: 0, modifiers: [.command, .option, .control]))
        precondition(!ShortcutKey.i.matches(code: ShortcutKey.i.code, modifiers: [.command, .option]))
        precondition(!ShortcutKey.d.matches(code: ShortcutKey.i.code, modifiers: [.command, .option, .control]))
        precondition(!ShortcutKey.i.matches(code: ShortcutKey.i.code, modifiers: [.command, .option, .control, .shift]))
        print("Shortcut isolation and modifier checks passed.")
        var usbEvents = Attachment()
        precondition(usbEvents.update(connected: true, action: .manual) == .manual && usbEvents.deferred)
        usbEvents.manualSelection()
        precondition(usbEvents.update(connected: true, action: .control) == nil && !usbEvents.deferred)
        precondition(usbEvents.update(connected: false, action: .last) == nil)
        precondition(usbEvents.update(connected: true, action: .control) == .control)
        var recovery = RecoveryPlan()
        func tick(_ time: Double, _ phase: DisplaySender.Phase, _ fallback: Bool = true) -> RecoveryAction {
            recovery.step(phase: phase, now: time, limit: 1, interval: 5, fallback: fallback)
        }
        precondition(tick(0, .waiting) == .none && tick(35, .waiting) == .none)
        precondition(tick(40, .waiting) == .retry && tick(41, .failed) == .control)
        precondition(tick(42, .failed) == .stopped && tick(43, .paused) == .none)
        precondition(tick(44, .failed) == .none && tick(49, .failed) == .retry)
        precondition(tick(50, .failed, false) == .stopped)
        precondition(tick(51, .streaming) == .none && recovery.attempts == 0)
        precondition(tick(52, .failed) == .none && tick(60, .permission) == .none)
        precondition(tick(65, .failed) == .none && tick(71, .paused) == .none)
        print("USB attach, manual priority, retry and fallback checks passed.")
        try lifecycle(info)
        if CommandLine.arguments.contains("--video") {
            try encodeSyntheticFrame(codec: VideoStreamConfiguration.h264Codec)
            if VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC) {
                try encodeSyntheticFrame(codec: VideoStreamConfiguration.hevcCodec)
            }
        }
        print("USB selection, protocol, desktop, quality and cancellation checks passed.")
    }

    @MainActor static func testPreviewModes(_ defaults: UserDefaults) async {
        let untouched = USBPreview(defaults: defaults)
        precondition(untouched.usbMode == .compatibility && untouched.usesDeviceFrames && !untouched.active)
        defaults.set("unknown", forKey: "USBPreviewMode")
        let preview = USBPreview(defaults: defaults)
        precondition(preview.usbMode == .compatibility)
        precondition(DeviceFrameStream.arguments(wireless: false) == ["--frames"])
        precondition(DeviceFrameStream.arguments(wireless: true) == ["--wifi", "--frames"])
        precondition(PreviewInputClient.Purpose.preparePreview.arguments == ["--prepare-preview"])
        var requests: [((String?) -> Void)] = []
        preview.verify = { requests.append($0) }
        preview.selectUSBMode(.smooth)
        precondition(!preview.usesDeviceFrames && requests.isEmpty && !preview.wantsAgent)
        precondition(USBPreview(defaults: defaults).usbMode == .smooth)
        preview.setAgentAccess(true)
        preview.selectUSBMode(.smooth)
        precondition(requests.count == 1)
        preview.selectUSBMode(.compatibility)
        requests[0](nil)
        precondition(requests.count == 2 && preview.wantsAgent && preview.wantsWindow && preview.usesDeviceFrames)
        preview.useWireless(true, ready: true)
        requests[1](nil)
        preview.setAgentForeground(false)
        preview.selectUSBMode(.smooth)
        precondition(requests.count == 3 && preview.usesDeviceFrames && preview.wireless)
        preview.useWireless(false, ready: true)
        requests[2](nil)
        precondition(!preview.usesDeviceFrames && !preview.wantsWindow && preview.wantsAgent && requests.count == 4)
        preview.useWireless(false, ready: false)
        preview.selectUSBMode(.compatibility)
        precondition(requests.count == 4 && preview.transitioning)
        preview.useWireless(false, ready: true)
        precondition(requests.count == 5 && preview.usesDeviceFrames)
        preview.setAgentForeground(true)
        preview.stop()
        requests[4](nil)
        precondition(!preview.active && !preview.wantsAgent && !preview.agentEnabled)
        let solo = USBPreview(defaults: defaults)
        solo.verify = { requests.append($0) }
        solo.toggleStandalonePreview()
        solo.selectUSBMode(.smooth)
        solo.selectUSBMode(.compatibility)
        precondition(solo.wantsWindow && !solo.wantsAgent && !solo.agentEnabled && requests.count == 8)
        requests[7](nil)
        precondition(solo.stopping && solo.label == L("preview.stopping"))
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        precondition(!solo.active && solo.failed && solo.label == L("preview.compatibilityFailed"))
        precondition(USBPreview(defaults: defaults).usbMode == .compatibility && requests.count == 8)
        print("USB preview defaults, persistence, live switches, stale responses and Wi-Fi isolation passed.")
    }

    @MainActor static func lifecycle(_ info: PhoneInfo) throws {
        let model = DisplaySender()
        func report() -> ConnectionReport {
            ConnectionReport(sender: model, at: ProcessInfo.processInfo.systemUptime)
        }
        model.panelStatus(L("control.linked"), detail: L("control.verify"), device: L("device.unlocked"),
                          link: .connected, preview: L("preview.off"), agent: nil)
        let control = report()
        precondition(control.section == L("mode.control"))
        precondition(control.rows.map(\.0) == [L("stream.keyboard"), L("stream.device"), L("stream.preview"), L("stream.agent")])
        precondition(control.rows.map(\.1) == [L("stream.linked"), L("device.unlocked"), L("preview.off"), L("stream.agentOff")])
        precondition(!control.diagnostics.contains("—") && !control.diagnostics.contains(L("stream.fps")))
        for (state, expected) in [(ControlConnection.disconnected, L("stream.unlinked")), (.unknown, L("stream.unknown"))] {
            model.panelStatus(state == .unknown ? L("control.enabled") : L("control.unlinked"), detail: "",
                              device: L("wifi.unlocked"), link: state, preview: "Wi-Fi · 1536 × 2048", agent: L("preview.ready"))
            let wifi = report()
            precondition(wifi.rows.map(\.1) == [expected, L("wifi.unlocked"), "Wi-Fi · 1536 × 2048", L("preview.ready")])
            precondition(wifi.diagnostics.contains(expected) && !wifi.diagnostics.contains(L("device.unlocked")))
        }
        model.panelStatus(L("status.idle"), detail: "", device: L("device.unlocked"), link: .unknown, preview: nil, agent: nil)
        precondition(report().rows.map(\.0) == [L("stream.status"), L("stream.device")])
        let first = MacSender(transport: .usb(udid: "test", port: 9000), name: "iPad", mode: .extend)
        model.attach(first, offsetKey: "test.serial")
        precondition(model.isWaiting)
        first.onHello?(info)
        precondition(model.phase == .preparing && !model.isStreaming && model.sizes.count == 4)
        precondition(!report().diagnostics.contains("—") && !report().diagnostics.contains(L("stream.fps")))
        let config = try VideoStreamConfiguration.make(source: info.facts.pixels, quality: .best)
        first.onStreamEvent?(.streaming(config))
        precondition(model.isStreaming && model.statusDetail.contains("2048") && model.statusDetail.contains(model.quality.localizedTitle))
        let streaming = report()
        precondition(streaming.diagnostics.contains("USB · iPad") && streaming.diagnostics.contains("2048"))
        precondition(streaming.diagnostics.contains(L("stream.fps")) && streaming.diagnostics.contains(L("stream.codec")))
        precondition(!streaming.diagnostics.contains(L("stream.keyboard")))
        let previous = LanguageSettings.shared.selection
        let started = model.metrics.started
        var translated = Set<String>()
        for language in AppLanguage.allCases {
            LanguageSettings.shared.choose(language)
            translated.insert(model.statusTitle)
            precondition(model.isStreaming && model.metrics.started == started && model.metrics.reconnects == 0)
            precondition(model.statusDetail.contains(model.quality.localizedTitle))
            precondition(L("layout.moved", "Screen A", Placement.left.title).contains("Screen A"))
        }
        precondition(translated.count == AppLanguage.allCases.count - 1)
        LanguageSettings.shared.choose(previous)
        print("Live language switches preserved the active sender.")
        first.onStreamEvent?(.reconnecting)
        precondition(!model.isStreaming && model.metrics.reconnects == 1)
        precondition(report().rows.map(\.0) == [L("stream.status"), L("stream.device"), L("stream.duration"), L("stream.reconnects")])
        first.onStreamEvent?(.streaming(config))
        model.suspendForHandoff()
        model.suspendForHandoff()
        first.onStreamEvent?(.streaming(config))
        precondition(!model.isStreaming && model.metrics.reconnects == 2 && model.metrics.started == started)
        model.useWireless(true)
        first.onStreamEvent?(.streaming(config))
        precondition(model.isStreaming && model.wireless && model.metrics.reconnects == 2)
        precondition(report().diagnostics.contains("Wi-Fi · iPad"))
        print("Mode-specific connection details and diagnostics checks passed.")
        first.onCaptureStoppedByUser?()
        precondition(model.phase == .paused && model.configuration == nil && model.metrics.started == nil)
        first.onStreamEvent?(.streaming(config))
        model.stop()
        precondition(model.phase == .paused)
        var retries = 0
        model.onRetry = { retries += 1 }
        model.retry()
        precondition(retries == 1 && model.phase == .idle)
        let next = MacSender(transport: .usb(udid: "other", port: 9000), name: "iPad", mode: .extend)
        model.attach(next, offsetKey: "test.other")
        first.onPeerClosed?()
        precondition(model.isWaiting)
        next.onPeerSleeping?()
        precondition(model.phase == .idle && model.sizes.isEmpty)
        model.attach(MacSender(transport: .usb(udid: "third", port: 9000), name: "iPad", mode: .extend),
                     offsetKey: "test.third")
        model.selectMode(.mirror)
        precondition(model.isMirroring && retries == 2 && model.phase == .idle)
        model.reset()
        precondition(!model.isMirroring && !model.canSelectMode)
        print("Sender lifecycle, restart and stale callback checks passed.")
    }

    // Exercise real VideoToolbox with a blank frame. No screen access or USB needed.
    static func encodeSyntheticFrame(codec: String) throws {
        let size = PixelSize(width: 640, height: 480)
        let config = VideoStreamConfiguration(codec: codec, encodedSize: size,
                                              bitrate: 2_000_000, framesPerSecond: 30)
        let queue = DispatchQueue(label: "test.encoder")
        let encoder = try VideoEncoder(configuration: config, outputQueue: queue)
        defer { encoder.invalidate() }
        let pixel = blankFrame(size)
        let done = DispatchSemaphore(value: 0)
        let submitted = encoder.encode(pixel, pts: .zero, forceKeyframe: true) { result in
            guard case .success(let frame) = result else { fatalError("Failed encoding \(codec)") }
            precondition(frame.data.starts(with: [0, 0, 0, 1]))
            print("\(codec) keyframe: \(frame.data.count) bytes")
            done.signal()
        }
        precondition(submitted == .submitted && done.wait(timeout: .now() + 5) == .success)
    }

    static func blankFrame(_ size: PixelSize) -> CVPixelBuffer {
        var pixel: CVPixelBuffer?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary
        let status = CVPixelBufferCreate(nil, size.width, size.height, kCVPixelFormatType_32BGRA,
                                         attributes, &pixel)
        guard status == kCVReturnSuccess, let pixel else { fatalError("No pixel buffer") }
        CVPixelBufferLockBaseAddress(pixel, [])
        memset(CVPixelBufferGetBaseAddress(pixel), 0, CVPixelBufferGetDataSize(pixel))
        CVPixelBufferUnlockBaseAddress(pixel, [])
        return pixel
    }

    @MainActor static func loopback(_ port: NWEndpoint.Port) async throws {
        let model = DisplaySender()
        let address = NWEndpoint.hostPort(host: "127.0.0.1", port: port)
        let instance = MacSender(transport: .tcp(address), name: "iPad", mode: .extend)
        model.attach(instance, offsetKey: "test.loopback")
        defer { model.reset() }
        instance.connectForTesting()
        try await wait(model, for: .preparing)
        let size = PixelSize(width: 640, height: 480)
        let config = try VideoStreamConfiguration.make(source: size, quality: .best)
        try instance.sendSyntheticFrameForTesting(blankFrame(size), configuration: config)
        try await wait(model, for: .streaming)
        precondition(model.configuration == config)
        print("streaming")
        fflush(stdout)
        try await wait(model, for: .idle)
        print("Receiver close released the session.")
    }

    @MainActor static func wait(_ model: DisplaySender, for phase: DisplaySender.Phase) async throws {
        for _ in 0..<500 {
            if model.phase == phase { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        fatalError("Timed out waiting for \(phase), got \(model.phase)")
    }
}
