import Foundation

/// USB identities and AVFoundation device IDs use different namespaces.
/// Never choose by array position or fall back to a camera.
struct PreviewSource: Equatable {
    let id: String
    let name: String

    static func match(_ candidates: [Self], enrolledName: String?) -> Self? {
        guard let name = enrolledName, !name.isEmpty, candidates.count == 1,
              let source = candidates.first, !source.id.isEmpty, source.name == name else { return nil }
        return source
    }
}

/// A slow first frame may need a fresh session. Never retry a changed source,
/// or silently restart an already visible preview after a stall.
struct PreviewStartup {
    enum Action { case wait, retry, stop }
    private(set) var retried = false

    mutating func evaluate(elapsed: TimeInterval, receivedFrame: Bool, matches: Bool) -> Action {
        guard matches else { return .stop }
        if receivedFrame { return elapsed > 10 ? .stop : .wait }
        if retried { return elapsed >= 18 ? .stop : .wait }
        guard elapsed >= 12 else { return .wait }
        retried = true
        return .retry
    }
}
