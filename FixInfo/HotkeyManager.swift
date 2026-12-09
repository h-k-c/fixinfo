import AppKit
import Carbon.HIToolbox

class HotkeyManager {
    var onFixHotkey: (() -> Void)?
    var onPolishHotkey: (() -> Void)?
    var onCancelHotkey: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    // 每次按键都重新解析，改完设置立即生效
    private var fixBinding: (keyCode: UInt16, modifiers: String)? {
        Self.parseHotkey(SettingsManager.shared.fixHotkey)
    }
    private var polishBinding: (keyCode: UInt16, modifiers: String)? {
        Self.parseHotkey(SettingsManager.shared.polishHotkey)
    }

    func startListening() {
        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: { (_, type, event, refcon) -> Unmanaged<CGEvent>? in
                guard let refcon else { return Unmanaged.passRetained(event) }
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
        // 系统因回调超时/输入事件过多会临时停用 event tap，这里必须重新打开，
        // 否则快捷键会永久失效且没有任何提示
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passRetained(event)
        }

        guard type == .keyDown else { return Unmanaged.passRetained(event) }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))

        // ESC 取消（不拦截，继续传给前台 App）
        if keyCode == 53 {
            DispatchQueue.main.async { [weak self] in self?.onCancelHotkey?() }
            return Unmanaged.passRetained(event)
        }

        let flags = event.flags
        guard flags.contains(.maskCommand) || flags.contains(.maskControl) else {
            return Unmanaged.passRetained(event)
        }

        let modifiers = Self.modifierString(from: flags)
        let fix      = fixBinding
        let polish   = polishBinding

        // 两个快捷键配成一样时，避免同时触发两个动作
        let fixMatches    = fix.map    { $0.keyCode == keyCode && $0.modifiers == modifiers } ?? false
        let polishMatches = polish.map { $0.keyCode == keyCode && $0.modifiers == modifiers } ?? false

        if fixMatches {
            DispatchQueue.main.async { [weak self] in self?.onFixHotkey?() }
            return nil
        }
        if polishMatches {
            DispatchQueue.main.async { [weak self] in self?.onPolishHotkey?() }
            return nil
        }

        return Unmanaged.passRetained(event)
    }

    // MARK: - 解析

    /// 解析失败返回 nil —— 不做静默兜底，避免配错键位后偷偷变成 ⌘L
    static func parseHotkey(_ hotkey: String) -> (keyCode: UInt16, modifiers: String)? {
        let modifiers = modifierSymbols(in: hotkey)
        let key = hotkey
            .filter { !"⌘⇧⌥⌃".contains($0) }
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard !key.isEmpty, let code = keyMap[key] else { return nil }
        return (code, modifiers)
    }

    private static func modifierSymbols(in hotkey: String) -> String {
        var s = ""
        if hotkey.contains("⌘") { s += "⌘" }
        if hotkey.contains("⇧") { s += "⇧" }
        if hotkey.contains("⌥") { s += "⌥" }
        if hotkey.contains("⌃") { s += "⌃" }
        return s
    }

    private static func modifierString(from flags: CGEventFlags) -> String {
        var s = ""
        if flags.contains(.maskCommand)   { s += "⌘" }
        if flags.contains(.maskShift)     { s += "⇧" }
        if flags.contains(.maskAlternate) { s += "⌥" }
        if flags.contains(.maskControl)   { s += "⌃" }
        return s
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
        "⏎": 36, "⌫": 51, "⎋": 53, "⇥": 48, "␣": 49, "␣SPACE": 49,
        // 符号键
        "-": 27, "=": 24, "[": 33, "]": 30, "\\": 42,
        ";": 41, "'": 39, ",": 43, ".": 47, "/": 44, "`": 50
    ]
}
