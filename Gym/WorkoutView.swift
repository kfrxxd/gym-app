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

struct WorkoutView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let workoutID: UUID

    @State private var editing: SetEditTarget?
    @State private var showAdd = false
    @State private var newName = ""
    @State private var showRename = false
    @State private var renameID: UUID?
    @State private var renameText = ""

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
                                TechLabel(kind.title).padding(.top, 8)
                                ForEach(list) { e in
                                    ExerciseCard(
                                        workoutID: w.id,
                                        exercise: e,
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
        .toolbar {
            ToolbarItem(placement: .principal) {
                TechLabel(String(format: "Тренировка %02ld", store.workout(workoutID)?.number ?? 0),
                          color: .white)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    newName = ""
                    showAdd = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
            }
        }
        .sheet(item: $editing) { target in
            SetEditor(target: target) { weight, reps, applyNext in
                store.updateSet(workoutID, target.exerciseID, target.set.id,
                                weight: weight, reps: reps, applyToNext: applyNext)
            }
            .presentationDetents([.height(400)])
            .presentationDragIndicator(.visible)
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
    }

    private func header(_ w: Workout) -> some View {
        let progress = w.totalSets == 0 ? 0 : Double(w.doneSets) / Double(w.totalSets)
        return VStack(alignment: .leading, spacing: 10) {
            if w.legDay {
                TechLabel("День ног", color: Theme.orange)
            } else {
                TechLabel("Верх тела", color: Theme.orange)
            }
            Text(w.title)
                .font(.system(size: 34, weight: .heavy, design: .rounded))
            Text(w.subtitle)
                .foregroundColor(Theme.dim)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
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
        .padding(.top, 8)
    }

    @ViewBuilder
    private func footer(_ w: Workout) -> some View {
        if let date = w.completedAt {
            VStack(spacing: 10) {
                HStack {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.gradient)
                    Text("Выполнена \(date.formatted(date: .long, time: .omitted))")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                }
                Button("Отметить как невыполненную") { store.reopen(w.id) }
                    .font(.footnote)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
        } else {
            Button("Завершить тренировку") {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                store.complete(w.id)
                dismiss()
            }
            .buttonStyle(PrimaryButton())
            .padding(.top, 16)
        }
    }
}

struct StatBox: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TechLabel(title)
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.faint))
    }
}

// MARK: - Exercise card

struct ExerciseCard: View {
    @EnvironmentObject var store: Store
    let workoutID: UUID
    let exercise: Exercise
    var onEditSet: (SetEntry) -> Void
    var onRename: () -> Void

    private var allDone: Bool { exercise.doneCount == exercise.sets.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                    if !exercise.note.isEmpty {
                        Text(exercise.note)
                            .font(.footnote)
                            .foregroundColor(Theme.dim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                Text("\(exercise.doneCount)/\(exercise.sets.count)")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(allDone ? Theme.orange : Theme.dim)
                    .padding(.top, 4)
                Menu {
                    Button {
                        onRename()
                    } label: {
                        Label("Переименовать", systemImage: "pencil")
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
                .foregroundColor(Theme.dim)
            }

            VStack(spacing: 8) {
                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { item in
                    SetRow(index: item.offset + 1,
                           set: item.element,
                           unit: exercise.unit,
                           perDumbbell: exercise.perDumbbell,
                           onToggle: {
                               UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                               store.toggleSet(workoutID, exercise.id, item.element.id)
                           },
                           onEdit: { onEditSet(item.element) })
                }
            }
        }
        .glassCard()
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.orange.opacity(allDone ? 0.5 : 0), lineWidth: 1.5)
        )
    }
}

struct SetRow: View {
    let index: Int
    let set: SetEntry
    let unit: SetUnit
    let perDumbbell: Bool
    var onToggle: () -> Void
    var onEdit: () -> Void

    private let big = Font.system(size: 21, weight: .bold, design: .rounded).monospacedDigit()
    private let small = Font.system(size: 12, weight: .semibold, design: .monospaced)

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
                .foregroundColor(Theme.dim)
                .frame(width: 22)

            Button(action: onEdit) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if unit == .reps {
                        if set.weight > 0 {
                            Text(set.weight.kg).font(big)
                            Text(perDumbbell ? "кг×2" : "кг").font(small).foregroundColor(Theme.dim)
                        } else {
                            Text("СВ").font(big).foregroundColor(Theme.dim)
                        }
                        Text("×").font(big).foregroundColor(Theme.dim)
                    }
                    Text(valueText).font(big)
                    if !valueUnit.isEmpty {
                        Text(valueUnit).font(small).foregroundColor(Theme.dim)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onToggle) {
                ZStack {
                    Circle()
                        .fill(set.done ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(set.done ? .black : Theme.dim)
                }
                .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(set.done ? Theme.orange.opacity(0.13) : Color.white.opacity(0.04))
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
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 20)

                HStack(spacing: 14) {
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
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .tint(Theme.orange)
                }

                Button("Сохранить") {
                    onSave(weight, reps, applyNext && !target.set.isMax)
                    dismiss()
                }
                .buttonStyle(PrimaryButton())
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
            TechLabel(title)
            Text(value)
                .font(.system(size: 40, weight: .heavy, design: .rounded).monospacedDigit())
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
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.faint))
    }
}

// MARK: - Rest timer

struct RestTimerBar: View {
    @EnvironmentObject var store: Store
    @State private var now = Date()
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

                    VStack(alignment: .leading, spacing: 0) {
                        TechLabel("Отдых")
                        Text(timeString(Int(left.rounded(.up))))
                            .font(.system(size: 28, weight: .heavy, design: .rounded).monospacedDigit())
                    }

                    Spacer()

                    Button("+30") { store.addRest(30) }
                        .buttonStyle(PillButton())
                    Button {
                        store.stopRest()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(PillButton())
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Theme.orange.opacity(0.35), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4), value: store.restEnd)
        .onReceive(tick) { t in
            now = t
            if let end = store.restEnd, t >= end {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                store.finishRest()
            }
        }
    }
}
