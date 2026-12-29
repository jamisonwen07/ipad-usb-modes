import AppKit
import Combine

// The Objective-C controller owns device eligibility and Universal Control.
// Only its ensureDevice: call may start a new sender, including after a retry.
@MainActor
@objc(USBDisplaySender)
final class DisplaySender: NSObject, ObservableObject {
    @objc let options = DeviceOptions()
    @objc let shortcut = ModeShortcut()
    struct PanelStatus: Equatable {
        let title: String
        let detail: String
        let device: String
        let control: ControlStatus?
    }

    struct ControlStatus: Equatable {
        let link: ControlConnection
        let preview: String
        let agent: String
    }

    @Published private(set) var panel = PanelStatus(title: L("status.idle"), detail: L("status.idleHint"),
                                                   device: L("device.reading"), control: nil)

    // The controller supplies a preview status only in Universal Control mode, even when capture is off.
    @objc func panelStatus(_ title: String, detail: String, device: String, link: ControlConnection,
                           preview: String?, agent: String?) {
        let control = preview.map { ControlStatus(link: link, preview: $0, agent: agent ?? L("stream.agentOff")) }
        let next = PanelStatus(title: title, detail: detail, device: device, control: control)
        if panel != next { panel = next }
    }

    enum Phase: Equatable {
        case idle, permission, waiting, preparing, streaming, reconnecting, recovering, paused, failed
    }

    @Published private(set) var phase: Phase = .idle {
        didSet {
            guard oldValue != phase else { return }
            // A callback can stop this sender. Never re-enter the controller mid-transition.
            DispatchQueue.main.async { [weak self] in self?.onChange?() }
        }
    }
    @Published private(set) var mode: CaptureMode = .extend
    @Published private(set) var quality = UserDefaults.standard.string(forKey: "ODQuality")
        .flatMap(StreamQuality.init(rawValue:)) ?? .best
    @Published private(set) var displaySize: DisplaySize = .default
    @Published private(set) var sizes: [DisplaySizeOutcome] = []
    @Published private(set) var configuration: VideoStreamConfiguration?
    @Published private(set) var mirrorKey = UserDefaults.standard.string(forKey: "ODMirrorScreen") ?? ""
    @Published private(set) var sourceMissing = false
    var extendedDisplay: VirtualDisplay? { sender?.extendedDisplay }
    var screens: [MacScreen] { MacScreen.current(except: extendedDisplay?.displayID) }
    var selectedSource: MacScreen? { MacScreen.source(key: mirrorKey, in: screens, main: CGMainDisplayID()) }

    @Published private(set) var retryCount = 0
    @objc var isPaused: Bool { phase == .paused }

    func setRetryCount(_ count: Int) {
        if retryCount != count { retryCount = count }
    }

    @objc func automaticRetry() { finish(.idle) }
    @objc func endRetries() { if phase != .failed { finish(.failed) } }

    @Published private(set) var metrics = StreamMetrics()
    @Published private(set) var canCapture = false
    @Published private(set) var canTouch = false
    @objc var onChange: (() -> Void)?
    @objc var onRetry: (() -> Void)?
    private var target: String?
    private var sender: MacSender?
    private var task: Task<Void, Never>?
    private var receiver: PhoneInfo?

    @objc var isStreaming: Bool { phase == .streaming }
    @objc var isWaiting: Bool { phase == .waiting }
    var canSelectMode: Bool { sender != nil || phase == .failed }
    @objc var isMirroring: Bool { mode == .mirror }
    @objc var needsCapturePermission: Bool { phase == .permission }
    @objc var needsMirrorSource: Bool { phase == .failed && sourceMissing }
    @objc var isRecovering: Bool { phase == .reconnecting || phase == .recovering }
    @objc var needsAttention: Bool { [.failed, .paused, .permission].contains(phase) }
    @objc var statusTitle: String {
        switch phase {
        case .idle: return L("status.idle")
        case .permission: return L("status.permission")
        case .waiting: return L("status.open")
        case .preparing: return isMirroring ? L("status.preparingMirror") : L("status.preparing")
        case .streaming: return isMirroring ? L("status.mirror") : L("status.extended")
        case .reconnecting: return L("status.reconnecting")
        case .recovering: return L("status.recovering")
        case .paused: return L("status.paused")
        case .failed: return L("status.failed")
        }
    }

    @objc var statusDetail: String {
        switch phase {
        case .idle: return L("status.idleHint")
        case .permission: return L("status.permissionHint")
        case .waiting: return L("status.openHint")
        case .preparing, .reconnecting, .recovering: return L("status.keepUnlocked")
        case .streaming:
            guard let config = configuration else { return "" }
            let codec = config.codec == VideoStreamConfiguration.hevcCodec ? "HEVC" : "H.264"
            return "\(config.encodedSize.width) × \(config.encodedSize.height) · \(codec) · \(quality.localizedTitle)"
        case .paused: return L("status.resume")
        case .failed:
            if sourceMissing { return L("status.sourceMissing") }
            if retryCount > 0 { return L("status.retryHint") }
            return L("status.failedHint")
        }
    }

    func refreshPermissions() {
        let capture = CGPreflightScreenCaptureAccess()
        let touch = AXIsProcessTrusted()
        if canCapture != capture { canCapture = capture }
        if canTouch != touch { canTouch = touch }
    }

    // Keep a stable monitor identity across reconnects without logging the UDID.
    static func serial(for device: String) -> UInt32 {
        let value = ("usb:" + device).utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
        return value == 0 ? 1 : value
    }

    @Published private(set) var wireless = false

    private func transport(_ id: String) -> SenderTransport {
        wireless ? .pairedWiFi(udid: id, port: 9000) : .usb(udid: id, port: 9000)
    }

    private var handoffPending = false

    private func markReconnecting() {
        guard phase != .reconnecting else { return }
        metrics.interrupted()
        phase = .reconnecting
    }

    // Close the old socket even if its network route is still usable.
    // Keep the capture and virtual display while the controller checks the replacement.
    @objc func suspendForHandoff() {
        guard !handoffPending, let sender else { return }
        handoffPending = true
        markReconnecting()
        sender.switchTransport(to: nil)
    }

    @objc func useWireless(_ value: Bool) {
        guard wireless != value || handoffPending else { return }
        wireless = value
        handoffPending = false
        if let sender, let target {
            markReconnecting()
            sender.switchTransport(to: transport(target))
        }
    }

    @objc(ensureDevice:)
    func ensure(device: String) {
        guard !device.isEmpty else { stop(); return }
        if target != device {
            if target != nil { reset() }
            target = device
        }
        guard phase != .paused, phase != .failed else { return }
        refreshPermissions()
        guard canCapture else { finish(.permission); return }
        guard sender == nil else { return }
        let source = isMirroring ? selectedSource : nil
        sourceMissing = isMirroring && source == nil
        guard !sourceMissing else { finish(.failed); return }
        let serial = Self.serial(for: device)
        let offsetKey = "ODIdentityOffset.\(serial)"
        let instance = MacSender(transport: transport(device), name: "iPad",
                                 mode: mode, quality: quality, displaySerial: serial,
                                 identityOffset: UInt32(clamping: UserDefaults.standard.integer(forKey: offsetKey)),
                                 mirrorDisplayID: source?.id)
        attach(instance, offsetKey: offsetKey)
        task = Task { [weak self] in
            do {
                try await instance.start()
            } catch {
                guard !Task.isCancelled, self?.sender === instance else { return }
                Log.info("Failed to start display: \(error)")
                self?.finish(.failed)
            }
        }
    }

    func attach(_ instance: MacSender, offsetKey: String) {
        sender = instance
        phase = .waiting
        // Drop every late callback from a previous USB attachment or quality change.
        instance.onHello = { [weak self, weak instance] info in
            guard let self, let instance, self.sender === instance else { return }
            guard !self.handoffPending else { return }
            self.receiver = info
            self.sizes = instance.displaySizeOutcomes(for: info)
            self.displaySize = DisplaySizeStore.load(key: instance.displaySizeKey(for: info))
            if self.phase == .waiting || self.phase == .reconnecting { self.phase = .preparing }
        }
        instance.onDisplayIdentityBumped = { [weak self, weak instance] offset in
            guard let instance, self?.sender === instance else { return }
            UserDefaults.standard.set(Int(offset), forKey: offsetKey)
        }
        instance.onStats = { [weak self, weak instance] total, mbps in
            guard let self, let instance, self.sender === instance, self.isStreaming else { return }
            self.metrics.record(total: total, mbps: mbps, at: ProcessInfo.processInfo.systemUptime)
        }
        instance.onStreamEvent = { [weak self, weak instance] event in
            guard let self, let instance, self.sender === instance else { return }
            guard !self.handoffPending else { return }
            switch event {
            case .streaming(let config):
                self.metrics.connected(at: ProcessInfo.processInfo.systemUptime)
                self.configuration = config
                self.phase = .streaming
            case .reconnecting:
                self.markReconnecting()
            case .recovering: self.phase = .recovering
            case .failed: self.finish(.failed)
            }
        }
        instance.onCaptureStoppedByUser = { [weak self, weak instance] in
            guard let instance, self?.sender === instance else { return }
            self?.finish(.paused)
        }
        instance.onDisconnected = { [weak self, weak instance] in
            guard let instance, self?.sender === instance else { return }
            self?.finish(.idle)
        }
        instance.onPeerSleeping = instance.onDisconnected
        instance.onPeerClosed = instance.onDisconnected
    }

    private func finish(_ next: Phase) {
        let old = sender
        handoffPending = false
        sender = nil
        task?.cancel()
        task = nil
        old?.stop()
        receiver = nil
        if metrics.started != nil { metrics = StreamMetrics() }
        if !sizes.isEmpty { sizes = [] }
        if configuration != nil { configuration = nil }
        if phase != next { phase = next }
    }

    // A lock/unplug must not undo an explicit Stop Sharing from macOS.
    @objc func stop() {
        setRetryCount(0)
        if mode != .extend { mode = .extend }
        if sourceMissing { sourceMissing = false }
        if phase != .paused && phase != .idle { finish(.idle) }
    }

    @objc func reset() {
        stop()
        target = nil
        if phase == .paused { finish(.idle) }
    }

    @objc func retry() {
        finish(.idle)
        onRetry?()
    }

    @objc func checkMirrorSource() {
        guard isMirroring, let id = sender?.mirrorDisplayID else { return }
        guard screens.contains(where: { $0.id == id && (mirrorKey.isEmpty || $0.key == mirrorKey) }) else {
            sourceMissing = true
            finish(.failed)
            return
        }
    }

    func selectSource(_ key: String) {
        guard mirrorKey != key, key.isEmpty || screens.contains(where: { $0.key == key }) else { return }
        mirrorKey = key
        sourceMissing = false
        UserDefaults.standard.set(key, forKey: "ODMirrorScreen")
        if isMirroring && (sender != nil || phase == .failed) { retry() }
    }

    func place(beside key: String, on side: Placement) -> String {
        let mac = screens
        guard isStreaming, let display = extendedDisplay, let anchor = mac.first(where: { $0.key == key })
            else { return L("layout.missing") }
        let size = CGDisplayBounds(display.displayID).size
        guard let origin = side.target(size: size, beside: anchor.bounds, screens: mac.map(\.bounds))
            else { return L("layout.blocked") }
        return display.place(at: origin) ? L("layout.moved", anchor.name, side.title) :
            L("layout.failed")
    }

    func selectMode(_ newMode: CaptureMode) {
        guard canSelectMode, newMode != mode else { return }
        mode = newMode
        sourceMissing = false
        retry()
    }

    func selectQuality(_ newQuality: StreamQuality) {
        guard newQuality != quality else { return }
        quality = newQuality
        UserDefaults.standard.set(newQuality.rawValue, forKey: "ODQuality")
        if sender != nil { retry() }
    }

    func selectSize(_ choice: DisplaySize) {
        guard let sender, let receiver, mode == .extend, choice != displaySize else { return }
        displaySize = choice
        sender.setDisplaySize(choice, for: receiver)
    }
}
