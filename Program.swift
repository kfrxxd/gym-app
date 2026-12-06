import Foundation

/// Блок из 8 тренировок: акцент на верх, ноги через тренировку.
/// Старт: жим 60×4, присед 72,5×4.
enum Program {

    private static func ex(_ name: String,
                           _ kind: ExerciseKind,
                           weight: Double = 0,
                           sets: Int,
                           reps: Int,
                           unit: SetUnit = .reps,
                           perDumbbell: Bool = false,
                           note: String = "",
                           rest: Int? = nil) -> Exercise {
        let defaultRest: Int
        switch kind {
        case .main: defaultRest = 180
        case .accessory: defaultRest = 90
        case .finisher: defaultRest = 60
        case .stretch: defaultRest = 0
        }
        let list = (0..<sets).map { _ in SetEntry(weight: weight, target: reps) }
        return Exercise(name: name,
                        note: note,
                        kind: kind,
                        unit: unit,
                        perDumbbell: perDumbbell,
                        rest: rest ?? defaultRest,
                        sets: list)
    }

    private static let warmup = "Разминка: гриф ×10, ~50% ×5, ~70% ×3. Отдых 3 мин."

    private static func finisher() -> [Exercise] {
        [
            ex("Гиперэкстензия", .finisher, sets: 3, reps: 12,
               note: "Медленно, без рывка. Легко — держи блин у груди"),
            ex("Н.Ч.К.", .finisher, sets: 4, reps: 0,
               note: "4 подхода на максимум"),
            ex("Пресс", .finisher, sets: 2, reps: 0,
               note: "2 подхода на максимум"),
            ex("Вис на турнике", .finisher, sets: 3, reps: 0, unit: .seconds,
               note: "На максимум по времени. Хват + разгрузка спины"),
            ex("Растяжка", .stretch, sets: 1, reps: 480, unit: .seconds,
               note: "Грудь, плечи, широчайшие, задняя поверхность бедра")
        ]
    }

    // MARK: - Ноги + жим

    private static func legDay(number: Int,
                               squat: (Double, Int, Int),
                               bench: (Double, Int, Int),
                               benchName: String,
                               pull: String,
                               press: Exercise,
                               legAcc: Exercise) -> Workout {
        var list: [Exercise] = [
            ex("Приседания со штангой", .main, weight: squat.0, sets: squat.1, reps: squat.2,
               note: warmup),
            ex(benchName, .main, weight: bench.0, sets: bench.1, reps: bench.2,
               note: benchName.contains("пауз") ? "Пауза 2 сек на груди, потом мощно вверх" : "Лопатки сведены, ноги в пол"),
            ex(pull, .accessory, weight: 40, sets: 3, reps: 10, note: "До груди, локти вниз"),
            press,
            legAcc,
            ex("Подъёмы на икры", .accessory, weight: 40, sets: 4, reps: 15,
               note: "Пауза вверху 1 сек, полная амплитуда", rest: 60)
        ]
        list += finisher()
        return Workout(number: number,
                       title: "Ноги + Жим",
                       subtitle: "Присед \(squat.0.kg) · жим \(bench.0.kg) кг",
                       legDay: true,
                       exercises: list,
                       completedAt: nil)
    }

    // MARK: - Верх

    private static func upperHeavy(number: Int, bench: (Double, Int, Int)) -> Workout {
        var list: [Exercise] = [
            ex("Жим лёжа", .main, weight: bench.0, sets: bench.1, reps: bench.2, note: warmup),
            ex("Разводки гантелей 30°", .accessory, weight: 8, sets: 3, reps: 12, perDumbbell: true,
               note: "Наклонная скамья, локти слегка согнуты"),
            ex("Горизонтальная тяга блока", .accessory, weight: 40, sets: 4, reps: 10,
               note: "Тяни к поясу, сводя лопатки"),
            ex("Жим гантелей сидя", .accessory, weight: 12, sets: 3, reps: 8, perDumbbell: true),
            ex("Махи гантелями в стороны", .accessory, weight: 6, sets: 3, reps: 12, perDumbbell: true,
               note: "Без раскачки", rest: 60),
            ex("Французский жим лёжа", .accessory, weight: 20, sets: 3, reps: 10),
            ex("Бицепс со штангой стоя", .accessory, weight: 20, sets: 3, reps: 10, rest: 60)
        ]
        list += finisher()
        return Workout(number: number,
                       title: "Верх · Тяжёлый",
                       subtitle: "Жим \(bench.0.kg) кг · \(bench.1)×\(bench.2)",
                       legDay: false,
                       exercises: list,
                       completedAt: nil)
    }

    private static func upperVolume(number: Int, bench: (Double, Int, Int)) -> Workout {
        var list: [Exercise] = [
            ex("Жим лёжа", .main, weight: bench.0, sets: bench.1, reps: bench.2, note: warmup),
            ex("Отжимания на брусьях", .accessory, sets: 3, reps: 10,
               note: "Легко — повесь блин на пояс"),
            ex("Тяга верхнего блока обратным хватом", .accessory, weight: 40, sets: 3, reps: 10),
            ex("Жим гантелей сидя", .accessory, weight: 10, sets: 3, reps: 10, perDumbbell: true),
            ex("Махи гантелями в стороны", .accessory, weight: 6, sets: 3, reps: 15, perDumbbell: true,
               rest: 60),
            ex("Разгибания рук на блоке", .accessory, weight: 20, sets: 3, reps: 12, rest: 60),
            ex("Молотки с гантелями", .accessory, weight: 10, sets: 3, reps: 12, perDumbbell: true,
               rest: 60)
        ]
        list += finisher()
        return Workout(number: number,
                       title: "Верх · Объём",
                       subtitle: "Жим \(bench.0.kg) кг · \(bench.1)×\(bench.2)",
                       legDay: false,
                       exercises: list,
                       completedAt: nil)
    }

    private static func control(number: Int) -> Workout {
        let bench = Exercise(name: "Жим лёжа — контроль",
                             note: "Без единичек. Последние подходы по самочувствию: если 62,5 идёт тяжело — оставайся на нём",
                             kind: .main,
                             rest: 240,
                             sets: [
                                SetEntry(weight: 60, target: 3),
                                SetEntry(weight: 62.5, target: 2),
                                SetEntry(weight: 65, target: 2),
                                SetEntry(weight: 52.5, target: 6)
                             ])
        var list: [Exercise] = [
            bench,
            ex("Отжимания на брусьях", .accessory, sets: 3, reps: 10),
            ex("Горизонтальная тяга блока", .accessory, weight: 40, sets: 3, reps: 10),
            ex("Махи гантелями в стороны", .accessory, weight: 6, sets: 3, reps: 12, perDumbbell: true,
               rest: 60),
            ex("Французский жим лёжа", .accessory, weight: 20, sets: 2, reps: 10),
            ex("Бицепс со штангой стоя", .accessory, weight: 20, sets: 2, reps: 10, rest: 60)
        ]
        list += finisher()
        return Workout(number: number,
                       title: "Контроль",
                       subtitle: "Жим на 2–3 повтора, без максимума",
                       legDay: false,
                       exercises: list,
                       completedAt: nil)
    }

    static func make() -> [Workout] {
        [
            legDay(number: 1,
                   squat: (62.5, 4, 5),
                   bench: (50, 5, 3),
                   benchName: "Жим лёжа с паузой",
                   pull: "Тяга верхнего блока к груди",
                   press: ex("Жим гантелей на наклонной", .accessory, weight: 14, sets: 3, reps: 10, perDumbbell: true),
                   legAcc: ex("Сгибания ног лёжа", .accessory, weight: 25, sets: 3, reps: 12)),
            upperHeavy(number: 2, bench: (55, 5, 3)),
            legDay(number: 3,
                   squat: (65, 4, 5),
                   bench: (52.5, 4, 6),
                   benchName: "Жим лёжа",
                   pull: "Тяга верхнего блока обратным хватом",
                   press: ex("Отжимания на брусьях", .accessory, sets: 3, reps: 10),
                   legAcc: ex("Выпады с гантелями", .accessory, weight: 8, sets: 3, reps: 10, perDumbbell: true,
                              note: "10 на каждую ногу")),
            upperVolume(number: 4, bench: (47.5, 4, 8)),
            legDay(number: 5,
                   squat: (67.5, 4, 4),
                   bench: (52.5, 5, 3),
                   benchName: "Жим лёжа с паузой",
                   pull: "Тяга верхнего блока к груди",
                   press: ex("Жим гантелей на наклонной", .accessory, weight: 14, sets: 3, reps: 10, perDumbbell: true),
                   legAcc: ex("Разгибания ног", .accessory, weight: 30, sets: 3, reps: 12)),
            upperHeavy(number: 6, bench: (57.5, 5, 3)),
            legDay(number: 7,
                   squat: (70, 4, 4),
                   bench: (55, 4, 5),
                   benchName: "Жим лёжа",
                   pull: "Тяга верхнего блока обратным хватом",
                   press: ex("Жим гантелей на наклонной", .accessory, weight: 16, sets: 3, reps: 8, perDumbbell: true),
                   legAcc: ex("Сгибания ног лёжа", .accessory, weight: 30, sets: 3, reps: 12)),
            control(number: 8)
        ]
    }
}
