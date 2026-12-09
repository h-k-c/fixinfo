import AppKit
import SwiftUI

final class LoadingOverlay {
    private var window: NSWindow?
    private var toastWindow: NSWindow?
    private var mouseMonitors: [Any] = []
    private var isShowing = false

    private let overlaySize: CGFloat = 56

    // MARK: - 处理中指示器

    func show(accent: Color = LoadingView.fixAccent) {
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

            let hostingView = NSHostingView(rootView: LoadingView(accent: accent))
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
    /// 修正 / 翻译用绿色
    static let fixAccent = Color(red: 0.29, green: 0.68, blue: 0.48)
    /// 润色用紫罗兰色，一眼区分当前在做什么
    static let polishAccent = Color(red: 0.48, green: 0.42, blue: 0.92)

    var accent: Color = LoadingView.fixAccent

    @State private var rotation: Double = 0
    @State private var appear = false
    @State private var breathe = false

    var body: some View {
        dial
            .frame(width: 26, height: 26)
            // 极淡的暗色柔光，只为了在白色背景上也能看清环，不构成"卡片"
            .background(
                Circle()
                    .fill(Color.black.opacity(0.12))
                    .blur(radius: 9)
                    .padding(-4)
            )
            .shadow(color: .black.opacity(0.22), radius: 4, x: 0, y: 1)
            .frame(width: 56, height: 56)
            .scaleEffect(appear ? 1 : 0.88)
            .opacity(appear ? 1 : 0)
            .accessibilityLabel("正在处理")
            .onAppear(perform: start)
    }

    // MARK: - 转圈

    private var arcShape: some Shape {
        Circle().trim(from: 0.02, to: 0.76)
    }

    private var gradient: AngularGradient {
        AngularGradient(
            gradient: Gradient(stops: [
                .init(color: accent.opacity(0.00), location: 0.00),
                .init(color: accent.opacity(0.35), location: 0.35),
                .init(color: accent,               location: 0.90),
                .init(color: accent,               location: 1.00)
            ]),
            center: .center,
            startAngle: .degrees(0),
            endAngle: .degrees(280)
        )
    }

    private var dial: some View {
        ZStack {
            // 轨道（很淡，只补全圆圈的感觉）
            Circle()
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 2.2)

            // 外溢的柔光，呼吸式强弱
            arcShape
                .stroke(gradient, style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
                .blur(radius: 2.8)
                .opacity(breathe ? 0.55 : 0.20)

            // 主弧
            arcShape
                .stroke(gradient, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))

            // 弧头的镜面高光
            Circle()
                .trim(from: 0.72, to: 0.765)
                .stroke(Color.white.opacity(0.90),
                        style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
                .blur(radius: 0.5)
        }
        .rotationEffect(.degrees(rotation))
    }

    private func start() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
            appear = true
        }
        withAnimation(.linear(duration: 0.95).repeatForever(autoreverses: false)) {
            rotation = 360
        }
        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
            breathe = true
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
