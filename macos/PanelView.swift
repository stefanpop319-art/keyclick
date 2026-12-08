import SwiftUI

/// Root of the status-item panel. Picks the DESIGN.md palette from the colour scheme.
struct PanelView: View {
    static let width: CGFloat = 340
    @ObservedObject var model: AppModel
    let version: String
    let openAccessibility: () -> Void
    let quit: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        PanelContent(model: model, version: version, openAccessibility: openAccessibility, quit: quit)
            .environment(\.palette, scheme == .dark ? .dark : .light)
    }
}

private struct PanelContent: View {
    @ObservedObject var model: AppModel
    let version: String
    let openAccessibility: () -> Void
    let quit: () -> Void
    @Environment(\.palette) private var p

    var body: some View {
        // Natural height when it fits; a scroll view when the screen is too short for it.
        ViewThatFits(in: .vertical) {
            stack
            ScrollView(.vertical, showsIndicators: false) { stack }
        }
        .frame(width: PanelView.width)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(p.surface1)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous).inset(by: 0.5).stroke(
                        LinearGradient(colors: [p.highlight, .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.08)),
                        lineWidth: 1
                    )
                )
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(p.hairline, lineWidth: 1))
        )
    }

    private var stack: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.bottom, 16)
            if !model.isTrusted {
                PermissionBanner(open: openAccessibility).padding(.bottom, 16)
            }
            profiles.padding(.bottom, 24)
            VolumeSection(model: model).padding(.bottom, 24)
            options.padding(.bottom, 16)
            footer
        }
        .padding(16)
    }

    // MARK: Header: wordmark, live LED, master switch

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("KeyClick")
                        .font(.system(size: 22, weight: .semibold, design: .serif))
                        .foregroundColor(p.text)
                    LED(color: model.isLive ? p.signal : nil)
                        .accessibilityLabel(model.isLive ? "Activ" : "Inactiv")
                }
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(p.textMuted)
            }
            Spacer(minLength: 12)
            KeySwitch(label: "Sunet tastatură", isOn: $model.isEnabled, large: true)
        }
    }

    private var subtitle: String {
        if !model.isEnabled { return "Oprit. Tastele sunt silențioase." }
        if !model.isTrusted { return "Așteaptă permisiunea Accessibility" }
        return "Activ · \(model.activePack?.name ?? "")"
    }

    // MARK: Sound profiles (the hero)

    private var profiles: some View {
        VStack(alignment: .leading, spacing: 8) {
            Engraved("Profil sunet")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(availablePacks, id: \.id) { pack in
                    PackCard(
                        pack: pack,
                        isSelected: pack.id == model.activePackId,
                        isLive: model.isLive,
                        levels: model.signatures[pack.id] ?? [],
                        pulse: model.pulse
                    ) { model.selectPack(pack.id) }
                }
            }
        }
    }

    // MARK: Options

    private var options: some View {
        VStack(spacing: 0) {
            OptionRow(title: "Sunet și la click mouse") {
                KeySwitch(label: "Sunet și la click mouse", isOn: $model.playOnMouseClick)
            }
            Rectangle().fill(p.hairline).frame(height: 1)
            OptionRow(title: "Pornește la login") {
                KeySwitch(
                    label: "Pornește la login",
                    isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) })
                )
                .disabled(!model.canManageLoginItem)
                .opacity(model.canManageLoginItem ? 1 : 0.45)
            }
            if model.loginNeedsApproval {
                HStack(spacing: 8) {
                    Text("Aprobă KeyClick în Setări › Elemente login.")
                        .font(.system(size: 11))
                        .foregroundColor(p.textMuted)
                    Spacer(minLength: 4)
                    Button("Deschide") { model.openLoginItemsSettings() }
                        .buttonStyle(PanelButtonStyle())
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
            if let message = model.loginMessage {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundColor(p.err)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
            }
            if model.isTrusted {
                Rectangle().fill(p.hairline).frame(height: 1)
                HStack(spacing: 8) {
                    LED(color: p.ok, size: 6)
                    Text("Accessibility activ")
                        .font(.system(size: 13))
                        .foregroundColor(p.text)
                    Spacer()
                    Text("Tastele se aud")
                        .font(.system(size: 11))
                        .foregroundColor(p.textMuted)
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .accessibilityElement(children: .combine)
            }
        }
        .raised(radius: 10)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 8) {
            Button("Testează sunetul") { model.testSound() }
                .buttonStyle(PanelButtonStyle())
            Spacer()
            Text("v\(version)")
                .font(.readout(10))
                .foregroundColor(p.textFaint)
            Button(action: quit) {
                HStack(spacing: 6) {
                    Text("Închide")
                    Text("⌘Q").font(.readout(10)).foregroundColor(p.textMuted)
                }
            }
            .buttonStyle(PanelButtonStyle())
            .accessibilityLabel("Închide KeyClick")
        }
    }
}

// MARK: - Pack card

private struct PackCard: View {
    let pack: SoundPack
    let isSelected: Bool
    let isLive: Bool
    let levels: [CGFloat]
    let pulse: KeyPulse
    let action: () -> Void
    @Environment(\.palette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    // Only the active profile observes the keystroke pulse.
                    if isSelected && isLive && !reduceMotion {
                        PulsingSignature(pulse: pulse, levels: levels, color: barColor)
                    } else {
                        Signature(levels: levels, color: barColor, flash: 0)
                    }
                    Spacer(minLength: 4)
                    LED(color: isSelected ? p.signal : nil, size: 6)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(pack.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(p.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(pack.character)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(p.textMuted)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .raised(radius: 10, fill: isSelected ? p.signalSoft : nil, border: isSelected ? p.signal.opacity(0.55) : nil)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(pack.name), \(pack.character)")
        .accessibilityHint("Alege profilul și ascultă-l")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var barColor: Color {
        isSelected ? p.signal : p.textMuted.opacity(0.7)
    }
}

private struct PulsingSignature: View {
    @ObservedObject var pulse: KeyPulse
    let levels: [CGFloat]
    let color: Color

    var body: some View {
        Signature(levels: levels, color: color, flash: pulse.level)
    }
}

/// Measured waveform of the pack's sample (PackSignature), drawn as centred peak bars like the web studio.
private struct Signature: View {
    let levels: [CGFloat]
    let color: Color
    let flash: CGFloat
    private let height: CGFloat = 24

    var body: some View {
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(levels.indices, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1)
                    .fill(color)
                    .frame(width: 3, height: max(3, height * levels[i] * (0.8 + 0.2 * flash)))
            }
        }
        .frame(height: height)
        .opacity(0.85 + 0.15 * flash)
        .accessibilityHidden(true)
    }
}

// MARK: - Volume

private struct VolumeSection: View {
    @ObservedObject var model: AppModel
    @Environment(\.palette) private var p

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Engraved("Volum")
                Spacer()
                Text("\(Int((model.volume * 100).rounded()))%")
                    .font(.readout(12))
                    .foregroundColor(p.text)
            }
            VolumeSlider(value: $model.volume, commit: model.commitVolume)
        }
    }
}

/// Continuous slider with detents at the old menu presets (20/35/60/100). Preview click on release.
private struct VolumeSlider: View {
    @Binding var value: Float
    let commit: () -> Void
    @Environment(\.palette) private var p
    private let thumb: CGFloat = 18

    var body: some View {
        GeometryReader { geo in
            let usable = geo.size.width - thumb
            let x = thumb / 2 + CGFloat(value) * usable
            VStack(spacing: 6) {
                ZStack(alignment: .leading) {
                    Color.clear.frame(height: 6).recessed(radius: 3)
                    Capsule(style: .continuous)
                        .fill(p.signal)
                        .frame(width: max(x, 6), height: 6)
                    Circle()
                        .fill(p.knob)
                        .overlay(Circle().strokeBorder(.black.opacity(0.12), lineWidth: 0.5))
                        .shadow(color: .black.opacity(0.35), radius: 1, x: 0, y: 1)
                        .frame(width: thumb, height: thumb)
                        .offset(x: x - thumb / 2)
                }
                .frame(height: thumb)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            value = snappedVolume(Float((drag.location.x - thumb / 2) / max(usable, 1)))
                        }
                        .onEnded { _ in commit() }
                )

                ZStack(alignment: .topLeading) {
                    ForEach(volumeTicks, id: \.self) { tick in
                        Button {
                            value = tick
                            commit()
                        } label: {
                            VStack(spacing: 3) {
                                Rectangle().fill(p.textFaint).frame(width: 1, height: 4)
                                Text("\(Int(tick * 100))")
                                    .font(.readout(10))
                                    .foregroundColor(abs(tick - value) < 0.001 ? p.text : p.textFaint)
                            }
                            .frame(width: 28)
                        }
                        .buttonStyle(PressStyle())
                        .offset(x: thumb / 2 + CGFloat(tick) * usable - 14)
                        .accessibilityLabel("Volum \(Int(tick * 100)) la sută")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(height: thumb + 6 + 20)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Volum")
        .accessibilityValue("\(Int((value * 100).rounded())) la sută")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(1, value + 0.05)
            case .decrement: value = max(0, value - 0.05)
            @unknown default: return
            }
            commit()
        }
    }
}

// MARK: - Rows

private struct OptionRow<Control: View>: View {
    let title: String
    @ViewBuilder let control: () -> Control
    @Environment(\.palette) private var p

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(p.text)
            Spacer()
            control()
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
    }
}

private struct PermissionBanner: View {
    let open: () -> Void
    @Environment(\.palette) private var p

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                LED(color: p.err, size: 6)
                Text("Lipsește permisiunea Accessibility")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(p.text)
            }
            Text("Fără ea, KeyClick nu aude tastele. Activează KeyClick în Setări › Confidențialitate › Accessibility.")
                .font(.system(size: 11.5))
                .foregroundColor(p.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button("Deschide Setări", action: open)
                .buttonStyle(PanelButtonStyle(kind: .ink))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .raised(radius: 10, border: p.err.opacity(0.4))
    }
}
