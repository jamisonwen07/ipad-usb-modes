import SwiftUI

struct PlacementSettings: View {
    @ObservedObject var sender: DisplaySender
    let screens: [MacScreen]
    let size: CGRect
    @State private var anchorKey = ""
    @State private var result = ""
    @State private var previous: CGRect?

    var body: some View {
        let anchor = screens.first { $0.key == anchorKey } ??
            screens.first { $0.id == CGMainDisplayID() } ?? screens.first
        if let anchor, !size.isEmpty, sender.isStreaming {
            VStack(spacing: 12) {
                DisplayMap(screens: screens, ipad: size, anchorID: anchor.id)
                    .frame(height: 96).padding(.vertical, 4)
                Picker(L("layout.anchor"), selection: Binding(get: { anchor.key }, set: { anchorKey = $0; result = "" })) {
                    ForEach(screens) { Text($0.name).tag($0.key) }
                }
                LabeledContent(L("layout.move")) {
                    HStack(spacing: 6) {
                        ForEach(Placement.allCases, id: \.self) { side in
                            let available = side.target(size: size.size, beside: anchor.bounds,
                                                        screens: screens.map(\.bounds)) != nil
                            Button(side.title) {
                                if let display = sender.extendedDisplay {
                                    let before = CGDisplayBounds(display.displayID)
                                    result = sender.place(beside: anchor.key, on: side)
                                    if before != CGDisplayBounds(display.displayID) { previous = before }
                                }
                            }
                                .disabled(!available)
                                .help(available ? L("layout.moveHint", anchor.name, side.title) : L("layout.occupied"))
                        }
                    }
                }
                if !result.isEmpty || previous != nil {
                    HStack {
                        Text(result).font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        if let old = previous {
                            Button(L("layout.undo")) {
                                guard let display = sender.extendedDisplay,
                                      CGDisplayBounds(display.displayID).size == old.size,
                                      DisplayArrangement.fits(old, among: sender.screens.map(\.bounds)),
                                      display.place(at: old.origin) else {
                                    result = L("layout.undoError")
                                    return
                                }
                                previous = nil
                                result = L("layout.restored")
                            }
                        }
                    }
                }
            }
        } else {
            Text(L("layout.hint"))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct DisplayMap: View {
    let screens: [MacScreen]
    let ipad: CGRect
    let anchorID: CGDirectDisplayID

    var body: some View {
        GeometryReader { geo in
            let all = screens.reduce(ipad) { $0.union($1.bounds) }
            let scale = min(geo.size.width / max(all.width, 1), geo.size.height / max(all.height, 1))
            let transform = CGAffineTransform(a: scale, b: 0, c: 0, d: scale,
                tx: geo.size.width / 2 - all.midX * scale, ty: geo.size.height / 2 - all.midY * scale)
            ZStack {
                ForEach(screens) { screen in
                    tile(screen.name, screen.bounds.applying(transform), screen.id == anchorID ? .indigo : .gray)
                }
                tile("iPad", ipad.applying(transform), .blue)
            }
        }.accessibilityElement(children: .ignore).accessibilityLabel(L("layout.map"))
    }

    private func tile(_ text: String, _ rect: CGRect, _ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 6).fill(color.gradient)
            .overlay { Text(text).font(.caption.bold()).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.65).padding(.horizontal, 4) }
            .frame(width: max(rect.width - 3, 1), height: max(rect.height - 3, 1))
            .position(x: rect.midX, y: rect.midY)
    }
}
