import SwiftUI

struct StreamDetails: View {
    @ObservedObject var sender: DisplaySender
    @State private var copied = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let fields = rows(at: ProcessInfo.processInfo.systemUptime)
            Form {
                Section(L("stream.session")) {
                    ForEach(fields.indices, id: \.self) { i in
                        LabeledContent(fields[i].0) {
                            Text(fields[i].1).monospacedDigit().textSelection(.enabled)
                        }
                    }
                }
                Section {
                    Text(L("stream.note"))
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button {
                            let report = [L("app.name") + " " + appVersion, "OpenDisplay 1.37.1"] +
                                fields.map { $0.0 + "  " + $0.1 }
                            NSPasteboard.general.clearContents()
                            copied = NSPasteboard.general.setString(report.joined(separator: "\n"), forType: .string)
                        } label: { Label(L("stream.copy"), systemImage: "doc.on.doc") }
                        if copied { Text(L("stream.copied")).foregroundStyle(.secondary) }
                    }
                }
            }.formStyle(.grouped)
        }
        .onChange(of: copied) { _, value in
            if value { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false } }
        }
    }

    private func rows(at now: TimeInterval) -> [(String, String)] {
        let c = sender.isStreaming ? sender.configuration : nil
        let rates = sender.isStreaming ? sender.metrics.rates(at: now) : nil
        var rows = [(L("stream.status"), sender.phase == .idle ? sender.panelTitle : sender.statusTitle),
                    (L("stream.transport"), c == nil ? "—" : "USB · iPad")]
        if let id = sender.extendedDisplay?.displayID {
            let size = CGDisplayBounds(id).size
            rows.append((L("display.size"), L("stream.size", String(Int(size.width)), String(Int(size.height)))))
        }
        rows += [
            (L("stream.resolution"), c.map { "\($0.encodedSize.width) × \($0.encodedSize.height)" } ?? "—"),
            (L("stream.codec"), c.map { $0.codec == "hevc" ? "HEVC" : "H.264" } ?? "—"),
            (L("stream.limit"), c.map { "\($0.framesPerSecond) FPS" } ?? "—"),
            (L("stream.fps"), rates.map { String(format: "%.1f FPS", $0.fps) } ?? "—"),
            (L("stream.rate"), rates.map { String(format: "%.2f Mbps", $0.mbps) } ?? "—"),
            (L("stream.duration"), sender.metrics.duration(at: now)),
            (L("stream.reconnects"), String(sender.metrics.reconnects))
        ]
        return rows
    }
}

var appVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4.0"
}
