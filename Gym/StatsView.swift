import SwiftUI
import Charts

struct StatsView: View {
    @EnvironmentObject var store: Store
    @State private var editingGoal: LiftStat?
    @State private var showBody = false
    @State private var chartKey: String?

    private var stats: [LiftStat] { store.liftStats }
    private var keyLifts: [LiftStat] { stats.filter { $0.target != nil } }
    private var others: [LiftStat] { stats.filter { $0.target == nil } }
    private var withData: [LiftStat] { stats.filter { !$0.entries.isEmpty } }

    private var chartStat: LiftStat? {
        if let k = chartKey, let s = withData.first(where: { $0.key == k }) { return s }
        return keyLifts.first(where: { !$0.entries.isEmpty }) ?? withData.first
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

                        bodyCard
                        keyLiftsSection
                        chartCard
                        allLiftsSection
                        historyCard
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

    // MARK: Вес тела

    private var bodyCard: some View {
        let p = store.progress.profile
        return Button {
            showBody = true
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    TechLabel("Вес тела", color: Color.white.opacity(0.5))
                    Text(p.weight.map { "\($0.kg) кг" } ?? "Указать")
                        .font(.system(size: 30, weight: .semibold).monospacedDigit())
                        .foregroundColor(p.weight == nil ? Theme.orange : .white)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    TechLabel("Рост", color: Color.white.opacity(0.5))
                    Text(p.height.map { "\(Int($0)) см" } ?? "—")
                        .font(.system(size: 20, weight: .semibold).monospacedDigit())
                        .foregroundColor(.white.opacity(0.8))
                }
                Image(systemName: "pencil")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Theme.orange)
                    .padding(.leading, 6)
            }
            .darkCard()
        }
        .buttonStyle(.plain)
    }

    // MARK: Цели

    private var keyLiftsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            TechLabel("Цели · максимум на 1 раз")
            if keyLifts.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Задай цель для главных упражнений")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(Theme.ink)
                    Text("Например: жим лёжа — 120 кг на раз. Старт возьмётся из первой тренировки. Нажми на упражнение в списке ниже.")
                        .font(.footnote)
                        .foregroundColor(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .lightCard()
            }
            ForEach(keyLifts) { s in
                Button {
                    editingGoal = s
                } label: {
                    GoalCard(stat: s, bodyWeight: store.progress.profile.weight)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: График

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TechLabel("Максимум на 1 раз, кг", color: Color.white.opacity(0.5))
                Spacer()
                if withData.count > 1 {
                    Menu {
                        ForEach(withData) { s in
                            Button(s.name) { chartKey = s.key }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(chartStat?.name ?? "")
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.orange)
                    }
                }
            }
            if let s = chartStat {
                if withData.count <= 1 {
                    Text(s.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                }
                Chart {
                    ForEach(s.entries) { e in
                        LineMark(x: .value("Дата", e.date), y: .value("кг", e.max1))
                            .foregroundStyle(Theme.orange)
                            .interpolationMethod(.catmullRom)
                        PointMark(x: .value("Дата", e.date), y: .value("кг", e.max1))
                            .foregroundStyle(Theme.orange)
                    }
                    if let t = s.target {
                        RuleMark(y: .value("Цель", t))
                            .foregroundStyle(Color.white.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            .annotation(position: .top, alignment: .leading) {
                                Text("цель \(t.kg)")
                                    .font(.caption2)
                                    .foregroundColor(.white.opacity(0.6))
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
                .frame(height: 200)
                if let last = s.entries.last {
                    Text("Последний лучший подход: \(last.weight.kg) кг × \(last.reps) ≈ \(Int(last.max1.rounded())) кг на раз")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.6))
                }
            } else {
                Text("Заверши тренировку — здесь появится график максимума. Например, 60 кг × 5 ≈ 70 кг на раз.")
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .darkCard()
    }

    // MARK: Все упражнения

    private var allLiftsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            TechLabel("Все упражнения")
            if others.isEmpty {
                Text("Все упражнения уже с целями.")
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
            }
            ForEach(others) { s in
                Button {
                    editingGoal = s
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.name)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)
                            Text(s.current.map { "Макс. ≈ \(Int($0.rounded())) кг на раз" } ?? "Пока нет данных")
                                .font(.caption)
                                .foregroundColor(Theme.muted)
                        }
                        Spacer()
                        Text("+ цель")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.orange)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: История

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            TechLabel("История · \(store.planName)")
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
