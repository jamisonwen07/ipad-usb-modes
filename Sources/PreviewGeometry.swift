import CoreGraphics
import Foundation

/// Displayed points use the top-left origin of the upright USB image. Native
/// touch coordinates use the device's native portrait display, irrespective of rotation.
enum PreviewOrientation: String, CaseIterable, Codable {
    case portrait, portraitUpsideDown, landscapeLeft, landscapeRight

    // SpringBoard reports interface orientation. The existing landscape
    // geometry is named for physical device orientation (the opposite side).
    init?(interfaceValue: Int32) {
        switch interfaceValue {
        case 1: self = .portrait
        case 2: self = .portraitUpsideDown
        case 3: self = .landscapeLeft
        case 4: self = .landscapeRight
        default: return nil
        }
    }

    var landscape: Bool { self == .landscapeLeft || self == .landscapeRight }

    func native(_ p: CGPoint, landscape imageIsLandscape: Bool) -> CGPoint? {
        guard landscape == imageIsLandscape, (0...1).contains(p.x), (0...1).contains(p.y) else { return nil }
        switch self {
        case .portrait: return p
        case .portraitUpsideDown: return CGPoint(x: 1 - p.x, y: 1 - p.y)
        case .landscapeLeft: return CGPoint(x: 1 - p.y, y: p.x) // Home button at right
        case .landscapeRight: return CGPoint(x: p.y, y: 1 - p.x)
        }
    }

    /// AppKit view coordinates are in points with a bottom-left origin. Use the
    /// aspect-fitted image rect so neither the title bar nor black bars receive taps.
    static func imagePoint(_ point: CGPoint, in bounds: CGRect, frame: CGSize) -> CGPoint? {
        guard bounds.width > 0, bounds.height > 0, frame.width > 0, frame.height > 0 else { return nil }
        let scale = min(bounds.width / frame.width, bounds.height / frame.height)
        let x = 0.5 + (point.x - bounds.midX) / (frame.width * scale)
        let y = 0.5 - (point.y - bounds.midY) / (frame.height * scale)
        guard (0...1).contains(x), (0...1).contains(y) else { return nil }
        return CGPoint(x: x, y: y)
    }

    // AppKit's constrainFrameRect permits partly offscreen windows. Keep
    // both the full touch surface and title bar visible after a rotation.
    static func visibleFrame(_ frame: CGRect, in screen: CGRect) -> CGRect {
        var adjusted = frame
        adjusted.origin.x = max(screen.minX, min(frame.minX, screen.maxX - frame.width))
        adjusted.origin.y = max(screen.minY, min(frame.minY, screen.maxY - frame.height))
        return adjusted
    }
}

struct PreviewCommand: Codable {
    enum Action: String, Codable { case down, move, up, cancel, key, home }
    let action: Action
    var point: CGPoint? = nil
    var landscape = false
    var key: UInt16? = nil
    var receipt: UUID? = nil
    var time = ProcessInfo.processInfo.systemUptime

    // AppKit can coalesce fast drags into a single mouse-up. Send the
    // missing positions with contact still down, including the endpoint.
    static func dragPath(from start: CGPoint, to end: CGPoint) -> [CGPoint] {
        let dx = end.x - start.x, dy = end.y - start.y
        let distance = max(abs(dx), abs(dy))
        guard distance > 0, distance <= 1 else { return [] }
        let count = Int(ceil(distance * 16))
        return (1...count).map { step in
            if step == count { return end }
            let fraction = CGFloat(step) / CGFloat(count)
            return CGPoint(x: start.x + dx * fraction, y: start.y + dy * fraction)
        }
    }

    static func usage(for text: String) -> UInt16? {
        guard text.utf8.count == 1, let ch = text.utf8.first else { return nil }
        switch ch {
        case 97...122: return UInt16(ch - 97) + 4
        case 49...57: return UInt16(ch - 49) + 30
        case 48: return 39
        case 32: return 44
        default: return nil
        }
    }
}
