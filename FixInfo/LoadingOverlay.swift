import AppKit
import SwiftUI

final class LoadingOverlay {
    private var window: NSWindow?
    private var toastWindow: NSWindow?
    private var trackingTimer: Timer?
    private var isShowing = false
    
    private let overlaySize: CGFloat = 44
    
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
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
            window.hidesOnDeactivate = false
            window.isReleasedWhenClosed = false
            window.alphaValue = 1
            
            let hostingView = NSHostingView(rootView: LoadingView())
            hostingView.frame = NSRect(x: 0, y: 0, width: self.overlaySize, height: self.overlaySize)
            hostingView.wantsLayer = true
            
            window.contentView = hostingView
            
            let mouseLocation = NSEvent.mouseLocation
            let rawOrigin = NSPoint(
                x: mouseLocation.x + 16,
                y: mouseLocation.y - self.overlaySize - 8
            )
            let alignedOrigin = self.alignedPoint(rawOrigin, for: window)
            window.setFrameOrigin(alignedOrigin)
            
            window.orderFrontRegardless()
            self.window = window
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.startMouseTracking()
            }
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
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().alphaValue = 0
            } completionHandler: {
                window.orderOut(nil)
                self.window = nil
                self.isShowing = false
            }
        }
    }
    
    func showError(_ message: String) {
        hide()

        DispatchQueue.main.async {
            // 关掉上一条还未消失的 toast
            self.dismissToast(animated: false)

            guard let screen = NSScreen.main else { return }
            let screenFrame = screen.visibleFrame

            let toastWidth: CGFloat = 310
            let toastHeight: CGFloat = 72

            let finalOrigin = NSPoint(
                x: screenFrame.midX - toastWidth / 2,
                y: screenFrame.maxY - 90
            )
            let startOrigin = NSPoint(x: finalOrigin.x, y: finalOrigin.y + 18)

            let hostingView = NSHostingView(rootView: ToastView(message: message))
            hostingView.frame = NSRect(x: 0, y: 0, width: toastWidth, height: toastHeight)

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
            window.hasShadow = true    // 系统阴影跟随 alpha 通道，不受窗口边界截断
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
                ctx.duration = 0.28
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().alphaValue = 1
                window.animator().setFrameOrigin(finalOrigin)
            }

            // 自动退场：渐隐 + 上移
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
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
                ctx.duration = 0.22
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
    
    private func startMouseTracking() {
        stopMouseTracking()
        
        trackingTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.updatePosition()
        }
        
        if let trackingTimer = trackingTimer {
            RunLoop.main.add(trackingTimer, forMode: .common)
        }
    }
    
    private func stopMouseTracking() {
        trackingTimer?.invalidate()
        trackingTimer = nil
    }
    
    private func updatePosition() {
        guard let window = window else { return }
        
        let mouseLocation = NSEvent.mouseLocation
        let rawOrigin = NSPoint(
            x: mouseLocation.x + 16,
            y: mouseLocation.y - window.frame.height - 8
        )
        let newOrigin = alignedPoint(rawOrigin, for: window)
        
        if window.frame.origin != newOrigin {
            window.setFrameOrigin(newOrigin)
        }
    }
    
    private func alignedPoint(_ point: NSPoint, for window: NSWindow) -> NSPoint {
        let scale = window.screen?.backingScaleFactor
            ?? NSScreen.main?.backingScaleFactor
            ?? 2.0
        
        return NSPoint(
            x: round(point.x * scale) / scale,
            y: round(point.y * scale) / scale
        )
    }
}

struct LoadingView: View {
    @State private var rotation: Double = 0
    @State private var opacity: Double = 0
    
    private let green = Color(red: 0.0, green: 0.7, blue: 0.15)
    
    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: 4)
                .frame(width: 28, height: 28)

            Circle()
                .trim(from: 0, to: 0.72)
                .stroke(
                    green,
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .frame(width: 28, height: 28)
                .rotationEffect(.degrees(rotation))
        }
        .frame(width: 44, height: 44)
        .opacity(opacity)
        .drawingGroup(opaque: false, colorMode: .linear)
        .onAppear {
            withAnimation(.easeIn(duration: 0.12)) {
                opacity = 1
            }
            
            withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        }
    }
}

struct ToastView: View {
    let message: String

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(.orange)

            Text(message)
                .font(.system(size: 13))
                .foregroundColor(.primary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial)
        .cornerRadius(13)
    }
}
