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
            Section("啟動") {
                Toggle("登入 Mac 時自動啟動", isOn: Binding(
                    get: { login.status == .enabled || login.status == .requiresApproval }, set: login.set))
                if login.status == .requiresApproval || !login.error.isEmpty {
                    Text(login.error.isEmpty ? "請在系統設定允許登入時開啟。" : login.error)
                        .font(.callout).foregroundStyle(.secondary)
                    Button("開啟登入項目…") { SMAppService.openSystemSettingsLoginItems() }
                }
                Picker("接上已登錄的 iPad 時", selection: $plug) {
                    ForEach(PlugAction.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text(plug == .manual ? "下次接上或啟動時，會等你從選單列選擇模式。" :
                     "下次接上或啟動時生效。iPad 解鎖後才會連線，手動切換優先。")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Section("切換至延伸螢幕") {
                Toggle("自動開啟 iPad 上的 OpenDisplay", isOn: Binding(
                    get: { options.autoOpen }, set: { options.changeAutoOpen?($0) }))
                    .disabled(!options.canConfigure)
                Text("需要完整的 Xcode，以及已透過 USB 配對並啟用開發者模式的 iPad。")
                    .font(.callout).foregroundStyle(.secondary)
                Toggle("切換延伸螢幕時顯示提示", isOn: Binding(
                    get: { options.reminders }, set: { options.changeReminders?($0) }))
            }
            Section("延伸螢幕連線失敗時") {
                Picker("自動重試", selection: $limit) {
                    Text("關閉").tag(0)
                    ForEach(1...5, id: \.self) { Text("\($0) 次").tag($0) }
                }
                if limit > 0 {
                    Picker("重試間隔", selection: $interval) {
                        ForEach([3, 5, 10, 15, 30], id: \.self) { Text("\($0) 秒").tag($0) }
                    }
                    Toggle("重試用盡後切回通用控制", isOn: $fallback)
                }
                Text("先讓 OpenDisplay 自行恢復。連線失敗或等候超過 35 秒才開始計時。鎖定、缺少權限或手動停止分享時不重試。")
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
            Section("全域快捷鍵") {
                Picker("切換延伸螢幕與通用控制", selection: Binding(get: { shortcut.key }, set: shortcut.choose)) {
                    ForEach(ShortcutKey.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                if !shortcut.error.isEmpty { Text(shortcut.error).foregroundStyle(.red) }
                Text("在任何 App 按下 Control、Option、Command 和所選字母，就能切換模式。僅註冊選定的組合鍵，不需要輸入監控權限。")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }.formStyle(.grouped)
    }
}
