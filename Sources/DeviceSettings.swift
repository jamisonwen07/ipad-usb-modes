import SwiftUI

/// The controller owns the verified USB target and USB checks. Publish its
/// accepted values only, so cancelling a test never flips an option in the UI.
@MainActor
@objc(USBDeviceOptions)
final class DeviceOptions: NSObject, ObservableObject {
    @objc weak var preview: USBPreview?
    @Published var page = SettingsPage.display
    @objc func showGeneral() { page = .general }
    @objc func showDisplays() { page = .display }
    @objc func showConnection() { page = .details }
    @objc func showPermissions() { page = .permissions }
    @objc func showDevice() { page = .device }
    @Published private(set) var registered = false
    @Published private(set) var canEnroll = false
    @Published private(set) var canConfigure = false
    @Published private(set) var wakeEnabled = false
    @Published private(set) var wakeStatus = L("wake.off")
    @Published private(set) var autoOpen = false
    @Published private(set) var reminders = true
    @Published private(set) var wirelessAllowed = false
    @Published private(set) var savingWireless = false
    @objc var changeWireless: ((Bool) -> Void)?
    @objc func updateWireless(_ allowed: Bool, saving: Bool) {
        if wirelessAllowed != allowed { wirelessAllowed = allowed }
        if savingWireless != saving { savingWireless = saving }
    }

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

private struct USBPreviewPicker: View {
    @ObservedObject var preview: USBPreview

    var body: some View {
        Section {
            LabeledContent(L("preview.usbMode")) {
                Picker(L("preview.usbMode"), selection: Binding(
                    get: { preview.usbMode }, set: { preview.selectUSBMode($0) })) {
                    ForEach(USBPreviewMode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel(L("preview.usbMode"))
                .accessibilityHint(L("preview.usbNote"))
            }
            Text(L("preview.usbNote"))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct DeviceSettings: View {
    @ObservedObject var options: DeviceOptions

    var body: some View {
        Form {
            Section(L("device.trusted")) {
                LabeledContent(options.registered ? L("device.registered") : L("device.unregistered")) {
                    Button(L("action.enroll")) { options.enroll?() }.disabled(!options.canEnroll)
                }
                Text(L("device.hint"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            if let preview = options.preview { USBPreviewPicker(preview: preview) }
            Section {
                Toggle(L("wifi.toggle"), isOn: Binding(
                    get: { options.wirelessAllowed }, set: { options.changeWireless?($0) }))
                    .disabled(!options.canConfigure || options.savingWireless)
                Text(options.savingWireless ? L("wifi.saving") : L("wifi.note"))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Section(L("wake.title")) {
                LabeledContent(options.wakeStatus) {
                    Button(options.wakeEnabled ? L("action.off") : L("wake.testEnable")) { options.configureWake?() }
                        .accessibilityLabel(options.wakeEnabled ? L("wake.disable") : L("wake.enable"))
                        .disabled(!options.canConfigure)
                }
                Text(L("wake.note"))
                Text(L("wake.requirements"))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }
}
