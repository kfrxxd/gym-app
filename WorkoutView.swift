import SwiftUI
import UIKit

struct SetEditTarget: Identifiable {
    let id = UUID()
    let exerciseID: UUID
    let exerciseName: String
    let set: SetEntry
    let unit: SetUnit
    let perDumbbell: Bool
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct WorkoutView: View {
    @EnvironmentObject var store: Store
    let workoutID: UUID

    @State private var editing: SetEditTarget?
    @State private var sharing: ShareItem?
    @State private var showAdd = false
    @State private var newName = ""
    @State private var showRename = false
    @State private var renameID: UUID?
    @State private var renameText = ""
    @State private var showVideo = false
    @State private var videoID: UUID?
    @State private var videoText = ""

    var body: some View {
        ZStack(alignment: .bottom) {
            AppBackground()

            if let w = store.workout(workoutID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header(w)

                        ForEach(ExerciseKind.allCases, id: \.self) { kind in
                            let list = w.exercises.filter { $0.kind == kind }
                            if !list.isEmpty {
                                TechLabel(kind.title).padding(.top, 10)
                                ForEach(list) { e in
                                    ExerciseCard(
                                        workoutID: w.id,
                                        exercise: e,
                                        dark: kind == .main,
                                        onEditSet: { s in
                                            editing = SetEditTarget(exerciseID: e.id,
                                                                    exerciseName: e.name,
                                                                    set: s,
                                                                    unit: e.unit,
                                                                    perDumbbell: e.perDumbbell)
                                        },
                                        onRename: {
                                            renameID = e.id
                                            renameText = e.name
                                            showRename = true
                                        },
                                        onSetVideo: {
                                            videoID = e.id
                                            videoText = e.video ?? ""
                                            showVideo = true
                                        }
                                    )
                                }
                            }
                        }

                        footer(w)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 150)
                }
            }

            RestTimerBar()
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Theme.bg, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("SPORTWITH")
                    .font(.system(size: 13, weight: .heavy))
                    .tracking(3)
                    .foregroundColor(Theme.orange)
            }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    share()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                Button {
                    newName = ""
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $editing) { target in
            SetEditor(target: target) { weight, reps, applyNext in
                store.updateSet(workoutID, target.exerciseID, target.set.id,
                                weight: weight, reps: reps, applyToNext: applyNext)
            }
            .presentationDetents([.height(420)])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $sharing) { item in
            ActivityView(items: [item.url])
                .presentationDetents([.medium, .large])
        }
        .alert("Новое упражнение", isPresented: $showAdd) {
            TextField("Название", text: $newName)
            Button("Добавить") { store.addExercise(workoutID, name: newName) }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Переименовать", isPresented: $showRename) {
            TextField("Название", text: $renameText)
            Button("Сохранить") {
                if let id = renameID { store.rename(workoutID, id, to: renameText) }
            }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Видео с техникой", isPresented: $showVideo) {
            TextField("Ссылка на YouTube", text: $videoText)
            Button("Сохранить") {
                if let id = videoID { store.setVideo(workoutID, id, link: videoText) }
            }
            Button("Сбросить на поиск", role: .destructive) {
                if let id = videoID { store.setVideo(workoutID, id, link: "") }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Открой видео в YouTube → «Поделиться» → «Копировать ссылку» и вставь сюда.")
        }
    }

    private func share() {
        guard let w = store.workout(workoutID), let url = PDFExporter.make(workout: w) else { return }
        sharing = ShareItem(url: url)
    }

    private func header(_ w: Workout) -> some View {
        let progress = w.totalSets == 0 ? 0 : Double(w.doneSets) / Double(w.totalSets)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TechLabel(String(format: "Тренировка %02ld", w.number), color: Theme.orange)
                TechLabel(w.legDay ? "· день ног" : "· верх тела")
            }
            Text(w.title)
                .font(.system(size: 40, weight: .semibold))
                .tracking(-1.4)
                .foregroundColor(Theme.ink)
            Text(w.subtitle)
                .foregroundColor(Theme.muted)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.07))
                    Capsule()
                        .fill(Theme.gradient)
                        .frame(width: max(8, geo.size.width * progress))
                }
            }
            .frame(height: 8)
            .animation(.spring(response: 0.4), value: progress)

            HStack(spacing: 10) {
                StatBox(title: "Подходы", value: "\(w.doneSets)/\(w.totalSets)")
                StatBox(title: "Тоннаж", value: "\(Int(w.tonnage)) кг")
                StatBox(title: "Упражн.", value: "\(w.exercises.count)")
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private func footer(_ w: Workout) -> some View {
        VStack(spacing: 12) {
            if let date = w.completedAt {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.gradient)
                    Text("Выполнена \(date.formatted(date: .long, time: .omitted))")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.ink)
                }
                Button {
                    share()
                } label: {
                    Label("Поделиться тренировкой (PDF)", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(PrimaryButton())
                Button("Отметить как невыполненную") { store.reopen(w.id) }
                    .font(.footnote)
            } else {
                Button("Завершить тренировку") {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    store.complete(w.id)
                }
                .buttonStyle(PrimaryButton())
                Button {
                    share()
                } label: {
                    Label("Поделиться (PDF)", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(InkButton())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
    }
}

struct StatBox: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TechLabel(title)
            Text(value)
                .font(.system(size: 18, weight: .semibold).monospacedDigit())
                .foregroundColor(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
    }
}

// MARK: - Exercise card

struct ExerciseCard: View {
    @EnvironmentObject var store: Store
    let workoutID: UUID
    let exercise: Exercise
    var dark: Bool
    var onEditSet: (SetEntry) -> Void
    var onRename: () -> Void
    var onSetVideo: () -> Void

    @Environment(\.openURL) private var openURL
    @State private var showHacks = false
    @State private var showRest = false
    @State private var showLib = false

    private var allDone: Bool { exercise.doneCount == exercise.sets.count }
    private var hackCount: Int { store.hacks(for: exercise.name).count }
    private var textColor: Color { dark ? .white : Theme.ink }
    private var subColor: Color { dark ? Color.white.opacity(0.5) : Theme.muted }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(exercise.name)
                    .font(.system(size: 20, weight: .semibold))
                    .tracking(-0.4)
                    .foregroundColor(textColor)
                if exercise.custom == true {
                    Text("НОВОЕ")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.gradient))
                }
            }
            if let m = exercise.bestE1RM {
                Text("Макс. на 1 раз ≈ \(Int(m.rounded())) кг")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(Theme.orange)
            }
            if !exercise.note.isEmpty {
                Text(exercise.note)
                    .font(.footnote)
                    .foregroundColor(subColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                if exercise.kind != .stretch || exercise.video != nil {
                    Button {
                        if let url = exercise.techniqueURL { openURL(url) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "play.rectangle.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text(exercise.video == nil ? "Техника" : "Моё видео")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(dark ? .black : .white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(dark ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Theme.ink)))
                    }
                    .buttonStyle(.plain)
                }
                if exercise.kind != .stretch {
                    Button {
                        showRest = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "timer")
                                .font(.system(size: 11, weight: .bold))
                            Text(timeString(exercise.rest))
                                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        }
                        .foregroundColor(subColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().stroke(subColor.opacity(0.5), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    showHacks = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "lightbulb.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(hackCount > 0 ? "Лайфхаки \(hackCount)" : "Лайфхаки")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(hackCount > 0 ? Theme.orange : subColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().stroke(hackCount > 0 ? Theme.orange : subColor.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                titleBlock
                Spacer(minLength: 8)
                Text("\(exercise.doneCount)/\(exercise.sets.count)")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(allDone ? Theme.orange : subColor)
                    .padding(.top, 4)
                Menu {
                    Button {
                        onRename()
                    } label: {
                        Label("Переименовать", systemImage: "pencil")
                    }
                    Button {
                        onSetVideo()
                    } label: {
                        Label("Своё видео с техникой", systemImage: "play.rectangle")
                    }
                    Button {
                        showLib = true
                    } label: {
                        Label("Найти в справочнике (фото, мышцы)", systemImage: "figure.strengthtraining.traditional")
                    }
                    Button {
                        store.toggleMain(workoutID, exercise.id)
                    } label: {
                        Label(exercise.kind == .main ? "Перенести в аксессуары" : "Перенести в основу",
                              systemImage: "arrow.up.arrow.down")
                    }
                    Button {
                        store.addSet(workoutID, exercise.id)
                    } label: {
                        Label("Добавить подход", systemImage: "plus")
                    }
                    Button {
                        store.removeSet(workoutID, exercise.id)
                    } label: {
                        Label("Убрать подход", systemImage: "minus")
                    }
                    Button(role: .destructive) {
                        store.deleteExercise(workoutID, exercise.id)
                    } label: {
                        Label("Удалить упражнение", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .bold))
                        .frame(width: 32, height: 28)
                        .contentShape(Rectangle())
                }
                .foregroundColor(subColor)
            }

            VStack(spacing: 8) {
                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { item in
                    SetRow(index: item.offset + 1,
                           set: item.element,
                           unit: exercise.unit,
                           perDumbbell: exercise.perDumbbell,
                           dark: dark,
                           onToggle: {
                               UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                               store.toggleSet(workoutID, exercise.id, item.element.id)
                           },
                           onEdit: { onEditSet(item.element) })
                }
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(dark ? Theme.ink : Color.white)
                .shadow(color: Color.black.opacity(dark ? 0.15 : 0.05), radius: 14, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Theme.orange.opacity(allDone ? 0.8 : 0), lineWidth: 1.5)
        )
        .sheet(isPresented: $showRest) {
            RestPickerSheet(
                title: exercise.name,
                initial: exercise.rest,
                onSave: { store.setRest(workoutID, exercise.id, seconds: $0) },
                onStart: { sec in
                    store.setRest(workoutID, exercise.id, seconds: sec)
                    store.startRest(sec, workout: workoutID, exercise: exercise.id, name: exercise.name)
                }
            )
            .presentationDetents([.height(560)])
        }
        .sheet(isPresented: $showHacks) {
            ExerciseHacksSheet(exerciseName: exercise.name)
                .environmentObject(store)
        }
        .sheet(isPresented: $showLib) {
            LibraryView(initialQuery: Library.query(from: exercise.name), showsClose: true)
                .environmentObject(store)
        }
    }
}

struct SetRow: View {
    let index: Int
    let set: SetEntry
    let unit: SetUnit
    let perDumbbell: Bool
    var dark: Bool
    var onToggle: () -> Void
    var onEdit: () -> Void

    private let big = Font.system(size: 22, weight: .semibold).monospacedDigit()
    private let small = Font.system(size: 12, weight: .semibold, design: .monospaced)

    private var textColor: Color { dark ? .white : Theme.ink }
    private var subColor: Color { dark ? Color.white.opacity(0.45) : Theme.muted }

    private var valueText: String {
        guard let v = set.value else { return "МАКС" }
        return unit == .seconds && v >= 60 ? timeString(v) : "\(v)"
    }

    private var valueUnit: String {
        if unit == .seconds {
            if let v = set.value, v >= 60 { return "мин" }
            return "сек"
        }
        return set.value == nil ? "" : "раз"
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(String(format: "%02ld", index))
                .font(small)
                .foregroundColor(subColor)
                .frame(width: 22)

            Button(action: onEdit) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if unit == .reps {
                        if set.weight > 0 {
                            Text(set.weight.kg).font(big).foregroundColor(textColor)
                            Text(perDumbbell ? "кг×2" : "кг").font(small).foregroundColor(subColor)
                        } else {
                            Text("СВ").font(big).foregroundColor(subColor)
                        }
                        Text("×").font(big).foregroundColor(subColor)
                    }
                    Text(valueText).font(big).foregroundColor(textColor)
                    if !valueUnit.isEmpty {
                        Text(valueUnit).font(small).foregroundColor(subColor)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onToggle) {
                CheckBox(done: set.done, dark: dark, size: 40)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(set.done ? Theme.orange.opacity(dark ? 0.18 : 0.1)
                               : (dark ? Color.white.opacity(0.06) : Color.black.opacity(0.035)))
        )
        .animation(.spring(response: 0.3), value: set.done)
    }
}

// MARK: - Set editor

struct SetEditor: View {
    let target: SetEditTarget
    var onSave: (Double, Int, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var weight: Double
    @State private var reps: Int
    @State private var applyNext = true

    init(target: SetEditTarget, onSave: @escaping (Double, Int, Bool) -> Void) {
        self.target = target
        self.onSave = onSave
        _weight = State(initialValue: target.set.weight)
        _reps = State(initialValue: target.set.value ?? 0)
    }

    private var weightStep: Double { target.perDumbbell ? 1 : 2.5 }
    private var repsStep: Int { target.unit == .seconds ? 5 : 1 }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 20) {
                VStack(spacing: 4) {
                    TechLabel("Подход")
                    Text(target.exerciseName)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(Theme.ink)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 22)

                HStack(spacing: 12) {
                    if target.unit == .reps {
                        StepperColumn(title: target.perDumbbell ? "кг / гантель" : "Вес, кг",
                                      value: weight == 0 ? "СВ" : weight.kg,
                                      minus: { weight = max(0, weight - weightStep) },
                                      plus: { weight += weightStep })
                    }
                    StepperColumn(title: target.unit == .seconds ? "Секунды" : "Повторы",
                                  value: target.unit == .seconds && reps >= 60 ? timeString(reps) : "\(reps)",
                                  minus: { reps = max(0, reps - repsStep) },
                                  plus: { reps += repsStep })
                }

                if !target.set.isMax {
                    Toggle("Применить к следующим подходам", isOn: $applyNext)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Theme.ink)
                        .tint(Theme.orange)
                }

                Button("Сохранить") {
                    onSave(weight, reps, applyNext && !target.set.isMax)
                    dismiss()
                }
                .buttonStyle(InkButton())
            }
            .padding(.horizontal, 20)
        }
    }
}

struct StepperColumn: View {
    let title: String
    let value: String
    var minus: () -> Void
    var plus: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            TechLabel(title, color: Color.white.opacity(0.5))
            Text(value)
                .font(.system(size: 42, weight: .semibold).monospacedDigit())
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            HStack(spacing: 10) {
                Button(action: minus) { Image(systemName: "minus") }
                    .buttonStyle(PillButton())
                Button(action: plus) { Image(systemName: "plus") }
                    .buttonStyle(PillButton())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.ink))
    }
}

// MARK: - Rest timer

struct RestTimerBar: View {
    @EnvironmentObject var store: Store
    @State private var now = Date()
    @State private var showPicker = false
    private let tick = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if let end = store.restEnd {
                let left = max(0, end.timeIntervalSince(now))
                let progress = store.restTotal > 0 ? left / Double(store.restTotal) : 0
                HStack(spacing: 14) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.12), lineWidth: 4)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(Theme.gradient, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName: "timer")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Theme.orange)
                    }
                    .frame(width: 42, height: 42)

                    Button {
                        showPicker = true
                    } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            TechLabel(store.restName.isEmpty ? "Отдых" : "Отдых · \(store.restName)",
                                      color: Color.white.opacity(0.5))
                                .lineLimit(1)
                            HStack(spacing: 6) {
                                Text(timeString(Int(left.rounded(.up))))
                                    .font(.system(size: 28, weight: .semibold).monospacedDigit())
                                    .foregroundColor(.white)
                                Image(systemName: "pencil")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Theme.orange)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        store.stopRest()
                    } label: {
                        Text("Стоп")
                    }
                    .buttonStyle(PillButton())
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Theme.ink)
                )
                .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4), value: store.restEnd)
        .onReceive(tick) { t in
            now = t
            if let end = store.restEnd, t >= end {
                store.finishRest()
            }
        }
        .sheet(isPresented: $showPicker) {
            RestPickerSheet(
                title: store.restName.isEmpty ? "Текущий отдых" : store.restName,
                initial: store.restTotal,
                startLabel: "Запустить заново",
                onSave: { store.setCurrentRest($0) },
                onStart: { store.setCurrentRest($0) }
            )
            .presentationDetents([.height(560)])
        }
    }
}
