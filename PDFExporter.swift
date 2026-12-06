import UIKit

/// Отчёт о тренировке в PDF + блок оценки для тренера/друга
enum PDFExporter {

    private static let orange = UIColor(red: 1.0, green: 0.42, blue: 0.0, alpha: 1)
    private static let ink = UIColor(red: 0.08, green: 0.08, blue: 0.09, alpha: 1)
    private static let muted = UIColor(white: 0.45, alpha: 1)
    private static let line = UIColor(white: 0.88, alpha: 1)
    private static let cream = UIColor(red: 0.945, green: 0.937, blue: 0.918, alpha: 1)

    private static func attrs(_ font: UIFont, _ color: UIColor,
                              align: NSTextAlignment = .left,
                              kern: CGFloat = 0) -> [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.alignment = align
        p.lineBreakMode = .byWordWrapping
        return [.font: font, .foregroundColor: color, .paragraphStyle: p, .kern: kern]
    }

    @discardableResult
    private static func draw(_ s: String, at origin: CGPoint, width: CGFloat,
                             _ a: [NSAttributedString.Key: Any]) -> CGFloat {
        let ns = s as NSString
        let size = ns.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                   options: [.usesLineFragmentOrigin, .usesFontLeading],
                                   attributes: a, context: nil)
        let h = ceil(size.height)
        ns.draw(with: CGRect(x: origin.x, y: origin.y, width: width, height: h),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: a, context: nil)
        return h
    }

    private static func setText(_ s: SetEntry, _ e: Exercise) -> String {
        var value: String
        if let v = s.value {
            if e.unit == .seconds {
                value = v >= 60 ? "\(timeString(v)) мин" : "\(v) сек"
            } else {
                value = "\(v) повт."
            }
        } else {
            value = e.unit == .seconds ? "макс. время" : "макс."
        }
        if e.unit == .reps {
            let w: String
            if s.weight > 0 {
                w = e.perDumbbell ? "\(s.weight.kg) кг ×2" : "\(s.weight.kg) кг"
            } else {
                w = "свой вес"
            }
            return "\(w)  ×  \(value)"
        }
        return value
    }

    /// Кратко про подходы: «4×5 · 62,5 кг», «60×3 · 62,5×2 · 65×2», «3×макс»
    static func setsSummary(_ e: Exercise) -> String {
        var groups: [(SetEntry, Int)] = []
        for s in e.sets {
            if let last = groups.last, last.0.weight == s.weight, last.0.target == s.target {
                groups[groups.count - 1].1 += 1
            } else {
                groups.append((s, 1))
            }
        }
        let parts: [String] = groups.map { g in
            let s = g.0
            let n = g.1
            let reps: String
            if s.isMax {
                reps = "макс"
            } else if e.unit == .seconds {
                reps = s.target >= 60 ? "\(timeString(s.target)) мин" : "\(s.target) сек"
            } else {
                reps = "\(s.target)"
            }
            var text = "\(n)×\(reps)"
            if e.unit == .reps {
                if s.weight > 0 {
                    text += e.perDumbbell ? " · \(s.weight.kg) кг ×2" : " · \(s.weight.kg) кг"
                } else {
                    text += " · свой вес"
                }
            }
            return text
        }
        return parts.joined(separator: "   +   ")
    }

    /// Весь план одним PDF — чтобы делиться полностью, а не по одной тренировке
    static func makePlan(workouts: [Workout], name: String, notes: String = "", telegram: String = "@kojnn") -> URL? {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 40
        let contentW = page.width - margin * 2
        let bottomLimit = page.height - margin

        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let data = renderer.pdfData { ctx in
            var y: CGFloat = 0

            func newPage() {
                ctx.beginPage()
                cream.setFill()
                UIRectFill(page)
                y = margin
            }

            func ensure(_ h: CGFloat) {
                if y + h > bottomLimit { newPage() }
            }

            newPage()
            let header = CGRect(x: margin, y: margin, width: contentW, height: 118)
            ink.setFill()
            UIBezierPath(roundedRect: header, cornerRadius: 22).fill()
            draw("SPORTWITH · ПЛАН ТРЕНИРОВОК", at: CGPoint(x: margin + 22, y: margin + 20), width: contentW - 44,
                 attrs(.systemFont(ofSize: 11, weight: .heavy), orange, kern: 2))
            draw(name, at: CGPoint(x: margin + 22, y: margin + 42), width: contentW - 44,
                 attrs(.systemFont(ofSize: 26, weight: .semibold), .white, kern: -0.6))
            let total = workouts.reduce(0) { $0 + $1.exercises.count }
            draw("\(workouts.count) тренировок · \(total) упражнений   ·   Telegram \(telegram)",
                 at: CGPoint(x: margin + 22, y: margin + 84), width: contentW - 44,
                 attrs(.systemFont(ofSize: 12, weight: .regular), UIColor(white: 1, alpha: 0.55)))
            y = header.maxY + 20

            let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedNotes.isEmpty {
                ensure(60)
                draw("ПРИМЕЧАНИЯ", at: CGPoint(x: margin, y: y), width: contentW,
                     attrs(.monospacedSystemFont(ofSize: 10, weight: .semibold), orange, kern: 1.5))
                y += 18
                for para in trimmedNotes.components(separatedBy: "\n") where !para.trimmingCharacters(in: .whitespaces).isEmpty {
                    let a = attrs(.systemFont(ofSize: 10.5), ink)
                    let h = (para as NSString).boundingRect(with: CGSize(width: contentW, height: .greatestFiniteMagnitude),
                                                           options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                           attributes: a, context: nil).height
                    ensure(ceil(h) + 8)
                    y += draw(para, at: CGPoint(x: margin, y: y), width: contentW, a) + 7
                }
                y += 12
            }

            for w in workouts {
                ensure(70)
                let card = CGRect(x: margin, y: y, width: contentW, height: 44)
                UIColor.white.setFill()
                UIBezierPath(roundedRect: card, cornerRadius: 14).fill()
                draw(String(format: "%02ld", w.number), at: CGPoint(x: margin + 14, y: y + 13), width: 30,
                     attrs(.monospacedDigitSystemFont(ofSize: 14, weight: .bold), orange))
                draw(w.title, at: CGPoint(x: margin + 46, y: y + 12), width: contentW - 200,
                     attrs(.systemFont(ofSize: 15, weight: .semibold), ink))
                draw(w.legDay ? "ДЕНЬ НОГ" : "ВЕРХ", at: CGPoint(x: margin, y: y + 16), width: contentW - 14,
                     attrs(.monospacedSystemFont(ofSize: 9, weight: .bold), muted, align: .right, kern: 1))
                y += 44 + 10

                if w.exercises.isEmpty {
                    draw("Пока без упражнений", at: CGPoint(x: margin + 14, y: y), width: contentW - 28,
                         attrs(.systemFont(ofSize: 11), muted))
                    y += 20
                }
                for e in w.exercises {
                    let summary = setsSummary(e)
                    let noteH: CGFloat = e.note.isEmpty ? 0 : 14
                    ensure(36 + noteH)
                    let nameH = draw(e.name, at: CGPoint(x: margin + 14, y: y), width: 210,
                                     attrs(.systemFont(ofSize: 12, weight: e.kind == .main ? .bold : .medium), ink))
                    let sumH = draw(summary, at: CGPoint(x: margin + 230, y: y), width: contentW - 244,
                                    attrs(.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
                                          e.kind == .main ? orange : ink))
                    y += max(nameH, sumH) + 2
                    if !e.note.isEmpty {
                        let h = draw(e.note, at: CGPoint(x: margin + 14, y: y), width: contentW - 28,
                                     attrs(.systemFont(ofSize: 9.5), muted))
                        y += h
                    }
                    y += 6
                    line.setStroke()
                    let p = UIBezierPath()
                    p.move(to: CGPoint(x: margin + 14, y: y))
                    p.addLine(to: CGPoint(x: margin + contentW - 14, y: y))
                    p.lineWidth = 0.5
                    p.stroke()
                    y += 7
                }
                y += 14
            }

            ensure(30)
            draw("Импорт в приложение: файл .sportwith из «Мой план → Поделиться файлом».  Сделано в SPORTWITH · \(telegram)",
                 at: CGPoint(x: margin, y: y), width: contentW,
                 attrs(.systemFont(ofSize: 9, weight: .medium), muted, align: .center))
        }

        let safe = name.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("SPORTWITH — \(safe).pdf")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    static func make(workout w: Workout, telegram: String = "@kojnn") -> URL? {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 40
        let contentW = page.width - margin * 2
        let bottomLimit = page.height - margin

        let df = DateFormatter()
        df.locale = Locale(identifier: "ru_RU")
        df.dateFormat = "d MMMM yyyy"
        let dateText = df.string(from: w.completedAt ?? Date())

        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let data = renderer.pdfData { ctx in
            var y: CGFloat = 0

            func newPage() {
                ctx.beginPage()
                cream.setFill()
                UIRectFill(page)
                y = margin
            }

            func ensure(_ h: CGFloat) {
                if y + h > bottomLimit { newPage() }
            }

            // ---------- Шапка ----------
            newPage()
            let header = CGRect(x: margin, y: margin, width: contentW, height: 132)
            ink.setFill()
            UIBezierPath(roundedRect: header, cornerRadius: 22).fill()

            draw("SPORTWITH", at: CGPoint(x: margin + 22, y: margin + 20), width: 300,
                 attrs(.systemFont(ofSize: 12, weight: .heavy), orange, kern: 3))
            draw(dateText, at: CGPoint(x: margin + 22, y: margin + 20), width: contentW - 44,
                 attrs(.systemFont(ofSize: 11, weight: .medium), UIColor(white: 1, alpha: 0.55), align: .right))
            draw(String(format: "Тренировка %02ld · %@", w.number, w.title),
                 at: CGPoint(x: margin + 22, y: margin + 46), width: contentW - 44,
                 attrs(.systemFont(ofSize: 26, weight: .semibold), .white, kern: -0.6))
            draw("\(w.subtitle)   ·   Telegram \(telegram)",
                 at: CGPoint(x: margin + 22, y: margin + 92), width: contentW - 44,
                 attrs(.systemFont(ofSize: 12, weight: .regular), UIColor(white: 1, alpha: 0.55)))
            y = header.maxY + 16

            // ---------- Сводка ----------
            var bestBench = 0.0
            var bestSquat = 0.0
            for e in w.exercises where e.kind == .main {
                guard let v = e.bestE1RM else { continue }
                let n = e.name.lowercased()
                if n.contains("присед") { bestSquat = max(bestSquat, v) }
                if n.contains("жим") { bestBench = max(bestBench, v) }
            }
            var boxes: [(String, String)] = [
                ("ПОДХОДЫ", "\(w.doneSets) / \(w.totalSets)"),
                ("ТОННАЖ", "\(Int(w.tonnage)) кг")
            ]
            if bestBench > 0 { boxes.append(("ЖИМ ~1ПМ", "\(Int(bestBench)) кг")) }
            if bestSquat > 0 { boxes.append(("ПРИСЕД ~1ПМ", "\(Int(bestSquat)) кг")) }
            if boxes.count == 2 { boxes.append(("УПРАЖНЕНИЙ", "\(w.exercises.count)")) }

            let gap: CGFloat = 10
            let boxW = (contentW - gap * CGFloat(boxes.count - 1)) / CGFloat(boxes.count)
            for (i, b) in boxes.enumerated() {
                let r = CGRect(x: margin + CGFloat(i) * (boxW + gap), y: y, width: boxW, height: 62)
                UIColor.white.setFill()
                UIBezierPath(roundedRect: r, cornerRadius: 14).fill()
                draw(b.0, at: CGPoint(x: r.minX + 12, y: r.minY + 11), width: boxW - 24,
                     attrs(.monospacedSystemFont(ofSize: 8.5, weight: .semibold), muted, kern: 1))
                draw(b.1, at: CGPoint(x: r.minX + 12, y: r.minY + 28), width: boxW - 24,
                     attrs(.systemFont(ofSize: 18, weight: .semibold), ink))
            }
            y += 62 + 22

            // ---------- Упражнения ----------
            draw("ЧТО СДЕЛАНО", at: CGPoint(x: margin, y: y), width: contentW,
                 attrs(.monospacedSystemFont(ofSize: 10, weight: .semibold), muted, kern: 1.5))
            y += 20

            for e in w.exercises {
                let blockH = 30 + CGFloat(e.sets.count) * 17 + 14
                ensure(blockH)

                let titleH = draw(e.name, at: CGPoint(x: margin, y: y), width: contentW - 140,
                                  attrs(.systemFont(ofSize: 14, weight: .semibold), ink))
                let status = "\(e.doneCount)/\(e.sets.count)"
                draw(status, at: CGPoint(x: margin, y: y), width: contentW,
                     attrs(.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
                           e.doneCount == e.sets.count ? orange : muted, align: .right))
                if e.custom == true {
                    draw("ДОБАВЛЕНО", at: CGPoint(x: margin, y: y + 2), width: contentW - 40,
                         attrs(.monospacedSystemFont(ofSize: 8.5, weight: .bold), orange, align: .right, kern: 1))
                }
                y += titleH + 6

                for (i, s) in e.sets.enumerated() {
                    let rowA = attrs(.monospacedDigitSystemFont(ofSize: 11, weight: .regular), s.done ? ink : muted)
                    draw(String(format: "%02ld", i + 1), at: CGPoint(x: margin + 4, y: y), width: 30, rowA)
                    draw(setText(s, e), at: CGPoint(x: margin + 34, y: y), width: 300, rowA)
                    draw(s.done ? "✓ выполнено" : "— пропущено",
                         at: CGPoint(x: margin, y: y), width: contentW,
                         attrs(.systemFont(ofSize: 10.5, weight: .medium), s.done ? orange : muted, align: .right))
                    y += 17
                }
                y += 7
                line.setStroke()
                let p = UIBezierPath()
                p.move(to: CGPoint(x: margin, y: y))
                p.addLine(to: CGPoint(x: margin + contentW, y: y))
                p.lineWidth = 0.6
                p.stroke()
                y += 12
            }

            // ---------- Оценка ----------
            let criteria = ["Техника", "Интенсивность", "Объём работы", "Прогресс", "Общая оценка"]
            let ratingH: CGFloat = 70 + CGFloat(criteria.count) * 34 + 150
            ensure(ratingH)
            y += 6

            let card = CGRect(x: margin, y: y, width: contentW, height: ratingH - 10)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: card, cornerRadius: 20).fill()
            orange.setStroke()
            let border = UIBezierPath(roundedRect: card.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 20)
            border.lineWidth = 1
            border.stroke()

            var cy = card.minY + 18
            draw("ОЦЕНКА ТРЕНИРОВКИ", at: CGPoint(x: card.minX + 20, y: cy), width: contentW - 40,
                 attrs(.systemFont(ofSize: 15, weight: .heavy), ink, kern: 1.5))
            cy += 22
            draw("Для тренера или друга: обведи оценку от 1 до 5 и оставь комментарий. На iPhone — кнопка «Разметка» ✏️",
                 at: CGPoint(x: card.minX + 20, y: cy), width: contentW - 40,
                 attrs(.systemFont(ofSize: 10, weight: .regular), muted))
            cy += 30

            for c in criteria {
                draw(c, at: CGPoint(x: card.minX + 20, y: cy + 5), width: 200,
                     attrs(.systemFont(ofSize: 13, weight: c == "Общая оценка" ? .bold : .medium), ink))
                for n in 1...5 {
                    let d: CGFloat = 24
                    let x = card.maxX - 20 - CGFloat(6 - n) * (d + 10) + 10
                    let r = CGRect(x: x, y: cy, width: d, height: d)
                    (c == "Общая оценка" ? orange : muted).setStroke()
                    let circle = UIBezierPath(ovalIn: r)
                    circle.lineWidth = 1
                    circle.stroke()
                    draw("\(n)", at: CGPoint(x: r.minX, y: r.minY + 5), width: d,
                         attrs(.systemFont(ofSize: 11, weight: .semibold), muted, align: .center))
                }
                cy += 34
            }

            cy += 6
            draw("Комментарий:", at: CGPoint(x: card.minX + 20, y: cy), width: 200,
                 attrs(.systemFont(ofSize: 12, weight: .semibold), ink))
            cy += 22
            line.setStroke()
            for _ in 0..<3 {
                cy += 20
                let l = UIBezierPath()
                l.move(to: CGPoint(x: card.minX + 20, y: cy))
                l.addLine(to: CGPoint(x: card.maxX - 20, y: cy))
                l.lineWidth = 0.8
                l.stroke()
            }
            cy += 22
            draw("Оценил: ______________________          Дата: ______________",
                 at: CGPoint(x: card.minX + 20, y: cy), width: contentW - 40,
                 attrs(.systemFont(ofSize: 11, weight: .regular), muted))

            y = card.maxY + 14
            ensure(16)
            draw("Сделано в SPORTWITH · Telegram \(telegram)", at: CGPoint(x: margin, y: y), width: contentW,
                 attrs(.systemFont(ofSize: 9, weight: .medium), muted, align: .center))
        }

        let name = String(format: "SPORTWITH_trenirovka_%02ld.pdf", w.number)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
