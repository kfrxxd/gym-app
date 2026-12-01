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

    var doneCount: Int { sets.filter { $0.done }.count }

    /// Лучший расчётный 1ПМ (формула Эпли) по выполненным подходам
    var bestE1RM: Double? {
        var best: Double?
        for s in sets where s.done && s.weight > 0 {
            guard let reps = s.value, reps > 0 else { continue }
            let e = s.weight * (1.0 + Double(reps) / 30.0)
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
