import SwiftUI
import UIKit

/// «Мой план»: импорт/экспорт всего плана и редактирование списка тренировок
struct PlanSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var sharing: ShareItem?
    @State private var errorText: String?
    @State private var showError = false

    @State private var showAddWorkout = false
    @State private var newWorkoutTitle = ""

    @State private var showRenamePlan = false
    @State private var planNameText = ""

    @State private var renameWorkoutID: UUID?
    @State private var renameWorkoutText = ""
    @State private var showRenameWorkout = false

    @State private var deleteWorkoutID: UUID?
    @State private var showDeleteWorkout = false

    @State private var confirmEmpty = false
    @State private var confirmReset = false
    @State private var showNotesEditor = false
    @State private var showFullReset = false

    private var exerciseCount: Int {
        store.workouts.reduce(0) { $0 + $1.exercises.count }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                content
            }
        }
        .fullResetAlert($showFullReset)
        .sheet(isPresented: $showNotesEditor) {
            NotesEditor()
                .environmentObject(store)
        }
        .sheet(item: $sharing) { item in
            ActivityView(items: [item.url])
                .presentationDetents([.medium, .large])
        }
        .alert("Не получилось", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
        .alert("Новая тренировка", isPresented: $showAddWorkout) {
            TextField("Название, например «Спина + бицепс»", text: $newWorkoutTitle)
            Button("Верх тела") { store.addWorkout(title: newWorkoutTitle, legDay: false) }
            Button("День ног") { store.addWorkout(title: newWorkoutTitle, legDay: true) }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Название плана", isPresented: $showRenamePlan) {
            TextField("Название", text: $planNameText)
            Button("Сохранить") { store.renamePlan(planNameText) }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Переименовать тренировку", isPresented: $showRenameWorkout) {
            TextField("Название", text: $renameWorkoutText)
            Button("Сохранить") {
                if let id = renameWorkoutID { store.renameWorkout(id, title: renameWorkoutText) }
            }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Удалить тренировку?", isPresented: $showDeleteWorkout) {
            Button("Удалить", role: .destructive) {
                if let id = deleteWorkoutID { store.deleteWorkout(id) }
            }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Начать пустой план?", isPresented: $confirmEmpty) {
            Button("Начать", role: .destructive) { store.newEmptyPlan() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Текущий план сохранится в «Мои планы» — его можно будет вернуть.")
        }
        .alert("Вернуть стандартный план?", isPresented: $confirmReset) {
            Button("Вернуть", role: .destructive) { store.resetProgram() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Текущий план сохранится в «Мои планы» — его можно будет вернуть.")
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                TechLabel("Мой план", color: Theme.orange)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(PillButton(dark: false))
            }
            .padding(.top, 20)

            Text(store.planName)
                .font(.system(size: 32, weight: .semibold))
                .tracking(-1)
                .foregroundColor(Theme.ink)
            Text("\(store.workouts.count) тренировок · \(exerciseCount) упражнений")
                .font(.subheadline)
                .foregroundColor(Theme.muted)

            if !store.planNotes.isEmpty {
                NotesCard(notes: store.planNotes)
            }

            PlanLibrarySection()

            TechLabel("Поделиться планом").padding(.top, 8)
            VStack(spacing: 8) {
                ActionRow(icon: "doc.richtext", title: "Весь план в PDF",
                          subtitle: "Все тренировки одним документом — удобно читать и отправить", accent: true) {
                    exportPDF()
                }
                ActionRow(icon: "square.and.arrow.up", title: "Файл плана (.sportwith)",
                          subtitle: "Друг загрузит его в SPORTWITH на iPhone или Android") {
                    exportPlan(clean: true)
                }
                ActionRow(icon: "externaldrive", title: "Резервная копия",
                          subtitle: "Тот же файл, но с твоими отметками и датами") {
                    exportPlan(clean: false)
                }
            }

            ImportExportCard()
                .padding(.top, 4)

            TechLabel("Свой план").padding(.top, 8)
            VStack(spacing: 8) {
                ActionRow(icon: "plus.rectangle.on.rectangle", title: "Добавить тренировку",
                          subtitle: "Упражнения добавляются внутри тренировки кнопкой «+»") {
                    newWorkoutTitle = ""
                    showAddWorkout = true
                }
                ActionRow(icon: "pencil", title: "Переименовать план", subtitle: store.planName) {
                    planNameText = store.planName
                    showRenamePlan = true
                }
                ActionRow(icon: "note.text", title: "Примечания к плану",
                          subtitle: store.planNotes.isEmpty ? "Советы, питание, расшифровка режимов" : "Редактировать") {
                    showNotesEditor = true
                }
                ActionRow(icon: "sparkles", title: "Новый пустой план",
                          subtitle: "Начать с чистого листа") {
                    confirmEmpty = true
                }
                ActionRow(icon: "arrow.counterclockwise", title: "Вернуть стандартный план",
                          subtitle: Store.defaultPlanName) {
                    confirmReset = true
                }
            }

            TechLabel("Опасная зона").padding(.top, 8)
            ActionRow(icon: "trash", title: "Полный сброс",
                      subtitle: "Удалить все программы, результаты, цели и лайфхаки") {
                showFullReset = true
            }

            TechLabel("Тренировки").padding(.top, 8)
            if store.workouts.isEmpty {
                Text("Пока нет тренировок. Нажми «Добавить тренировку».")
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
            }
            ForEach(store.workouts) { w in
                workoutRow(w)
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 40)
    }

    private func workoutRow(_ w: Workout) -> some View {
    HStack(spacing: 12) {
        Text(String(format: "%02ld", w.number))
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundColor(Theme.orange)
        VStack(alignment: .leading, spacing: 2) {
            Text(w.title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Theme.ink)
            Text("\(w.exercises.count) упр. · \(w.totalSets) подх.")
                .font(.caption)
                .foregroundColor(Theme.muted)
        }
        Spacer()
        Menu {
            Button {
                renameWorkoutID = w.id
                renameWorkoutText = w.title
                showRenameWorkout = true
            } label: {
                Label("Переименовать", systemImage: "pencil")
            }
            Button {
                store.moveWorkout(w.id, by: -1)
            } label: {
                Label("Выше", systemImage: "arrow.up")
            }
            Button {
                store.moveWorkout(w.id, by: 1)
            } label: {
                Label("Ниже", systemImage: "arrow.down")
            }
            Button(role: .destructive) {
                deleteWorkoutID = w.id
                showDeleteWorkout = true
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Theme.ink)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
    }
    .padding(14)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white))
    }

    private func exportPlan(clean: Bool) {
        guard !store.workouts.isEmpty else {
            errorText = "План пустой — сначала добавь тренировки."
            showError = true
            return
        }
        if let url = ImportExport.exportFile(store.workouts, clean: clean, name: store.planName, notes: store.planNotes) {
            sharing = ShareItem(url: url)
        } else {
            errorText = "Не удалось создать файл."
            showError = true
        }
    }

    private func exportPDF() {
        guard !store.workouts.isEmpty else {
            errorText = "План пустой — сначала добавь тренировки."
            showError = true
            return
        }
        if let url = PDFExporter.makePlan(workouts: store.workouts, name: store.planName, notes: store.planNotes) {
            sharing = ShareItem(url: url)
        } else {
            errorText = "Не удалось создать PDF."
            showError = true
        }
    }
}

struct ActionRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var accent: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(accent ? .black : .white)
                    .frame(width: 44, height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(accent ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Theme.ink))
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Theme.ink)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(Theme.muted)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.muted)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Примечания к плану: сворачиваемая карточка
struct NotesCard: View {
    let notes: String
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "pin.fill")
                    .foregroundStyle(Theme.gradient)
                Text("Примечания к плану")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Spacer()
            }
            Text(notes)
                .font(.system(size: 14))
                .foregroundColor(Theme.ink.opacity(0.8))
                .lineLimit(expanded ? nil : 4)
                .fixedSize(horizontal: false, vertical: true)
            Button(expanded ? "Свернуть" : "Показать всё") {
                withAnimation(.spring(response: 0.35)) { expanded.toggle() }
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(Theme.orange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .lightCard()
    }
}

/// Редактор примечаний
struct NotesEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .font(.system(size: 15))
                .padding(12)
                .navigationTitle("Примечания")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отмена") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Сохранить") {
                            store.planNotes = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            dismiss()
                        }
                    }
                }
        }
        .onAppear { text = store.planNotes }
    }
}

/// «Мои планы»: текущий, новые и старые планы
struct PlanLibrarySection: View {
    @EnvironmentObject var store: Store

    @State private var sharing: ShareItem?
    @State private var renameID: UUID?
    @State private var renameText = ""
    @State private var showRename = false
    @State private var deleteID: UUID?
    @State private var showDelete = false
    @State private var showDeleteCurrent = false
    @State private var activateID: UUID?
    @State private var showActivate = false

    private var newPlans: [SavedPlan] { store.library.filter { !$0.isStarted } }
    private var oldPlans: [SavedPlan] { store.library.filter { $0.isStarted } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TechLabel("Мои планы").padding(.top, 8)

            currentCard

            if store.library.isEmpty {
                Text("Когда загрузишь новый план или начнёшь пустой, текущий сохранится здесь — его можно будет вернуть.")
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !newPlans.isEmpty {
                TechLabel("Новые · ещё не начаты", color: Theme.orange).padding(.top, 6)
                ForEach(newPlans) { p in row(p) }
            }
            if !oldPlans.isEmpty {
                TechLabel("Старые · с прогрессом").padding(.top, 6)
                ForEach(oldPlans) { p in row(p) }
            }
        }
        .sheet(item: $sharing) { item in
            ActivityView(items: [item.url])
                .presentationDetents([.medium, .large])
        }
        .alert("Переименовать план", isPresented: $showRename) {
            TextField("Название", text: $renameText)
            Button("Сохранить") {
                if let id = renameID { store.renameSaved(id, name: renameText) }
            }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Удалить план?", isPresented: $showDelete) {
            Button("Удалить", role: .destructive) {
                if let id = deleteID { store.deleteSaved(id) }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("План и его отметки удалятся навсегда.")
        }
        .alert("Удалить текущий план?", isPresented: $showDeleteCurrent) {
            Button("Удалить", role: .destructive) { store.deleteCurrent() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text(store.library.isEmpty
                 ? "План удалится, останется пустой план."
                 : "План удалится, текущим станет «\(store.library.first?.name ?? "")».")
        }
        .alert("Сделать этот план текущим?", isPresented: $showActivate) {
            Button("Сделать текущим") {
                if let id = activateID { store.activate(id) }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Текущий план «\(store.planName)» сохранится в список вместе с отметками.")
        }
    }

    private var currentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("ТЕКУЩИЙ")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1)
                    .foregroundColor(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.gradient))
                Spacer()
            }
            Text(store.planName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white)
            Text("\(store.workouts.count) трен. · выполнено \(store.doneCount)/\(store.workouts.count)")
                .font(.caption)
                .foregroundColor(.white.opacity(0.55))
            HStack(spacing: 8) {
                Button {
                    store.duplicateCurrent()
                } label: {
                    Label("Копия", systemImage: "plus.square.on.square")
                }
                .buttonStyle(PillButton())
                Button(role: .destructive) {
                    showDeleteCurrent = true
                } label: {
                    Label("Удалить", systemImage: "trash")
                }
                .buttonStyle(PillButton())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard(radius: 22)
    }

    private func row(_ p: SavedPlan) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(p.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(2)
                Text("\(p.workouts.count) трен. · \(p.exerciseCount) упр. · выполнено \(p.doneCount)/\(p.workouts.count)")
                    .font(.caption)
                    .foregroundColor(Theme.muted)
                Text("Сохранён \(p.updated.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption2)
                    .foregroundColor(Theme.muted)
            }
            Spacer()
            Menu {
                Button {
                    activateID = p.id
                    showActivate = true
                } label: {
                    Label("Сделать текущим / изменить", systemImage: "checkmark.circle")
                }
                Button {
                    renameID = p.id
                    renameText = p.name
                    showRename = true
                } label: {
                    Label("Переименовать", systemImage: "pencil")
                }
                Button {
                    if let url = ImportExport.exportFile(p.workouts, clean: true, name: p.name, notes: p.notes) {
                        sharing = ShareItem(url: url)
                    }
                } label: {
                    Label("Поделиться файлом", systemImage: "square.and.arrow.up")
                }
                Button(role: .destructive) {
                    deleteID = p.id
                    showDelete = true
                } label: {
                    Label("Удалить", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Theme.ink)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white))
        .contentShape(Rectangle())
        .onTapGesture {
            activateID = p.id
            showActivate = true
        }
    }
}
