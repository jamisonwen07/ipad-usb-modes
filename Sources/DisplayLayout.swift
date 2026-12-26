import AppKit

struct MacScreen: Identifiable, Equatable {
    let id: CGDirectDisplayID
    let key: String
    let name: String
    let bounds: CGRect

    @MainActor static func current(except excluded: CGDirectDisplayID?) -> [Self] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                  number.uint32Value != excluded, CGDisplayIsActive(number.uint32Value) != 0,
                  let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue() else { return nil }
            return Self(id: number.uint32Value, key: CFUUIDCreateString(nil, uuid) as String,
                        name: screen.localizedName, bounds: CGDisplayBounds(number.uint32Value))
        }
    }

    static func source(key: String, in screens: [Self], main: CGDirectDisplayID) -> Self? {
        screens.first { key.isEmpty ? $0.id == main : $0.key == key }
    }
}

enum Placement: String, CaseIterable {
    case left = "layout.left", right = "layout.right", above = "layout.above", below = "layout.below"

    @MainActor var title: String { L(rawValue) }

    /// Prefer centred edges. If blocked, try the nearest free segment on that edge.
    func target(size: CGSize, beside anchor: CGRect, screens: [CGRect]) -> CGPoint? {
        guard size.width > 0, size.height > 0, !anchor.isEmpty else { return nil }
        let vertical = self == .left || self == .right
        let length = vertical ? size.height : size.width
        let start = vertical ? anchor.minY : anchor.minX
        let end = vertical ? anchor.maxY : anchor.maxX
        let center = ((start + end - length) / 2).rounded(.down)
        var candidates = [center, start, end - length]
        for rect in screens {
            candidates.append(vertical ? rect.maxY : rect.maxX)
            candidates.append((vertical ? rect.minY : rect.minX) - length)
        }
        for cross in candidates.sorted(by: { abs($0 - center) < abs($1 - center) }) {
            guard cross < end, cross + length > start else { continue }
            let origin: CGPoint
            switch self {
            case .left: origin = CGPoint(x: anchor.minX - size.width, y: cross)
            case .right: origin = CGPoint(x: anchor.maxX, y: cross)
            case .above: origin = CGPoint(x: cross, y: anchor.minY - size.height)
            case .below: origin = CGPoint(x: cross, y: anchor.maxY)
            }
            if DisplayArrangement.fits(CGRect(origin: origin, size: size), among: screens) { return origin }
        }
        return nil
    }
}
