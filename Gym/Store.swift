import SwiftUI
import UserNotifications

final class Store: ObservableObject {
    @Published var workouts: [Workout] = [] {
        didSet { save() }
    }
    @Published var restEnd: Date?
    @Published var restTotal: Int = 0
    @Published var restName: String = ""
    var restWorkoutID: UUID?
    var restExerciseID: UUID?
    @Published var homePath: [UUID] = []
    @Published var hacks: [Hack] = [] {
        didSet { saveHacks() }
    }
    /// Сохранённые планы (кроме текущего)
    @Published var library: [SavedPlan] = [] {
        didSet { saveLibrary() }
    }
    var activePlanID: UUID = UUID(uuidString: UserDefaults.standard.string(forKey: "activePlanID") ?? "") ?? UUID() {
        didSet { UserDefaults.standard.set(activePlanID.uuidString, forKey: "activePlanID") }
    }

    private let libraryURL: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("plans_v1.json")

    private let fileURL: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("program_v1.json")

    private let hacksURL: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("hacks_v1.json")

    init() {
        load()
        if let data = try? Data(contentsOf: libraryURL),
           let saved = try? JSONDecoder().decode([SavedPlan].self, from: data) {
            library = saved
        }
        UserDefaults.standard.set(activePlanID.uuidString, forKey: "activePlanID")
        if let data = try? Data(contentsOf: hacksURL),
           let saved = try? JSONDecoder().decode([Hack].self, from: data) {
            hacks = saved
        }
    }

    private func saveHacks() {
        guard let data = try? JSONEncoder().encode(hacks) else { return }
        try? data.write(to: hacksURL, options: .atomic)
    }

    func addHack(title: String, link: String, exercise: String?) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let l = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !l.isEmpty else { return }
        hacks.insert(Hack(title: t.isEmpty ? "Лайфхак" : t, link: l, exercise: exercise), at: 0)
    }

    func deleteHack(_ id: UUID) {
        hacks.removeAll { $0.id == id }
    }

    func hacks(for exercise: String) -> [Hack] {
        hacks.filter { $0.exercise == exercise }
    }

    /// Все названия упражнений в программе (для привязки видео)
    var allExerciseNames: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for w in workouts {
            for e in w.exercises where !seen.contains(e.name) {
                seen.insert(e.name)
                result.append(e.name)
            }
        }
        return result
    }

    // MARK: - Persistence

    private func load() {
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode([Workout].self, from: data) {
            workouts = saved
        } else {
            workouts = Program.make()
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(workouts) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func replaceProgram(_ list: [Workout]) {
        stopRest()
        homePath = []
        workouts = renumber(list, start: 1)
    }

    func appendProgram(_ list: [Workout]) {
        let start = (workouts.map { $0.number }.max() ?? 0) + 1
        workouts = workouts + renumber(list, start: start)
    }

    private func renumber(_ list: [Workout], start: Int) -> [Workout] {
        list.enumerated().map { item in
            var c = item.element
            c.id = UUID()
            c.number = start + item.offset
            return c
        }
    }

    static let defaultPlanName = "Блок 02 · Акцент на верх"

    @Published var planName: String = UserDefaults.standard.string(forKey: "planName") ?? Store.defaultPlanName {
        didSet { UserDefaults.standard.set(planName, forKey: "planName") }
    }

    @Published var planNotes: String = UserDefaults.standard.string(forKey: "planNotes") ?? "" {
        didSet { UserDefaults.standard.set(planNotes, forKey: "planNotes") }
    }

    func resetProgram() {
        archiveCurrent()
        activePlanID = UUID()
        stopRest()
        homePath = []
        workouts = Program.make()
        planName = Store.defaultPlanName
        planNotes = ""
    }

    /// Импорт: заменить план целиком или добавить тренировки к текущему
    func applyImport(_ r: ImportResult, replace: Bool) {
        if replace {
            archiveCurrent()
            activePlanID = UUID()
            replaceProgram(r.workouts)
            if let n = r.name, !n.isEmpty { planName = n }
            planNotes = r.notes ?? ""
        } else {
            appendProgram(r.workouts)
            if let extra = r.notes, !extra.isEmpty {
                planNotes = planNotes.isEmpty ? extra : planNotes + "\n\n" + extra
            }
        }
    }

    // MARK: - Свой план

    func newEmptyPlan() {
        archiveCurrent()
        activePlanID = UUID()
        replaceProgram([])
        planName = "Мой план"
        planNotes = ""
    }

    // MARK: - Библиотека планов

    private func saveLibrary() {
        guard let data = try? JSONEncoder().encode(library) else { return }
        try? data.write(to: libraryURL, options: .atomic)
    }

    /// Текущий план как запись библиотеки
    var currentAsSaved: SavedPlan {
        SavedPlan(id: activePlanID, name: planName, notes: planNotes, workouts: workouts, updated: Date())
    }

    /// Сохранить текущий план в список (перед заменой)
    func archiveCurrent() {
        guard !workouts.isEmpty else { return }
        var list = library.filter { $0.id != activePlanID }
        list.insert(currentAsSaved, at: 0)
        library = list
    }

    /// Сделать сохранённый план текущим (текущий уходит в список)
    func activate(_ id: UUID) {
        guard let p = library.first(where: { $0.id == id }) else { return }
        archiveCurrent()
        stopRest()
        homePath = []
        library.removeAll { $0.id == id }
        activePlanID = p.id
        workouts = p.workouts
        planName = p.name
        planNotes = p.notes
    }

    func renameSaved(_ id: UUID, name: String) {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, let i = library.firstIndex(where: { $0.id == id }) else { return }
        library[i].name = t
    }

    func deleteSaved(_ id: UUID) {
        library.removeAll { $0.id == id }
    }

    /// Удалить текущий план: следующим станет последний сохранённый (или пустой)
    func deleteCurrent() {
        stopRest()
        homePath = []
        if let next = library.first {
            library.removeAll { $0.id == next.id }
            activePlanID = next.id
            workouts = next.workouts
            planName = next.name
            planNotes = next.notes
        } else {
            activePlanID = UUID()
            workouts = []
            planName = "Мой план"
            planNotes = ""
        }
    }

    func duplicateCurrent() {
        var copy = currentAsSaved
        copy.id = UUID()
        copy.name = planName + " (копия)"
        copy.workouts = ImportExport.cleaned(workouts)
        library.insert(copy, at: 0)
    }

    func renamePlan(_ name: String) {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { planName = t }
    }

    private func renumberAll() {
        var list = workouts
        for i in list.indices { list[i].number = i + 1 }
        workouts = list
    }

    func addWorkout(title: String, legDay: Bool) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let w = Workout(number: workouts.count + 1,
                        title: t.isEmpty ? "Тренировка \(workouts.count + 1)" : t,
                        subtitle: legDay ? "День ног" : "Своя тренировка",
                        legDay: legDay,
                        exercises: [],
                        completedAt: nil)
        workouts.append(w)
    }

    func renameWorkout(_ id: UUID, title: String) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        mutateWorkout(id) { $0.title = t }
    }

    func deleteWorkout(_ id: UUID) {
        homePath = []
        workouts.removeAll { $0.id == id }
        renumberAll()
    }

    func moveWorkout(_ id: UUID, by delta: Int) {
        guard let i = workouts.firstIndex(where: { $0.id == id }) else { return }
        let j = i + delta
        guard j >= 0, j < workouts.count else { return }
        var list = workouts
        list.swapAt(i, j)
        workouts = list
        renumberAll()
    }

    func toggleMain(_ wid: UUID, _ eid: UUID) {
        mutateExercise(wid, eid) { e in
            if e.kind == .main {
                e.kind = .accessory
                e.rest = 90
            } else {
                e.kind = .main
                e.rest = 180
            }
        }
    }

    // MARK: - Queries

    var nextWorkout: Workout? { workouts.first { $0.completedAt == nil } }
    var doneCount: Int { workouts.filter { $0.completedAt != nil }.count }
    var progress: Double {
        workouts.isEmpty ? 0 : Double(doneCount) / Double(workouts.count)
    }

    func workout(_ id: UUID) -> Workout? { workouts.first { $0.id == id } }

    // MARK: - Mutations

    func mutateWorkout(_ id: UUID, _ change: (inout Workout) -> Void) {
        guard let i = workouts.firstIndex(where: { $0.id == id }) else { return }
        var w = workouts[i]
        change(&w)
        workouts[i] = w
    }

    func mutateExercise(_ wid: UUID, _ eid: UUID, _ change: (inout Exercise) -> Void) {
        mutateWorkout(wid) { w in
            if let j = w.exercises.firstIndex(where: { $0.id == eid }) {
                change(&w.exercises[j])
            }
        }
    }

    func toggleSet(_ wid: UUID, _ eid: UUID, _ sid: UUID) {
        var restAfter = 0
        var name = ""
        mutateExercise(wid, eid) { e in
            guard let k = e.sets.firstIndex(where: { $0.id == sid }) else { return }
            e.sets[k].done.toggle()
            if e.sets[k].done {
                restAfter = e.rest
                name = e.name
            }
        }
        if restAfter > 0 {
            startRest(restAfter, workout: wid, exercise: eid, name: name)
        }
    }

    /// Время отдыха для одного упражнения (точное, в секундах)
    func setRest(_ wid: UUID, _ eid: UUID, seconds: Int) {
        mutateExercise(wid, eid) { $0.rest = max(0, seconds) }
    }

    func updateSet(_ wid: UUID, _ eid: UUID, _ sid: UUID, weight: Double, reps: Int, applyToNext: Bool) {
        mutateExercise(wid, eid) { e in
            guard let k = e.sets.firstIndex(where: { $0.id == sid }) else { return }
            for i in k..<e.sets.count {
                if i != k && !applyToNext { break }
                e.sets[i].weight = weight
                if e.sets[i].isMax {
                    if i == k { e.sets[i].actual = reps }
                } else {
                    e.sets[i].target = reps
                }
            }
        }
    }

    func addSet(_ wid: UUID, _ eid: UUID) {
        mutateExercise(wid, eid) { e in
            if let last = e.sets.last {
                e.sets.append(SetEntry(weight: last.weight, target: last.target))
            } else {
                e.sets.append(SetEntry(weight: 0, target: 10))
            }
        }
    }

    func removeSet(_ wid: UUID, _ eid: UUID) {
        mutateExercise(wid, eid) { e in
            if e.sets.count > 1 { e.sets.removeLast() }
        }
    }

    func rename(_ wid: UUID, _ eid: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        mutateExercise(wid, eid) { $0.name = trimmed }
    }

    func setVideo(_ wid: UUID, _ eid: UUID, link: String) {
        let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
        mutateExercise(wid, eid) { $0.video = trimmed.isEmpty ? nil : trimmed }
    }

    func deleteExercise(_ wid: UUID, _ eid: UUID) {
        mutateWorkout(wid) { w in
            w.exercises.removeAll { $0.id == eid }
        }
    }

    func addExercise(_ wid: UUID, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let sets = (0..<3).map { _ in SetEntry(weight: 0, target: 10) }
        let new = Exercise(name: trimmed, kind: .accessory, rest: 90, sets: sets, custom: true)
        mutateWorkout(wid) { w in
            if let firstFinisher = w.exercises.firstIndex(where: { $0.kind == .finisher || $0.kind == .stretch }) {
                w.exercises.insert(new, at: firstFinisher)
            } else {
                w.exercises.append(new)
            }
        }
    }

    func complete(_ wid: UUID) {
        stopRest()
        mutateWorkout(wid) { $0.completedAt = Date() }
    }

    func reopen(_ wid: UUID) {
        mutateWorkout(wid) { $0.completedAt = nil }
    }

    // MARK: - Rest timer

    func startRest(_ seconds: Int, workout: UUID? = nil, exercise: UUID? = nil, name: String = "") {
        TimerSound.stop()
        guard seconds > 0 else {
            stopRest()
            return
        }
        restWorkoutID = workout
        restExerciseID = exercise
        restName = name
        restTotal = seconds
        let end = Date().addingTimeInterval(TimeInterval(seconds))
        restEnd = end
        scheduleNotification(at: end)
    }

    /// Поставить точное время текущему таймеру и запомнить его для этого упражнения
    func setCurrentRest(_ seconds: Int) {
        if let w = restWorkoutID, let e = restExerciseID {
            setRest(w, e, seconds: seconds)
        }
        startRest(seconds, workout: restWorkoutID, exercise: restExerciseID, name: restName)
    }

    func stopRest() {
        restEnd = nil
        TimerSound.stop()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["rest"])
    }

    func finishRest() {
        restEnd = nil
        TimerSound.play()
    }

    func requestNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func scheduleNotification(at date: Date) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["rest"])
        let content = UNMutableNotificationContent()
        content.title = "Отдых окончен"
        content.body = restName.isEmpty ? "Пора на следующий подход" : "Следующий подход: \(restName)"
        content.sound = UNNotificationSound(named: UNNotificationSoundName("timer_sound.wav"))
        let interval = max(1, date.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: "rest", content: content, trigger: trigger)
        center.add(request, withCompletionHandler: nil)
    }
}
