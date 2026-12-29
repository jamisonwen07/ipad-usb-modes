import Foundation

enum PlugAction: String, CaseIterable {
    case last, display, control, manual
    @MainActor var title: String {
        switch self {
        case .last: return L("plug.last")
        case .display: return L("mode.extend")
        case .control: return L("mode.control")
        case .manual: return L("plug.manual")
        }
    }
}

/// The routine two-second device probe is also run for lock changes and UI updates.
/// A handoff keeps the same attachment and manual mode. Never power-cycle a port here.
struct Attachment {
    private var present = false
    private(set) var deferred = false

    mutating func manualSelection() {
        deferred = false
    }

    mutating func update(connected: Bool, action: PlugAction) -> PlugAction? {
        guard connected != present else { return nil }
        present = connected
        deferred = connected && action == .manual
        return connected ? action : nil
    }
}

@objc enum RecoveryAction: Int { case none, retry, control, stopped }

struct RecoveryPlan {
    private(set) var attempts = 0
    private var pendingSince: TimeInterval?
    private var failureSince: TimeInterval?
    private(set) var exhausted = false

    mutating func step(phase: DisplaySender.Phase, now: TimeInterval,
                       limit: Int, interval: Int, fallback: Bool) -> RecoveryAction {
        guard limit > 0, [.waiting, .preparing, .recovering, .reconnecting, .failed].contains(phase) else {
            self = Self()
            return .none
        }
        if exhausted { return .stopped }
        if pendingSince == nil { pendingSince = now }
        // Leave transient reconnects and capture recovery to the transport first.
        guard phase == .failed || now - (pendingSince ?? now) >= 35 else { return .none }
        guard attempts < min(limit, 5) else {
            exhausted = true
            return fallback ? .control : .stopped
        }
        if failureSince == nil { failureSince = now }
        guard now - (failureSince ?? now) >= Double(max(2, min(interval, 30))) else { return .none }
        attempts += 1
        pendingSince = nil
        failureSince = nil
        return .retry
    }
}

@MainActor
@objc(ODAutomation)
final class Automation: NSObject {
    private var attachment = Attachment()
    private var recovery = RecoveryPlan()
    @objc var deferred: Bool { attachment.deferred }

    @objc func observeUSB(_ connected: Bool) -> String? {
        let value = UserDefaults.standard.string(forKey: "USBPlugAction") ?? ""
        let action = attachment.update(connected: connected, action: PlugAction(rawValue: value) ?? .last)
        if !connected || action != nil { resetRecovery() }
        return action?.rawValue
    }

    @objc func manualSelection() {
        attachment.manualSelection()
        resetRecovery()
    }

    @objc func resetRecovery() { recovery = RecoveryPlan() }

    @objc func evaluate(_ sender: DisplaySender) -> RecoveryAction {
        let defaults = UserDefaults.standard
        let action = recovery.step(phase: sender.sourceMissing ? .paused : sender.phase,
            now: ProcessInfo.processInfo.systemUptime,
            limit: defaults.integer(forKey: "ODRetryLimit"),
            interval: defaults.object(forKey: "ODRetryInterval") as? Int ?? 5,
            fallback: defaults.bool(forKey: "ODFallback"))
        sender.setRetryCount(recovery.attempts)
        return action
    }
}
