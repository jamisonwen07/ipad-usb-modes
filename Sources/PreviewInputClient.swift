import AppKit

/// Owned by one USB preview session. Closing stdin ends the helper.
@MainActor
final class PreviewInputClient {
    enum State { case off, connecting, ready, rotation, unavailable }

    private var process: Process?
    private var writer: FileHandle?
    private var generation = 0
    private var receipt: UUID?
    private var completion: CheckedContinuation<Bool, Never>?
    private(set) var state: State = .off { didSet { if oldValue != state { changed?() } } }
    var changed: (() -> Void)?
    var enabled: Bool { state == .ready || state == .rotation }

    func connect(_ resolve: (@escaping (String?) -> Void) -> Void) {
        guard !enabled, state != .connecting else { return }
        guard let helper = Bundle.main.url(forAuxiliaryExecutable: "PreviewInput"),
              FileManager.default.isExecutableFile(atPath: helper.path),
              let marker = Bundle.main.url(forResource: "CoreDevice", withExtension: "version"),
              let expected = try? String(contentsOf: marker, encoding: .utf8),
              let framework = Bundle(path: "/Library/Developer/PrivateFrameworks/CoreDevice.framework"),
              let version = framework.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
              version == expected.trimmingCharacters(in: .whitespacesAndNewlines) else {
            state = .unavailable
            return
        }
        generation += 1
        let token = generation
        state = .connecting
        resolve { [weak self] value in
            guard let self, token == self.generation else { return }
            guard let value, let uuid = UUID(uuidString: value) else { self.stop(.unavailable); return }
            self.launch(helper, uuid: uuid, token: token)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            guard let self, self.generation == token, self.state == .connecting else { return }
            self.stop(.unavailable)
        }
    }

    private func launch(_ url: URL, uuid: UUID, token: Int) {
        let child = Process()
        let input = Pipe(), output = Pipe()
        child.executableURL = url
        child.standardInput = input
        child.standardOutput = output
        child.standardError = FileHandle.nullDevice
        let handle = input.fileHandleForWriting
        // A missing/incompatible developer framework must not terminate the main app.
        _ = fcntl(handle.fileDescriptor, F_SETNOSIGPIPE, 1)
        _ = fcntl(handle.fileDescriptor, F_SETFL, O_NONBLOCK)
        child.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == token else { return }
                self.stop(.unavailable)
            }
        }
        do {
            try child.run()
            process = child
            writer = handle
            try write(Data(uuid.uuidString.utf8))
        } catch { stop(.unavailable); return }
        Task { [weak self] in
            do {
                for try await status in output.fileHandleForReading.bytes.lines {
                    guard let self, token == self.generation else { return }
                    switch status {
                    case "ready", "active": self.state = .ready
                    case "rotation": self.state = .rotation; self.finish(false)
                    case let line where line.hasPrefix("sent "):
                        if let receipt = self.receipt, line == "sent " + receipt.uuidString { self.finish(true) }
                    default: self.stop(.unavailable); return
                    }
                }
            } catch {
                if let self, self.generation == token { self.stop(.unavailable) }
            }
        }
    }

    private func write(_ data: Data) throws {
        guard let writer else { throw CocoaError(.fileWriteUnknown) }
        // Each packet is smaller than PIPE_BUF. Fail closed on a stalled reader.
        let line = data + [10]
        let count = line.withUnsafeBytes { Darwin.write(writer.fileDescriptor, $0.baseAddress, $0.count) }
        guard count == line.count else { throw CocoaError(.fileWriteUnknown) }
    }

    func send(_ event: PreviewCommand) {
        if event.action == .cancel { finish(false) }
        guard enabled else { return }
        do { try write(JSONEncoder().encode(event)) }
        catch { stop(.unavailable) }
    }

    private func finish(_ success: Bool) {
        receipt = nil
        completion?.resume(returning: success)
        completion = nil
    }

    /// A successful write to the pipe does not yet mean HID dispatch has finished.
    func dispatch(_ events: [PreviewCommand]) async -> Bool {
        guard enabled, !events.isEmpty, completion == nil else { return false }
        let id = UUID()
        return await withCheckedContinuation { continuation in
            receipt = id
            completion = continuation
            for (index, var event) in events.enumerated() {
                event.time = ProcessInfo.processInfo.systemUptime
                if index == events.count - 1 { event.receipt = id }
                send(event)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                if self?.receipt == id { self?.stop(.unavailable) }
            }
        }
    }

    func stop(_ result: State = .off) {
        finish(false)
        if enabled { try? write(JSONEncoder().encode(PreviewCommand(action: .cancel))) }
        generation += 1
        try? writer?.close()
        writer = nil
        if let child = process {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                if child.isRunning { child.terminate() }
            }
        }
        process = nil
        state = result
    }
}

@MainActor
final class PreviewSurface: NSView {
    var imageSize = CGSize.zero
    var available: () -> Bool = { false }
    var send: (PreviewCommand) -> Void = { _ in }
    private(set) var trackingTouch = false
    private var lastMove = 0.0
    override var acceptsFirstResponder: Bool { available() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { available() }

    func cancelTouch() {
        if trackingTouch { send(PreviewCommand(action: .cancel)) }
        trackingTouch = false
    }

    private func touch(_ action: PreviewCommand.Action, _ event: NSEvent) {
        guard available(),
              let point = PreviewOrientation.imagePoint(convert(event.locationInWindow, from: nil),
                                                        in: bounds, frame: imageSize) else {
            cancelTouch()
            return
        }
        trackingTouch = action != .up
        send(PreviewCommand(action: action, point: point, landscape: imageSize.width > imageSize.height))
    }

    override func mouseDown(with event: NSEvent) {
        guard available() else { return }
        cancelTouch()
        window?.makeFirstResponder(self)
        touch(.down, event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard trackingTouch, event.timestamp - lastMove >= 1.0 / 60 else { return }
        lastMove = event.timestamp
        touch(.move, event)
    }

    override func mouseUp(with event: NSEvent) {
        if trackingTouch { touch(.up, event) }
    }

    override func keyDown(with event: NSEvent) {
        guard available(), !trackingTouch, !event.isARepeat,
              event.modifierFlags.intersection([.command, .control, .option, .shift, .capsLock]).isEmpty,
              let code = PreviewCommand.usage(for: event.characters ?? "") else {
            super.keyDown(with: event)
            return
        }
        send(PreviewCommand(action: .key, key: code))
    }
}
