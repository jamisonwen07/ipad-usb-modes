import Foundation
import CoreDevice
import UniversalHID

private extension HIDServiceID {
    @_silgen_name("$s10CoreDevice12HIDServiceIDV0aB9UtilitiesE13isTouchscreenSbvg")
    func isTouchscreen() -> Bool
}

private extension OrientationInfo {
    var imageOrientation: PreviewOrientation? {
        guard !currentDeviceOrientationLocked else { return nil }
        func direction(_ value: DeviceOrientation) -> PreviewOrientation? {
            switch value {
            case .portrait: return .portrait
            case .portraitUpsideDown: return .portraitUpsideDown
            case .landscapeLeft: return .landscapeLeft
            case .landscapeRight: return .landscapeRight
            default: return nil
            }
        }
        let last = direction(currentDeviceNonFlatOrientation)
        switch currentDeviceOrientation {
        case .faceUp, .faceDown: return last
        default:
            let current = direction(currentDeviceOrientation)
            return current == last ? current : nil
        }
    }
}

private enum InputFailure: Error { case unavailable, stale, malformed }

/// Xcode 27 single-finger digitizer. The lift preserves the same contact ID
/// and coordinates, clearing both touch and in-range.
private func report(_ point: CGPoint, pressed: Bool) throws -> HIDReport {
    var bytes = Data(repeating: 0, count: 58)
    bytes[0] = 9
    bytes[1] = 1
    bytes[2] = 1
    bytes[3] = pressed ? 0xc0 : 0
    func put(_ value: CGFloat, at offset: Int) {
        let word = UInt16((value * 65535).rounded())
        bytes[offset] = UInt8(truncatingIfNeeded: word)
        bytes[offset + 1] = UInt8(word >> 8)
    }
    put(point.x, at: 4)
    put(point.y, at: 6)
    let result = HIDReport(data: bytes)
    guard result.data == bytes else { throw InputFailure.unavailable }
    return result
}

@MainActor
private final class TouchSession {
    let device: RemoteDevice
    let service: any UniversalHIDService
    let screen: HIDServiceID
    let sensor: any OrientationControl
    private let usage: DeviceUsageAssertion
    private var keyboard: (any HIDKeyboard)?
    private var contact: (point: CGPoint, direction: PreviewOrientation)?
    private var timeout: Task<Void, Never>?
    private var lastCheck: TimeInterval = 0
    private var downAt: TimeInterval = 0
    private var lastReport: TimeInterval = 0
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    init(_ id: UUID) async throws {
        let manager = DeviceManager.shared
        for _ in 0..<50 {
            if manager.fullyInitialized && manager.devices[id] != nil { break }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        guard let match = manager.devices[id], match.deviceIdentifier == id else { throw InputFailure.unavailable }
        device = match
        // devicectl releases its own usage assertion when it exits. Keep only
        // the already available developer services alive for this input session.
        guard match.supports(CapabilityStaticMember<UniversalHIDServiceCapability>.universalHidService) else {
            throw InputFailure.unavailable
        }
        usage = try await match.acquireDeviceUsageAssertion(
            withReason: "USB Preview", options: UsageAssertionOptions(requiredPreparedness: .developerDiskImageServicesEnabled))
        sensor = try await match.getImplementation(for: CapabilityStaticMember<OrientationControlCapability>.orientationControl)
        service = try await match.getImplementation(for: CapabilityStaticMember<UniversalHIDServiceCapability>.universalHidService)
        let touchscreens = try await service.fetchConnectedServiceDescriptors().map(\.serviceID).filter { $0.isTouchscreen() }
        guard touchscreens.count == 1 else { throw InputFailure.unavailable }
        screen = touchscreens[0]
        try await checkLock()
    }

    private func checkLock() async throws {
        let lock = try await device.currentLockState
        guard lock.hasBeenUnlockedSinceBoot, !lock.isPasscodeRequired else { throw InputFailure.unavailable }
    }

    func release() throws {
        timeout?.cancel()
        timeout = nil
        if let previous = contact {
            try service.sendReport(report(previous.point, pressed: false), to: screen)
            service.sendBarrier()
            contact = nil
        }
    }

    private func key(_ usage: UInt16) async throws {
        guard contact == nil, (4...39).contains(usage) || usage == 44 else { return }
        if keyboard == nil {
            let cap = CapabilityStaticMember<HIDDeviceCapability>.keyboard
            guard device.supports(cap) else { throw InputFailure.unavailable }
            keyboard = try await device.getImplementation(for: cap)
        }
        guard let keyboard else { return }
        let code = HIDKeyboardUsageCode(rawValue: usage)
        try keyboard.send(key: code, state: .down)
        do { try keyboard.send(key: code, state: .up) }
        catch { try? keyboard.send(key: code, state: .up); throw error }
        keyboard.sendBarrier()
    }

    func apply(_ event: PreviewCommand) async throws {
        if event.action == .cancel { try release(); return }
        if event.action == .down || event.action == .key {
            try release()
            try await checkLock()
        } else if contact == nil { return }

        if event.action == .key {
            guard let usage = event.key, now - event.time < 0.65 else { throw InputFailure.stale }
            try await key(usage)
            return
        }
        var direction = contact?.direction
        if event.action != .move || now - lastCheck > 0.12 {
            direction = try await sensor.currentDeviceOrientation().imageOrientation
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
                try service.sendReport(report(position, pressed: true), to: screen)
                lastReport = now
            }
            if event.action == .up {
                try await waitUntil(max(downAt + 0.04, lastReport + 0.008))
                try release()
            }
            return
        }
        contact = (native, direction)
        try service.sendReport(report(native, pressed: true), to: screen)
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
            guard let first = try await lines.next(), let id = UUID(uuidString: first) else { return }
            let session = try await TouchSession(id)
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
