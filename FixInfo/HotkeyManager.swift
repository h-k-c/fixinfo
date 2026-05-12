import AppKit
import Carbon.HIToolbox

class HotkeyManager {
    var onFixHotkey: (() -> Void)?
    var onPolishHotkey: (() -> Void)?
    var onCancelHotkey: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    private var fixKeyCode: UInt16    { keyCodeFromHotkeyString(SettingsManager.shared.fixHotkey) }
    private var polishKeyCode: UInt16 { keyCodeFromHotkeyString(SettingsManager.shared.polishHotkey) }

    func startListening() {
        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: { (_, type, event, refcon) -> Unmanaged<CGEvent>? in
                guard let refcon = refcon else { return Unmanaged.passRetained(event) }
                let mgr = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
                return mgr.handleEvent(type: type, event: event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let source = runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    func stopListening() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let src = runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetCurrent(), src, .commonModes) }
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        guard type == .keyDown else { return Unmanaged.passRetained(event) }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags   = event.flags

        // ESC 取消（不拦截，继续传递给前台 App）
        if keyCode == 53 {
            DispatchQueue.main.async { [weak self] in self?.onCancelHotkey?() }
            return Unmanaged.passRetained(event)
        }

        // 仅处理单一修饰键组合（支持 ⌘、⌘⇧、⌘⌥、⌘⌃ 等）
        let hasCmd  = flags.contains(.maskCommand)
        let hasCtrl = flags.contains(.maskControl)
        let hasAlt  = flags.contains(.maskAlternate)
        let hasShift = flags.contains(.maskShift)
        guard hasCmd || hasCtrl else { return Unmanaged.passRetained(event) }

        // 精确匹配修饰键组合
        let modifiers = modifierStringFrom(flags: flags)
        let fixMods   = modifierStringFrom(hotkeyString: SettingsManager.shared.fixHotkey)
        let polishMods = modifierStringFrom(hotkeyString: SettingsManager.shared.polishHotkey)
        _ = (hasShift, hasAlt) // suppress unused warning

        if modifiers == fixMods && keyCode == fixKeyCode {
            DispatchQueue.main.async { [weak self] in self?.onFixHotkey?() }
            return nil
        } else if modifiers == polishMods && keyCode == polishKeyCode {
            DispatchQueue.main.async { [weak self] in self?.onPolishHotkey?() }
            return nil
        }

        return Unmanaged.passRetained(event)
    }

    // MARK: - 修饰键字符串提取

    private func modifierStringFrom(flags: CGEventFlags) -> String {
        var s = ""
        if flags.contains(.maskCommand)  { s += "⌘" }
        if flags.contains(.maskShift)    { s += "⇧" }
        if flags.contains(.maskAlternate){ s += "⌥" }
        if flags.contains(.maskControl)  { s += "⌃" }
        return s
    }

    private func modifierStringFrom(hotkeyString: String) -> String {
        var s = ""
        if hotkeyString.contains("⌘") { s += "⌘" }
        if hotkeyString.contains("⇧") { s += "⇧" }
        if hotkeyString.contains("⌥") { s += "⌥" }
        if hotkeyString.contains("⌃") { s += "⌃" }
        return s
    }

    // MARK: - 键名 → 键码

    private func keyCodeFromHotkeyString(_ hotkey: String) -> UInt16 {
        let key = hotkey
            .replacingOccurrences(of: "⌘", with: "")
            .replacingOccurrences(of: "⇧", with: "")
            .replacingOccurrences(of: "⌥", with: "")
            .replacingOccurrences(of: "⌃", with: "")
            .uppercased()
        return Self.keyMap[key] ?? 37
    }

    // 完整键码表（字母、数字、功能键、符号键、方向键、特殊键）
    static let keyMap: [String: UInt16] = [
        // 字母
        "A": 0,  "S": 1,  "D": 2,  "F": 3,  "H": 4,  "G": 5,
        "Z": 6,  "X": 7,  "C": 8,  "V": 9,  "B": 11,
        "Q": 12, "W": 13, "E": 14, "R": 15, "Y": 16,
        "T": 17, "U": 32, "I": 34, "O": 31, "P": 35,
        "L": 37, "J": 38, "K": 40, "N": 45, "M": 46,
        // 数字
        "1": 18, "2": 19, "3": 20, "4": 21, "5": 23,
        "6": 22, "7": 26, "8": 28, "9": 25, "0": 29,
        // 功能键
        "F1":  122, "F2":  120, "F3":  99,  "F4":  118,
        "F5":  96,  "F6":  97,  "F7":  98,  "F8":  100,
        "F9":  101, "F10": 109, "F11": 103, "F12": 111,
        // 方向键
        "←": 123, "→": 124, "↓": 125, "↑": 126,
        // 特殊键
        "⏎": 36, "⌫": 51, "⎋": 53, "⇥": 48, "␣": 49,
        // 符号键
        "-": 27, "=": 24, "[": 33, "]": 30, "\\": 42,
        ";": 41, "'": 39, ",": 43, ".": 47, "/": 44, "`": 50
    ]
}
