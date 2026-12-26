import AppKit
import SwiftUI

struct ScreenRecordingDragDropGuideView: View {
    let signingStatus: AppSigningStatus
    let isAllowed: Bool
    let openSettings: () -> Void
    let revealInFinder: () -> Void
    let relaunch: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDragging = false

    init(
        signingStatus: AppSigningStatus = .current(),
        isAllowed: Bool = false,
        openSettings: @escaping () -> Void,
        revealInFinder: @escaping () -> Void = {
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        },
        relaunch: @escaping () -> Void = {
            AirTranslateAppRelaunch.relaunchCurrentApp()
        }
    ) {
        self.signingStatus = signingStatus
        self.isAllowed = isAllowed
        self.openSettings = openSettings
        self.revealInFinder = revealInFinder
        self.relaunch = relaunch
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.md) {
            headerRow
            signingBadge

            if signingStatus.isRunningFromMountedVolume {
                Label(PermissionSetupCopy.mountedVolumeWarning, systemImage: "externaldrive.badge.exclamationmark")
                    .font(AirTranslateDesign.Typography.meta.weight(.semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(AirTranslateDesign.Spacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        AirTranslateDesign.Palette.pausedSoft,
                        in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                    )
            }

            interactiveStage

            if isDragging {
                Label(PermissionSetupCopy.dragStatusActive, systemImage: "arrow.up.forward.app.fill")
                    .font(AirTranslateDesign.Typography.meta.weight(.semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.accent)
                    .accessibilityLabel(PermissionSetupCopy.dragStatusActive)
            }

            actionBar
        }
        .padding(AirTranslateDesign.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            AirTranslateDesign.Palette.canvas.opacity(0.65),
            in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                .strokeBorder(
                    isDragging ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.hairline,
                    lineWidth: isDragging ? 1.5 : 1
                )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screenRecordingDragDropGuide")
    }

    private var headerRow: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xxs) {
            HStack(spacing: AirTranslateDesign.Spacing.xs) {
                Image(systemName: isAllowed ? "checkmark.shield.fill" : "hand.draw.fill")
                    .foregroundStyle(isAllowed ? AirTranslateDesign.Palette.live : AirTranslateDesign.Palette.accent)
                    .accessibilityHidden(true)

                Text(PermissionSetupCopy.dragDropTitle)
                    .font(AirTranslateDesign.Typography.label.weight(.semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }

            Text(PermissionSetupCopy.dragDropSubtitle)
                .font(AirTranslateDesign.Typography.meta)
                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var signingBadge: some View {
        let symbol: String
        let title: String
        let foreground: Color
        let background: Color

        switch signingStatus.kind {
        case .certificateSigned:
            symbol = "checkmark.seal.fill"
            title = PermissionSetupCopy.signingPersistentTitle
            foreground = AirTranslateDesign.Palette.live
            background = AirTranslateDesign.Palette.liveSoft
        case .adHoc:
            symbol = "exclamationmark.triangle.fill"
            title = PermissionSetupCopy.signingAdHocTitle
            foreground = AirTranslateDesign.Palette.warning
            background = AirTranslateDesign.Palette.pausedSoft
        case .unknown:
            symbol = "questionmark.circle"
            title = PermissionSetupCopy.signingUnknownTitle
            foreground = AirTranslateDesign.Palette.textSecondary
            background = AirTranslateDesign.Palette.raisedHover
        }

        return HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
            Text(title)
                .font(AirTranslateDesign.Typography.meta.weight(.semibold))
                .lineLimit(2)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(background, in: Capsule())
        .overlay {
            Capsule().strokeBorder(foreground.opacity(0.32), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("appSigningStatusBadge")
    }

    private var interactiveStage: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AirTranslateDesign.Spacing.sm) {
                draggableAppTile
                    .frame(width: 170)

                flowConnector
                    .frame(width: 56)

                systemSettingsPreviewCard
                    .frame(maxWidth: .infinity)
            }

            VStack(spacing: AirTranslateDesign.Spacing.sm) {
                draggableAppTile
                    .frame(maxWidth: .infinity)

                Image(systemName: "arrow.down")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AirTranslateDesign.Palette.accent)
                    .accessibilityHidden(true)

                systemSettingsPreviewCard
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var draggableAppTile: some View {
        let appIcon = NSWorkspace.shared.icon(forFile: signingStatus.bundleURL.path)
        return ZStack {
            VStack(spacing: AirTranslateDesign.Spacing.xs) {
                Image(nsImage: appIcon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 56, height: 56)
                    .shadow(color: AirTranslateDesign.Palette.shadow.opacity(0.28), radius: 8, y: 3)

                Text(signingStatus.bundleURL.lastPathComponent)
                    .font(AirTranslateDesign.Typography.meta.weight(.semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                    .lineLimit(1)

                Label(PermissionSetupCopy.dragMePill, systemImage: "hand.draw")
                    .font(AirTranslateDesign.Typography.sectionLabel)
                    .foregroundStyle(AirTranslateDesign.Palette.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(AirTranslateDesign.Palette.accentSoft, in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(AirTranslateDesign.Palette.accent.opacity(0.45), lineWidth: 1)
                    }
            }
            .padding(.vertical, AirTranslateDesign.Spacing.md)
            .padding(.horizontal, AirTranslateDesign.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 148)
            .background(
                AirTranslateDesign.Palette.raised,
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                    .strokeBorder(
                        isDragging ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.hairlineStrong,
                        lineWidth: isDragging ? 2 : 1
                    )
            }
            .scaleEffect(reduceMotion ? 1 : (isDragging ? 0.97 : 1))
            .opacity(isDragging ? 0.78 : 1)
            .animation(reduceMotion ? nil : AirTranslateDesign.Motion.quick, value: isDragging)

            // Exports Finder-identical public.file-url drag payload accepted by macOS System Settings.
            AppBundleDragSourceView(
                bundleURL: signingStatus.bundleURL,
                dragImage: appIcon,
                onDraggingChanged: { isDragging = $0 }
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(signingStatus.bundleURL.lastPathComponent), \(PermissionSetupCopy.dragMePill)")
        .accessibilityHint(PermissionSetupCopy.dragIconAccessibilityHint)
        .accessibilityIdentifier("draggableAppBundleTile")
    }

    private var flowConnector: some View {
        TimelineView(.animation(minimumInterval: 0.08, paused: reduceMotion)) { context in
            let phase = reduceMotion ? 0 : CGFloat(context.date.timeIntervalSinceReferenceDate * 18)
            HStack(spacing: 2) {
                DashedFlowLine(phase: phase)
                    .stroke(
                        AirTranslateDesign.Palette.accent,
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5], dashPhase: -phase)
                    )
                    .frame(height: 2)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AirTranslateDesign.Palette.accent)
            }
        }
        .accessibilityHidden(true)
    }

    private var systemSettingsPreviewCard: some View {
        Button(action: openSettings) {
            VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xs) {
                HStack(spacing: 6) {
                    Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 7, height: 7)
                    Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 7, height: 7)
                    Circle().fill(Color(red: 0.15, green: 0.79, blue: 0.25)).frame(width: 7, height: 7)
                    Spacer(minLength: 4)
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                    Text(PermissionSetupCopy.mockSettingsTitle)
                        .font(AirTranslateDesign.Typography.sectionLabel)
                        .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .accessibilityHidden(true)

                HStack(spacing: 8) {
                    Image(systemName: "plus.square.dashed")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AirTranslateDesign.Palette.accent)
                    Text(PermissionSetupCopy.dropHereSlot)
                        .font(AirTranslateDesign.Typography.meta.weight(.semibold))
                        .foregroundStyle(AirTranslateDesign.Palette.accent)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    AirTranslateDesign.Palette.accentSoft.opacity(0.65),
                    in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                        .strokeBorder(
                            AirTranslateDesign.Palette.accent,
                            style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                        )
                }

                HStack(spacing: 8) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: signingStatus.bundleURL.path))
                        .resizable()
                        .frame(width: 20, height: 20)
                    Text("AirTranslate")
                        .font(AirTranslateDesign.Typography.meta.weight(.medium))
                        .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                    Spacer(minLength: 0)
                    Capsule()
                        .fill(AirTranslateDesign.Palette.live)
                        .frame(width: 28, height: 16)
                        .overlay(alignment: .trailing) {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 12, height: 12)
                                .padding(2)
                        }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    AirTranslateDesign.Palette.canvas.opacity(0.75),
                    in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                )
                .accessibilityHidden(true)

                HStack {
                    Spacer(minLength: 0)
                    Label(PermissionSetupCopy.mockSettingsHint, systemImage: "arrow.up.right.square")
                        .font(AirTranslateDesign.Typography.sectionLabel)
                        .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                }
            }
            .padding(AirTranslateDesign.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading)
            .background(
                AirTranslateDesign.Palette.raised,
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                    .strokeBorder(
                        isDragging ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.hairlineStrong,
                        lineWidth: isDragging ? 1.5 : 1
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous))
        }
        .buttonStyle(.plain)
        .airFocusRing(cornerRadius: AirTranslateDesign.Radius.surface)
        .accessibilityLabel("\(PermissionSetupCopy.mockSettingsTitle), \(PermissionSetupCopy.mockSettingsHint)")
        .accessibilityIdentifier("systemSettingsDropPreviewCard")
    }

    private var actionBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AirTranslateDesign.Spacing.xs) {
                actionButtons
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xs) {
                actionButtons
            }
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        Button(action: openSettings) {
            Label(PermissionSetupCopy.stepOpenSettings, systemImage: "gearshape.fill")
                .foregroundStyle(AirTranslateDesign.Palette.onAccent)
        }
        .buttonStyle(.borderedProminent)
        .tint(AirTranslateDesign.Palette.accent)
        .controlSize(.small)
        .accessibilityIdentifier("openScreenRecordingFromGuide")

        Button(action: revealInFinder) {
            Label(PermissionSetupCopy.stepShowInFinder, systemImage: "folder")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .accessibilityIdentifier("showInFinderFromGuide")

        Button(action: relaunch) {
            Label(PermissionSetupCopy.stepRelaunch, systemImage: "arrow.clockwise")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .accessibilityIdentifier("relaunchFromPermissionGuide")
    }
}

private struct DashedFlowLine: Shape {
    var phase: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

private struct AppBundleDragSourceView: NSViewRepresentable {
    let bundleURL: URL
    let dragImage: NSImage
    let onDraggingChanged: (Bool) -> Void

    func makeNSView(context: Context) -> NativeBundleDragView {
        let view = NativeBundleDragView()
        view.bundleURL = bundleURL
        view.dragImage = dragImage
        view.onDraggingChanged = onDraggingChanged
        return view
    }

    func updateNSView(_ nsView: NativeBundleDragView, context: Context) {
        nsView.bundleURL = bundleURL
        nsView.dragImage = dragImage
        nsView.onDraggingChanged = onDraggingChanged
    }
}

private final class NativeBundleDragView: NSView, NSDraggingSource {
    var bundleURL: URL?
    var dragImage: NSImage?
    var onDraggingChanged: ((Bool) -> Void)?
    private var trackingArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .cursorUpdate],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func cursorUpdate(with event: NSEvent) {
        NSCursor.openHand.set()
    }

    override func mouseDown(with event: NSEvent) {
        guard let bundleURL else { return }
        let draggingItem = NSDraggingItem(pasteboardWriter: bundleURL as NSURL)
        let imageSize = NSSize(width: 56, height: 56)
        let image = (dragImage?.copy() as? NSImage) ?? NSWorkspace.shared.icon(forFile: bundleURL.path)
        image.size = imageSize
        let location = convert(event.locationInWindow, from: nil)
        let dragFrame = NSRect(
            x: location.x - imageSize.width / 2,
            y: location.y - imageSize.height / 2,
            width: imageSize.width,
            height: imageSize.height
        )
        draggingItem.setDraggingFrame(dragFrame, contents: image)
        NSCursor.closedHand.push()
        onDraggingChanged?(true)
        beginDraggingSession(with: [draggingItem], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .link] : .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        NSCursor.pop()
        onDraggingChanged?(false)
    }
}
