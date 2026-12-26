import AppKit
import Carbon.HIToolbox
import ServiceManagement

enum ShortcutKey: String, CaseIterable {
    case none, i = "I", d = "D", u = "U", m = "M"
    @MainActor var label: String { self == .none ? L("action.off") : "⌃⌥⌘" + rawValue }
    func matches(code: Int, modifiers: NSEvent.ModifierFlags) -> Bool {
        let relevant: NSEvent.ModifierFlags = [.command, .control, .option, .shift]
        return self != .none && self.code == code &&
            modifiers.intersection(relevant) == [.control, .option, .command]
    }

    var code: Int {
        switch self {
        case .none: return 0
        case .i: return kVK_ANSI_I
        case .d: return kVK_ANSI_D
        case .u: return kVK_ANSI_U
        case .m: return kVK_ANSI_M
        }
    }
}

@MainActor
@objc(ODShortcut)
final class ModeShortcut: NSObject, ObservableObject {
    @Published private(set) var key = ShortcutKey.none
    @Published private var registrationFailed = false
    @Published private var conflict: ShortcutKey?
    var error: String {
        if registrationFailed { return L("shortcut.error") }
        if let conflict { return L("shortcut.conflict", conflict.label) }
        return ""
    }
    @objc var onSwitch: (() -> Void)?
    private var localKeys: Any?
    private var lastSwitch = -Double.infinity
    private var registered: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let signature: OSType = 0x49505553 // IPUS

    private func trigger() {
        let now = ProcessInfo.processInfo.systemUptime
        guard key != .none, now - lastSwitch > 0.35 else { return }
        lastSwitch = now
        onSwitch?()
    }

    @objc func start() {
        guard handler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                    EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size,
                                    nil, &id) == noErr, id.signature == 0x49505553, id.id == 1
            else { return OSStatus(eventNotHandledErr) }
            let shortcut = Unmanaged<ModeShortcut>.fromOpaque(context).takeUnretainedValue()
            DispatchQueue.main.async { shortcut.trigger() }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { registrationFailed = true; return }
        // Some input sources deliver a key equivalent directly to the focused
        // app. Only handle events destined for our own windows, never other apps.
        localKeys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, NSApp.modalWindow == nil else { return event }
            if self.key.matches(code: Int(event.keyCode), modifiers: event.modifierFlags) {
                if !event.isARepeat { self.trigger() }
                return nil
            }
            // Accessory apps have no Window menu to supply the standard Cmd-W.
            if event.keyCode == kVK_ANSI_W,
               event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command,
               let window = event.window ?? NSApp.keyWindow, window.styleMask.contains(.closable) {
                window.performClose(nil)
                return nil
            }
            return event
        }
        if let saved = UserDefaults.standard.string(forKey: "ModeHotKey"), let key = ShortcutKey(rawValue: saved) {
            choose(key)
        }
    }

    func choose(_ choice: ShortcutKey) {
        guard handler != nil, choice != key else { return }
        var next: EventHotKeyRef?
        if choice != .none {
            let result = RegisterEventHotKey(UInt32(choice.code), UInt32(cmdKey | controlKey | optionKey),
                                             EventHotKeyID(signature: signature, id: 1),
                                             GetApplicationEventTarget(), 0, &next)
            guard result == noErr else {
                conflict = choice
                return
            }
        }
        if let registered { UnregisterEventHotKey(registered) }
        registered = next
        key = choice
        conflict = nil
        UserDefaults.standard.set(choice.rawValue, forKey: "ModeHotKey")
    }

    @objc func stop() {
        onSwitch = nil
        if let localKeys { NSEvent.removeMonitor(localKeys) }
        localKeys = nil
        if let registered { UnregisterEventHotKey(registered) }
        if let handler { RemoveEventHandler(handler) }
        registered = nil
        handler = nil
    }
}

@MainActor
final class LoginSetting: ObservableObject {
    @Published private(set) var status = SMAppService.mainApp.status
    @Published private(set) var error = ""

    func refresh() { status = SMAppService.mainApp.status }

    func set(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            error = ""
        } catch {
            self.error = L("login.error")
        }
        refresh()
    }
}
