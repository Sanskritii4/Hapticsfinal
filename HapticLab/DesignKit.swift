import SwiftUI

// How each direction looks and is described on screen.
extension Direction {
    var icon: String {
        switch self {
        case .left: return "arrow.turn.up.left"
        case .right: return "arrow.turn.up.right"
        case .straight: return "arrow.up"
        }
    }

    var feel: String {
        switch self {
        case .left: return "One short buzz"
        case .right: return "One long buzz"
        case .straight: return "Three quick taps"
        }
    }

    var tint: Color {
        switch self {
        case .left: return .blue
        case .right: return .purple
        case .straight: return .teal
        }
    }
}

// What a card shows for a signal. Off route has its own look, since it isn't a direction.
extension Signal {
    var title: String { offRoute ? "Off route" : direction.rawValue }
    var feel: String { offRoute ? "A fast rattle of taps" : direction.feel }
    var icon: String { offRoute ? "exclamationmark.triangle.fill" : direction.icon }
    var tint: Color { offRoute ? .orange : direction.tint }
}

// Draws a vibration pattern on a timeline: bars for buzzes (taller = stronger,
// brighter = crisper) and orange lines for taps.
struct WaveformView: View {
    let pulses: [Pulse]
    var tint: Color = .accentColor
    var duration: TimeInterval? = nil   // share one scale across cards so lengths compare

    var body: some View {
        Canvas { ctx, size in
            let natural = pulses.map { $0.start + max($0.length, 0.05) }.max() ?? 1
            let total = max(duration ?? natural, 0.5)
            let scale = size.width / CGFloat(total)
            let mid = size.height / 2

            var base = Path()
            base.move(to: CGPoint(x: 0, y: mid))
            base.addLine(to: CGPoint(x: size.width, y: mid))
            ctx.stroke(base, with: .color(.secondary.opacity(0.3)), lineWidth: 1)

            for p in pulses {
                let x = CGFloat(p.start) * scale
                switch p.kind {
                case .buzz:
                    let h = size.height * CGFloat(p.strength)
                    let w = max(CGFloat(p.length) * scale, 3)
                    let rect = CGRect(x: x, y: mid - h / 2, width: w, height: h)
                    let opacity = 0.45 + 0.55 * Double(p.sharpness)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(tint.opacity(opacity)))
                case .tap:
                    let rect = CGRect(x: x - 1.5, y: 0, width: 3, height: size.height)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(.orange))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// A round icon badge.
struct IconBadge: View {
    let systemName: String
    var tint: Color = .accentColor
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint.gradient, in: Circle())
            .accessibilityHidden(true)
    }
}

// Rounded card background that adapts to light and dark mode.
struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
}

// Yellow notice, e.g. when the device can't play haptics.
struct NoticeBanner: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.yellow.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
