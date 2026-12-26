import SwiftUI
import ServiceManagement

struct AutomationSettings: View {
    @ObservedObject var options: DeviceOptions
    @StateObject private var login = LoginSetting()
    @AppStorage("USBPlugAction") private var plug = PlugAction.last
    @AppStorage("ODRetryLimit") private var limit = 0
    @AppStorage("ODRetryInterval") private var interval = 5
    @AppStorage("ODFallback") private var fallback = false

    var body: some View {
        Form {
            Section(L("login.startup")) {
                Toggle(L("login.toggle"), isOn: Binding(
                    get: { login.status == .enabled || login.status == .requiresApproval }, set: login.set))
                if login.status == .requiresApproval || !login.error.isEmpty {
                    Text(login.error.isEmpty ? L("login.approve") : login.error)
                        .font(.callout).foregroundStyle(.secondary)
                    Button(L("login.open")) { SMAppService.openSystemSettingsLoginItems() }
                }
                Picker(L("plug.label"), selection: $plug) {
                    ForEach(PlugAction.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text(plug == .manual ? L("plug.wait") :
                     L("plug.note"))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Section(L("automation.extend")) {
                Toggle(L("automation.open"), isOn: Binding(
                    get: { options.autoOpen }, set: { options.changeAutoOpen?($0) }))
                    .disabled(!options.canConfigure)
                Text(L("automation.requirements"))
                    .font(.callout).foregroundStyle(.secondary)
                Toggle(L("automation.remind"), isOn: Binding(
                    get: { options.reminders }, set: { options.changeReminders?($0) }))
            }
            Section(L("retry.failure")) {
                Picker(L("retry.limit"), selection: $limit) {
                    Text(L("action.off")).tag(0)
                    ForEach(1...5, id: \.self) { Text(L("retry.times", String($0))).tag($0) }
                }
                if limit > 0 {
                    Picker(L("retry.interval"), selection: $interval) {
                        ForEach([3, 5, 10, 15, 30], id: \.self) { Text(L("retry.seconds", String($0))).tag($0) }
                    }
                    Toggle(L("retry.fallback"), isOn: $fallback)
                }
                Text(L("retry.note"))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .onAppear { login.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login.refresh()
        }
    }
}

struct ShortcutSettings: View {
    @ObservedObject var shortcut: ModeShortcut
    var body: some View {
        Form {
            Section(L("shortcut.global")) {
                Picker(L("shortcut.toggle"), selection: Binding(get: { shortcut.key }, set: shortcut.choose)) {
                    ForEach(ShortcutKey.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                if !shortcut.error.isEmpty { Text(shortcut.error).foregroundStyle(.red) }
                Text(L("shortcut.note"))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }.formStyle(.grouped)
    }
}
