import SwiftUI

enum Theme {
    static let orange = Color(red: 1.0, green: 0.42, blue: 0.0)
    static let amber = Color(red: 1.0, green: 0.66, blue: 0.18)
    static let bg = Color(red: 0.035, green: 0.035, blue: 0.045)
    static let dim = Color.white.opacity(0.55)
    static let faint = Color.white.opacity(0.08)

    static var gradient: LinearGradient {
        LinearGradient(colors: [amber, orange], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Тёмный фон с инженерной сеткой и оранжевым свечением
struct AppBackground: View {
    var body: some View {
        ZStack {
            Theme.bg
            GeometryReader { geo in
                Path { p in
                    let step: CGFloat = 28
                    var x: CGFloat = 0
                    while x < geo.size.width {
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: geo.size.height))
                        x += step
                    }
                    var y: CGFloat = 0
                    while y < geo.size.height {
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: geo.size.width, y: y))
                        y += step
                    }
                }
                .stroke(Color.white.opacity(0.035), lineWidth: 0.5)
            }
            RadialGradient(colors: [Theme.orange.opacity(0.32), .clear],
                           center: .topTrailing, startRadius: 10, endRadius: 460)
        }
        .ignoresSafeArea()
    }
}

struct GlassCard: ViewModifier {
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(LinearGradient(colors: [Color.white.opacity(0.18), Color.white.opacity(0.03)],
                                           startPoint: .top, endPoint: .bottom),
                            lineWidth: 1)
            )
    }
}

extension View {
    func glassCard(radius: CGFloat = 22) -> some View {
        modifier(GlassCard(radius: radius))
    }
}

struct TechLabel: View {
    let text: String
    var color: Color = Theme.dim
    init(_ text: String, color: Color = Theme.dim) {
        self.text = text
        self.color = color
    }
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .tracking(1.6)
            .foregroundColor(color)
    }
}

struct Chip: View {
    let text: String
    var dark: Bool = true
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .tracking(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundColor(dark ? .black.opacity(0.75) : Theme.orange)
            .background(Capsule().fill(dark ? Color.black.opacity(0.14) : Theme.orange.opacity(0.14)))
    }
}

struct ProgressRing: View {
    var progress: Double
    var label: String
    var size: CGFloat = 66
    var line: CGFloat = 6

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.1), lineWidth: line)
            Circle()
                .trim(from: 0, to: max(0.001, progress))
                .stroke(Theme.gradient, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(label)
                .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
        }
        .frame(width: size, height: size)
        .animation(.spring(response: 0.5), value: progress)
    }
}

struct PillButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.22 : 0.1)))
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.gradient))
            .shadow(color: Theme.orange.opacity(0.4), radius: 16, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25), value: configuration.isPressed)
    }
}
