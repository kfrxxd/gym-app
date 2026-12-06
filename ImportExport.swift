import Foundation
import PDFKit

// MARK: - Формат файла .sportwith (одинаковый для iPhone и Android)

struct ExSet: Codable {
    var weight: Double
    var target: Int
    var actual: Int?
    var done: Bool?
}

struct ExExercise: Codable {
    var name: String
    var note: String?
    var kind: String
    var unit: String?
    var perDumbbell: Bool?
    var rest: Int?
    var custom: Bool?
    var video: String?
    var sets: [ExSet]
}

struct ExWorkout: Codable {
    var number: Int
    var title: String
    var subtitle: String?
    var legDay: Bool?
    /// миллисекунды с 1970
    var completedAt: Int64?
    var exercises: [ExExercise]
}

struct ExFile: Codable {
    var format: String
    var version: Int
    var workouts: [ExWorkout]
    var name: String?
    var notes: String?
}

enum ImportExport {

    // MARK: Экспорт

    static func toExchange(_ list: [Workout]) -> ExFile {
        let ws = list.map { w -> ExWorkout in
            let ex = w.exercises.map { e -> ExExercise in
                ExExercise(name: e.name,
                           note: e.note,
                           kind: e.kind.rawValue,
                           unit: e.unit.rawValue,
                           perDumbbell: e.perDumbbell,
                           rest: e.rest,
                           custom: e.custom ?? false,
                           video: e.video,
                           sets: e.sets.map { ExSet(weight: $0.weight, target: $0.target, actual: $0.actual, done: $0.done) })
            }
            var ms: Int64? = nil
            if let d = w.completedAt { ms = Int64(d.timeIntervalSince1970 * 1000) }
            return ExWorkout(number: w.number, title: w.title, subtitle: w.subtitle,
                             legDay: w.legDay, completedAt: ms, exercises: ex)
        }
        return ExFile(format: "sportwith", version: 1, workouts: ws)
    }

    static func fromExchange(_ f: ExFile) -> [Workout] {
        f.workouts.map { w in
            let ex = w.exercises.map { e -> Exercise in
                let kind = ExerciseKind(rawValue: e.kind.lowercased()) ?? .accessory
                let unit = SetUnit(rawValue: (e.unit ?? "reps").lowercased()) ?? .reps
                return Exercise(name: e.name,
                                note: e.note ?? "",
                                kind: kind,
                                unit: unit,
                                perDumbbell: e.perDumbbell ?? false,
                                rest: e.rest ?? defaultRest(kind),
                                sets: e.sets.map { SetEntry(weight: $0.weight, target: $0.target, actual: $0.actual, done: $0.done ?? false) },
                                custom: (e.custom ?? false) ? true : nil,
                                video: e.video)
            }
            var date: Date? = nil
            if let ms = w.completedAt { date = Date(timeIntervalSince1970: Double(ms) / 1000) }
            return Workout(number: w.number,
                           title: w.title,
                           subtitle: w.subtitle ?? "\(ex.count) упр.",
                           legDay: w.legDay ?? isLegDay(ex),
                           exercises: ex,
                           completedAt: date)
        }
    }

    /// Чистый план без отметок — чтобы делиться с другими
    static func cleaned(_ list: [Workout]) -> [Workout] {
        list.map { w in
            var c = w
            c.completedAt = nil
            c.exercises = w.exercises.map { e in
                var x = e
                x.sets = e.sets.map { s in
                    var t = s
                    t.done = false
                    if t.isMax { t.actual = nil }
                    return t
                }
                return x
            }
            return c
        }
    }

    static func exportFile(_ list: [Workout], clean: Bool = true, name: String? = nil, notes: String? = nil) -> URL? {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        var file = toExchange(clean ? cleaned(list) : list)
        file.name = name
        file.notes = (notes?.isEmpty ?? true) ? nil : notes
        guard let data = try? enc.encode(file) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("SPORTWITH_programma.sportwith")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    // MARK: Импорт

    /// PDF, файл .sportwith (JSON) или обычный текст
    static func importData(_ data: Data) -> ImportResult {
        if data.count > 4, let head = String(data: data.prefix(5), encoding: .ascii), head.hasPrefix("%PDF") {
            guard let doc = PDFDocument(data: data), let text = doc.string else { return ImportResult(workouts: []) }
            return parsePlan(text)
        }
        if DocxReader.isZip(data) {
            guard let text = DocxReader.text(data) else { return ImportResult(workouts: []) }
            return parsePlan(text)
        }
        if let f = try? JSONDecoder().decode(ExFile.self, from: data), !f.workouts.isEmpty {
            return ImportResult(workouts: fromExchange(f), name: f.name, notes: f.notes)
        }
        if let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1251) {
            return parsePlan(text)
        }
        return ImportResult(workouts: [])
    }

    // MARK: Разбор текста

    struct Draft {
        var title: String
        var exercises: [Exercise]
    }

    static func parseText(_ raw: String) -> [Workout] {
        var drafts: [Draft] = []

        for rawLine in raw.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let low = line.lowercased()

            if low.contains("оценка тренировки") { break }

            // «✓ выполнено» / «— пропущено» отдельной строкой (из нашего PDF)
            if low.firstGroups("^[✓—\\-]?\\s*(выполнено|пропущено)$") != nil {
                if low.contains("выполн"),
                   let di = drafts.indices.last,
                   let ei = drafts[di].exercises.indices.last,
                   !drafts[di].exercises[ei].sets.isEmpty {
                    let si = drafts[di].exercises[ei].sets.count - 1
                    drafts[di].exercises[ei].sets[si].done = true
                }
                continue
            }

            if isNoise(low) { continue }

            if let title = headerTitle(low, original: line) {
                drafts.append(Draft(title: title, exercises: []))
                continue
            }

            // Строка подхода из PDF: «01  60 кг × 5 повт.  ✓ выполнено»
            if low.firstGroups("^\\d{2}\\s") != nil,
               low.contains("кг") || low.contains("повт") || low.contains("сек") || low.contains("мин")
                || low.contains("свой вес") || low.contains("макс") {
                if let di = drafts.indices.last, let ei = drafts[di].exercises.indices.last {
                    let parsed = parseSetLine(low)
                    drafts[di].exercises[ei].sets.append(parsed.set)
                    if parsed.seconds { drafts[di].exercises[ei].unit = .seconds }
                }
                continue
            }

            if let e = parseExercise(low) {
                if drafts.isEmpty { drafts.append(Draft(title: "", exercises: [])) }
                drafts[drafts.count - 1].exercises.append(e)
            }
        }

        var result: [Workout] = []
        for d in drafts where !d.exercises.isEmpty {
            let ex = d.exercises.map { e -> Exercise in
                var c = e
                if c.sets.isEmpty {
                    if c.kind == .stretch {
                        c.unit = .seconds
                        c.sets = [SetEntry(weight: 0, target: 480)]
                    } else {
                        c.sets = (0..<3).map { _ in SetEntry(weight: 0, target: 10) }
                    }
                }
                return c
            }
            let n = result.count + 1
            result.append(Workout(number: n,
                                  title: d.title.isEmpty ? "Тренировка \(n)" : d.title,
                                  subtitle: "\(ex.count) упр. · импорт",
                                  legDay: isLegDay(ex),
                                  exercises: ex,
                                  completedAt: nil))
        }
        return result
    }

    private static let noise = ["sportwith", "что сделано", "подходы", "тоннаж", "~1пм", "упражнений",
                                "telegram", "сделано в", "добавлено", "оценил", "комментарий",
                                "для тренера", "расчётный", "старт:"]

    private static func isNoise(_ low: String) -> Bool {
        if noise.contains(where: { low.contains($0) }) { return true }
        if low.firstGroups("[a-zа-яё]") == nil { return true }
        if low.firstGroups("^\\d{1,2}\\s+[а-яё]+\\s+\\d{4}") != nil { return true }
        return false
    }

    static func headerTitle(_ low: String, original: String) -> String? {
        if low.firstGroups("^(i|ii|iii|iv|v|vi|vii|viii|ix|x|xi|xii)[.)]?$") != nil { return "" }
        // «1 – ая тренировка», «2-й день», «3 занятие: спина»
        let numbered = "^(\\d{1,2})\\s*[–—\\-]?\\s*(?:ая|я|ой|ое|й|ый|ий)?\\s*(?:тренировк[а-яё]*|занят[а-яё]*|день)\\s*[:.·—–\\-]*\\s*(.*)$"
        if let g = low.firstGroups(numbered) {
            let rest = g[2]
            if rest.isEmpty { return "" }
            let tail = String(original.suffix(rest.count))
            return tail.trimmingCharacters(in: CharacterSet(charactersIn: " :.·—–-"))
        }
        let p = "^(тренировка|трен\\.|день|day|workout|занятие)\\s*(№|#)?\\s*(\\d+)?\\s*[:.·—–\\-]*\\s*(.*)$"
        if let g = low.firstGroups(p) {
            let rest = g[4]
            if rest.isEmpty { return "" }
            // берём хвост из оригинала, чтобы сохранить регистр
            let tail = String(original.suffix(rest.count))
            return tail.trimmingCharacters(in: CharacterSet(charactersIn: " :.·—–-"))
        }
        if let g = low.firstGroups("^#\\s*\\d+\\s*[:.·—–\\-]*\\s*(.*)$") {
            let tail = String(original.suffix(g[1].count))
            return tail.trimmingCharacters(in: CharacterSet(charactersIn: " :.·—–-"))
        }
        return nil
    }

    private static func parseSetLine(_ low: String) -> (set: SetEntry, seconds: Bool) {
        let s = low.replacingRegex("(\\d),(\\d)", with: "$1.$2")
        var weight = 0.0
        if let g = s.firstGroups("^\\s*\\d{1,2}\\s+(\\d+(?:\\.\\d+)?)\\s*кг") {
            weight = Double(g[1]) ?? 0
        }
        var value: Int? = nil
        var seconds = false
        if let g = s.firstGroups("(\\d+):(\\d{2})\\s*мин") {
            value = (Int(g[1]) ?? 0) * 60 + (Int(g[2]) ?? 0)
            seconds = true
        } else if let g = s.firstGroups("(\\d+)\\s*сек") {
            value = Int(g[1])
            seconds = true
        } else if let g = s.firstGroups("(\\d+)\\s*повт") {
            value = Int(g[1])
        }
        let done = s.contains("✓") || s.contains("выполн")
        return (SetEntry(weight: weight, target: value ?? 0, actual: nil, done: done), seconds)
    }

    private static func parseExercise(_ low: String) -> Exercise? {
        var s = low
        s = s.replacingRegex("\\s+\\d+/\\d+\\s*$", with: "")                        // «4/4» из PDF
        s = s.replacingRegex("^\\s*(\\d{1,2}[.)]|[-•*–—])\\s*", with: "")             // нумерация
        s = s.replacingRegex("(\\d),(\\d)", with: "$1.$2")                            // 62,5 → 62.5
        s = s.replacingRegex("(\\d)\\s*п(одх[а-яё]*\\.?)?(?=\\s*[xх×*])", with: "$1")  // 4п x
        s = s.replacingRegex("(?<=[\\d∞])\\s*[xх×*]\\s*(?=[\\d∞]|макс)", with: "x")
        s = s.replacingRegex("x(∞|макс[а-яё]*\\.?)", with: "x0")

        var name = s
        var weight = 0.0
        var sets = 0
        var reps = 10
        var found = false
        var unit: SetUnit = .reps
        var note = ""

        if let g = s.firstGroups("(\\d+(?:\\.\\d+)?)\\s*(?:кг)?\\s*x(\\d+)x(\\d+)") {
            weight = Double(g[1]) ?? 0
            reps = Int(g[2]) ?? 10
            sets = Int(g[3]) ?? 3
            found = true
            name = name.removingFirst(g[0])
        } else if let g = s.firstGroups("(\\d+)x(\\d+)") {
            sets = Int(g[1]) ?? 3
            reps = Int(g[2]) ?? 10
            found = true
            name = name.removingFirst(g[0])
            if let k = name.firstGroups("(\\d+(?:\\.\\d+)?)\\s*кг") {
                weight = Double(k[1]) ?? 0
                name = name.removingFirst(k[0])
            } else if let k = name.firstGroups("(?<![\\d.])(\\d+(?:\\.\\d+)?)(?![\\d.%°])"),
                      let v = Double(k[1]), v >= 2, v <= 400 {
                weight = v
                name = name.removingFirst(k[0])
            }
        }

        if let p = name.firstGroups("(\\d+)\\s*%") {
            note = "\(p[1])% от максимума"
            name = name.removingFirst(p[0])
        }
        if s.contains("мин") && found {
            unit = .seconds
            reps *= 60
        } else if s.contains("сек") {
            unit = .seconds
        }
        if !found && s.contains("макс") {
            reps = 0
        }

        name = name.replacingRegex("(?<![а-яёa-z])(кг|сек[а-яё]*|мин[а-яё]*|повт[а-яё]*\\.?|раза?)(?![а-яёa-z])", with: " ")
        name = name.replacingRegex("\\s+", with: " ")
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: " :;,.·—–-!"))
        guard name.count >= 3 else { return nil }
        name = name.prefix(1).uppercased() + name.dropFirst()

        let kind = kindFor(name.lowercased())
        let list = found ? (0..<max(1, sets)).map { _ in SetEntry(weight: weight, target: reps) } : []
        return Exercise(name: name,
                        note: note,
                        kind: kind,
                        unit: unit,
                        perDumbbell: name.lowercased().contains("гантел"),
                        rest: defaultRest(kind),
                        sets: list,
                        custom: nil,
                        video: nil)
    }

    static func kindFor(_ n: String) -> ExerciseKind {
        if n.contains("растяж") || n.contains("заминк") { return .stretch }
        if n.contains("присед") || n.contains("жим лёжа") || n.contains("жим лежа") || n.contains("становая") {
            return .main
        }
        if n.contains("пресс") || n.contains("гиперэкст") || n.contains("вис") || n.contains("планк")
            || n.contains("н.ч.к") || n.contains("нчк") {
            return .finisher
        }
        return .accessory
    }

    static func defaultRest(_ k: ExerciseKind) -> Int {
        switch k {
        case .main: return 180
        case .accessory: return 90
        case .finisher: return 60
        case .stretch: return 0
        }
    }

    static func isLegDay(_ ex: [Exercise]) -> Bool {
        ex.contains { e in
            let n = e.name.lowercased()
            return n.contains("присед") || n.contains("выпад") || n.contains("икр") || n.contains("ног")
        }
    }
}

// MARK: - Регулярки

extension String {
    func replacingRegex(_ pattern: String, with template: String) -> String {
        guard let r = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return self }
        return r.stringByReplacingMatches(in: self, range: NSRange(startIndex..., in: self), withTemplate: template)
    }

    /// Группы первого совпадения: [0] — всё совпадение
    func firstGroups(_ pattern: String) -> [String]? {
        guard let r = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = r.firstMatch(in: self, range: NSRange(startIndex..., in: self)) else { return nil }
        var out: [String] = []
        for i in 0..<m.numberOfRanges {
            if let rr = Range(m.range(at: i), in: self) {
                out.append(String(self[rr]))
            } else {
                out.append("")
            }
        }
        return out
    }

    func removingFirst(_ part: String) -> String {
        guard !part.isEmpty, let r = range(of: part) else { return self }
        var c = self
        c.replaceSubrange(r, with: " ")
        return c
    }
}
