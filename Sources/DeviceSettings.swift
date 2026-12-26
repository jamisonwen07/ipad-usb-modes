import SwiftUI

/// The controller owns the verified USB target and Xcode checks. Publish its
/// accepted values only, so cancelling a test never flips an option in the UI.
@MainActor
@objc(USBDeviceOptions)
final class DeviceOptions: NSObject, ObservableObject {
    @Published var page = SettingsPage.display
    @objc func showDisplays() { page = .display }
    @objc func showConnection() { page = .details }
    @objc func showPermissions() { page = .permissions }
    @objc func showDevice() { page = .device }
    @Published private(set) var registered = false
    @Published private(set) var canEnroll = false
    @Published private(set) var canConfigure = false
    @Published private(set) var wakeEnabled = false
    @Published private(set) var wakeStatus = "已關閉"
    @Published private(set) var autoOpen = false
    @Published private(set) var reminders = true
    @objc var enroll: (() -> Void)?
    @objc var configureWake: (() -> Void)?
    @objc var changeAutoOpen: ((Bool) -> Void)?
    @objc var changeReminders: ((Bool) -> Void)?

    @objc func update(registered: Bool, canEnroll: Bool, wake: Bool, status: String,
                      autoOpen: Bool, reminders: Bool) {
        if self.registered != registered { self.registered = registered }
        if self.canEnroll != canEnroll { self.canEnroll = canEnroll }
        let enabled = registered && canEnroll
        if canConfigure != enabled { canConfigure = enabled }
        if wakeEnabled != wake { wakeEnabled = wake }
        if wakeStatus != status { wakeStatus = status }
        if self.autoOpen != autoOpen { self.autoOpen = autoOpen }
        if self.reminders != reminders { self.reminders = reminders }
    }
}

struct DeviceSettings: View {
    @ObservedObject var options: DeviceOptions

    var body: some View {
        Form {
            Section("已信任的裝置") {
                LabeledContent(options.registered ? "已登錄 iPad" : "尚未登錄 iPad") {
                    Button("登錄 iPad…") { options.enroll?() }.disabled(!options.canEnroll)
                }
                Text("要登錄或更換裝置，請只接上一台已信任這部 Mac 的 iPad，並先解鎖。")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("USB 自動亮屏") {
                LabeledContent(options.wakeStatus) {
                    Button(options.wakeEnabled ? "關閉" : "測試並啟用…") { options.configureWake?() }
                        .accessibilityLabel(options.wakeEnabled ? "關閉 USB 自動亮屏" : "測試並啟用 USB 自動亮屏")
                        .disabled(!options.canConfigure)
                }
                Text("切換模式時，若 iPad 已鎖定，會短暫中斷這個 USB 埠的供電來喚醒螢幕。亮屏後仍需自行解鎖。")
                Text("需要 uhubctl 和支援單埠斷電的集線器。請避開備份、同步與更新期間，換埠後需重新測試。")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }
}
