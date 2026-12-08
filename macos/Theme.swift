import SwiftUI

// DESIGN.md tokens ("Sky Blue aluminium"). Light is the machine itself; dark is the same machine at night.
struct Palette {
    let bg, surface1, surface2, surface3: Color
    let hairline, highlight: Color
    let text, textMuted, textFaint: Color
    let signal, signalSoft, onSignal, ok, err: Color
    let shadow: Color      // tight raised-surface shadow
    let inset: Color       // inner top shade of recessed wells
    let knob: Color        // switch / slider thumb on a neutral track

    static let dark = Palette(
        bg: hex(0x0B0F14), surface1: hex(0x121921), surface2: hex(0x19222C), surface3: hex(0x232E3A),
        hairline: rgba(200, 225, 255, 0.08), highlight: rgba(220, 236, 255, 0.06),
        text: hex(0xEAF1F8), textMuted: hex(0x8696A8), textFaint: hex(0x4B5868),
        signal: hex(0x8CC8F5), signalSoft: rgba(140, 200, 245, 0.14), onSignal: hex(0x0B1A28),
        ok: hex(0x7BD88F), err: hex(0xFF6B6B),
        shadow: .black.opacity(0.4), inset: .black.opacity(0.5), knob: hex(0xEAF1F8)
    )

    static let light = Palette(
        bg: hex(0xE6ECF2), surface1: hex(0xF1F5F9), surface2: hex(0xFBFCFE), surface3: hex(0xD8E1EA),
        hairline: rgba(28, 52, 80, 0.11), highlight: .white.opacity(0.95),
        text: hex(0x16212C), textMuted: hex(0x5A6B7D), textFaint: hex(0xA0AFBE),
        signal: hex(0x2F7FC6), signalSoft: rgba(47, 127, 198, 0.12), onSignal: hex(0xFFFFFF),
        ok: hex(0x2F9E4F), err: hex(0xD93A3A),
        shadow: rgba(28, 52, 80, 0.10), inset: rgba(28, 52, 80, 0.08), knob: hex(0xFFFFFF)
    )

    static func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> Color {
        Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: a)
    }

    static func hex(_ value: UInt32) -> Color {
        Color(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.dark
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

enum Motion {
    static let press = Animation.easeOut(duration: 0.09)
    static let release = Animation.spring(response: 0.18, dampingFraction: 0.72)
    static let state = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.2)
}

// MARK: - Surfaces

/// Raised: surface-2 fill, hairline border, 1px highlight on the top inner edge, tight shadow.
struct RaisedSurface: ViewModifier {
    @Environment(\.palette) private var p
    var radius: CGFloat
    var fill: Color?
    var border: Color?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background(
            shape.fill(fill ?? p.surface2)
                .overlay(
                    shape.inset(by: 0.5).stroke(
                        LinearGradient(colors: [p.highlight, .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.2)),
                        lineWidth: 1
                    )
                )
                .overlay(shape.strokeBorder(border ?? p.hairline, lineWidth: 1))
                .shadow(color: p.shadow, radius: 1, x: 0, y: 1)
        )
    }
}

/// Recessed well (readout display, slider track): darker than the panel, shaded at the top.
struct RecessedSurface: ViewModifier {
    @Environment(\.palette) private var p
    var radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background(
            shape.fill(p.bg)
                .overlay(
                    shape.inset(by: 0.5).stroke(
                        LinearGradient(colors: [p.inset, .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.3)),
                        lineWidth: 1
                    )
                )
                .overlay(shape.strokeBorder(p.hairline, lineWidth: 1))
        )
    }
}

extension View {
    func raised(radius: CGFloat = 10, fill: Color? = nil, border: Color? = nil) -> some View {
        modifier(RaisedSurface(radius: radius, fill: fill, border: border))
    }

    func recessed(radius: CGFloat = 10) -> some View {
        modifier(RecessedSurface(radius: radius))
    }
}

// MARK: - Type

/// Small engraved panel label: 10pt, 600, +0.06em, uppercase, muted.
struct Engraved: View {
    @Environment(\.palette) private var p
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.6)
            .foregroundColor(p.textMuted)
    }
}

extension Font {
    static func readout(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
    }
}

// MARK: - Controls

/// Status LED: lit (accent colour) or dark, set in a thin bezel.
struct LED: View {
    @Environment(\.palette) private var p
    var color: Color?
    var size: CGFloat = 8

    var body: some View {
        Circle()
            .fill(color ?? p.surface3)
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(color == nil ? p.hairline : .black.opacity(0.15), lineWidth: 1))
            .padding(2)
            .background(Circle().fill(color?.opacity(0.18) ?? .clear))
    }
}

/// Hardware-style switch: recessed track that lights up in `signal`, raised knob.
struct KeySwitch: View {
    @Environment(\.palette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let label: String
    @Binding var isOn: Bool
    var large = false

    var body: some View {
        let width: CGFloat = large ? 52 : 36
        let height: CGFloat = large ? 30 : 20
        let knob = height - 6

        Button { isOn.toggle() } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(isOn ? p.signal : p.surface3)
                    .overlay(Capsule(style: .continuous).strokeBorder(isOn ? .black.opacity(0.12) : p.hairline, lineWidth: 1))
                    .overlay(
                        Capsule(style: .continuous).inset(by: 0.5).stroke(
                            LinearGradient(colors: [p.inset, .clear], startPoint: .top, endPoint: .center), lineWidth: 1
                        )
                    )
                Circle()
                    .fill(isOn ? p.onSignal : p.knob)
                    .overlay(Circle().strokeBorder(.black.opacity(0.10), lineWidth: 0.5))
                    .shadow(color: .black.opacity(0.35), radius: 1, x: 0, y: 1)
                    .frame(width: knob, height: knob)
                    .padding(3)
            }
            .frame(width: width, height: height)
            .animation(reduceMotion ? nil : Motion.state, value: isOn)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "Pornit" : "Oprit")
        .accessibilityAddTraits(.isButton)
    }
}

/// Press down to 0.97 in 90ms, spring back in ~180ms.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(configuration.isPressed ? Motion.press : Motion.release, value: configuration.isPressed)
    }
}

/// Footer and call-to-action buttons. `.ink` is the strong neutral CTA (accent stays reserved for "on").
struct PanelButtonStyle: ButtonStyle {
    enum Kind { case raised, ink }
    @Environment(\.palette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var kind: Kind = .raised

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(kind == .ink ? p.bg : p.text)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .raised(radius: 6, fill: fill(pressed: configuration.isPressed))
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(configuration.isPressed ? Motion.press : Motion.release, value: configuration.isPressed)
    }

    private func fill(pressed: Bool) -> Color {
        switch kind {
        case .raised: return pressed ? p.surface3 : p.surface2
        case .ink: return pressed ? p.text.opacity(0.85) : p.text
        }
    }
}
