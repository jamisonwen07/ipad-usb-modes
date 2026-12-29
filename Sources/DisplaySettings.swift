import SwiftUI
import AppKit

@MainActor
@objc(ODSettingsController)
final class DisplaySettingsController: NSWindowController {
    @objc(initWithSender:)
    init(sender: DisplaySender) {
        let panel = NSHostingController(rootView: DisplaySettings(sender: sender, options: sender.options))
        let window = NSWindow(contentViewController: panel)
        window.title = L("settings.title", L("app.name"))
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
    }

    @objc func refreshLanguage() { window?.title = L("settings.title", L("app.name")) }

    required init?(coder: NSCoder) { nil }
}

@MainActor
extension StreamQuality {
    var localizedTitle: String {
        switch self {
        case .best: return L("quality.best")
        case .balanced: return L("quality.balanced")
        case .fast: return L("quality.fast")
        }
    }
    var hint: String {
        switch self {
        case .best: return L("quality.bestHint")
        case .balanced: return L("quality.balancedHint")
        case .fast: return L("quality.fastHint")
        }
    }
}

@MainActor
private extension DisplaySizeOutcome {
    var localizedTitle: String {
        let name: String
        switch choice {
        case .largerText: name = L("size.large")
        case .default: name = L("size.default")
        case .moreSpace: name = L("size.space")
        case .native: name = L("size.native")
        }
        return "\(name) (\(desktop.pointsWide) × \(desktop.pointsHigh))"
    }
}

enum SettingsPage: String, CaseIterable {
    case general = "page.general"
    case display = "page.display", quality = "page.quality", details = "page.details"
    case device = "page.device", automation = "page.automation", shortcut = "page.shortcut", permissions = "page.permissions", about = "page.about"
    var icon: String {
        switch self {
        case .general: return "globe"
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
    @ObservedObject private var language = LanguageSettings.shared
    @ObservedObject var options: DeviceOptions
    @State private var screens: [MacScreen] = []
    @State private var ipadBounds = CGRect.zero

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("app.name")).font(.headline)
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
                                Text(L(section.rawValue)).fontWeight(section == options.page ? .semibold : .regular)
                                    .lineLimit(1).minimumScaleFactor(0.9)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10).frame(height: 34)
                            .foregroundStyle(section == options.page ? Color.white : Color.primary)
                            .background(section == options.page ? Color.accentColor : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L(section.rawValue))
                        .accessibilityAddTraits(section == options.page ? .isSelected : [])
                    }
                }.padding(10)
                Spacer()
            }.frame(width: 222).background(.regularMaterial)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: sender.needsAttention ? "exclamationmark.circle" :
                          sender.isStreaming ? "checkmark.circle.fill" : "info.circle")
                        .foregroundStyle(Color.accentColor).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(sender.phase == .idle ? sender.panel.title : sender.statusTitle).font(.headline)
                        Text(sender.phase == .idle || sender.isWaiting ? sender.panel.detail : sender.statusDetail)
                            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        if sender.retryCount > 0 {
                            Text(L("retry.count", String(sender.retryCount))).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 6)
                    if sender.phase == .permission {
                        Button(L("permissions.view")) { options.page = .permissions }
                    } else if sender.phase != .idle {
                        Button(L("action.retry")) { sender.retry() }
                    }
                }.padding(.horizontal, 20).frame(minHeight: 72)
                Divider()
                switch options.page {
                case .general: generalPage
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
        .frame(width: 824, height: 588)
        .environment(\.locale, Locale(identifier: language.current.rawValue))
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

    private var generalPage: some View {
        Form {
            Section {
                Picker(selection: Binding(get: { language.selection }, set: language.choose)) {
                    ForEach(AppLanguage.allCases, id: \.self) { choice in
                        Text(verbatim: choice.title).tag(choice)
                    }
                } label: {
                    Label(L("language.label"), systemImage: "globe")
                }
                // AppKit caches the popup's selected title, including the translated system option.
                .id(language.current)
                .accessibilityIdentifier("app-language")
                LabeledContent(L("language.current"), value: language.current.title)
            } footer: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(L("language.note"))
                    if language.selection == .system { Text(L("language.fallback")) }
                }
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }.formStyle(.grouped)
    }

    private var displayPage: some View {
        Form {
            Section(L("display.mode")) {
                Picker(L("display.desktop"), selection: Binding(get: { sender.mode }, set: sender.selectMode)) {
                    Text(L("mode.extend")).tag(CaptureMode.extend)
                    Text(L("mode.mirror")).tag(CaptureMode.mirror)
                }.pickerStyle(.segmented).disabled(!sender.canSelectMode)
                Picker(L("display.source"), selection: Binding(get: { sender.mirrorKey }, set: sender.selectSource)) {
                    Text(L("display.primary")).tag("")
                    ForEach(screens) { Text($0.name).tag($0.key) }
                    if !sender.mirrorKey.isEmpty && !screens.contains(where: { $0.key == sender.mirrorKey }) {
                        Text(L("display.offline")).tag(sender.mirrorKey)
                    }
                }
                if sender.isMirroring {
                    Text(L("display.mirrorHint"))
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else {
                    if sender.sizes.isEmpty {
                        LabeledContent(L("display.size"), value: L("display.afterConnect"))
                    } else {
                        Picker(L("display.size"), selection: Binding(get: { sender.displaySize }, set: sender.selectSize)) {
                            ForEach(sender.sizes, id: \.choice) { Text($0.localizedTitle).tag($0.choice) }
                        }
                    }
                    LabeledContent(L("display.orientation"), value: L("display.rotate"))
                }
            }
            if !sender.isMirroring {
                Section(L("display.placement")) {
                    PlacementSettings(sender: sender, screens: screens, size: ipadBounds)
                    LabeledContent(L("display.manual")) {
                        Button(L("display.arrange")) { openSettings("com.apple.Displays-Settings.extension") }
                    }
                }
            }
        }.formStyle(.grouped)
    }

    private var qualityPage: some View {
        Form {
            Section(L("quality.stream")) {
                Picker(L("quality.label"), selection: Binding(get: { sender.quality }, set: sender.selectQuality)) {
                    ForEach(StreamQuality.allCases, id: \.self) { Text($0.localizedTitle).tag($0) }
                }.pickerStyle(.segmented)
                Text(sender.quality.hint).foregroundStyle(.secondary)
                LabeledContent(L("quality.scale"), value: "\(Int(sender.quality.scale * 100))%")
                LabeledContent(L("quality.bitrate"), value: "\(sender.quality.bitrate / 1_000_000) Mbps")
                Text(L("quality.note"))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }

    private var permissionPage: some View {
        Form {
            Section(L("page.permissions")) {
                permission(L("permissions.record"), help: L("permissions.recordHint"), granted: sender.canCapture) {
                    if !CGRequestScreenCaptureAccess() { openPrivacy("ScreenCapture") }
                }
                permission(L("permissions.access"), help: L("permissions.accessHint"), granted: sender.canTouch) {
                    if !InputInjector.ensureAccessibilityPermission() { openPrivacy("Accessibility") }
                }
            }
        }.formStyle(.grouped)
    }

    private var aboutPage: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 92, height: 92)
            Text(L("app.name")).font(.title.bold())
            Text(L("about.version", appVersion)).foregroundStyle(.secondary)
            Button(L("about.licenses")) {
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
                Label(L("permissions.granted"), systemImage: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
            } else {
                Button(L("permissions.allow")) {
                    request()
                    sender.refreshPermissions()
                }.accessibilityLabel(L("permissions.allowNamed", name))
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
