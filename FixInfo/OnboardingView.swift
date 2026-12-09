import SwiftUI

struct OnboardingView: View {
    var onComplete: () -> Void
    @State private var currentStep = 0
    @State private var accessibilityGranted = AXIsProcessTrusted()
    @State private var timer: Timer?

    var body: some View {
        ZStack {
            // 明确底色，避免窗口透明时文字糊在壁纸上
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()

        VStack(spacing: 0) {
            // 顶部 Logo
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [Color(red: 0.0, green: 0.7, blue: 0.15),
                                 Color(red: 0.0, green: 0.5, blue: 0.1)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                    .frame(width: 72, height: 72)
                Image(systemName: "wand.and.stars.inverse")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundColor(.white)
            }
            .padding(.top, 40)

            Text("Welcome to FixInfo")
                .font(.system(size: 22, weight: .bold))
                .padding(.top, 16)

            HStack(spacing: 8) {
                ForEach(0..<3) { i in
                    Capsule()
                        .fill(i == currentStep
                              ? Color(red: 0.0, green: 0.7, blue: 0.15)
                              : Color.secondary.opacity(0.2))
                        .frame(width: i == currentStep ? 24 : 8, height: 8)
                        .animation(.spring(), value: currentStep)
                }
            }
            .padding(.top, 16)

            Divider().padding(.vertical, 24)

            Group {
                if currentStep == 0      { step1 }
                else if currentStep == 1 { step2 }
                else                     { step3 }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal:   .move(edge: .leading).combined(with: .opacity)
            ))
            .animation(.spring(response: 0.4), value: currentStep)

            Spacer()

            bottomButton
                .padding(.horizontal, 40)
                .padding(.bottom, 36)
        }
        .frame(width: 480, height: 540)
        .onAppear { startPollingPermission() }
        .onDisappear { stopTimer() }
        // 窗口关闭时（isReleasedWhenClosed=false 场景下 onDisappear 可能不触发）
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in
            stopTimer()
        }
        }
    }

    // MARK: - Step 1: 权限

    private var step1: some View {
        VStack(spacing: 20) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 48))
                .foregroundColor(accessibilityGranted ? .green : Color(red: 0.0, green: 0.7, blue: 0.15))

            Text("Grant Accessibility Permission")
                .font(.system(size: 16, weight: .semibold))

            Text("FixInfo needs Accessibility access to detect\nyour shortcuts and paste the result back.")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            // 说明里带上系统实际的入口名，避免用户找不到
            Text("入口：\(SystemPermissionGuide.paneDescription)")
                .font(.system(size: 11))
                .foregroundColor(.secondary.opacity(0.75))
                .multilineTextAlignment(.center)

            if accessibilityGranted {
                Label("Permission granted!", systemImage: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.system(size: 13, weight: .medium))
            } else {
                VStack(spacing: 8) {
                    Button(action: requestAccessibility) {
                        Text("Open System Settings")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .background(Color(red: 0.0, green: 0.7, blue: 0.15))
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 14) {
                        Text("在 Finder 中显示")
                            .onTapGesture { revealAppInFinder() }
                        Text("重新检测")
                            .onTapGesture { recheckAccessibility() }
                    }
                    .font(.system(size: 11))
                    .foregroundColor(Color(red: 0.0, green: 0.6, blue: 0.15))

                    // 未签名的 App 不会自动出现在列表里，给出一条手动添加的路径
                    Text("列表里没有 FixInfo？点「在 Finder 中显示」，把 App 拖进权限列表")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 40)
    }

    // MARK: - Step 2: 配置 API

    private var step2: some View {
        VStack(spacing: 20) {
            Image(systemName: "key.fill")
                .font(.system(size: 48))
                .foregroundColor(Color(red: 0.0, green: 0.7, blue: 0.15))

            Text("Configure Your AI Provider")
                .font(.system(size: 16, weight: .semibold))

            Text("Click the FixInfo icon in your menu bar,\nthen open Settings to configure your AI provider.\n\nSupports 通义千问, DeepSeek, Kimi, 智谱 AI,\nOpenAI, Claude, or local Ollama / LM Studio.")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
    }

    // MARK: - Step 3: 使用说明

    private var step3: some View {
        VStack(spacing: 20) {
            Image(systemName: "text.cursor")
                .font(.system(size: 48))
                .foregroundColor(Color(red: 0.0, green: 0.7, blue: 0.15))

            Text("You're All Set!")
                .font(.system(size: 16, weight: .semibold))

            VStack(alignment: .leading, spacing: 14) {
                UsageRow(key: SettingsManager.shared.fixHotkey,    desc: "Fix & translate text to English")
                UsageRow(key: SettingsManager.shared.polishHotkey, desc: "Polish your English expression")
                UsageRow(key: "ESC", desc: "Cancel current request")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(Color.secondary.opacity(0.08))
            .cornerRadius(10)
        }
        .padding(.horizontal, 40)
    }

    // MARK: - 底部按钮

    private var bottomButton: some View {
        Group {
            if currentStep == 0 {
                Button(action: { if accessibilityGranted { nextStep() } }) {
                    Text("Continue")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(accessibilityGranted
                                    ? Color(red: 0.0, green: 0.7, blue: 0.15)
                                    : Color.secondary.opacity(0.3))
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .disabled(!accessibilityGranted)
            } else if currentStep == 1 {
                Button(action: nextStep) {
                    Text("Continue")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(red: 0.0, green: 0.7, blue: 0.15))
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
            } else {
                Button(action: onComplete) {
                    Text("Get Started")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(red: 0.0, green: 0.7, blue: 0.15))
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 辅助

    private func nextStep() { withAnimation { currentStep += 1 } }

    private func requestAccessibility() {
        // 1) 先调系统授权 API（首次安装会弹窗）
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        AXIsProcessTrustedWithOptions(options as CFDictionary)

        // 2) 再直接定位到设置面板。ad-hoc 签名的 App 经常不再弹窗，
        //    只调上面那句就会变成"点了没反应"。
        SystemPermissionGuide.openPane()
    }

    /// 手动再检测一次，不用等轮询、也不用重开 App
    private func recheckAccessibility() {
        accessibilityGranted = AXIsProcessTrusted()
        if accessibilityGranted { withAnimation { currentStep = 1 } }
    }

    /// 没有正式签名时，App 不会自动出现在无障碍列表里，需要用户手动添加
    private func revealAppInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    private func startPollingPermission() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            DispatchQueue.main.async { accessibilityGranted = AXIsProcessTrusted() }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

struct UsageRow: View {
    let key: String
    let desc: String

    var body: some View {
        HStack(spacing: 12) {
            Text(key)
                .font(.system(.body, design: .monospaced))
                .fontWeight(.semibold)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.15))
                .cornerRadius(6)
                .frame(width: 56)
            Text(desc)
                .font(.system(size: 13))
                .foregroundColor(.secondary)
            Spacer()
        }
    }
}

// MARK: - 系统权限面板（按系统版本适配）

/// macOS 27 把「辅助功能」这类"控制整个 Mac"的授权并进了新的
/// 「系统与 App 保护覆盖」面板，深链接和文案都得跟着变，不能写死。
enum SystemPermissionGuide {

    /// 给用户看的入口路径，按系统版本给不同的名字
    static var paneDescription: String {
        if #available(macOS 27, *) {
            return "系统设置 → 系统与 App 保护覆盖 → 打开 FixInfo 开关"
        }
        if #available(macOS 13, *) {
            return "系统设置 → 隐私与安全性 → 无障碍 → 打开 FixInfo 开关"
        }
        return "系统偏好设置 → 安全性与隐私 → 辅助功能"
    }

    /// 依次尝试各版本可用的深链接，返回是否成功唤起
    @discardableResult
    static func openPane() -> Bool {
        let newStyle = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility"
        let legacy  = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"

        // 新版系统优先走新链接（会落到「系统与 App 保护覆盖」），旧系统反之
        let candidates = isModernSettings ? [newStyle, legacy] : [legacy, newStyle]

        for string in candidates {
            if let url = URL(string: string), NSWorkspace.shared.open(url) {
                return true
            }
        }
        // 最后兜底：至少把系统设置打开，用户自己能找
        return NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
    }

    private static var isModernSettings: Bool {
        if #available(macOS 27, *) { return true }
        return false
    }
}

// MARK: - 首次点击即生效的 HostingView

/// 窗口不在最前时，默认第一次点击只用来激活窗口，按钮不触发 ——
/// 引导页里这就是"点了没反应"。这里让第一次点击直接生效。
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
