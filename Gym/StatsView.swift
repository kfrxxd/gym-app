import SwiftUI
import Charts

struct LiftPoint: Identifiable {
    let id = UUID()
    let label: String
    let lift: String
    let value: Double
}

struct StatsView: View {
    @EnvironmentObject var store: Store

    private static let benchStart = 60.0 * (1.0 + 4.0 / 30.0)
    private static let squatStart = 72.5 * (1.0 + 4.0 / 30.0)

    private func liftName(_ name: String) -> String? {
        let n = name.lowercased()
        if n.contains("присед") { return "Присед" }
        if n.contains("жим лёжа") || n.contains("жим лежа") { return "Жим" }
        return nil
    }

    private var points: [LiftPoint] {
        var result: [LiftPoint] = [
            LiftPoint(label: "Старт", lift: "Жим", value: Self.benchStart),
            LiftPoint(label: "Старт", lift: "Присед", value: Self.squatStart)
        ]
        for w in store.workouts where w.completedAt != nil {
            var best: [String: Double] = [:]
            for e in w.exercises where e.kind == .main {
                guard let lift = liftName(e.name), let v = e.bestE1RM else { continue }
                best[lift] = max(best[lift] ?? 0, v)
            }
            for (lift, v) in best.sorted(by: { $0.key < $1.key }) {
                result.append(LiftPoint(label: "#\(w.number)", lift: lift, value: v))
            }
        }
        return result
    }

    private func current(_ lift: String) -> Double {
        points.filter { $0.lift == lift }.map { $0.value }.max() ?? 0
    }

    private var completed: [Workout] {
        store.workouts.filter { $0.completedAt != nil }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("SPORTWITH")
                                .font(.system(size: 13, weight: .heavy))
                                .tracking(3)
                                .foregroundColor(Theme.orange)
                            Text("Прогресс")
                                .font(.system(size: 40, weight: .semibold))
                                .tracking(-1.4)
                                .foregroundColor(Theme.ink)
                        }
                        .padding(.top, 14)

                        chartCard
                        recordsCard
                        historyCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 120)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            TechLabel("Расчётный максимум, кг", color: Color.white.opacity(0.5))
            Chart(points) { p in
                LineMark(x: .value("Тренировка", p.label),
                         y: .value("кг", p.value))
                    .foregroundStyle(by: .value("Упражнение", p.lift))
                    .interpolationMethod(.catmullRom)
                PointMark(x: .value("Тренировка", p.label),
                          y: .value("кг", p.value))
                    .foregroundStyle(by: .value("Упражнение", p.lift))
            }
            .chartForegroundStyleScale(["Жим": Theme.orange, "Присед": Color.white])
            .chartYScale(domain: .automatic(includesZero: false))
            .chartXAxis {
                AxisMarks { _ in
                    AxisValueLabel().foregroundStyle(Color.white.opacity(0.6))
                }
            }
            .chartYAxis {
                AxisMarks { _ in
                    AxisGridLine().foregroundStyle(Color.white.opacity(0.1))
                    AxisValueLabel().foregroundStyle(Color.white.opacity(0.6))
                }
            }
            .chartLegend(.visible)
            .frame(height: 220)
            Text("По формуле Эпли из выполненных подходов. Единички делать не нужно.")
                .font(.caption)
                .foregroundColor(Color.white.opacity(0.5))
        }
        .darkCard()
    }

    private var recordsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            TechLabel("Возврат к прошлым рекордам")
            RecordRow(name: "Жим лёжа", current: current("Жим"), record: 120)
            RecordRow(name: "Присед", current: current("Присед"), record: 145)
            RecordRow(name: "Становая тяга", current: 0, record: 150)
        }
        .lightCard()
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            TechLabel("История")
            if completed.isEmpty {
                Text("Пока нет завершённых тренировок")
                    .foregroundColor(Theme.muted)
            } else {
                ForEach(completed) { w in
                    HStack {
                        Text(String(format: "%02ld", w.number))
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .foregroundColor(Theme.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(w.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(Theme.ink)
                            if let d = w.completedAt {
                                Text(d.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption)
                                    .foregroundColor(Theme.muted)
                            }
                        }
                        Spacer()
                        Text("\(Int(w.tonnage)) кг")
                            .font(.system(size: 15, weight: .semibold).monospacedDigit())
                            .foregroundColor(Theme.ink)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .lightCard()
    }
}

struct RecordRow: View {
    let name: String
    let current: Double
    let record: Double

    private var ratio: Double { record > 0 ? min(1, current / record) : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Spacer()
                Text(current > 0 ? "\(Int(current)) / \(Int(record)) кг" : "— / \(Int(record)) кг")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundColor(Theme.muted)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.07))
                    Capsule()
                        .fill(Theme.gradient)
                        .frame(width: max(6, geo.size.width * ratio))
                }
            }
            .frame(height: 6)
            Text(current > 0 ? "\(Int(ratio * 100))% от рекорда" : "Нет в этом блоке")
                .font(.caption)
                .foregroundColor(Theme.muted)
        }
    }
}
