import AppKit
import SwiftUI
import ServiceManagement

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarItem: NSStatusItem?
    private var hotkeyManager: HotkeyManager?
    private var loadingOverlay: LoadingOverlay?
    private var isProcessing = false
    private var onboardingWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if SettingsManager.shared.launchAtLogin {
            try? SMAppService.mainApp.register()
        }

        DispatchQueue.main.async {
            self.loadingOverlay = LoadingOverlay()
            self.setupStatusBar()
            self.setupHotkeys()
            self.checkFirstLaunch()
        }
    }

    // MARK: - 首次启动 / 引导

    private func checkFirstLaunch() {
        let hasLaunched = UserDefaults.standard.bool(forKey: "hasLaunched")
        if !hasLaunched {
            UserDefaults.standard.set(true, forKey: "hasLaunched")
            showOnboarding()
        } else {
            checkAccessibilityPermission()
        }
    }

    private func showOnboarding() {
        if onboardingWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 480, height: 540),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Welcome to FixInfo"
            window.center()
            window.level = .normal
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: OnboardingView {
                window.close()
            })
            onboardingWindow = window
        }
        onboardingWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func checkAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false]
        if !AXIsProcessTrustedWithOptions(options as CFDictionary) {
            showOnboarding()
        }
    }

    // MARK: - 快捷键注册

    private func setupHotkeys() {
        hotkeyManager = HotkeyManager()
        hotkeyManager?.onFixHotkey    = { [weak self] in self?.processText(useFixPrompt: true) }
        hotkeyManager?.onPolishHotkey = { [weak self] in self?.processText(useFixPrompt: false) }
        hotkeyManager?.onCancelHotkey = { [weak self] in
            guard let self = self, self.isProcessing else { return }
            APIClient.shared.cancel()
            self.loadingOverlay?.hide()
            self.isProcessing = false
        }
        hotkeyManager?.startListening()
    }

    // MARK: - 核心处理流程

    private let maxTextLength = 5000

    private func processText(useFixPrompt: Bool) {
        guard !isProcessing else { return }
        isProcessing = true

        ClipboardManager.shared.copySelectedText { [weak self] selectedText in
            guard let self = self else { return }

            DispatchQueue.main.async {
                // 无障碍权限未授权时给出明确提示
                guard AXIsProcessTrusted() else {
                    self.loadingOverlay?.showError("需要无障碍权限，请前往「系统设置 → 隐私与安全 → 无障碍」开启")
                    self.isProcessing = false
                    return
                }

                guard let text = selectedText, !text.isEmpty else {
                    self.loadingOverlay?.showError("未检测到选中文本，请先选中需要处理的内容")
                    self.isProcessing = false
                    return
                }

                // 文本长度保护
                guard text.count <= self.maxTextLength else {
                    self.loadingOverlay?.showError("文本过长（\(text.count) 字），最多支持 \(self.maxTextLength) 字，请选中较短内容")
                    self.isProcessing = false
                    return
                }

                self.loadingOverlay?.show()
                let prompt = useFixPrompt ? PromptManager.shared.fixPrompt : PromptManager.shared.polishPrompt

                APIClient.shared.processText(text: text, systemPrompt: prompt) { result in
                    DispatchQueue.main.async {
                        switch result {
                        case .success(let processedText):
                            self.loadingOverlay?.hide()
                            // 等进度圈动画完成后再粘贴，粘贴完才解锁下一次触发
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                ClipboardManager.shared.pasteText(processedText)
                                self.isProcessing = false
                            }

                        case .failure(let error):
                            self.isProcessing = false
                            if case .cancelled = error { return }
                            self.loadingOverlay?.showError(error.localizedDescription)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 状态栏菜单

    private func setupStatusBar() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusBarItem?.button {
            let icon   = NSImage(systemSymbolName: "wand.and.stars.inverse", accessibilityDescription: "FixInfo")
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .bold)
            button.image = icon?.withSymbolConfiguration(config)
            button.image?.isTemplate = true
        }

        let menu = NSMenu()

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit FixInfo", action: #selector(NSApp.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusBarItem?.menu = menu
    }

    @objc func openSettings() {
        if let existing = NSApp.windows.first(where: { $0.title == "FixInfo Settings" }) {
            existing.level = .floating
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 490),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "FixInfo Settings"
        window.contentViewController = NSHostingController(rootView: PreferencesView())
        window.level = .floating
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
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
