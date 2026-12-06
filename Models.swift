import Foundation

enum SetUnit: String, Codable {
    case reps
    case seconds
}

enum ExerciseKind: String, Codable, CaseIterable {
    case main
    case accessory
    case finisher
    case stretch

    var title: String {
        switch self {
        case .main: return "Основа"
        case .accessory: return "Аксессуары"
        case .finisher: return "Спина · Кор · Хват"
        case .stretch: return "Заминка"
        }
    }
}

struct SetEntry: Identifiable, Codable, Hashable {
    var id = UUID()
    /// 0 = собственный вес
    var weight: Double
    /// 0 = на максимум
    var target: Int
    /// фактический результат для подходов на максимум
    var actual: Int?
    var done: Bool = false

    var isMax: Bool { target == 0 }
    var value: Int? { actual ?? (isMax ? nil : target) }
}

struct Exercise: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var note: String = ""
    var kind: ExerciseKind
    var unit: SetUnit = .reps
    var perDumbbell: Bool = false
    /// отдых после подхода, секунды
    var rest: Int
    var sets: [SetEntry]
    /// true — упражнение добавлено пользователем
    var custom: Bool? = nil
    /// своя ссылка на видео с техникой (YouTube)
    var video: String? = nil

    /// Ссылка для кнопки «Техника»: своё видео или поиск на YouTube
    var techniqueURL: URL? {
        if let v = video?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty {
            let full = v.hasPrefix("http") ? v : "https://" + v
            if let u = URL(string: full) { return u }
        }
        let query = "\(name) техника выполнения"
        var comps = URLComponents(string: "https://www.youtube.com/results")
        comps?.queryItems = [URLQueryItem(name: "search_query", value: query)]
        return comps?.url
    }

    var doneCount: Int { sets.filter { $0.done }.count }

    /// Лучший расчётный 1ПМ (формула Эпли) по выполненным подходам
    var bestE1RM: Double? {
        var best: Double?
        for s in sets where s.done && s.weight > 0 {
            guard let reps = s.value, reps > 0 else { continue }
            let e = e1rm(s.weight, reps)
            if best == nil || e > best! { best = e }
        }
        return best
    }
}

struct Workout: Identifiable, Codable, Hashable {
    var id = UUID()
    var number: Int
    var title: String
    var subtitle: String
    var legDay: Bool
    var exercises: [Exercise]
    var completedAt: Date?

    var totalSets: Int { exercises.reduce(0) { $0 + $1.sets.count } }
    var doneSets: Int { exercises.reduce(0) { $0 + $1.doneCount } }

    var tonnage: Double {
        var total: Double = 0
        for e in exercises where e.unit == .reps {
            let k: Double = e.perDumbbell ? 2 : 1
            for s in e.sets where s.done {
                total += s.weight * Double(s.value ?? 0) * k
            }
        }
        return total
    }
}

// MARK: - Лайфхаки (видео из YouTube / Instagram)

enum HackSource {
    case youtube(id: String)
    case instagram(embed: URL)
    case other
}

struct Hack: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var link: String
    /// название упражнения, к которому привязано видео (nil — без привязки)
    var exercise: String?
    var added: Date = Date()

    var url: URL? {
        let t = link.trimmingCharacters(in: .whitespacesAndNewlines)
        return URL(string: t.hasPrefix("http") ? t : "https://" + t)
    }

    var source: HackSource {
        guard let u = url, let host = u.host?.lowercased() else { return .other }
        let parts = u.pathComponents.filter { $0 != "/" }
        if host.contains("youtu.be"), let first = parts.first {
            return .youtube(id: first)
        }
        if host.contains("youtube.com") {
            if let v = URLComponents(url: u, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "v" })?.value {
                return .youtube(id: v)
            }
            if parts.count >= 2, ["shorts", "embed", "live"].contains(parts[0]) {
                return .youtube(id: parts[1])
            }
        }
        if host.contains("instagram.com"), parts.count >= 2,
           ["reel", "reels", "p", "tv"].contains(parts[0]) {
            let kind = parts[0] == "reels" ? "reel" : parts[0]
            if let e = URL(string: "https://www.instagram.com/\(kind)/\(parts[1])/embed/") {
                return .instagram(embed: e)
            }
        }
        return .other
    }

    var isInstagram: Bool {
        if case .instagram = source { return true }
        return false
    }

    var thumbnail: URL? {
        if case .youtube(let id) = source {
            return URL(string: "https://img.youtube.com/vi/\(id)/hqdefault.jpg")
        }
        return nil
    }

    /// Что открывать во встроенном плеере
    var playerURL: URL? {
        switch source {
        case .youtube(let id): return URL(string: "https://m.youtube.com/watch?v=\(id)")
        case .instagram(let embed): return embed
        case .other: return url
        }
    }
}

extension Double {
    var kg: String {
        if self.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(self))
        }
        return String(format: "%.1f", self).replacingOccurrences(of: ".", with: ",")
    }
}

func timeString(_ seconds: Int) -> String {
    let m = seconds / 60
    let s = seconds % 60
    return String(format: "%ld:%02ld", m, s)
}


// MARK: - Сохранённый план

struct SavedPlan: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var notes: String
    var workouts: [Workout]
    var updated: Date = Date()

    var doneCount: Int { workouts.filter { $0.completedAt != nil }.count }
    var isStarted: Bool { doneCount > 0 }
    var exerciseCount: Int { workouts.reduce(0) { $0 + $1.exercises.count } }
}

// MARK: - Прогресс: максимум на 1 раз, цели, вес тела

/// Максимум на 1 повторение (формула Эпли). 1 повтор = сам вес.
func e1rm(_ weight: Double, _ reps: Int) -> Double {
    guard weight > 0, reps > 0 else { return 0 }
    return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
}

/// Ключ упражнения: без регистра, ё = е
func liftKey(_ name: String) -> String {
    name.lowercased()
        .replacingOccurrences(of: "ё", with: "е")
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

/// Лучший подход упражнения в завершённой тренировке
struct LiftLog: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var workoutID: UUID?
    var exercise: String
    var weight: Double
    var reps: Int
    var max1: Double
}

struct LiftGoal: Codable, Hashable {
    /// желанный вес на 1 раз
    var target: Double?
    /// свой старт (если пусто — из первой тренировки)
    var start: Double?
}

struct BodyProfile: Codable, Hashable {
    var weight: Double?
    var height: Double?
}

struct ProgressData: Codable {
    var log: [LiftLog] = []
    var goals: [String: LiftGoal] = [:]
    var profile = BodyProfile()
    var backfilled = false
}

/// Сводка по одному упражнению для экрана «Прогресс»
struct LiftStat: Identifiable {
    var id: String { key }
    let key: String
    let name: String
    let entries: [LiftLog]
    let goal: LiftGoal?

    var autoStart: Double? { entries.first?.max1 }
    var start: Double? { goal?.start ?? autoStart }
    var current: Double? { entries.map { $0.max1 }.max() }
    var target: Double? { goal?.target }

    /// 0…1 — путь от старта к цели
    var ratio: Double? {
        guard let t = target, let c = current else { return nil }
        let s = start ?? 0
        guard t > s else { return c >= t ? 1 : 0 }
        return min(1, max(0, (c - s) / (t - s)))
    }
}

/// Вкладка программы
struct PlanTab: Identifiable, Hashable {
    let id: UUID
    let name: String
    let isCurrent: Bool
}

/// Число из поля ввода: «62,5» → 62.5
func parseNumber(_ s: String) -> Double? {
    let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
    guard !t.isEmpty, let v = Double(t), v >= 0 else { return nil }
    return v
}
