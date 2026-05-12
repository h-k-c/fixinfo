import AppKit
import Carbon

class ClipboardManager {
    static let shared = ClipboardManager()
    private let pasteboard = NSPasteboard.general
    private var previousApp: NSRunningApplication?
    private var changeObserver: Any?
    
    private init() {}
    
    func copySelectedText(completion: @escaping (String?) -> Void) {
        previousApp = NSWorkspace.shared.frontmostApplication
        
        // 记录当前剪贴板变化计数
        let beforeCount = pasteboard.changeCount
        
        simulateKey(keyCode: 8, flags: .maskCommand) // Cmd+C
        
        // 监听剪贴板变化，而不是固定等待
        waitForClipboardChange(beforeCount: beforeCount, timeout: 1.0) { changed in
            guard changed else {
                // 剪贴板未变化，说明没有选中文本
                completion(nil)
                return
            }
            completion(self.pasteboard.string(forType: .string))
        }
    }
    
    private func waitForClipboardChange(beforeCount: Int, timeout: TimeInterval, completion: @escaping (Bool) -> Void) {
        let start = Date()
        let timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { timer in
            if self.pasteboard.changeCount != beforeCount {
                // 剪贴板变化了
                timer.invalidate()
                // 稍等一下确保内容写入完成
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    completion(true)
                }
            } else if Date().timeIntervalSince(start) >= timeout {
                // 超时
                timer.invalidate()
                completion(false)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }
    
    func pasteText(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        
        // 焦点还给原来的 App
        if let app = previousApp {
            app.activate()
        }
        
        // 等焦点切换完成再粘贴
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.simulateKey(keyCode: 9, flags: .maskCommand) // Cmd+V
        }
    }
    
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
