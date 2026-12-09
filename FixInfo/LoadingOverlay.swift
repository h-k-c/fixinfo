import AppKit
import SwiftUI

final class LoadingOverlay {
    private var window: NSWindow?
    private var toastWindow: NSWindow?
    private var mouseMonitors: [Any] = []
    private var isShowing = false

    private let overlaySize: CGFloat = 56

    // MARK: - 处理中指示器

    func show() {
        DispatchQueue.main.async {
            guard !self.isShowing else { return }
            self.isShowing = true

            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: self.overlaySize, height: self.overlaySize),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )

            window.level = .screenSaver
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = false          // 阴影由 SwiftUI 层负责，避免窗口边界截断
            window.ignoresMouseEvents = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
            window.hidesOnDeactivate = false
            window.isReleasedWhenClosed = false
            window.alphaValue = 1

            let hostingView = NSHostingView(rootView: LoadingView())
            hostingView.frame = NSRect(x: 0, y: 0, width: self.overlaySize, height: self.overlaySize)
            window.contentView = hostingView

            window.setFrameOrigin(self.anchorPoint(for: window))
            window.orderFrontRegardless()
            self.window = window

            self.startMouseTracking()
        }
    }

    func hide() {
        DispatchQueue.main.async {
            guard self.isShowing else { return }

            self.stopMouseTracking()

            guard let window = self.window else {
                self.isShowing = false
                return
            }

            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().alphaValue = 0
            } completionHandler: {
                window.orderOut(nil)
                self.window = nil
                self.isShowing = false
            }
        }
    }

    // MARK: - 错误提示

    func showError(_ message: String, detail: String? = nil) {
        hide()

        DispatchQueue.main.async {
            self.dismissToast(animated: false)

            guard let screen = NSScreen.main else { return }
            let screenFrame = screen.visibleFrame

            let toastWidth: CGFloat = 340
            let hostingView = NSHostingView(rootView: ToastView(message: message, detail: detail))
            hostingView.frame = NSRect(x: 0, y: 0, width: toastWidth, height: 10)
            let fitting = hostingView.fittingSize
            let toastHeight = max(52, fitting.height)

            let finalOrigin = NSPoint(
                x: screenFrame.midX - toastWidth / 2,
                y: screenFrame.maxY - toastHeight - 20
            )
            let startOrigin = NSPoint(x: finalOrigin.x, y: finalOrigin.y + 16)

            let window = NSWindow(
                contentRect: NSRect(origin: startOrigin,
                                    size: NSSize(width: toastWidth, height: toastHeight)),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.level = .screenSaver
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hasShadow = true
            window.ignoresMouseEvents = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
            window.hidesOnDeactivate = false
            window.isReleasedWhenClosed = false
            window.contentView = hostingView
            window.alphaValue = 0
            window.orderFrontRegardless()
            self.toastWindow = window

            // 入场：滑下 + 渐显
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.26
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().alphaValue = 1
                window.animator().setFrameOrigin(finalOrigin)
            }

            // 自动退场：渐隐 + 上移（带详情的提示停留久一点）
            let dwell: TimeInterval = detail == nil ? 3.2 : 4.6
            DispatchQueue.main.asyncAfter(deadline: .now() + dwell) {
                guard self.toastWindow === window else { return }
                self.dismissToast(animated: true)
            }
        }
    }

    private func dismissToast(animated: Bool) {
        guard let window = toastWindow else { return }
        toastWindow = nil

        if animated {
            let exitOrigin = NSPoint(x: window.frame.origin.x, y: window.frame.origin.y + 8)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.2
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                window.animator().alphaValue = 0
                window.animator().setFrameOrigin(exitOrigin)
            } completionHandler: {
                window.orderOut(nil)
            }
        } else {
            window.orderOut(nil)
        }
    }

    // MARK: - 跟随鼠标（事件驱动，不再 60fps 空转）

    private func startMouseTracking() {
        stopMouseTracking()

        let handler: (NSEvent) -> Void = { [weak self] _ in self?.updatePosition() }

        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved], handler: handler) {
            mouseMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved], handler: { event in
            handler(event)
            return event
        }) {
            mouseMonitors.append(local)
        }
    }

    private func stopMouseTracking() {
        mouseMonitors.forEach { NSEvent.removeMonitor($0) }
        mouseMonitors.removeAll()
    }

    private func updatePosition() {
        guard let window = window else { return }
        let origin = anchorPoint(for: window)
        if window.frame.origin != origin {
            window.setFrameOrigin(origin)
        }
    }

    /// 指示器出现在鼠标右下方，并对齐到像素网格，避免文字/图形发虚
    private func anchorPoint(for window: NSWindow) -> NSPoint {
        let mouse = NSEvent.mouseLocation
        let scale = window.screen?.backingScaleFactor
            ?? NSScreen.main?.backingScaleFactor
            ?? 2.0

        let raw = NSPoint(
            x: mouse.x + 18,
            y: mouse.y - window.frame.height - 10
        )
        return NSPoint(
            x: round(raw.x * scale) / scale,
            y: round(raw.y * scale) / scale
        )
    }
}

// MARK: - 处理中指示器视图

struct LoadingView: View {
    @State private var rotation: Double = 0
    @State private var appear = false

    private let accent = Color(red: 0.29, green: 0.68, blue: 0.48)

    var body: some View {
        ZStack {
            // 磨砂玻璃底
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.7)

            // 转圈
            Circle()
                .stroke(Color.primary.opacity(0.09), lineWidth: 3)
                .frame(width: 22, height: 22)

            Circle()
                .trim(from: 0, to: 0.7)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [accent.opacity(0.1), accent]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .frame(width: 22, height: 22)
                .rotationEffect(.degrees(rotation))
        }
        .frame(width: 56, height: 56)
        .shadow(color: .black.opacity(0.20), radius: 12, x: 0, y: 5)
        .scaleEffect(appear ? 1 : 0.85)
        .opacity(appear ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) {
                appear = true
            }
            withAnimation(.linear(duration: 0.85).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        }
    }
}

// MARK: - 错误提示视图

struct ToastView: View {
    let message: String
    let detail: String?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.orange.gradient))

            VStack(alignment: .leading, spacing: 3) {
                Text(message)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 340, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.7)
        )
    }
}
