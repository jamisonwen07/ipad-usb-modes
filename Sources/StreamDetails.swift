import SwiftUI

struct StreamDetails: View {
    @ObservedObject var sender: DisplaySender
    @State private var copied = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let fields = rows(at: ProcessInfo.processInfo.systemUptime)
            Form {
                Section("本次連線") {
                    ForEach(fields.indices, id: \.self) { i in
                        LabeledContent(fields[i].0) {
                            Text(fields[i].1).monospacedDigit().textSelection(.enabled)
                        }
                    }
                }
                Section {
                    Text("FPS 是 Mac 每秒送出的影格數。畫面靜止時會降低，暫無樣本時顯示「—」。")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button {
                            let report = ["iPad USB 模式切換 " + appVersion, "OpenDisplay 1.37.1"] +
                                fields.map { $0.0 + "  " + $0.1 }
                            NSPasteboard.general.clearContents()
                            copied = NSPasteboard.general.setString(report.joined(separator: "\n"), forType: .string)
                        } label: { Label("複製診斷資訊", systemImage: "doc.on.doc") }
                        if copied { Text("已複製").foregroundStyle(.secondary) }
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
        var rows = [("狀態", sender.phase == .idle ? sender.panelTitle : sender.statusTitle),
                    ("連線方式", c == nil ? "—" : "USB · iPad")]
        if let id = sender.extendedDisplay?.displayID {
            let size = CGDisplayBounds(id).size
            rows.append(("桌面大小", "\(Int(size.width)) × \(Int(size.height)) 點"))
        }
        rows += [
            ("傳輸解析度", c.map { "\($0.encodedSize.width) × \($0.encodedSize.height)" } ?? "—"),
            ("影像編碼", c.map { $0.codec == "hevc" ? "HEVC" : "H.264" } ?? "—"),
            ("串流上限", c.map { "\($0.framesPerSecond) FPS" } ?? "—"),
            ("實際送出影格率", rates.map { String(format: "%.1f FPS", $0.fps) } ?? "—"),
            ("實際傳輸量", rates.map { String(format: "%.2f Mbps", $0.mbps) } ?? "—"),
            ("連線時間", sender.metrics.duration(at: now)),
            ("串流重連次數", String(sender.metrics.reconnects))
        ]
        return rows
    }
}

var appVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.3.0"
}
