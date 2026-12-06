import SwiftUI
import Charts

struct StatsView: View {
    @EnvironmentObject var store: Store
    @State private var editingGoal: LiftStat?
    @State private var showBody = false
    @State private var showAll = false

    private var stats: [LiftStat] { store.liftStats }
    private var keyLifts: [LiftStat] { stats.filter { $0.target != nil } }
    private var history: [Workout] { store.completedHistory }

    static let palette: [Color] = [
        Theme.orange,
        Color.white,
        Color(red: 1.0, green: 0.78, blue: 0.35),
        Color(red: 0.55, green: 0.78, blue: 1.0),
        Color(red: 0.6, green: 0.9, blue: 0.6),
        Color(red: 0.95, green: 0.5, blue: 0.6)
    ]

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

                        bodyRow
                        TonnageGlowCard(history: history)
                        keyLiftsCard
                        allLiftsSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 120)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editingGoal) { s in
                GoalEditor(stat: s, bodyWeight: store.progress.profile.weight)
                    .environmentObject(store)
                    .presentationDetents([.height(470)])
            }
            .sheet(isPresented: $showBody) {
                BodyEditor()
                    .environmentObject(store)
                    .presentationDetents([.height(360)])
            }
        }
    }

    // MARK: Вес и рост — одна строка

    private var bodyRow: some View {
        let p = store.progress.profile
        return Button {
            showBody = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.gradient)
                Text(p.weight.map { "\($0.kg) кг" } ?? "Указать вес")
                    .font(.system(size: 17, weight: .semibold).monospacedDigit())
                    .foregroundColor(p.weight == nil ? Theme.orange : Theme.ink)
                if let h = p.height {
                    Text("· \(Int(h)) см")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Theme.muted)
                }
                Spacer()
                Image(systemName: "pencil")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.muted)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Capsule().fill(Color.white))
        }
        .buttonStyle(.plain)
    }

    // MARK: Акцентные упражнения: общий график + полоски

    private func color(_ i: Int) -> Color { StatsView.palette[i % StatsView.palette.count] }

    private var keyLiftsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            TechLabel("Акцентные упражнения · макс. на 1 раз", color: Color.white.opacity(0.5))
            if keyLifts.isEmpty {
                Text("Выбери главные упражнения и поставь им цель — здесь появится их общий график.")
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.65))
                Button("Выбрать упражнения") {
                    withAnimation(.spring(response: 0.35)) { showAll = true }
                }
                .buttonStyle(PrimaryButton())
            } else {
                let withData = keyLifts.filter { !$0.entries.isEmpty }
                if withData.isEmpty {
                    Text("График появится после первой завершённой тренировки с этими упражнениями.")
                        .font(.footnote)
                        .foregroundColor(.white.opacity(0.65))
                } else {
                    Chart {
                        ForEach(Array(withData.enumerated()), id: \.element.key) { item in
                            ForEach(item.element.entries) { e in
                                LineMark(x: .value("Дата", e.date),
                                         y: .value("кг", e.max1),
                                         series: .value("Упражнение", item.element.name))
                                    .foregroundStyle(color(item.offset))
                                    .interpolationMethod(.catmullRom)
                                PointMark(x: .value("Дата", e.date), y: .value("кг", e.max1))
                                    .foregroundStyle(color(item.offset))
                                    .symbolSize(30)
                            }
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .chartXAxis {
                        AxisMarks { _ in
                            AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                                .foregroundStyle(Color.white.opacity(0.6))
                        }
                    }
                    .chartYAxis {
                        AxisMarks { _ in
                            AxisGridLine().foregroundStyle(Color.white.opacity(0.1))
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.6))
                        }
                    }
                    .frame(height: 210)
                }

                VStack(spacing: 10) {
                    ForEach(Array(keyLifts.enumerated()), id: \.element.key) { item in
                        Button {
                            editingGoal = item.element
                        } label: {
                            keyRow(item.element, color: color(withDataIndex(item.element, in: withData) ?? item.offset))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .darkCard()
    }

    private func withDataIndex(_ s: LiftStat, in list: [LiftStat]) -> Int? {
        list.firstIndex { $0.key == s.key }
    }

    private func keyRow(_ s: LiftStat, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 9, height: 9)
                Text(s.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Spacer()
                Text("\(s.current.map { "\(Int($0.rounded()))" } ?? "—") / \(s.target.map { "\(Int($0.rounded()))" } ?? "—") кг")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.75))
                if let r = s.ratio {
                    Text("\(Int((r * 100).rounded()))%")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.orange)
                        .frame(width: 44, alignment: .trailing)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.1))
                    Capsule()
                        .fill(color)
                        .frame(width: max(5, geo.size.width * (s.ratio ?? 0)))
                }
            }
            .frame(height: 5)
        }
        .contentShape(Rectangle())
    }

    // MARK: Общий прогресс

    private var avgGrowth: Double? {
        let grows = stats.compactMap { s -> Double? in
            guard s.entries.count >= 2, let first = s.entries.first?.max1, first > 0,
                  let best = s.current else { return nil }
            return (best - first) / first
        }
        guard !grows.isEmpty else { return nil }
        return grows.reduce(0, +) / Double(grows.count)
    }

    private var overallCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            TechLabel("Общий прогресс · тоннаж за тренировку")
            if history.isEmpty {
                Text("Заверши первую тренировку — здесь появится график.")
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
            } else {
                Chart {
                    ForEach(history) { w in
                        BarMark(x: .value("Дата", w.completedAt ?? Date(), unit: .day),
                                y: .value("кг", w.tonnage))
                            .foregroundStyle(Theme.gradient)
                            .cornerRadius(5)
                    }
                }
                .chartXAxis {
                    AxisMarks { _ in
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    }
                }
                .frame(height: 150)
            }
            HStack(spacing: 8) {
                miniStat("Тренировок", "\(history.count)")
                miniStat("Тоннаж", "\(Int(history.reduce(0) { $0 + $1.tonnage } / 1000)) т")
                miniStat("Рост макс.", avgGrowth.map { String(format: "+%.0f%%", $0 * 100) } ?? "—")
            }
        }
        .lightCard()
    }

    private func miniStat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            TechLabel(title)
            Text(value)
                .font(.system(size: 18, weight: .semibold).monospacedDigit())
                .foregroundColor(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.035)))
    }

    // MARK: Все упражнения — спрятаны

    private var allLiftsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.spring(response: 0.35)) { showAll.toggle() }
            } label: {
                HStack {
                    Text("Все упражнения")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(Theme.ink)
                    Text("\(stats.count)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.muted)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .rotationEffect(.degrees(showAll ? 180 : 0))
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white))
            }
            .buttonStyle(.plain)

            if showAll {
                ForEach(stats) { s in
                    Button {
                        editingGoal = s
                    } label: {
                        liftRow(s)
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    private func liftRow(_ s: LiftStat) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                Text(s.current.map { "≈ \(Int($0.rounded())) кг на раз" } ?? "нет данных")
                    .font(.caption)
                    .foregroundColor(Theme.muted)
            }
            Spacer(minLength: 8)
            if s.entries.count >= 2 {
                Chart {
                    ForEach(s.entries) { e in
                        LineMark(x: .value("Дата", e.date), y: .value("кг", e.max1))
                            .foregroundStyle(Theme.orange)
                            .interpolationMethod(.catmullRom)
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(width: 70, height: 28)
            }
            Text(s.target == nil ? "+ цель" : "цель \(Int((s.target ?? 0).rounded()))")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(s.target == nil ? Theme.orange : .white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(s.target == nil ? Theme.orange.opacity(0.12) : Theme.ink))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
    }
}

// MARK: - Карточка цели

struct GoalCard: View {
    let stat: LiftStat
    let bodyWeight: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(stat.name)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                Spacer()
                if let r = stat.ratio {
                    Text("\(Int((r * 100).rounded()))%")
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.orange)
                }
            }
            HStack(spacing: 8) {
                numberBox("Старт", stat.start)
                numberBox("Сейчас", stat.current, accent: true)
                numberBox("Цель", stat.target)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.07))
                    Capsule()
                        .fill(Theme.gradient)
                        .frame(width: max(6, geo.size.width * (stat.ratio ?? 0)))
                }
            }
            .frame(height: 8)
            HStack {
                if let t = stat.target, let c = stat.current {
                    Text(c >= t ? "Цель достигнута 🔥" : "Осталось \((t - c).kg) кг")
                        .font(.caption)
                        .foregroundColor(Theme.muted)
                } else if stat.current == nil {
                    Text("Старт появится после первой тренировки с этим упражнением")
                        .font(.caption)
                        .foregroundColor(Theme.muted)
                }
                Spacer()
                if let bw = bodyWeight, bw > 0, let c = stat.current {
                    Text(String(format: "×%.2f веса тела", c / bw).replacingOccurrences(of: ".", with: ","))
                        .font(.caption)
                        .foregroundColor(Theme.muted)
                }
            }
        }
        .lightCard()
    }

    private func numberBox(_ title: String, _ v: Double?, accent: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            TechLabel(title)
            Text(v.map { "\(Int($0.rounded()))" } ?? "—")
                .font(.system(size: 22, weight: .semibold).monospacedDigit())
                .foregroundColor(accent ? Theme.orange : Theme.ink)
            + Text(v == nil ? "" : " кг")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.035)))
    }
}

// MARK: - Редактор цели

struct GoalEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let stat: LiftStat
    let bodyWeight: Double?

    @State private var targetText = ""
    @State private var startText = ""
    @State private var loaded = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                TechLabel("Цель · максимум на 1 раз", color: Theme.orange)
                    .padding(.top, 22)
                Text(stat.name)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Text(stat.current.map { "Сейчас ≈ \(Int($0.rounded())) кг на раз" } ?? "Пока нет данных — старт возьмётся из первой тренировки")
                    .font(.footnote)
                    .foregroundColor(Theme.muted)

                field("Желанный вес на 1 раз, кг", text: $targetText, placeholder: "например 70")
                field("Старт, кг (необязательно)", text: $startText,
                      placeholder: stat.autoStart.map { "авто: \(Int($0.rounded()))" } ?? "из первой тренировки")

                Button("Сохранить") {
                    store.setGoal(stat.name, target: parseNumber(targetText), start: parseNumber(startText))
                    dismiss()
                }
                .buttonStyle(InkButton())

                if stat.goal != nil {
                    Button("Убрать цель", role: .destructive) {
                        store.setGoal(stat.name, target: nil, start: nil)
                        dismiss()
                    }
                    .font(.footnote)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            if !loaded {
                targetText = stat.goal?.target.map { $0.kg } ?? ""
                startText = stat.goal?.start.map { $0.kg } ?? ""
                loaded = true
            }
        }
    }

    private func field(_ title: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            TechLabel(title)
            TextField(placeholder, text: text)
                .keyboardType(.decimalPad)
                .font(.system(size: 20, weight: .semibold))
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
        }
    }
}

// MARK: - Вес и рост

struct BodyEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var weightText = ""
    @State private var heightText = ""
    @State private var loaded = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                TechLabel("Профиль", color: Theme.orange)
                    .padding(.top, 22)
                VStack(alignment: .leading, spacing: 6) {
                    TechLabel("Вес тела, кг")
                    TextField("например 54", text: $weightText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 20, weight: .semibold))
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                }
                VStack(alignment: .leading, spacing: 6) {
                    TechLabel("Рост, см (необязательно)")
                    TextField("например 175", text: $heightText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 20, weight: .semibold))
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                }
                Button("Сохранить") {
                    store.setBody(weight: parseNumber(weightText), height: parseNumber(heightText))
                    dismiss()
                }
                .buttonStyle(InkButton())
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            if !loaded {
                weightText = store.progress.profile.weight.map { $0.kg } ?? ""
                heightText = store.progress.profile.height.map { $0.kg } ?? ""
                loaded = true
            }
        }
    }
}
