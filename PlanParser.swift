import Foundation
import Compression

/// Результат импорта: тренировки + название и примечания плана (если были в документе)
struct ImportResult {
    var workouts: [Workout]
    var name: String?
    var notes: String?
}

extension ImportExport {

    // MARK: - Планы с режимами (ГМВ / ОМВ / ВПДЕ) и примечаниями

    static let modeRe = "(?<![а-яёa-z])(гмв|омв|впде)(?![а-яёa-z])"
    private static let glossRe = "^([А-ЯЁA-Z]{2,6})\\s*\\(([^)]{3,80})\\)\\s*[–—\\-]\\s*(.+)$"
    private static let splitNames = ["пресс", "растяжка", "заминка", "планка", "вис"]

    private static let modeHints: [String: String] = [
        "гмв": "Медленно 30–40 сек, неполная амплитуда, ровное дыхание. Вес такой, чтобы к 30–40 сек наступил отказ. Отдых до полного восстановления.",
        "омв": "30 сек работа / 30 сек отдых ×3 в серии, медленно, неполная амплитуда. Вес очень лёгкий: дыхание ровное, жжение в мышцах, без отказа.",
        "впде": "Соревновательное движение с максимальным и около максимальным весом. Отдых между подходами до полного восстановления."
    ]

    /// Разбор любого текста плана: заголовок, примечания, тренировки
    static func parsePlan(_ raw: String) -> ImportResult {
        let lines = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let hasModes = raw.lowercased().firstGroups(modeRe) != nil
        let firstHeader = lines.firstIndex { headerTitle($0.lowercased(), original: $0) != nil }

        // Шапка документа: название, примечания, расшифровка режимов
        var name: String? = nil
        var notes: [String] = []
        var gloss: [String: String] = [:]
        if let fh = firstHeader, fh > 0 {
            let pre = Array(lines[0..<fh])
            let hasNoteWord = pre.contains { $0.lowercased().contains("примечан") }
            for l in pre {
                let low = l.lowercased()
                if name == nil, l.count < 80, !low.contains("sportwith"),
                   low.firstGroups("план|программ") != nil {
                    name = l.trimmingCharacters(in: CharacterSet(charactersIn: " .:"))
                    continue
                }
                if low.firstGroups("^примечани[ея]\\s*:?$") != nil { continue }
                if let g = l.firstGroups(glossRe) { gloss[g[1].lowercased()] = g[3] }
                if hasModes || hasNoteWord { notes.append(l) }
            }
        }
        let notesText = notes.isEmpty ? nil : notes.joined(separator: "\n\n")

        guard hasModes, let fh = firstHeader else {
            return ImportResult(workouts: parseText(raw), name: name, notes: notesText)
        }

        var drafts: [Draft] = []
        for l in lines[fh...] {
            let low = l.lowercased()
            if let t = headerTitle(low, original: l) {
                drafts.append(Draft(title: t, exercises: []))
                continue
            }
            guard !drafts.isEmpty else { continue }
            drafts[drafts.count - 1].exercises.append(contentsOf: modeExercises(l, gloss: gloss))
        }

        var result: [Workout] = []
        for d in drafts where !d.exercises.isEmpty {
            let n = result.count + 1
            result.append(Workout(number: n,
                                  title: d.title.isEmpty ? "Тренировка \(n)" : d.title,
                                  subtitle: subtitleFor(d.exercises),
                                  legDay: isLegDay(d.exercises),
                                  exercises: d.exercises,
                                  completedAt: nil))
        }
        return ImportResult(workouts: result, name: name, notes: notesText)
    }

    private static func subtitleFor(_ ex: [Exercise]) -> String {
        var modes: [String] = []
        for e in ex {
            if let g = e.note.firstGroups("^(ГМВ|ОМВ|ВПДЕ)"), !modes.contains(g[1].uppercased()) {
                modes.append(g[1].uppercased())
            }
        }
        let m = modes.isEmpty ? "" : " · " + modes.joined(separator: ", ")
        return "\(ex.count) упр.\(m)"
    }

    private static func cleanName(_ s: String) -> String {
        var n = s.replacingRegex("^\\s*(\\d{1,2}[.)]|[-•*–—])\\s*", with: "")
        n = n.replacingRegex("гиппер", with: "гипер")
        n = n.replacingRegex("\\s+", with: " ")
        n = n.trimmingCharacters(in: CharacterSet(charactersIn: " :;,.·—–-"))
        guard let f = n.first else { return n }
        return String(f).uppercased() + n.dropFirst()
    }

    private static func firstSentences(_ t: String, limit: Int = 230) -> String {
        var out = ""
        let parts = t.replacingRegex("([.!?])\\s+", with: "$1\u{1}").components(separatedBy: "\u{1}")
        for s in parts {
            if !out.isEmpty && out.count + s.count > limit { break }
            out += (out.isEmpty ? "" : " ") + s
        }
        guard let f = out.first else { return out }
        return String(f).uppercased() + out.dropFirst()
    }

    /// −1 — по умолчанию для режима, −2 — проходка до максимума, 0 — на максимум
    private static func parseScheme(_ rest: String) -> (sets: [Int], label: String) {
        var label = rest.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        label = label.replacingRegex("(\\d)\\s*[–—\\-]\\s*(\\d)", with: "$1–$2")
        label = label.replacingRegex("(\\d)\\s*[xх×]\\s*(?=\\d)", with: "$1×")
        label = label.replacingRegex("(мах|max|макс)\\s*[xх×]\\s*", with: "макс × ")
        label = label.replacingRegex("^[xх×]\\s*(?=\\d)", with: "")
        let r = label.lowercased()

        if r.firstGroups("до\\s*верх|проходк") != nil {
            return (Array(repeating: -2, count: 5), "проходка до максимума")
        }
        if let g = r.firstGroups("макс\\s*×\\s*(\\d+)") {
            return (Array(repeating: 0, count: max(1, Int(g[1]) ?? 3)), label)
        }
        if let g = r.firstGroups("^(\\d+)(?:–\\d+)?\\s*сер") {
            return (Array(repeating: -1, count: max(1, Int(g[1]) ?? 3)), label)
        }
        let pairs = r.allGroups("(\\d+)×(\\d+)")
        if !pairs.isEmpty {
            var out: [Int] = []
            for p in pairs {
                let reps = Int(p[1]) ?? 1
                let n = min(20, max(1, Int(p[2]) ?? 1))
                out += Array(repeating: reps, count: n)
            }
            return (out, label)
        }
        return ([], label)
    }

    private static func modeExercises(_ line: String, gloss: [String: String]) -> [Exercise] {
        let body = line.replacingRegex("^\\s*(\\d{1,2}[.)]|[-•*–—])\\s*", with: "")
            .trimmingCharacters(in: .whitespaces)

        // «Пресс, растяжка» → два упражнения
        let parts = body.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count > 1, parts.allSatisfy({ p in splitNames.contains { p.lowercased().hasPrefix($0) } }) {
            return parts.map { p in
                let low = p.lowercased()
                let stretch = low.hasPrefix("растяж") || low.hasPrefix("заминк")
                return Exercise(name: cleanName(p),
                                note: "",
                                kind: stretch ? .stretch : .finisher,
                                unit: stretch ? .seconds : .reps,
                                perDumbbell: false,
                                rest: stretch ? 0 : 60,
                                sets: stretch ? [SetEntry(weight: 0, target: 480)]
                                              : [SetEntry(weight: 0, target: 0), SetEntry(weight: 0, target: 0)],
                                custom: nil,
                                video: nil)
            }
        }

        var mode: String? = nil
        var namePart = body
        var rest = ""
        if let r = body.matchRange(modeRe) {
            mode = body[r].lowercased()
            namePart = String(body[..<r.lowerBound])
            rest = String(body[r.upperBound...])
        } else if let r = body.matchRange("\\d|(?<![а-яёa-z])(мах|max|макс)(?![а-яёa-z])") {
            namePart = String(body[..<r.lowerBound])
            rest = String(body[r.lowerBound...])
        }
        let name = cleanName(namePart)
        guard name.count >= 2 else { return [] }

        let scheme = parseScheme(rest)
        let pairHint = scheme.label.firstGroups("\\d×\\d") != nil ? " (повторы × подходы)" : ""
        var noteParts: [String] = []
        var unit: SetUnit = .reps
        var targets: [Int]
        var restSec: Int
        var kind = kindFor(name.lowercased())

        if let m = mode {
            noteParts.append(m.uppercased() + (scheme.label.isEmpty ? "" : " · " + scheme.label) + pairHint + ".")
            if let d = gloss[m] {
                noteParts.append(firstSentences(d))
            } else if let h = modeHints[m] {
                noteParts.append(h)
            }
        } else if !scheme.label.isEmpty {
            noteParts.append("Схема: " + scheme.label + pairHint + ".")
        }

        switch mode ?? "" {
        case "гмв", "омв":
            unit = .seconds
            let def = mode == "гмв" ? 40 : 90
            let base = scheme.sets.isEmpty ? [-1, -1, -1] : scheme.sets
            targets = base.map { $0 < 0 ? def : $0 }
            restSec = 180
        case "впде":
            let base = scheme.sets.isEmpty ? [1, 1, 1] : scheme.sets
            targets = base.map { $0 == -2 ? 0 : ($0 < 0 ? 1 : $0) }
            restSec = 300
            if kind == .accessory { kind = .main }
        default:
            let base = scheme.sets.isEmpty ? [10, 10, 10] : scheme.sets
            targets = base.map { $0 == -2 ? 0 : ($0 < 0 ? 10 : $0) }
            restSec = defaultRest(kind)
        }

        return [Exercise(name: name,
                         note: noteParts.joined(separator: " "),
                         kind: kind,
                         unit: unit,
                         perDumbbell: name.lowercased().contains("гантел"),
                         rest: restSec,
                         sets: targets.map { SetEntry(weight: 0, target: $0) },
                         custom: nil,
                         video: nil)]
    }
}

// MARK: - Word (.docx)

enum DocxReader {

    static func isZip(_ data: Data) -> Bool {
        data.count > 4 && data[data.startIndex] == 0x50 && data[data.startIndex + 1] == 0x4B
            && data[data.startIndex + 2] == 0x03 && data[data.startIndex + 3] == 0x04
    }

    static func text(_ data: Data) -> String? {
        guard let xmlData = entry("word/document.xml", in: [UInt8](data)),
              let xml = String(data: xmlData, encoding: .utf8) else { return nil }
        var t = xml.replacingRegex("</w:p>", with: "\n")
        t = t.replacingRegex("<w:tab\\s*/>", with: " ")
        t = t.replacingRegex("<w:br\\s*/>", with: "\n")
        t = t.replacingRegex("<[^>]+>", with: "")
        t = t.replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
        return t
    }

    private static func u16(_ b: [UInt8], _ o: Int) -> Int {
        guard o + 1 < b.count else { return 0 }
        return Int(b[o]) | (Int(b[o + 1]) << 8)
    }

    private static func u32(_ b: [UInt8], _ o: Int) -> Int {
        guard o + 3 < b.count else { return 0 }
        return Int(b[o]) | (Int(b[o + 1]) << 8) | (Int(b[o + 2]) << 16) | (Int(b[o + 3]) << 24)
    }

    private static func entry(_ name: String, in b: [UInt8]) -> Data? {
        // конец центрального каталога
        var eocd = -1
        var i = b.count - 22
        while i >= max(0, b.count - 65_557) {
            if u32(b, i) == 0x0605_4B50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { return nil }
        let count = u16(b, eocd + 10)
        var p = u32(b, eocd + 16)
        for _ in 0..<count {
            guard u32(b, p) == 0x0201_4B50 else { return nil }
            let method = u16(b, p + 10)
            let csize = u32(b, p + 20)
            let usize = u32(b, p + 24)
            let nlen = u16(b, p + 28)
            let elen = u16(b, p + 30)
            let clen = u16(b, p + 32)
            let local = u32(b, p + 42)
            guard p + 46 + nlen <= b.count else { return nil }
            let fname = String(decoding: b[(p + 46)..<(p + 46 + nlen)], as: UTF8.self)
            if fname == name {
                guard u32(b, local) == 0x0403_4B50 else { return nil }
                let start = local + 30 + u16(b, local + 26) + u16(b, local + 28)
                guard start + csize <= b.count else { return nil }
                let comp = Array(b[start..<(start + csize)])
                if method == 0 { return Data(comp) }
                if method == 8 { return inflate(comp, size: usize) }
                return nil
            }
            p += 46 + nlen + elen + clen
        }
        return nil
    }

    private static func inflate(_ src: [UInt8], size: Int) -> Data? {
        guard size > 0 else { return nil }
        let dst = UnsafeMutablePointer<UInt8>.allocate(capacity: size)
        defer { dst.deallocate() }
        let n = src.withUnsafeBufferPointer { buf -> Int in
            guard let base = buf.baseAddress else { return 0 }
            return compression_decode_buffer(dst, size, base, src.count, nil, COMPRESSION_ZLIB)
        }
        guard n > 0 else { return nil }
        return Data(bytes: dst, count: n)
    }
}

// MARK: - Регулярки (доп.)

extension String {
    /// Все совпадения, у каждого — группы ([0] — всё совпадение)
    func allGroups(_ pattern: String) -> [[String]] {
        guard let r = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        return r.matches(in: self, range: NSRange(startIndex..., in: self)).map { m in
            (0..<m.numberOfRanges).map { i in
                Range(m.range(at: i), in: self).map { String(self[$0]) } ?? ""
            }
        }
    }

    /// Диапазон первого совпадения в этой же строке
    func matchRange(_ pattern: String) -> Range<String.Index>? {
        guard let r = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = r.firstMatch(in: self, range: NSRange(startIndex..., in: self)) else { return nil }
        return Range(m.range, in: self)
    }
}
