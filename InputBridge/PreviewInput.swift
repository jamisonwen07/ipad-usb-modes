import Foundation

private enum InputFailure: Error { case unavailable, stale, malformed }

@MainActor
private final class TouchSession {
    private var contact: (point: CGPoint, direction: PreviewOrientation)?
    private var timeout: Task<Void, Never>?
    private var lastCheck: TimeInterval = 0
    private var downAt: TimeInterval = 0
    private var lastReport: TimeInterval = 0
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private func checkLock() throws {
        guard usb_lock() == 0 else { throw InputFailure.unavailable }
    }

    private func send(_ point: CGPoint, pressed: Bool) throws {
        let x = UInt16((point.x * 65535).rounded())
        let y = UInt16((point.y * 65535).rounded())
        guard usb_touch(x, y, pressed ? 1 : 0) == 1 else { throw InputFailure.unavailable }
    }

    func release() throws {
        timeout?.cancel()
        timeout = nil
        if let previous = contact {
            contact = nil
            try send(previous.point, pressed: false)
        }
    }

    func apply(_ event: PreviewCommand) async throws {
        if event.action == .cancel { try release(); return }
        if event.action == .down || event.action == .key || event.action == .home {
            try release()
            try checkLock()
        } else if contact == nil { return }

        if event.action == .home {
            guard now - event.time < 0.65, usb_home() == 1 else { throw InputFailure.unavailable }
            return
        }
        if event.action == .key {
            guard let usage = event.key, now - event.time < 0.65 else { throw InputFailure.stale }
            guard usb_key(usage) == 1 else { throw InputFailure.unavailable }
            return
        }
        var direction = contact?.direction
        if event.action != .move || now - lastCheck > 0.12 {
            direction = PreviewOrientation(interfaceValue: usb_orientation())
            lastCheck = now
        }
        guard let direction, let point = event.point,
              let native = direction.native(point, landscape: event.landscape),
              event.action == .down || contact?.direction == direction else {
            try release()
            print("rotation")
            return
        }
        guard now - event.time < 0.65 else { try release(); throw InputFailure.stale }
        if event.action != .down {
            guard let start = contact?.point else { return }
            // USB checks can batch events. iPadOS needs distinct pressed
            // reports over time, even when the last move and lift coincide.
            for position in PreviewCommand.dragPath(from: start, to: native) {
                try await waitUntil(lastReport + 0.008)
                guard contact != nil else { return }
                contact = (position, direction)
                try send(position, pressed: true)
                lastReport = now
            }
            if event.action == .up {
                try await waitUntil(max(downAt + 0.04, lastReport + 0.008))
                try release()
            }
            return
        }
        contact = (native, direction)
        try send(native, pressed: true)
        downAt = now
        lastReport = downAt
        print("active")
        // Release even if AppKit never delivers mouseUp.
        timeout = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 4_000_000_000) } catch { return }
            try? self?.release()
        }
    }

    private func waitUntil(_ deadline: TimeInterval) async throws {
        let remaining = deadline - now
        if remaining > 0 { try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
    }
}

@main
private enum PreviewInput {
    @MainActor static func main() async {
        setbuf(stdout, nil)
        do {
            var lines = FileHandle.standardInput.bytes.lines.makeAsyncIterator()
            let arguments = CommandLine.arguments.dropFirst()
            let wireless = arguments.contains("--wifi")
            let mode = arguments.first { $0 != "--wifi" }
            guard let first = try await lines.next(), first.utf8.count <= 42,
                  first.withCString({ usb_bind($0, wireless ? 1 : 0) }) == 1 else { throw InputFailure.unavailable }
            if mode == "--enable-wifi" {
                print(!wireless && usb_enable_wifi() == 1 ? "enabled" : "failed")
                return
            }
            if mode == "--frames" {
                // Keep the authenticated service open, but only fetch when the consumer is ready.
                var bytes = [UInt8](repeating: 0, count: 24 * 1024 * 1024)
                while try await lines.next() == "next" {
                    let count = bytes.withUnsafeMutableBufferPointer { usb_next_frame($0.baseAddress, $0.count) }
                    guard count > 0 else { return }
                    var size = UInt32(count).bigEndian
                    try withUnsafeBytes(of: &size) { try FileHandle.standardOutput.write(contentsOf: Data($0)) }
                    try FileHandle.standardOutput.write(contentsOf: Data(bytes.prefix(Int(count))))
                }
                return
            }
            if mode == "--lock" {
                switch usb_lock() {
                case 0: print("unlocked")
                case 1: print("locked")
                default: print("unknown")
                }
                return
            }
            switch usb_check_image() {
            case 1: break
            case 2:
                print("prepare")
                guard try await lines.next() == "approve", usb_lock() == 0,
                      DeveloperImage.mount() else { throw InputFailure.unavailable }
            case 3:
                print("developer")
                if try await lines.next() == "reveal" { _ = usb_reveal_developer_setting() }
                return
            default: throw InputFailure.unavailable
            }
            if mode == "--prepare-preview" {
                // No HID input and no Agent access for a standalone preview.
                print("ready")
                _ = try await lines.next()
                return
            }
            if mode == "--receiver" {
                guard usb_open_receiver() == 1 else { throw InputFailure.unavailable }
                print("ready")
                _ = try await lines.next()
                return
            }
            guard mode == nil, usb_input() == 1 else { throw InputFailure.unavailable }
            let session = TouchSession()
            defer { try? session.release() }
            print("ready")
            while let line = try await lines.next() {
                guard line.utf8.count < 512 else { throw InputFailure.malformed }
                let event = try JSONDecoder().decode(PreviewCommand.self, from: Data(line.utf8))
                try await session.apply(event)
                if let receipt = event.receipt { print("sent " + receipt.uuidString) }
            }
        } catch {
            print("failed")
        }
    }
}
