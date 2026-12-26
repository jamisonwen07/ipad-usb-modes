import Foundation

/// The transport counts cumulative successful sends, not frames decoded by iPad.
struct StreamMetrics {
    private(set) var started: TimeInterval?
    private(set) var reconnects = 0
    private var sample: (time: TimeInterval, frames: Int)?
    private var rate: (fps: Double, mbps: Double)?

    mutating func connected(at now: TimeInterval) {
        if started == nil { started = now }
    }

    mutating func interrupted() {
        if started != nil { reconnects += 1 }
        sample = nil
        rate = nil
    }

    mutating func record(total: Int, mbps: Double, at now: TimeInterval) {
        defer { sample = (now, total) }
        guard let previous = sample, total >= previous.frames, now > previous.time else {
            rate = nil
            return
        }
        rate = (Double(total - previous.frames) / (now - previous.time), mbps)
    }

    func rates(at now: TimeInterval) -> (fps: Double, mbps: Double)? {
        guard let sample, now - sample.time < 3 else { return nil }
        return rate
    }

    func duration(at now: TimeInterval) -> String {
        guard let started else { return "—" }
        let seconds = Int(max(0, now - started))
        return String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }
}
