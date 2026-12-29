import AppKit
import AVFoundation
import CoreImage
import CoreMediaIO
import OSLog
import Combine

private let previewLog = Logger(subsystem: "io.github.jamisonwen07.ipad-usb-modes", category: "USBPreview")

/// All capture configuration, blocking session operations and pixel conversion run off the main thread.
private final class PreviewCapture: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let queue = DispatchQueue(label: "ipad.usb.preview", qos: .userInitiated)
    private let session = AVCaptureSession()
    private let video = AVCaptureVideoDataOutput()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let slot = DispatchSemaphore(value: 1)
    private var frameCount = 0
    private var lastDraw = -Double.infinity
    private var accepting = false
    var frame: ((CGImage, CGSize) -> Void)?
    var failed: (() -> Void)?

    func start(_ device: AVCaptureDevice) {
        queue.async { [self] in
            guard device.isConnected, !device.isSuspended,
                  let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
                failed?()
                return
            }
            session.addInput(input)
            for port in input.ports where port.mediaType == .audio { port.isEnabled = false }
            video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            video.alwaysDiscardsLateVideoFrames = true
            video.setSampleBufferDelegate(self, queue: queue)
            guard session.canAddOutput(video) else { failed?(); return }
            session.addOutput(video)
            guard video.connection(with: .video) != nil, video.connection(with: .audio) == nil else {
                failed?()
                return
            }
            accepting = true
            session.startRunning()
            if !session.isRunning { failed?() }
        }
    }

    func stop(completion: @escaping @MainActor @Sendable () -> Void) {
        queue.async { [self] in
            accepting = false
            video.setSampleBufferDelegate(nil, queue: nil)
            session.stopRunning()
            for output in session.outputs { session.removeOutput(output) }
            for input in session.inputs { session.removeInput(input) }
            previewLog.notice("preview stopped frames=\(self.frameCount, privacy: .public) running=\(self.session.isRunning, privacy: .public)")
            DispatchQueue.main.async(execute: completion)
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard accepting, CMSampleBufferDataIsReady(sample), let pixel = CMSampleBufferGetImageBuffer(sample) else { return }
        let width = CVPixelBufferGetWidth(pixel), height = CVPixelBufferGetHeight(pixel)
        guard width > 0, height > 0 else { return }
        frameCount += 1
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastDraw >= 1.0 / 30, slot.wait(timeout: .now()) == .success else { return }
        lastDraw = now
        autoreleasepool {
            let image = CIImage(cvPixelBuffer: pixel)
            guard let rendered = context.createCGImage(image, from: image.extent) else { slot.signal(); return }
            DispatchQueue.main.async { [weak self, slot] in
                defer { slot.signal() }
                self?.frame?(rendered, CGSize(width: width, height: height))
            }
        }
    }
}

private final class PreviewWindow: NSPanel {
    override func cancelOperation(_ sender: Any?) { performClose(sender) }
}

enum USBPreviewMode: String, CaseIterable {
    case compatibility, smooth

    @MainActor var title: String {
        switch self {
        case .compatibility: return L("preview.compatibility")
        case .smooth: return L("preview.smooth")
        }
    }
}

@MainActor
@objc(USBPreview)
final class USBPreview: NSObject, NSWindowDelegate, ObservableObject {
    @objc var verify: ((@escaping (String?) -> Void) -> Void)?
    @objc var resolveInput: ((@escaping (String?) -> Void) -> Void)?
    @objc var changed: (() -> Void)?
    @objc private(set) var active = false
    @objc private(set) var stopping = false
    @objc private(set) var failed = false
    @objc var showing: Bool { window?.isVisible == true }
    @objc var ready: Bool { active && latest != nil }
    // Preferences never grant access or start a new session.
    private let defaults: UserDefaults
    private static let backgroundKey = "AgentPreviewInBackground"
    private static let modeKey = "USBPreviewMode"
    @Published private(set) var usbMode: USBPreviewMode
    @objc var usesDeviceFrames: Bool { wireless || usbMode == .compatibility }
    @objc private(set) var wantsWindow = false
    @objc private(set) var wantsAgent = false
    @objc var agentEnabled: Bool { agent != nil }
    @objc var agentStatus: String {
        if agentFailed { return L("preview.agentFailed") }
        guard agentEnabled else { return "" }
        switch input.state {
        case .connecting: return L("touch.connecting")
        case .ready: return L("preview.ready")
        case .rotation: return L("touch.rotation")
        default: return L("touch.failed")
        }
    }
    private var latest: CGImage?
    private var sequence = 0
    private var agent: PreviewAgent?
    private var agentFailed = false
    private var manualTouch = false
    private var ticket = PreviewTicket()
    private var dispatching = false
    private var generation = 0
    private var configured = false
    @objc private(set) var wireless = false
    @objc private(set) var transitioning = false
    @objc var recheckTransport: (() -> Void)?
    private let preparation = PreviewInputClient(.preparePreview)
    private var frames: DeviceFrameStream?
    private var draining = false
    private var lastFrameFailure: TimeInterval?
    private var discovery: AVCaptureDevice.DiscoverySession?
    private var capture: PreviewCapture?
    private var source: PreviewSource?
    private var deadline: TimeInterval = 0
    private var startedAt: TimeInterval = 0
    private var startup = PreviewStartup()
    private var timedOut = false
    private var lastFrame: TimeInterval = 0
    private var dimensions = CGSize.zero
    private var window: NSPanel?
    private var pinned = true
    private let pin = NSButton()
    private let touch = NSButton()
    private let input = PreviewInputClient()
    private var surface: PreviewSurface? { window?.contentView as? PreviewSurface }
    private var pending: [PreviewCommand] = []
    private var inputToken = 0
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    override convenience init() { self.init(defaults: .standard) }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        usbMode = USBPreviewMode(rawValue: defaults.string(forKey: Self.modeKey) ?? "") ?? .compatibility
        super.init()
        input.changed = { [weak self] in
            guard let self else { return }
            self.refreshLanguage()
            if self.active && !self.transitioning { self.changed?() }
        }
    }

    func selectUSBMode(_ mode: USBPreviewMode) {
        guard usbMode != mode else { return }
        usbMode = mode
        defaults.set(mode.rawValue, forKey: Self.modeKey)
        guard !wireless else { return }
        lastFrameFailure = nil
        guard active else {
            if failed { failed = false; changed?() }
            return
        }
        pauseForTransition()
        resumeSourceIfNeeded()
    }

    private func displayWindow(_ value: Bool) {
        guard value != wantsWindow else { return }
        wantsWindow = value
        if !value {
            stopManualTouch()
            window?.orderOut(nil)
            surface?.layer?.contents = nil
        } else if let latest {
            showWindow(size: dimensions)
            draw(latest)
        }
    }

    @objc func setAgentAccess(_ value: Bool) {
        guard !stopping, value != wantsAgent else { return }
        guard value else { stop(); return }
        wantsAgent = true
        agentFailed = false
        // Joining an existing standalone preview keeps its window on screen.
        if wantsWindow { defaults.set(false, forKey: Self.backgroundKey) }
        displayWindow(!defaults.bool(forKey: Self.backgroundKey))
        reconcile()
    }

    @objc func setAgentForeground(_ foreground: Bool) {
        guard !stopping, wantsAgent, foreground != wantsWindow else { return }
        defaults.set(!foreground, forKey: Self.backgroundKey)
        displayWindow(foreground)
        changed?()
    }

    @objc func toggleStandalonePreview() {
        guard !stopping else { return }
        if wantsWindow && !wantsAgent { stop(); return }
        if wantsAgent {
            wantsAgent = false
            disableAgent()
            refreshLanguage()
        }
        agentFailed = false
        displayWindow(true)
        reconcile()
    }

    /// Standalone and Agent sessions can share a pending or live capture.
    private func reconcile() {
        if !active {
            start()
        } else {
            if ready && wantsAgent && agent == nil { enableAgent() }
            changed?()
        }
    }

    @objc var label: String {
        if stopping { return L("preview.stopping") }
        if failed {
            if !wireless && usbMode == .compatibility { return L("preview.compatibilityFailed") }
            return timedOut ? L("preview.timeout") : L("preview.failed")
        }
        if transitioning { return L("wifi.switching") }
        if active && dimensions == .zero { return startup.retried ? L("preview.retrying") : L("preview.starting") }
        if active {
            let route = wireless ? "Wi-Fi" : "USB · " + usbMode.title
            return "\(route) · \(Int(dimensions.width)) × \(Int(dimensions.height))"
        }
        return L("preview.off")
    }

    private func option(_ selector: CMIOObjectPropertySelector, _ flag: UInt32) -> Bool {
        var value = flag
        var address = CMIOObjectPropertyAddress(mSelector: selector, mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                                               mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
        return CMIOObjectSetPropertyData(CMIOObjectID(kCMIOObjectSystemObject), &address, 0, nil, 4, &value) == noErr
    }

    // These flags only control which devices this process can discover. Cycling the
    // wired device list on every window close can disrupt the next USB handshake.
    private func configureSources() -> Bool {
        if !configured {
            configured = option(CMIOObjectPropertySelector(kCMIOHardwarePropertyAllowWirelessScreenCaptureDevices), 0)
                && option(CMIOObjectPropertySelector(kCMIOHardwarePropertyAllowScreenCaptureDevices), 1)
        }
        return configured
    }

    private func start() {
        guard !active, !stopping else { return }
        guard let verify else {
            wantsWindow = false
            wantsAgent = false
            failed = true
            changed?()
            return
        }
        agentFailed = false
        active = true
        failed = false
        timedOut = false
        changed?()
        beginSource(verify)
    }

    // Pause the live session without carrying an input connection or a
    // ticket across a route change. Keep the window, pin and presentation.
    @objc func pauseForTransition() {
        guard active, !transitioning else { return }
        transitioning = true
        generation += 1
        latest = nil
        lastFrame = 0
        dimensions = .zero
        source = nil
        surface?.layer?.contents = nil
        disableAgent()
        cancelInput()
        input.stop()
        stopDeviceFrames()
        discovery = nil
        if let worker = capture {
            capture = nil
            draining = true
            worker.stop { [weak self] in
                guard let self else { return }
                self.draining = false
                self.resumeSourceIfNeeded()
            }
        }
        changed?()
    }

    private var routeReady = true

    @objc func useWireless(_ enabled: Bool, ready: Bool) {
        let switching = enabled != wireless
        routeReady = ready
        if switching || !ready { pauseForTransition() }
        wireless = enabled
        input.wireless = enabled
        if switching { refreshLanguage() }
        if switching { lastFrameFailure = nil }
        resumeSourceIfNeeded()
    }

    private func resumeSourceIfNeeded() {
        guard active, transitioning, routeReady, !draining, let verify else { return }
        transitioning = false
        beginSource(verify)
    }

    private func beginSource(_ verify: (@escaping (String?) -> Void) -> Void) {
        generation += 1
        let token = generation
        startup = PreviewStartup()
        startedAt = now
        verify { [weak self] name in
            guard let self, self.generation == token else { return }
            if self.usesDeviceFrames {
                guard let name, !name.isEmpty else { self.end(error: true); return }
                if self.wireless { self.beginDeviceFrames(name, token: token) }
                else { self.prepareUSBFrames(name, token: token) }
                return
            }
            guard let name, !name.isEmpty, self.configureSources()
            else { self.end(error: true); return }
            self.discovery = AVCaptureDevice.DiscoverySession(deviceTypes: [.external], mediaType: nil, position: .unspecified)
            self.deadline = self.now + 15
            self.discover(name: name, token: token, candidate: nil)
        }
    }

    private func device(named name: String) -> AVCaptureDevice? {
        let choices = discovery?.devices.filter {
            $0.isConnected && $0.hasMediaType(.muxed) && $0.manufacturer.lowercased().contains("apple")
                && $0.modelID.lowercased().contains("ios")
        } ?? []
        let sources = choices.map { PreviewSource(id: $0.uniqueID, name: $0.localizedName) }
        guard PreviewSource.match(sources, enrolledName: name) != nil,
              let only = choices.first, !only.isSuspended else { return nil }
        return only
    }

    private func discover(name: String, token: Int, candidate: String?) {
        guard token == generation else { return }
        guard now < deadline else { end(error: true); return }
        let id = device(named: name)?.uniqueID
        if let id, candidate == id {
            verify? { [weak self] currentName in
                guard let self, self.generation == token else { return }
                guard name == currentName, let device = self.device(named: name), device.uniqueID == id else {
                    self.end(error: true)
                    return
                }
                self.source = PreviewSource(id: id, name: name)
                self.beginCapture(device, token: token)
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + (id == nil ? 0.25 : 0.65)) { [weak self] in
                self?.discover(name: name, token: token, candidate: id)
            }
        }
    }

    private func beginCapture(_ device: AVCaptureDevice, token: Int) {
        let worker = PreviewCapture()
        capture = worker
        // Frames can arrive while the USB probe is still confirming the lock
        // state. Do not cache, display or serve those frames to a client.
        var checking = false
        var approved = false
        worker.frame = { [weak self] image, size in
            guard let self, token == self.generation else { return }
            guard approved else {
                guard !checking, let source = self.source, let verify = self.verify else { return }
                checking = true
                verify { [weak self] name in
                    guard let self, token == self.generation else { return }
                    guard name == source.name, self.device(named: source.name)?.uniqueID == source.id else {
                        self.end(error: true)
                        return
                    }
                    approved = true
                }
                return
            }
            self.accept(image, size: size)
        }
        worker.failed = { [weak self] in
            DispatchQueue.main.async {
                guard let self, token == self.generation else { return }
                self.end(error: true)
            }
        }
        startedAt = now
        worker.start(device)
    }

    // An image may need to be mounted before the first frame is available.
    // Reuse the existing consent flow without enabling touch or falling back to system capture.
    private func prepareUSBFrames(_ id: String, token: Int) {
        preparation.changed = { [weak self] in
            guard let self, self.generation == token else { return }
            let state = self.preparation.state
            guard state == .ready || state == .unavailable else { return }
            self.preparation.changed = nil
            self.preparation.stop()
            guard state == .ready, let verify = self.verify else { self.end(error: true); return }
            verify { [weak self] current in
                guard let self, self.generation == token else { return }
                guard current == id else { self.end(error: true); return }
                self.beginDeviceFrames(id, token: token)
            }
        }
        preparation.connect { $0(id) }
    }

    private func stopDeviceFrames() {
        preparation.changed = nil
        preparation.stop()
        frames?.stop()
        frames = nil
    }

    private func beginDeviceFrames(_ id: String, token: Int) {
        let worker = DeviceFrameStream()
        frames = worker
        startedAt = now
        source = PreviewSource(id: id, name: id)
        worker.receive = { [weak self] image in
            guard let self, self.generation == token else { return }
            self.accept(image, size: CGSize(width: image.width, height: image.height))
        }
        worker.disconnected = { [weak self] in
            guard let self, self.generation == token else { return }
            if self.lastFrameFailure.map({ self.now - $0 < 12 }) == true {
                self.end(error: true)
                return
            }
            self.lastFrameFailure = self.now
            self.routeReady = false
            self.pauseForTransition()
            self.recheckTransport?()
        }
        do { try worker.start(id, wireless: wireless) } catch { end(error: true) }
    }

    private func accept(_ image: CGImage, size: CGSize) {
        latest = image
        sequence += 1
        lastFrame = now
        if dimensions != size {
            cancelInput()
            dimensions = size
            if wantsWindow { showWindow(size: size) }
            reconcile()
            if manualTouch, !wantsAgent, let resolveInput { input.connect(resolveInput) }
            previewLog.notice("preview video=\(Int(size.width), privacy: .public)x\(Int(size.height), privacy: .public) wireless=\(self.wireless, privacy: .public) audio=off")
        }
        if wantsWindow { draw(image) }
    }

    private func matchesCurrentSource(_ expected: PreviewSource) -> Bool {
        guard !transitioning, source == expected else { return false }
        return usesDeviceFrames ? frames != nil : device(named: expected.name)?.uniqueID == expected.id
    }

    private func draw(_ image: CGImage) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        surface?.layer?.contents = image
        CATransaction.commit()
    }

    /// Called from the existing two-second device probe. Fail closed if the source changes.
    @objc func validate(_ name: String?) {
        guard active, let source else { return }
        if usesDeviceFrames {
            if name != source.name || now - (lastFrame == 0 ? startedAt : lastFrame) > 15 { end(error: true) }
            return
        }
        let matches = name == source.name && matchesCurrentSource(source)
        let elapsed = now - (lastFrame == 0 ? startedAt : lastFrame)
        switch startup.evaluate(elapsed: elapsed, receivedFrame: lastFrame != 0, matches: matches) {
        case .wait: return
        case .stop:
            timedOut = matches
            end(error: true)
        case .retry:
            guard let worker = capture else { end(error: true); return }
            generation += 1
            let token = generation
            startedAt = now
            previewLog.notice("preview waiting for first frame, retrying once")
            changed?()
            worker.stop { [weak self] in
                guard let self, token == self.generation else { return }
                self.capture = nil
                self.verify? { [weak self] checkedName in
                    guard let self, token == self.generation else { return }
                    guard checkedName == source.name, let device = self.device(named: source.name),
                          device.uniqueID == source.id else { self.end(error: true); return }
                    self.beginCapture(device, token: token)
                }
            }
        }
    }

    @objc func stop() {
        agentFailed = false
        if active { end(error: false) }
        failed = false
    }

    private func end(error: Bool) {
        guard active else { return }
        generation += 1
        active = false
        transitioning = false
        routeReady = true
        lastFrameFailure = nil
        stopDeviceFrames()
        wantsAgent = false
        wantsWindow = false
        manualTouch = false
        failed = error
        latest = nil
        sequence = 0
        disableAgent()
        cancelInput()
        input.stop()
        window?.delegate = nil
        window?.contentView?.layer?.contents = nil
        window?.orderOut(nil)
        window = nil
        source = nil
        dimensions = .zero
        lastFrame = 0
        let worker = capture
        capture = nil
        stopping = true
        let finish: @MainActor @Sendable () -> Void = { [weak self] in
            guard let self else { return }
            self.discovery = nil
            self.stopping = false
            self.changed?()
        }
        if let worker {
            // Don't re-enter the mode change or termination handler synchronously.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.stopping else { return }
                self.changed?()
            }
            worker.stop(completion: finish)
        } else {
            DispatchQueue.main.async(execute: finish)
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let panel = notification.object as? NSWindow, panel === window else { return }
        if wantsAgent { setAgentForeground(false) }
        else { stop() }
    }
    func windowWillStartLiveResize(_ notification: Notification) { cancelManualGesture() }
    func windowDidResignKey(_ notification: Notification) { cancelManualGesture() }

    private func cancelManualGesture() {
        if surface?.trackingTouch == true || !pending.isEmpty { cancelInput() }
    }

    private func stopManualTouch() {
        cancelManualGesture()
        manualTouch = false
        if agent == nil { input.stop() }
        refreshLanguage()
    }

    private var canInput: Bool {
        active && input.enabled && dimensions != .zero && lastFrame > 0 && now - lastFrame < 2
    }

    private func cancelInput() {
        ticket.invalidate()
        inputToken += 1
        pending.removeAll()
        surface?.cancelTouch()
        input.send(PreviewCommand(action: .cancel))
    }

    // Validate the same registered, unlocked device before the first
    // contact. Preserve a quick mouse-up that arrives during the device check.
    private func deliver(_ event: PreviewCommand) {
        ticket.invalidate()
        if dispatching { cancelInput() }
        if event.action == .cancel {
            inputToken += 1
            pending.removeAll()
            input.send(event)
            return
        }
        guard canInput, let source, let verify else { cancelInput(); return }
        if !pending.isEmpty {
            guard pending.count < 40 else { cancelInput(); return }
            pending.append(event)
            return
        }
        guard event.action == .down || event.action == .key else { input.send(event); return }
        pending = [event]
        inputToken += 1
        let token = inputToken
        verify { [weak self] name in
            guard let self, self.inputToken == token else { return }
            guard self.canInput, name == source.name, self.matchesCurrentSource(source),
                  self.now - event.time < 0.6 else {
                self.cancelInput()
                self.input.stop(.unavailable)
                return
            }
            let batch = self.pending
            self.pending.removeAll()
            for command in batch { self.input.send(command) }
        }
    }

    private func showWindow(size: CGSize) {
        let first = window == nil
        let panel = window ?? PreviewWindow(contentRect: NSRect(x: 0, y: 0, width: 345, height: 460),
            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel], backing: .buffered, defer: false)
        if first {
            window = panel
            panel.delegate = self
            panel.isReleasedWhenClosed = false
            panel.hidesOnDeactivate = false
            panel.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
            let canvas = PreviewSurface(frame: panel.contentLayoutRect)
            canvas.available = { [weak self] in
                guard let self else { return false }
                return self.wantsWindow && self.manualTouch && self.canInput
            }
            canvas.send = { [weak self] event in self?.deliver(event) }
            panel.contentView = canvas
            panel.contentView?.wantsLayer = true
            panel.contentView?.layer?.contentsGravity = .resizeAspect
            panel.contentView?.layer?.backgroundColor = NSColor.black.cgColor
            pin.frame = NSRect(x: 0, y: 0, width: 36, height: 24)
            pin.isBordered = false
            pin.imagePosition = .imageOnly
            pin.target = self
            pin.action = #selector(togglePin)
            let accessory = NSTitlebarAccessoryViewController()
            accessory.layoutAttribute = .right
            accessory.view = pin
            panel.addTitlebarAccessoryViewController(accessory)
            touch.frame = pin.frame
            touch.isBordered = false
            touch.imagePosition = .imageOnly
            touch.target = self
            touch.action = #selector(toggleInput)
            let control = NSTitlebarAccessoryViewController()
            control.layoutAttribute = .right
            control.view = touch
            panel.addTitlebarAccessoryViewController(control)
            refreshLanguage()
        }
        surface?.imageSize = size
        let screen = panel.screen ?? NSScreen.main
        let bounds = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1024, height: 768)
        let old = panel.contentView?.bounds.size ?? .zero
        let longest = first ? 460 : max(old.width, old.height)
        let scale = min(longest / max(size.width, size.height), bounds.width / size.width, (bounds.height - 50) / size.height)
        panel.contentMinSize = NSSize(width: 180, height: 180 * size.height / size.width)
        panel.contentAspectRatio = size
        panel.setContentSize(NSSize(width: size.width * scale, height: size.height * scale))
        if first { panel.setFrameTopLeftPoint(NSPoint(x: bounds.maxX - panel.frame.width - 24, y: bounds.maxY - 36)) }
        let constrained = panel.constrainFrameRect(panel.frame, to: screen)
        panel.setFrame(PreviewOrientation.visibleFrame(constrained, in: bounds), display: true)
        panel.orderFrontRegardless()
    }

    @objc private func togglePin() { pinned.toggle(); refreshLanguage() }

    @objc private func toggleInput() {
        guard wantsWindow, ready else { return }
        if manualTouch && (input.enabled || input.state == .connecting) {
            stopManualTouch()
        } else if let resolveInput {
            manualTouch = true
            input.connect(resolveInput)
            refreshLanguage()
        }
    }

    private func enableAgent() {
        let service = PreviewAgent()
        service.handle = { [weak self, weak service] args in
            guard let self, let service, self.agent === service else { return .error("off") }
            return await self.request(args, service: service)
        }
        do {
            try service.start()
            agent = service
            refreshLanguage()
            if let resolveInput { input.connect(resolveInput) }
        } catch {
            wantsAgent = false
            agentFailed = true
            end(error: false)
        }
    }

    private func disableAgent() {
        agent?.stop()
        agent = nil
        ticket.invalidate()
        if dispatching { cancelInput() }
        if !manualTouch { input.stop() }
    }

    private func request(_ args: [String], service: PreviewAgent, retrySlowRead: Bool = true) async -> AgentReply {
        guard let command = args.first, let verify, let source, ready else { return .error("off") }
        let token = inputToken
        let name = await withCheckedContinuation { continuation in verify { continuation.resume(returning: $0) } }
        func valid() -> Bool {
            agent === service && token == inputToken && ready && now - lastFrame < 2 &&
            source.name == name && matchesCurrentSource(source)
        }
        guard valid(), let image = latest else { return .error("stale") }
        var fields: [String: Any] = [
            "transport": wireless ? "wifi" : "usb", "mode": showing ? "foreground" : "background", "visible": showing, "frame": sequence,
            "capture": usesDeviceFrames ? "idevice" : "system",
            "width": image.width, "height": image.height, "input": input.enabled
        ]
        if args == ["status"] { return AgentReply(fields) }
        if args == ["frame"] || args == ["ocr"] {
            ticket.invalidate()
            let start = now
            let language = LanguageSettings.shared.current.rawValue
            let result = await Task.detached(priority: .userInitiated) {
                try? AgentImage.render(image, ocr: command == "ocr", language: language)
            }.value
            guard let result, valid() else { return .error("image unavailable") }
            // Never hand out coordinates for the old screen after a long model load.
            // Only reads can be repeated. Validate the device and take a fresh frame.
            if now - start > 2 {
                guard retrySlowRead else { return .error("slow image processing") }
                return await request(args, service: service, retrySlowRead: false)
            }
            fields["ticket"] = ticket.issue(at: start)
            fields["processingMs"] = (now - start) * 1000
            return AgentReply(fields, result)
        }
        guard let action = PreviewAction(args, size: dimensions), ticket.consume(action.ticket, at: now)
        else { return .error("read a fresh frame") }
        guard canInput, pending.isEmpty, surface?.trackingTouch != true else { return .error("input unavailable") }
        dispatching = true
        defer { dispatching = false }
        let batches = command == "text" ? action.events.map { [$0] } : [action.events]
        for batch in batches {
            guard valid(), canInput, await input.dispatch(batch), valid() else { return .error("interrupted") }
        }
        fields["sent"] = true
        return AgentReply(fields)
    }

    @objc func refreshLanguage() {
        let hintText: String
        let symbol: String
        let title: String
        switch manualTouch ? input.state : .off {
        case .off: title = L("preview.title"); hintText = L("touch.start"); symbol = "hand.tap"
        case .connecting: title = L("touch.connecting"); hintText = L("touch.stop"); symbol = "hourglass"
        case .ready: title = L("touch.active"); hintText = L("touch.stop"); symbol = "hand.tap.fill"
        case .rotation: title = L("touch.rotation"); hintText = L("touch.orientationHint"); symbol = "rotate.right"
        case .unavailable: title = L("touch.failed"); hintText = L("touch.requirements"); symbol = "exclamationmark.triangle"
        }
        let caption = wireless ? (manualTouch ? "Wi-Fi · " + title : L("wifi.preview")) : title
        window?.title = agentEnabled ? "\(caption) · Agent" : caption
        window?.standardWindowButton(.closeButton)?.toolTip = agentEnabled ? L("preview.hint") : L("preview.closeSolo")
        touch.image = NSImage(systemSymbolName: symbol, accessibilityDescription: hintText)
        touch.contentTintColor = manualTouch && input.enabled ? .controlAccentColor : .secondaryLabelColor
        touch.toolTip = hintText
        touch.setAccessibilityLabel(hintText)
        window?.level = pinned ? .floating : .normal
        let hint = pinned ? L("preview.unpin") : L("preview.pin")
        pin.image = NSImage(systemSymbolName: pinned ? "pin.fill" : "pin", accessibilityDescription: hint)
        pin.toolTip = hint
        pin.setAccessibilityLabel(hint)
    }
}
