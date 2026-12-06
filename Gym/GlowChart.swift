import SwiftUI

// MARK: - Тёмная карточка с «горящим» графиком тоннажа

struct TonnageGlowCard: View {
    let history: [Workout]
    @State private var byMonth = false
    @State private var selected: Int?

    static let months = ["ЯНВ", "ФЕВ", "МАР", "АПР", "МАЙ", "ИЮН", "ИЮЛ", "АВГ", "СЕН", "ОКТ", "НОЯ", "ДЕК"]

    private var series: (values: [Double], labels: [String]) {
        if byMonth {
            let cal = Calendar.current
            let now = Date()
            var values: [Double] = []
            var labels: [String] = []
            for back in stride(from: 11, through: 0, by: -1) {
                guard let d = cal.date(byAdding: .month, value: -back, to: now) else { continue }
                let m = cal.component(.month, from: d)
                let y = cal.component(.year, from: d)
                let sum = history.filter {
                    guard let c = $0.completedAt else { return false }
                    return cal.component(.month, from: c) == m && cal.component(.year, from: c) == y
                }.reduce(0) { $0 + $1.tonnage }
                values.append(sum)
                labels.append(TonnageGlowCard.months[m - 1])
            }
            return (values, labels)
        } else {
            let last = Array(history.suffix(12))
            let f = DateFormatter()
            f.dateFormat = "d.MM"
            return (last.map { $0.tonnage }, last.map { f.string(from: $0.completedAt ?? Date()) })
        }
    }

    private var total: Double { history.reduce(0) { $0 + $1.tonnage } }

    static func fmt(_ kg: Double) -> String {
        kg >= 1000 ? String(format: "%.1f т", kg / 1000) : "\(Int(kg.rounded())) кг"
    }

    var body: some View {
        let s = series
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("ПОДНЯТО ЗА ВСЁ ВРЕМЯ")
                    .font(.system(size: 12, weight: .semibold))
                    .tracking(1.5)
                    .foregroundColor(.white.opacity(0.85))
                Text(total >= 1000 ? String(format: "%.1f", total / 1000) : "\(Int(total))")
                    .font(.system(size: 54, weight: .semibold).monospacedDigit())
                    .tracking(-2)
                    .foregroundColor(.white)
                + Text(total >= 1000 ? " т" : " кг")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white.opacity(0.55))
                HStack(spacing: 2) {
                    modeButton("Тренировки", !byMonth) { byMonth = false; selected = nil }
                    modeButton("Месяцы", byMonth) { byMonth = true; selected = nil }
                }
                .padding(3)
                .background(Capsule().fill(Color.white.opacity(0.08)))
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 20)

            if history.isEmpty {
                ZStack {
                    GlowLineChart(values: [3, 5, 4, 6, 5.5, 8, 7, 7.5, 6, 6.5, 6.2, 5],
                                  labels: TonnageGlowCard.months, selected: .constant(nil), format: { _ in "пример" })
                        .opacity(0.25)
                        .allowsHitTesting(false)
                    Text("Заверши первую тренировку —\nи здесь загорится твой график")
                        .font(.system(size: 15, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white.opacity(0.85))
                }
                .frame(height: 260)
                .padding(.top, 4)
            } else {
                GlowLineChart(values: s.values, labels: s.labels, selected: $selected, format: TonnageGlowCard.fmt)
                    .frame(height: 260)
                    .padding(.top, 4)
            }

            HStack(spacing: 8) {
                darkStat("Тренировок", "\(history.count)")
                darkStat("Лучшая", TonnageGlowCard.fmt(history.map { $0.tonnage }.max() ?? 0))
                darkStat("В среднем", TonnageGlowCard.fmt(history.isEmpty ? 0 : total / Double(history.count)))
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 18)

        }
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [Color(red: 0.09, green: 0.09, blue: 0.1), Color(red: 0.16, green: 0.06, blue: 0.03)],
                           startPoint: .top, endPoint: .bottom)
        )
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(Color.white.opacity(0.07), lineWidth: 1))
        .shadow(color: Theme.orange.opacity(0.18), radius: 24, y: 10)
    }

    private func modeButton(_ t: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(on ? .black : .white.opacity(0.7))
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(Capsule().fill(on ? Theme.orange : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func darkStat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(1)
                .foregroundColor(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 17, weight: .semibold).monospacedDigit())
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.06)))
    }
}

struct TickerStrip: View {
    var body: some View {
        let year = Calendar.current.component(.year, from: Date())
        LinearGradient(colors: [Color(red: 0.75, green: 0.25, blue: 0.05), Color(red: 0.95, green: 0.55, blue: 0.35)],
                       startPoint: .leading, endPoint: .trailing)
            .frame(height: 40)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .leading) {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { _ in
                        Text("SPORTWITH")
                            .font(.system(size: 15, weight: .black))
                            .italic()
                        Text("ГОД В СПОРТЕ \(String(year))")
                            .font(.system(size: 13, weight: .bold))
                            .tracking(0.5)
                    }
                }
                .foregroundColor(.black.opacity(0.85))
                .lineLimit(1)
                .fixedSize()
                .padding(.leading, 18)
            }
            .clipped()
    }
}

struct GlowLineChart: View {
    let values: [Double]
    let labels: [String]
    @Binding var selected: Int?
    let format: (Double) -> String

    private var peak: Int {
        values.indices.max { values[$0] < values[$1] } ?? 0
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let labelH: CGFloat = 46
            let h = geo.size.height - labelH
            let top: CGFloat = 46
            let n = values.count
            let maxV = max(values.max() ?? 1, 1)
            let pad: CGFloat = 26
            let step = n > 1 ? (w - pad * 2) / CGFloat(n - 1) : 0
            let xs: [CGFloat] = (0..<n).map { n > 1 ? pad + CGFloat($0) * step : w / 2 }
            let ys: [CGFloat] = values.map { h - CGFloat($0 / maxV) * (h - top) * 0.92 - 4 }
            let sel = min(selected ?? peak, max(n - 1, 0))

            Canvas { ctx, size in
                guard n > 0 else { return }
                let orange = Theme.orange
                var line = Path()
                line.move(to: CGPoint(x: 0, y: h))
                for i in 0..<n { line.addLine(to: CGPoint(x: xs[i], y: ys[i])) }
                line.addLine(to: CGPoint(x: w, y: h))

                // сетка
                for i in 0..<n {
                    var g = Path()
                    g.move(to: CGPoint(x: xs[i], y: ys[i]))
                    g.addLine(to: CGPoint(x: xs[i], y: h))
                    ctx.stroke(g, with: .color(.white.opacity(0.07)), lineWidth: 1)
                }

                // заливка
                var fill = line
                fill.closeSubpath()
                ctx.fill(fill, with: .linearGradient(
                    Gradient(colors: [orange.opacity(0.55), orange.opacity(0.18), .clear]),
                    startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))

                // свечение
                ctx.drawLayer { l in
                    l.addFilter(.blur(radius: 9))
                    l.stroke(line, with: .color(orange.opacity(0.9)),
                             style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                }
                ctx.stroke(line, with: .color(orange),
                           style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))

                // выбранная точка
                let p = CGPoint(x: xs[sel], y: ys[sel])
                var v = Path()
                v.move(to: p)
                v.addLine(to: CGPoint(x: p.x, y: h))
                ctx.stroke(v, with: .color(orange), lineWidth: 1.5)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 22, y: p.y - 22, width: 44, height: 44)),
                         with: .color(orange.opacity(0.22)))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)),
                         with: .color(Color(red: 1, green: 0.3, blue: 0)))
                let label = ctx.resolve(Text(format(values[sel]))
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white))
                let lw = label.measure(in: size).width
                let leftSide = p.x + 28 + lw > w - 8
                ctx.draw(label, at: CGPoint(x: leftSide ? p.x - 28 : p.x + 28, y: p.y),
                         anchor: leftSide ? .trailing : .leading)

                // подписи снизу (вертикально)
                for i in 0..<n where i < labels.count {
                    var c = ctx
                    c.translateBy(x: xs[i], y: h + 8)
                    c.rotate(by: .degrees(90))
                    c.draw(Text(labels[i])
                            .font(.system(size: 12, weight: i == sel ? .bold : .medium))
                            .foregroundColor(i == sel ? .white : .white.opacity(0.55)),
                           at: .zero, anchor: .leading)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { g in
                    guard n > 0 else { return }
                    let i = xs.indices.min { abs(xs[$0] - g.location.x) < abs(xs[$1] - g.location.x) } ?? 0
                    if i != selected {
                        selected = i
                        UISelectionFeedbackGenerator().selectionChanged()
                    }
                }
            )
        }
    }
}
