import AppKit
import OSLog

@objc enum ControlConnection: Int { case unknown, disconnected, connected }

/// Preserve an existing link through one missing lock-state sample. This
/// never grants permission to start or continue either video stream.
struct ControlGrace {
    private var until: TimeInterval?

    mutating func hold(wasReady: Bool, temporarilyUnknown: Bool, now: TimeInterval) -> Bool {
        guard temporarilyUnknown else { until = nil; return false }
        if wasReady && until == nil { until = now + 3 }
        return now < (until ?? now)
    }
}

/// Universal Control reports a list of peers, not a mapping to USB identifiers.
/// Never infer an individual device, or a live connection from the enable switch.
struct ControlEvidence {
    var state: ControlConnection = .unknown
    var time = Date.distantPast

    static func status(_ message: String) -> ControlConnection {
        let prefix = "Connected Devices IDS: ["
        guard message.hasPrefix(prefix), message.hasSuffix("]") else { return .unknown }
        let peers = message.dropFirst(prefix.count).dropLast()
        if peers.isEmpty { return .disconnected }
        guard peers.split(separator: ",", omittingEmptySubsequences: false).allSatisfy({
            $0.trimmingCharacters(in: .whitespaces).range(of: "^[A-Za-z0-9-]{4,64}$", options: .regularExpression) != nil
        }) else { return .unknown }
        return .connected
    }

    func recent(at now: Date, since: Date) -> ControlConnection {
        guard time >= since, time <= now, now.timeIntervalSince(time) < 1800 else { return .unknown }
        return state
    }

    static func read(pid: pid_t, since: Date, previous: Self) -> Self {
        do {
            let store = try OSLogStore.local()
            let filter = NSPredicate(format: "process == 'UniversalControl' AND subsystem == 'com.apple.universalcontrol' AND category == 'EVNT' AND eventMessage BEGINSWITH 'Connected Devices IDS:'")
            var result = previous
            for case let entry as OSLogEntryLog in try store.getEntries(at: store.position(date: since), matching: filter)
                where entry.processIdentifier == pid && entry.date >= since && entry.date >= result.time {
                result = Self(state: status(entry.composedMessage), time: entry.date)
            }
            return result
        } catch {
            return Self()
        }
    }
}

@MainActor
@objc(USBControlLink)
final class ControlLink: NSObject {
    @objc private(set) var state: ControlConnection = .unknown
    @objc var changed: (() -> Void)?
    private var evidence = ControlEvidence()
    private var lastRead: Date?
    private var earliest = Date.distantPast
    private var pid: pid_t?
    private var generation = 0
    private var reading = false
    private var guide: NSPanel?
    private let heading = NSTextField(wrappingLabelWithString: "")
    private let detail = NSTextField(wrappingLabelWithString: "")
    private var guidedSince: Date?
    private var completed = false
    private var grace = ControlGrace()
    @objc var guiding: Bool { guide?.isVisible == true }

    @objc func holdExistingLink(_ ready: Bool, temporarilyUnknown: Bool) -> Bool {
        grace.hold(wasReady: ready, temporarilyUnknown: temporarilyUnknown, now: ProcessInfo.processInfo.systemUptime)
    }

    @objc func reset() {
        generation += 1
        grace = ControlGrace()
        reading = false
        earliest = Date()
        lastRead = nil
        evidence = ControlEvidence()
        state = .unknown
        guide?.orderOut(nil)
        guidedSince = nil
    }

    // Called when showing the panel or during a short, user-initiated link check.
    // Reuse the USB timer and read only the delta. Never launch log stream or save IDs.
    @objc func refresh() {
        guard !reading else { return }
        if let start = guidedSince, Date().timeIntervalSince(start) >= 60 {
            guide?.orderOut(nil)
            guidedSince = nil
        }
        let agents = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.universalcontrol")
        guard agents.count == 1, let agent = agents.first, !agent.isTerminated else {
            if state != .unknown { state = .unknown; changed?() }
            lastRead = nil
            evidence = ControlEvidence()
            return
        }
        let currentPID = agent.processIdentifier
        if pid != currentPID {
            pid = currentPID
            lastRead = nil
            evidence = ControlEvidence()
        }
        let start = Date()
        let since = max(earliest, agent.launchDate ?? .distantPast, start.addingTimeInterval(-1800),
                        lastRead?.addingTimeInterval(-5) ?? .distantPast)
        let token = generation
        let previous = evidence
        reading = true
        Task {
            let value = await Task.detached(priority: .utility) {
                ControlEvidence.read(pid: currentPID, since: since, previous: previous)
            }.value
            guard token == generation else { return }
            reading = false
            evidence = value
            lastRead = start
            let next: ControlConnection = agent.isTerminated ? .unknown :
                value.recent(at: Date(), since: max(earliest, agent.launchDate ?? .distantPast))
            if guiding, let began = guidedSince, next == .connected, value.time >= began, !completed {
                completed = true
                refreshLanguage()
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [self] in
                    if self.guidedSince == began { guide?.orderOut(nil) }
                }
            }
            if state != next { state = next; changed?() }
        }
    }

    @objc func guideRelink() {
        if guide == nil {
            let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 330, height: 104),
                                styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false
            panel.hidesOnDeactivate = false
            panel.level = .floating
            heading.font = .systemFont(ofSize: 14, weight: .semibold)
            detail.font = .systemFont(ofSize: 13)
            detail.textColor = .secondaryLabelColor
            let stack = NSStackView(views: [heading, detail])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 6
            stack.translatesAutoresizingMaskIntoConstraints = false
            let content = panel.contentView!
            content.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
                stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
                stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 14),
                heading.widthAnchor.constraint(equalTo: stack.widthAnchor),
                detail.widthAnchor.constraint(equalTo: stack.widthAnchor)
            ])
            guide = panel
        }
        guidedSince = Date()
        completed = false
        refreshLanguage()
        if let frame = NSScreen.main?.visibleFrame {
            guide?.setFrameTopLeftPoint(NSPoint(x: frame.minX + 20, y: frame.maxY - 20))
        }
        guide?.orderFrontRegardless()
        refresh()
    }

    @objc func refreshLanguage() {
        guide?.title = L("mode.control")
        heading.stringValue = completed ? L("control.linked") : L("control.open")
        detail.stringValue = completed ? L("control.verify") : L("control.choose")
    }
}
