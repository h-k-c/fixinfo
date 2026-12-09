import AppKit
import SwiftUI
import ServiceManagement

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarItem: NSStatusItem?
    private var hotkeyManager: HotkeyManager?
    private var loadingOverlay: LoadingOverlay?
    private var isProcessing = false
    private var onboardingWindow: NSWindow?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 立刻实例化，让旧版内置提示词在启动时就迁移到新默认值（懒加载会拖到用户打开设置才生效）
        _ = PromptManager.shared

        if SettingsManager.shared.launchAtLogin {
            try? SMAppService.mainApp.register()
        }

        loadingOverlay = LoadingOverlay()
        setupStatusBar()
        setupHotkeys()
        checkFirstLaunch()
    }

    // MARK: - 首次启动 / 引导

    private func checkFirstLaunch() {
        let hasLaunched = UserDefaults.standard.bool(forKey: "hasLaunched")
        if !hasLaunched {
            UserDefaults.standard.set(true, forKey: "hasLaunched")
            showOnboarding()
        } else if !AXIsProcessTrusted() {
            // 已启动过但权限被撤销（重装 / 系统重置），重新引导
            showOnboarding()
        }
    }

    private func showOnboarding() {
        if onboardingWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 480, height: 560),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = "Welcome to FixInfo"
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
            window.level = .normal
            window.isReleasedWhenClosed = false
            window.contentView = FirstMouseHostingView(rootView: OnboardingView {
                window.close()
            })
            onboardingWindow = window
        }
        onboardingWindow?.makeKeyAndOrderFront(nil)
        onboardingWindow?.center()
        if let window = onboardingWindow { forceVisible(window) }
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - 快捷键注册

    private func setupHotkeys() {
        hotkeyManager = HotkeyManager()
        hotkeyManager?.onFixHotkey    = { [weak self] in self?.processText(useFixPrompt: true) }
        hotkeyManager?.onPolishHotkey = { [weak self] in self?.processText(useFixPrompt: false) }
        hotkeyManager?.onCancelHotkey = { [weak self] in self?.cancelProcessing() }
        hotkeyManager?.startListening()
    }

    private func cancelProcessing() {
        guard isProcessing else { return }
        APIClient.shared.cancel()
        ClipboardManager.shared.discardSnapshot()   // 剪贴板还原成用户自己的内容
        loadingOverlay?.hide()
        isProcessing = false
    }

    // MARK: - 核心处理流程

    private let maxTextLength = 5000

    private func processText(useFixPrompt: Bool) {
        guard !isProcessing else { return }

        // 先校验权限，避免无谓地模拟 ⌘C 并空等一秒
        guard AXIsProcessTrusted() else {
            loadingOverlay?.showError("需要无障碍权限", detail: "系统设置 → 隐私与安全性 → 无障碍，勾选 FixInfo")
            return
        }

        isProcessing = true

        ClipboardManager.shared.copySelectedText { [weak self] selectedText in
            // 回调由主线程 Timer 触发，无需再切线程
            guard let self else { return }

            guard let text = selectedText, !text.isEmpty else {
                self.loadingOverlay?.showError("未检测到选中文本", detail: "请先选中需要处理的内容再按快捷键")
                self.isProcessing = false
                return
            }

            guard text.count <= self.maxTextLength else {
                self.loadingOverlay?.showError(
                    "文本过长（\(text.count) 字）",
                    detail: "单次最多支持 \(self.maxTextLength) 字，请选中较短内容"
                )
                self.isProcessing = false
                return
            }

            self.loadingOverlay?.show(accent: useFixPrompt ? LoadingView.fixAccent
                                                           : LoadingView.polishAccent)
            let prompt = useFixPrompt ? PromptManager.shared.fixPrompt : PromptManager.shared.polishPrompt

            APIClient.shared.processText(text: text, systemPrompt: prompt) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let processedText):
                        self.loadingOverlay?.hide()
                        // 等进度圈收尾动画结束再粘贴，粘贴完才解锁下一次触发
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            ClipboardManager.shared.pasteText(processedText)
                            self.isProcessing = false
                        }

                    case .failure(let error):
                        self.isProcessing = false
                        if case .cancelled = error {
                            ClipboardManager.shared.discardSnapshot()
                            return
                        }
                        self.loadingOverlay?.showError(error.localizedDescription)
                    }
                }
            }
        }
    }

    // MARK: - 状态栏菜单

    private func setupStatusBar() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusBarItem?.button {
            let icon   = NSImage(systemSymbolName: "wand.and.stars", accessibilityDescription: "FixInfo")
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            button.image = icon?.withSymbolConfiguration(config)
            button.image?.isTemplate = true
            button.toolTip = "FixInfo · ⌘L 修正 / ⌘P 润色"
        }

        let menu = NSMenu()

        // 不依赖快捷键也能用：直接点菜单处理当前选中文本
        let fixItem = NSMenuItem(title: "修正选中文本", action: #selector(fixSelection), keyEquivalent: "")
        fixItem.target = self
        fixItem.image = NSImage(systemSymbolName: "checkmark.circle", accessibilityDescription: nil)
        menu.addItem(fixItem)

        let polishItem = NSMenuItem(title: "润色选中文本", action: #selector(polishSelection), keyEquivalent: "")
        polishItem.target = self
        polishItem.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)
        menu.addItem(polishItem)

        menu.addItem(NSMenuItem.separator())

        let settingsItem = NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        settingsItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "退出 FixInfo", action: #selector(NSApp.terminate(_:)), keyEquivalent: "q")
        quitItem.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        menu.addItem(quitItem)

        statusBarItem?.menu = menu
    }

    @objc private func fixSelection()    { processText(useFixPrompt: true) }
    @objc private func polishSelection() { processText(useFixPrompt: false) }

    @objc func openSettings() {
        if let existing = settingsWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 520),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "FixInfo Settings"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        let root = PreferencesView { [weak self] height in
            guard let window = self?.settingsWindow else { return }
            let target = NSSize(width: 480, height: height)
            guard abs(window.contentLayoutRect.height - height) > 0.5 else { return }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().setContentSize(target)
            }
        }
        window.contentViewController = NSHostingController(rootView: root)
        window.level = .normal          // 不再强制置顶，避免挡其它窗口
        window.isReleasedWhenClosed = false

        // 玻璃窗口自己带圆角
        if let content = window.contentView {
            content.wantsLayer = true
            content.layer?.cornerRadius = 16
            content.layer?.cornerCurve = .continuous
            content.layer?.masksToBounds = true
        }

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window
        window.setContentSize(NSSize(width: 480, height: 458))

        centerOnActiveScreen(window)
    }


    /// 兜底：确保窗口落在某块屏幕的可见区域内（多屏下 center() 可能把窗口放到屏幕外）
    private func forceVisible(_ window: NSWindow) {
        let screens = NSScreen.screens
        let isVisible = screens.contains { screen in
            screen.visibleFrame.intersects(window.frame.insetBy(dx: 40, dy: 40))
        }
        guard !isVisible else { return }

        let screen = screens.first { $0.frame.origin == .zero } ?? screens.first
        guard let visible = screen?.visibleFrame else { return }
        let size = window.frame.size
        window.setFrame(NSRect(
            x: visible.midX - size.width / 2,
            y: visible.midY - size.height / 2,
            width: size.width,
            height: size.height
        ), display: true)
    }

    /// 多屏环境下 window.center() 可能把窗口扔到副屏，这里居中到鼠标所在的屏幕
    private func centerOnActiveScreen(_ window: NSWindow) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let size = window.frame.size
        window.setFrameOrigin(NSPoint(
            x: visible.midX - size.width / 2,
            y: visible.midY - size.height / 2
        ))
    }

    static func setLaunchAtLogin(_ enable: Bool) {
        do {
            if enable { try SMAppService.mainApp.register() }
            else       { try SMAppService.mainApp.unregister() }
            SettingsManager.shared.launchAtLogin = enable
        } catch {
            // 系统级别错误，静默处理（不影响核心功能）
        }
    }
}
