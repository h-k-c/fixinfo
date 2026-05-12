import SwiftUI

struct OnboardingView: View {
    var onComplete: () -> Void
    @State private var currentStep = 0
    @State private var accessibilityGranted = AXIsProcessTrusted()
    @State private var timer: Timer?

    var body: some View {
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

            if accessibilityGranted {
                Label("Permission granted!", systemImage: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.system(size: 13, weight: .medium))
            } else {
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
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        AXIsProcessTrustedWithOptions(options as CFDictionary)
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
