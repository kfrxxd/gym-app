import SwiftUI

enum Theme {
    static let orange = Color(red: 1.0, green: 0.42, blue: 0.0)
    static let amber = Color(red: 1.0, green: 0.62, blue: 0.16)
    static let bg = Color(red: 0.945, green: 0.937, blue: 0.918)
    static let ink = Color(red: 0.08, green: 0.08, blue: 0.09)
    static let muted = Color(red: 0.08, green: 0.08, blue: 0.09).opacity(0.45)
    static let soft = Color.black.opacity(0.05)

    static var gradient: LinearGradient {
        LinearGradient(colors: [amber, orange], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Светлый фон с еле заметной сеткой
struct AppBackground: View {
    var body: some View {
        ZStack {
            Theme.bg
            GeometryReader { geo in
                Path { p in
                    let step: CGFloat = 32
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
                .stroke(Color.black.opacity(0.025), lineWidth: 0.5)
            }
        }
        .ignoresSafeArea()
    }
}

struct LightCard: ViewModifier {
    var radius: CGFloat = 26
    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.05), radius: 14, y: 6)
            )
    }
}

struct DarkCard: ViewModifier {
    var radius: CGFloat = 28
    func body(content: Content) -> some View {
        content
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Theme.ink)
            )
    }
}

extension View {
    func lightCard(radius: CGFloat = 26) -> some View {
        modifier(LightCard(radius: radius))
    }
    func darkCard(radius: CGFloat = 28) -> some View {
        modifier(DarkCard(radius: radius))
    }
}

struct TechLabel: View {
    let text: String
    var color: Color = Theme.muted
    init(_ text: String, color: Color = Theme.muted) {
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

/// Квадратный чекбокс как в референсе
struct CheckBox: View {
    let done: Bool
    var dark: Bool = false
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(done ? AnyShapeStyle(Theme.gradient)
                           : AnyShapeStyle(dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05)))
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .stroke(done ? Color.clear : (dark ? Color.white.opacity(0.18) : Color.black.opacity(0.08)),
                        lineWidth: 1)
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundColor(done ? .black : (dark ? Color.white.opacity(0.35) : Theme.muted))
        }
        .frame(width: size, height: size)
    }
}

/// Декоративные «тетрис»-блоки; заполненные — оранжевые
struct BlockColumns: View {
    var heights: [Int]
    var filled: Int
    var size: CGFloat = 24
    var base: Color = Color.white.opacity(0.12)

    private func isFilled(_ c: Int, _ r: Int) -> Bool {
        var offset = 0
        for i in 0..<c { offset += heights[i] }
        let index = offset + (heights[c] - 1 - r)
        return index < filled
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(0..<heights.count, id: \.self) { c in
                VStack(spacing: 4) {
                    ForEach(0..<heights[c], id: \.self) { r in
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isFilled(c, r) ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(base))
                            .frame(width: size, height: size)
                    }
                }
            }
        }
    }
}

struct PillButton: ButtonStyle {
    var dark: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .bold))
            .foregroundColor(dark ? .white : Theme.ink)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(
                Capsule().fill(dark ? Color.white.opacity(configuration.isPressed ? 0.25 : 0.12)
                                    : Color.black.opacity(configuration.isPressed ? 0.12 : 0.06))
            )
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.gradient))
            .shadow(color: Theme.orange.opacity(0.35), radius: 14, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25), value: configuration.isPressed)
    }
}

struct InkButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.ink))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25), value: configuration.isPressed)
    }
}

func russianDayTitle(_ date: Date = Date()) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "ru_RU")
    f.dateFormat = "EEEE, d"
    let s = f.string(from: date)
    return s.prefix(1).uppercased() + s.dropFirst()
}
