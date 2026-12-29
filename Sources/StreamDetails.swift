import SwiftUI

/// The settings view and copied diagnostics share a snapshot of the same session.
@MainActor
struct ConnectionReport {
    let section: String
    let rows: [(String, String)]
    let note: String?

    init(sender: DisplaySender, at now: TimeInterval) {
        let panel = sender.panel
        let device = (L("stream.device"), panel.device)
        if let control = panel.control {
            let keyboard: String
            switch control.link {
            case .connected: keyboard = L("stream.linked")
            case .disconnected: keyboard = L("stream.unlinked")
            case .unknown: keyboard = L("stream.unknown")
            }
            section = L("mode.control")
            rows = [(L("stream.keyboard"), keyboard), device,
                    (L("stream.preview"), control.preview), (L("stream.agent"), control.agent)]
            note = L("stream.controlNote")
            return
        }

        section = L("stream.session")
        var fields = [(L("stream.status"), sender.phase == .idle ? panel.title : sender.statusTitle)]
        if sender.isStreaming, let config = sender.configuration {
            fields.append((L("stream.transport"), sender.wireless ? "Wi-Fi · iPad" : "USB · iPad"))
            if let id = sender.extendedDisplay?.displayID {
                let size = CGDisplayBounds(id).size
                fields.append((L("display.size"), L("stream.size", String(Int(size.width)), String(Int(size.height)))))
            }
            let rates = sender.metrics.rates(at: now)
            fields += [
                (L("stream.resolution"), "\(config.encodedSize.width) × \(config.encodedSize.height)"),
                (L("stream.codec"), config.codec == VideoStreamConfiguration.hevcCodec ? "HEVC" : "H.264"),
                (L("stream.limit"), "\(config.framesPerSecond) FPS"),
                (L("stream.fps"), rates.map { String(format: "%.1f FPS", $0.fps) } ?? "—"),
                (L("stream.rate"), rates.map { String(format: "%.2f Mbps", $0.mbps) } ?? "—")
            ]
            note = L("stream.note")
        } else {
            fields.append(device)
            note = nil
        }
        if sender.metrics.started != nil {
            fields.append((L("stream.duration"), sender.metrics.duration(at: now)))
            fields.append((L("stream.reconnects"), String(sender.metrics.reconnects)))
        }
        rows = fields
    }

    var diagnostics: String {
        let header = [L("app.name") + " " + appVersion, "OpenDisplay 1.37.1", section]
        return (header + rows.map { $0.0 + "  " + $0.1 }).joined(separator: "\n")
    }
}

struct StreamDetails: View {
    @ObservedObject var sender: DisplaySender
    @State private var copied = false

    var body: some View {
        Group {
            if sender.metrics.started != nil {
                TimelineView(.periodic(from: .now, by: 1)) { _ in reportForm }
            } else {
                reportForm
            }
        }
        .onChange(of: copied) { _, value in
            if value { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false } }
        }
    }

    private var reportForm: some View {
        let report = ConnectionReport(sender: sender, at: ProcessInfo.processInfo.systemUptime)
        return Form {
            Section(report.section) {
                ForEach(report.rows, id: \.0) { label, value in
                    LabeledContent(label) {
                        Text(value).monospacedDigit().textSelection(.enabled)
                            .multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Section {
                if let note = report.note {
                    Text(note).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Button {
                        NSPasteboard.general.clearContents()
                        copied = NSPasteboard.general.setString(report.diagnostics, forType: .string)
                    } label: { Label(L("stream.copy"), systemImage: "doc.on.doc") }
                    if copied { Text(L("stream.copied")).foregroundStyle(.secondary) }
                }
            }
        }.formStyle(.grouped)
    }
}

var appVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.7.0"
}
