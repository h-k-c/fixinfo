import AppKit
import Carbon

final class ClipboardManager {
    static let shared = ClipboardManager()

    private let pasteboard = NSPasteboard.general
    private var previousApp: NSRunningApplication?
    private var clipboardSnapshot: [NSPasteboardItem] = []

    private init() {}

    // MARK: - 读取选中文本

    func copySelectedText(completion: @escaping (String?) -> Void) {
        previousApp = NSWorkspace.shared.frontmostApplication

        // 先备份用户原本的剪贴板内容，处理结束后还原
        takeSnapshot()

        let beforeCount = pasteboard.changeCount
        simulateKey(keyCode: 8, flags: .maskCommand)   // ⌘C

        waitForClipboardChange(beforeCount: beforeCount, timeout: 1.0) { changed in
            guard changed else {
                // 剪贴板没变化 = 没有选中文本
                completion(nil)
                return
            }
            let text = self.pasteboard.string(forType: .string)
            // 选中的可能是图片/文件，此时没有纯文本
            completion((text?.isEmpty ?? true) ? nil : text)
        }
    }

    // MARK: - 粘贴处理结果，随后还原剪贴板

    func pasteText(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        // 焦点还给原来的 App
        previousApp?.activate()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.simulateKey(keyCode: 9, flags: .maskCommand)   // ⌘V

            // 等目标 App 读完剪贴板，再把用户自己复制的内容还回去
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                self.restoreSnapshot()
            }
        }
    }

    /// 用户中途取消时，也要把剪贴板还原成他自己的内容
    func discardSnapshot() {
        restoreSnapshot()
    }

    // MARK: - 剪贴板快照

    private func takeSnapshot() {
        clipboardSnapshot = (pasteboard.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) {
                    copy.setData(data, forType: type)
                }
            }
            return copy
        }
    }

    private func restoreSnapshot() {
        guard !clipboardSnapshot.isEmpty else { return }
        let snapshot = clipboardSnapshot
        clipboardSnapshot = []

        pasteboard.clearContents()
        pasteboard.writeObjects(snapshot)
    }

    // MARK: - 剪贴板变化监听

    private func waitForClipboardChange(beforeCount: Int, timeout: TimeInterval,
                                        completion: @escaping (Bool) -> Void) {
        let deadline = Date().addingTimeInterval(timeout)
        let timer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { timer in
            if self.pasteboard.changeCount != beforeCount {
                timer.invalidate()
                // 稍等一下，确保粘贴内容已经写完
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    completion(true)
                }
            } else if Date() >= deadline {
                timer.invalidate()
                completion(false)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: - 模拟按键

    private func simulateKey(keyCode: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        keyDown?.flags = flags
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        keyUp?.flags = flags
        keyUp?.post(tap: .cghidEventTap)
    }
}
