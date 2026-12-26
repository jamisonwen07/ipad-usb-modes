import SwiftUI
import AppKit

@MainActor
@objc(ODSettingsController)
final class DisplaySettingsController: NSWindowController {
    @objc(initWithSender:)
    init(sender: DisplaySender) {
        let panel = NSHostingController(rootView: DisplaySettings(sender: sender, options: sender.options))
        let window = NSWindow(contentViewController: panel)
        window.title = "iPad USB 模式切換設定"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) { nil }
}

extension StreamQuality {
    var chineseTitle: String {
        switch self {
        case .best: return "最佳畫質"
        case .balanced: return "平衡"
        case .fast: return "低延遲"
        }
    }
    var hint: String {
        switch self {
        case .best: return "保留較多畫面細節，適合閱讀文字。"
        case .balanced: return "降低傳輸解析度，兼顧清晰度與流暢度。"
        case .fast: return "優先縮短延遲，文字和圖像會稍微柔化。"
        }
    }
}

private extension DisplaySizeOutcome {
    var chineseTitle: String {
        let name: String
        switch choice {
        case .largerText: name = "較大文字"
        case .default: name = "預設"
        case .moreSpace: name = "更多空間"
        case .native: name = "原生大小"
        }
        return "\(name)（\(desktop.pointsWide) × \(desktop.pointsHigh)）"
    }
}

enum SettingsPage: String, CaseIterable {
    case display = "顯示器", quality = "畫質與效能", details = "連線資訊"
    case device = "裝置與 USB", automation = "自動化", shortcut = "快捷鍵", permissions = "系統權限", about = "關於"
    var icon: String {
        switch self {
        case .display: return "display.2"
        case .quality: return "slider.horizontal.3"
        case .details: return "waveform.path.ecg"
        case .device: return "cable.connector"
        case .automation: return "bolt"
        case .shortcut: return "keyboard"
        case .permissions: return "lock.shield"
        case .about: return "info.circle"
        }
    }
}

struct DisplaySettings: View {
    @ObservedObject var sender: DisplaySender
    @Environment(\.openURL) private var openURL
    @ObservedObject var options: DeviceOptions
    @State private var screens: [MacScreen] = []
    @State private var ipadBounds = CGRect.zero

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("iPad USB 模式切換").font(.headline)
                        Text("v" + appVersion).font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 12).padding(.top, 16)
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(SettingsPage.allCases, id: \.self) { section in
                        if section == .device || section == .permissions { Divider().padding(7) }
                        Button { options.page = section } label: {
                            HStack(spacing: 9) {
                                Image(systemName: section.icon).frame(width: 21)
                                    .foregroundStyle(section == options.page ? Color.white : Color.accentColor)
                                Text(section.rawValue).fontWeight(section == options.page ? .semibold : .regular)
                                Spacer()
                            }
                            .padding(.horizontal, 10).frame(height: 34)
                            .foregroundStyle(section == options.page ? Color.white : Color.primary)
                            .background(section == options.page ? Color.accentColor : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(section.rawValue)
                        .accessibilityAddTraits(section == options.page ? .isSelected : [])
                    }
                }.padding(10)
                Spacer()
            }.frame(width: 186).background(.regularMaterial)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: sender.needsAttention ? "exclamationmark.circle" :
                          sender.isStreaming ? "checkmark.circle.fill" : "info.circle")
                        .foregroundStyle(Color.accentColor).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(sender.phase == .idle ? sender.panelTitle : sender.statusTitle).font(.headline)
                        Text(sender.phase == .idle || sender.isWaiting ? sender.panelDetail : sender.statusDetail)
                            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        if sender.retryCount > 0 {
                            Text("已自動重試 \(sender.retryCount) 次").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 6)
                    if sender.phase == .permission {
                        Button("查看權限") { options.page = .permissions }
                    } else if sender.phase != .idle {
                        Button("重新連線") { sender.retry() }
                    }
                }.padding(.horizontal, 20).frame(minHeight: 72)
                Divider()
                switch options.page {
                case .display: displayPage
                case .quality: qualityPage
                case .details: StreamDetails(sender: sender)
                case .device: DeviceSettings(options: options)
                case .automation: AutomationSettings(options: options)
                case .shortcut: ShortcutSettings(shortcut: sender.shortcut)
                case .permissions: permissionPage
                case .about: aboutPage
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 750, height: 574)
        .onAppear { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            updateScreens()
        }
        .onChange(of: sender.phase) { _, _ in updateScreens() }
    }

    private func refresh() {
        sender.refreshPermissions()
        updateScreens()
    }

    private func updateScreens() {
        screens = sender.screens
        ipadBounds = sender.extendedDisplay.map { CGDisplayBounds($0.displayID) } ?? .zero
    }

    private var displayPage: some View {
        Form {
            Section("顯示方式") {
                Picker("桌面", selection: Binding(get: { sender.mode }, set: sender.selectMode)) {
                    Text("延伸螢幕").tag(CaptureMode.extend)
                    Text("鏡像輸出").tag(CaptureMode.mirror)
                }.pickerStyle(.segmented).disabled(!sender.canSelectMode)
                Picker("鏡像來源", selection: Binding(get: { sender.mirrorKey }, set: sender.selectSource)) {
                    Text("主要顯示器").tag("")
                    ForEach(screens) { Text($0.name).tag($0.key) }
                    if !sender.mirrorKey.isEmpty && !screens.contains(where: { $0.key == sender.mirrorKey }) {
                        Text("指定的顯示器已離線").tag(sender.mirrorKey)
                    }
                }
                if sender.isMirroring {
                    Text("iPad 會顯示所選螢幕的內容。請切回延伸螢幕調整桌面大小或使用觸控。")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else {
                    if sender.sizes.isEmpty {
                        LabeledContent("桌面大小", value: "連線後可調整")
                    } else {
                        Picker("桌面大小", selection: Binding(get: { sender.displaySize }, set: sender.selectSize)) {
                            ForEach(sender.sizes, id: \.choice) { Text($0.chineseTitle).tag($0.choice) }
                        }
                    }
                    LabeledContent("方向", value: "跟隨 iPad 旋轉")
                }
            }
            if !sender.isMirroring {
                Section("螢幕位置") {
                    PlacementSettings(sender: sender, screens: screens, size: ipadBounds)
                    LabeledContent("手動調整") {
                        Button("排列顯示器…") { openSettings("com.apple.Displays-Settings.extension") }
                    }
                }
            }
        }.formStyle(.grouped)
    }

    private var qualityPage: some View {
        Form {
            Section("USB 串流") {
                Picker("畫質", selection: Binding(get: { sender.quality }, set: sender.selectQuality)) {
                    ForEach(StreamQuality.allCases, id: \.self) { Text($0.chineseTitle).tag($0) }
                }.pickerStyle(.segmented)
                Text(sender.quality.hint).foregroundStyle(.secondary)
                LabeledContent("擷取比例", value: "\(Int(sender.quality.scale * 100))%")
                LabeledContent("預設目標位元率", value: "\(sender.quality.bitrate / 1_000_000) Mbps")
                Text("變更畫質會重新建立串流。實際解析度與編碼依裝置能力調整。")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }

    private var permissionPage: some View {
        Form {
            Section("系統權限") {
                permission("螢幕錄製", help: "傳送畫面到 iPad 時需要。", granted: sender.canCapture) {
                    if !CGRequestScreenCaptureAccess() { openPrivacy("ScreenCapture") }
                }
                permission("輔助使用", help: "選用。讓 iPad 觸控操作延伸桌面。", granted: sender.canTouch) {
                    if !InputInjector.ensureAccessibilityPermission() { openPrivacy("Accessibility") }
                }
            }
        }.formStyle(.grouped)
    }

    private var aboutPage: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 92, height: 92)
            Text("iPad USB 模式切換").font(.title.bold())
            Text("版本 " + appVersion + " · 內建 OpenDisplay 1.37.1").foregroundStyle(.secondary)
            Button("授權資訊…") {
                if let url = Bundle.main.url(forResource: "ThirdPartyNotices", withExtension: "txt") {
                    NSWorkspace.shared.open(url)
                }
            }.padding(.top, 10)
            Spacer()
        }.frame(maxWidth: .infinity)
    }

    private func permission(_ name: String, help: String, granted: Bool,
                            request: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                Text(help).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if granted {
                Label("已允許", systemImage: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
            } else {
                Button("允許…") {
                    request()
                    sender.refreshPermissions()
                }.accessibilityLabel("允許" + name)
            }
        }
    }

    private func openPrivacy(_ key: String) {
        openSettings("com.apple.preference.security?Privacy_" + key)
    }

    private func openSettings(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:" + pane) { openURL(url) }
    }
}
