import AppKit
import SwiftUI

enum AirTranslateDesign {
    enum Palette {
        // Light Mode hex tokens are exposed so tests can verify WCAG 2.2 AA (>= 4.5:1) contrast ratios.
        static let lightHex: (
            accent: UInt32,
            accentBright: UInt32,
            accentSoft: UInt32,
            live: UInt32,
            liveSoft: UInt32,
            paused: UInt32,
            pausedSoft: UInt32,
            danger: UInt32,
            dangerSoft: UInt32,
            warning: UInt32,
            canvas: UInt32,
            raised: UInt32,
            raisedHover: UInt32,
            settledCard: UInt32,
            hairline: UInt32,
            hairlineStrong: UInt32,
            onAccent: UInt32
        ) = (
            accent: 0x0F6E7A,
            accentBright: 0x0D626D,
            accentSoft: 0xE6F4F6,
            live: 0x117A42,
            liveSoft: 0xE8F7EE,
            paused: 0x8A5600,
            pausedSoft: 0xFBF3E0,
            danger: 0xB82E24,
            dangerSoft: 0xFCECEB,
            warning: 0x8A5600,
            canvas: 0xF4F5F7,
            raised: 0xFFFFFF,
            raisedHover: 0xF8FAFB,
            settledCard: 0xFFFFFF,
            hairline: 0xE5E7EA,
            hairlineStrong: 0xD4D8DD,
            onAccent: 0xFFFFFF
        )

        static let darkHex: (
            accent: UInt32,
            accentBright: UInt32,
            accentSoft: UInt32,
            live: UInt32,
            liveSoft: UInt32,
            paused: UInt32,
            pausedSoft: UInt32,
            danger: UInt32,
            dangerSoft: UInt32,
            warning: UInt32,
            canvas: UInt32,
            raised: UInt32,
            raisedHover: UInt32,
            settledCard: UInt32,
            hairline: UInt32,
            hairlineStrong: UInt32,
            onAccent: UInt32
        ) = (
            accent: 0x38C2CF,
            accentBright: 0x54CFDA,
            accentSoft: 0x183A3F,
            live: 0x3DD37F,
            liveSoft: 0x17372A,
            paused: 0xF2B53D,
            pausedSoft: 0x3B3018,
            danger: 0xFF6B5E,
            dangerSoft: 0x40211F,
            warning: 0xF2B53D,
            canvas: 0x121417,
            raised: 0x1B1E23,
            raisedHover: 0x22262C,
            settledCard: 0x16191E,
            hairline: 0x2B3037,
            hairlineStrong: 0x3A414A,
            onAccent: 0x07191B
        )

        static let accent = dynamicColor(light: lightHex.accent, dark: darkHex.accent)
        static let accentBright = dynamicColor(light: lightHex.accentBright, dark: darkHex.accentBright)
        static let accentSoft = dynamicColor(light: lightHex.accentSoft, dark: darkHex.accentSoft)
        static let live = dynamicColor(light: lightHex.live, dark: darkHex.live)
        static let liveSoft = dynamicColor(light: lightHex.liveSoft, dark: darkHex.liveSoft)
        static let paused = dynamicColor(light: lightHex.paused, dark: darkHex.paused)
        static let pausedSoft = dynamicColor(light: lightHex.pausedSoft, dark: darkHex.pausedSoft)
        static let pausedFill = paused.opacity(0.14)
        static let danger = dynamicColor(light: lightHex.danger, dark: darkHex.danger)
        static let dangerSoft = dynamicColor(light: lightHex.dangerSoft, dark: darkHex.dangerSoft)
        static let dangerFill = danger.opacity(0.14)
        static let warning = dynamicColor(light: lightHex.warning, dark: darkHex.warning)
        static let canvas = dynamicColor(light: lightHex.canvas, dark: darkHex.canvas)
        static let raised = dynamicColor(light: lightHex.raised, dark: darkHex.raised)
        static let raisedHover = dynamicColor(light: lightHex.raisedHover, dark: darkHex.raisedHover)
        static let settledCard = dynamicColor(light: lightHex.settledCard, dark: darkHex.settledCard)
        static let hairline = dynamicColor(light: lightHex.hairline, dark: darkHex.hairline)
        static let hairlineStrong = dynamicColor(light: lightHex.hairlineStrong, dark: darkHex.hairlineStrong)
        static let textPrimary = Color(nsColor: .labelColor)
        static let textSecondary = Color(nsColor: .secondaryLabelColor)
        static let textTertiary = Color(nsColor: .tertiaryLabelColor)
        static let onAccent = dynamicColor(light: lightHex.onAccent, dark: darkHex.onAccent)
        static let shadow = dynamicColor(light: 0x000000, dark: 0x000000)
        static let topHighlight = dynamicColor(light: 0xFFFFFF, dark: 0xFFFFFF)
        static let floatingScrimTop = dynamicColor(light: 0x172126, dark: 0x080B0D)
        static let floatingScrimBottom = dynamicColor(light: 0x0C1114, dark: 0x020405)
        static let floatingTextPrimary = Color.white
        static let floatingTextSecondary = Color.white.opacity(0.82)
        static let floatingOutline = Color.white.opacity(0.12)
        static let floatingShadow = Color.black.opacity(0.72)
        static let transparent = Color.clear
        static let maskOpaque = Color.black

        private static func dynamicColor(light: UInt32, dark: UInt32) -> Color {
            Color(nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return nsColor(hex: isDark ? dark : light)
            })
        }

        private static func nsColor(hex: UInt32) -> NSColor {
            NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        }
    }

    enum Typography {
        static let captionTranslation = Font.title2.weight(.medium)
        static let captionOriginal = Font.body
        static let stageTitle = Font.title3.weight(.semibold)
        static let label = Font.callout.weight(.medium)
        static let meta = Font.caption
        static let sectionLabel = Font.caption2.weight(.semibold)
        static let consolePrimary = Font.body.weight(.semibold)
        static let settingsTitle = Font.title2.weight(.semibold)
        static let libraryRowTitle = Font.body.weight(.medium)
    }

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    enum Radius {
        static let control: CGFloat = 8
        static let surface: CGFloat = 12
        static let console: CGFloat = 18
    }

    enum Elevation {
        static let floatingRadius: CGFloat = 24
        static let floatingY: CGFloat = 8
        static let floatingOpacity: Double = 0.16
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.14)
        static let state = Animation.spring(response: 0.28, dampingFraction: 0.86)
        static let enter = Animation.easeOut(duration: 0.22)
    }

    static let mainWindowMinimumWidth: CGFloat = 900
    static let mainWindowMinimumHeight: CGFloat = 560
    static let settingsWindowMinimumWidth: CGFloat = 900
    static let settingsWindowMinimumHeight: CGFloat = 650
    static let libraryMinimumWidth: CGFloat = 740
    static let libraryIdealWidth: CGFloat = 960
    static let libraryMinimumHeight: CGFloat = 520
    static let libraryIdealHeight: CGFloat = 620
    static let sidebarMinimum: CGFloat = 260
    static let sidebarIdeal: CGFloat = 280
    static let sidebarMaximum: CGFloat = 300
    static let settingsSidebarMinimum: CGFloat = 220
    static let settingsSidebarIdeal: CGFloat = 240
    static let settingsSidebarMaximum: CGFloat = 260
    static let settingsDetailMaximum: CGFloat = 760
    static let transcriptPairBreakpoint: CGFloat = 620
    static let settingsRowBreakpoint: CGFloat = 680
    static let libraryEditorBreakpoint: CGFloat = 620
    static let transcriptPaneMinimum: CGFloat = 280
    static let workspacePadding: CGFloat = Spacing.lg
    static let sectionSpacing: CGFloat = Spacing.md
    static let rowSpacing: CGFloat = Spacing.xs
    static let controlRadius: CGFloat = Radius.control
    static let surfaceRadius: CGFloat = Radius.surface
    static let iconSmall: CGFloat = 13
    static let iconRegular: CGFloat = 16
    static let iconLarge: CGFloat = 20
    static let separator = Palette.hairline
    static let quietFill = Palette.raisedHover
    static let selectedFill = Palette.accentSoft
}

private struct AirTranslateSurfaceModifier: ViewModifier {
    let isEmphasized: Bool

    func body(content: Content) -> some View {
        content
            .background(
                isEmphasized ? AirTranslateDesign.Palette.accentSoft : AirTranslateDesign.Palette.raised,
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.surfaceRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.surfaceRadius, style: .continuous)
                    .strokeBorder(AirTranslateDesign.Palette.hairline)
            }
    }
}

extension View {
    func airTranslateSurface(isEmphasized: Bool = false) -> some View {
        modifier(AirTranslateSurfaceModifier(isEmphasized: isEmphasized))
    }

    func airTranslateInteractiveSurface(
        isSelected: Bool = false,
        tint: Color = AirTranslateDesign.Palette.accent
    ) -> some View {
        modifier(AirTranslateInteractiveSurfaceModifier(isSelected: isSelected, tint: tint))
    }
}

private struct AirTranslateInteractiveSurfaceModifier: ViewModifier {
    let isSelected: Bool
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content
            .background(
                backgroundColor,
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.controlRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.controlRadius, style: .continuous)
                    .strokeBorder(borderColor)
            }
            .onHover { isHovering = $0 }
            .animation(reduceMotion ? nil : AirTranslateDesign.Motion.quick, value: isHovering)
    }

    private var backgroundColor: Color {
        if isSelected {
            return AirTranslateDesign.Palette.accentSoft
        }
        return isHovering ? AirTranslateDesign.Palette.raisedHover : Color.clear
    }

    private var borderColor: Color {
        if isSelected {
            return tint
        }
        return isHovering ? AirTranslateDesign.Palette.hairlineStrong : .clear
    }
}

struct AirTranslatePressButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.985 : 1))
            .opacity(configuration.isPressed ? 0.78 : 1)
            .animation(reduceMotion ? nil : AirTranslateDesign.Motion.quick, value: configuration.isPressed)
    }
}

private struct AirStageBlockModifier: ViewModifier {
    let isLive: Bool

    func body(content: Content) -> some View {
        content
            .padding(AirTranslateDesign.Spacing.md)
            .background(
                isLive ? AirTranslateDesign.Palette.raised : AirTranslateDesign.Palette.settledCard.opacity(0.75),
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
            )
            .overlay(alignment: .leading) {
                if isLive {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(AirTranslateDesign.Palette.accent)
                        .frame(width: 3)
                        .padding(.vertical, AirTranslateDesign.Spacing.sm)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                    .strokeBorder(
                        isLive
                            ? AirTranslateDesign.Palette.accent.opacity(0.32)
                            : AirTranslateDesign.Palette.hairline.opacity(0.65)
                    )
            }
    }
}

private struct AirConsoleSurfaceModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.console, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.console, style: .continuous)
                    .strokeBorder(AirTranslateDesign.Palette.hairlineStrong)
            }
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(AirTranslateDesign.Palette.topHighlight)
                    .frame(height: 1)
                    .opacity(0.08)
                    .clipShape(RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.console, style: .continuous))
            }
            .shadow(
                color: AirTranslateDesign.Palette.shadow.opacity(AirTranslateDesign.Elevation.floatingOpacity),
                radius: AirTranslateDesign.Elevation.floatingRadius,
                y: AirTranslateDesign.Elevation.floatingY
            )
    }
}

private struct AirRaisedSurfaceModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                AirTranslateDesign.Palette.raised,
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                    .strokeBorder(AirTranslateDesign.Palette.hairline)
            }
    }
}

private struct AirFocusRingModifier: ViewModifier {
    let cornerRadius: CGFloat
    let externalFocus: FocusState<Bool>.Binding?
    @FocusState private var internalFocus: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if let externalFocus {
            focusRing(
                content.focused(externalFocus),
                isFocused: externalFocus.wrappedValue
            )
        } else {
            focusRing(
                content.focused($internalFocus),
                isFocused: internalFocus
            )
        }
    }

    private func focusRing<FocusedContent: View>(
        _ content: FocusedContent,
        isFocused: Bool
    ) -> some View {
        content
            .focusEffectDisabled()
            .overlay {
                if isFocused {
                    RoundedRectangle(cornerRadius: cornerRadius + 2, style: .continuous)
                        .stroke(AirTranslateDesign.Palette.accent, lineWidth: 2)
                        .padding(-2)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}

extension View {
    func airStageBlock(isLive: Bool) -> some View {
        modifier(AirStageBlockModifier(isLive: isLive))
    }

    func airConsoleSurface() -> some View {
        modifier(AirConsoleSurfaceModifier())
    }

    func airRaisedSurface() -> some View {
        modifier(AirRaisedSurfaceModifier())
    }

    func airFocusRing(
        cornerRadius: CGFloat = AirTranslateDesign.Radius.control,
        focus: FocusState<Bool>.Binding? = nil
    ) -> some View {
        modifier(AirFocusRingModifier(cornerRadius: cornerRadius, externalFocus: focus))
    }
}

enum AirPillButtonKind {
    case start
    case stop
    case paused
}

struct AirPillButtonStyle: ButtonStyle {
    let kind: AirPillButtonKind
    var minWidth: CGFloat = 112
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AirTranslateDesign.Typography.consolePrimary)
            .foregroundStyle(foreground)
            .padding(.horizontal, AirTranslateDesign.Spacing.md)
            .frame(minWidth: minWidth, minHeight: 40)
            .background(background, in: Capsule())
            .overlay {
                Capsule().strokeBorder(border, lineWidth: 1)
            }
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.975 : 1))
            .animation(reduceMotion ? nil : AirTranslateDesign.Motion.quick, value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .start: AirTranslateDesign.Palette.onAccent
        case .stop: AirTranslateDesign.Palette.danger
        case .paused: AirTranslateDesign.Palette.paused
        }
    }

    private var background: AnyShapeStyle {
        switch kind {
        case .start:
            AnyShapeStyle(
                LinearGradient(
                    colors: [AirTranslateDesign.Palette.accent, AirTranslateDesign.Palette.accentBright],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        case .stop:
            AnyShapeStyle(AirTranslateDesign.Palette.dangerFill)
        case .paused:
            AnyShapeStyle(AirTranslateDesign.Palette.pausedFill)
        }
    }

    private var border: Color {
        switch kind {
        case .start: AirTranslateDesign.Palette.accent
        case .stop: AirTranslateDesign.Palette.danger
        case .paused: AirTranslateDesign.Palette.paused
        }
    }
}

struct AirChip: View {
    let text: String
    var systemImage: String?
    var tint = AirTranslateDesign.Palette.accent

    var body: some View {
        Group {
            if let systemImage {
                Label(text, systemImage: systemImage)
            } else {
                Text(text)
            }
        }
        .font(AirTranslateDesign.Typography.meta.weight(.semibold))
        .foregroundStyle(tint)
        .lineLimit(1)
        .padding(.horizontal, AirTranslateDesign.Spacing.xs)
        .padding(.vertical, AirTranslateDesign.Spacing.xxs)
        .background(AirTranslateDesign.Palette.raisedHover, in: Capsule())
        .overlay { Capsule().strokeBorder(AirTranslateDesign.Palette.hairline) }
    }
}

struct AirIconButton: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: AirTranslateDesign.iconRegular, weight: .semibold))
            .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
            .frame(width: 36, height: 36)
            .background(
                configuration.isPressed ? AirTranslateDesign.Palette.accentSoft : AirTranslateDesign.Palette.raisedHover,
                in: Circle()
            )
            .overlay { Circle().strokeBorder(AirTranslateDesign.Palette.hairline) }
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.94 : 1))
            .animation(reduceMotion ? nil : AirTranslateDesign.Motion.quick, value: configuration.isPressed)
    }
}
