import AppKit
import SwiftUI

/// Frosted-glass `NSPanel` that floats above every app (including fullscreen ones) without taking keyboard focus.
final class PopupController {
    static let size = NSSize(width: 372, height: 124)

    private var panel: NSPanel?
    private var model: PopupModel?
    private var timer: Timer?
    private var elapsed: TimeInterval = 0
    private var lastTick = Date()
    private var activity: NSObjectProtocol?
    private var hovering = false
    private var finished = false
    private var duration: TimeInterval = 25
    private var onFinish: ((Outcome) -> Void)?

    enum Outcome { case done, snoozed, dismissed, timedOut, replaced }

    var isShowing: Bool { panel != nil && !finished }

    func show(message: Message, sips: Int, settings: Settings, onFinish: @escaping (Outcome) -> Void) {
        discardCurrent()

        finished = false
        elapsed = 0
        lastTick = Date()
        hovering = false
        // Keep timers/animations accurate while a reminder is on screen (no App Nap throttling).
        activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "Showing a water reminder")
        duration = TimeInterval(settings.popupSeconds)
        self.onFinish = onFinish

        let model = PopupModel(message: message, sips: sips, snoozeMinutes: settings.snoozeMinutes)
        model.showsProgress = !settings.stayUntilDismissed
        self.model = model

        let size = Self.size
        let frames = Self.frames(corner: settings.corner, screenChoice: settings.screen, size: size)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        let panel = NSPanel(contentRect: reduceMotion ? frames.target : frames.start,
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        let fx = HoverEffectView(frame: NSRect(origin: .zero, size: size))
        fx.material = .hudWindow
        fx.blendingMode = .behindWindow
        fx.state = .active
        fx.wantsLayer = true
        fx.layer?.cornerRadius = 22
        fx.layer?.cornerCurve = .continuous
        fx.layer?.masksToBounds = true
        fx.layer?.borderWidth = 0.5
        fx.layer?.borderColor = NSColor.white.withAlphaComponent(0.25).cgColor
        fx.onHover = { [weak self] inside in self?.hovering = inside }

        let host = FirstMouseHostingView(rootView: PopupView(
            model: model,
            onDone: { [weak self] in self?.close(outcome: .done, animated: true) },
            onSnooze: { [weak self] in self?.close(outcome: .snoozed, animated: true) },
            onDismiss: { [weak self] in self?.close(outcome: .dismissed, animated: true) }))
        host.frame = fx.bounds
        host.autoresizingMask = [.width, .height]
        fx.addSubview(host)
        panel.contentView = fx
        self.panel = panel

        panel.alphaValue = reduceMotion ? 0 : 1
        panel.orderFrontRegardless()
        if settings.sound != .none { NSSound(named: NSSound.Name(settings.sound.rawValue))?.play() }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: "\(message.title). \(message.body)",
                                        .priority: NSAccessibilityPriorityLevel.high.rawValue])

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = reduceMotion ? 0.2 : 0.45
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1.0)
            if reduceMotion { panel.animator().alphaValue = 1 } else { panel.animator().setFrame(frames.target, display: true) }
        }

        let step = 1.0 / 20
        timer = Timer.scheduledTimer(withTimeInterval: step, repeats: true) { [weak self] _ in
            guard let self, !self.finished else { return }
            // Wall-clock deltas, so a throttled timer can never stretch the display time.
            let now = Date()
            let delta = now.timeIntervalSince(self.lastTick)
            self.lastTick = now
            if self.hovering || settings.stayUntilDismissed { return }   // hovering pauses the countdown
            self.elapsed += delta
            self.model?.progress = max(0, 1 - self.elapsed / self.duration)
            if self.elapsed >= self.duration { self.close(outcome: .timedOut, animated: true) }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func updateSips(_ n: Int) { model?.sips = n }

    /// Removes any popup that is still on screen (even mid fade-out) so a new one can take its place.
    private func discardCurrent() {
        timer?.invalidate(); timer = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
        model = nil
        onFinish = nil
        finished = true
    }

    func close(outcome: Outcome, animated: Bool) {
        guard let panel, !finished else { return }
        finished = true
        timer?.invalidate()
        timer = nil
        let callback = onFinish
        onFinish = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        let teardown = { [weak self] in
            panel.orderOut(nil)
            panel.contentView = nil
            // A newer popup may already own these references; only clear what is still ours.
            if let self, self.panel === panel { self.panel = nil; self.model = nil }
        }
        if animated {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.3
                panel.animator().alphaValue = 0
            }, completionHandler: teardown)
        } else {
            teardown()
        }
        callback?(outcome)
    }

    // MARK: Geometry

    static func frames(corner: PopupCorner, screenChoice: ScreenChoice, size: NSSize) -> (start: NSRect, target: NSRect) {
        let screen: NSScreen
        if screenChoice == .cursor,
           let s = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) {
            screen = s
        } else {
            screen = NSScreen.main ?? NSScreen.screens[0]
        }
        let vf = screen.visibleFrame
        let x = corner.isLeft ? vf.minX + 16 : vf.maxX - size.width - 16
        let y = corner.isTop ? vf.maxY - size.height - 12 : vf.minY + 12
        let startX = corner.isLeft ? vf.minX - size.width : vf.maxX
        return (NSRect(x: startX, y: y, width: size.width, height: size.height),
                NSRect(x: x, y: y, width: size.width, height: size.height))
    }
}

/// Visual-effect view that reports mouse enter/exit even though the panel never becomes key.
final class HoverEffectView: NSVisualEffectView {
    var onHover: ((Bool) -> Void)?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    override func mouseEntered(with event: NSEvent) { onHover?(true) }
    override func mouseExited(with event: NSEvent) { onHover?(false) }
}

/// Lets the very first click land on SwiftUI buttons inside a non-activating panel.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
