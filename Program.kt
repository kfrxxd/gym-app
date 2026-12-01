package com.odiljon.sportwith

/** Блок из 8 тренировок: акцент на верх, ноги через тренировку. Старт: жим 60×4, присед 72,5×4. */
object Program {

    private const val WARMUP = "Разминка: гриф ×10, ~50% ×5, ~70% ×3. Отдых 3 мин."

    private fun ex(
        name: String,
        kind: Kind,
        weight: Double = 0.0,
        sets: Int,
        reps: Int,
        unit: SetUnit = SetUnit.REPS,
        perDumbbell: Boolean = false,
        note: String = "",
        rest: Int? = null
    ): Exercise {
        val defaultRest = when (kind) {
            Kind.MAIN -> 180
            Kind.ACCESSORY -> 90
            Kind.FINISHER -> 60
            Kind.STRETCH -> 0
        }
        return Exercise(
            name = name,
            note = note,
            kind = kind,
            unit = unit,
            perDumbbell = perDumbbell,
            rest = rest ?: defaultRest,
            sets = List(sets) { SetEntry(weight = weight, target = reps) }
        )
    }

    private fun finisher(): List<Exercise> = listOf(
        ex("Гиперэкстензия", Kind.FINISHER, sets = 3, reps = 12,
            note = "Медленно, без рывка. Легко — держи блин у груди"),
        ex("Н.Ч.К.", Kind.FINISHER, sets = 4, reps = 0, note = "4 подхода на максимум"),
        ex("Пресс", Kind.FINISHER, sets = 2, reps = 0, note = "2 подхода на максимум"),
        ex("Вис на турнике", Kind.FINISHER, sets = 3, reps = 0, unit = SetUnit.SECONDS,
            note = "На максимум по времени. Хват + разгрузка спины"),
        ex("Растяжка", Kind.STRETCH, sets = 1, reps = 480, unit = SetUnit.SECONDS,
            note = "Грудь, плечи, широчайшие, задняя поверхность бедра")
    )

    private data class Scheme(val weight: Double, val sets: Int, val reps: Int)

    private fun legDay(
        number: Int,
        squat: Scheme,
        bench: Scheme,
        benchName: String,
        pull: String,
        press: Exercise,
        legAcc: Exercise
    ): Workout {
        val list = mutableListOf(
            ex("Приседания со штангой", Kind.MAIN, squat.weight, squat.sets, squat.reps, note = WARMUP),
            ex(benchName, Kind.MAIN, bench.weight, bench.sets, bench.reps,
                note = if (benchName.contains("пауз")) "Пауза 2 сек на груди, потом мощно вверх"
                else "Лопатки сведены, ноги в пол"),
            ex(pull, Kind.ACCESSORY, 40.0, 3, 10, note = "До груди, локти вниз"),
            press,
            legAcc,
            ex("Подъёмы на икры", Kind.ACCESSORY, 40.0, 4, 15,
                note = "Пауза вверху 1 сек, полная амплитуда", rest = 60)
        )
        list += finisher()
        return Workout(
            number = number,
            title = "Ноги + Жим",
            subtitle = "Присед ${fmtKg(squat.weight)} · жим ${fmtKg(bench.weight)} кг",
            legDay = true,
            exercises = list
        )
    }

    private fun upperHeavy(number: Int, bench: Scheme): Workout {
        val list = mutableListOf(
            ex("Жим лёжа", Kind.MAIN, bench.weight, bench.sets, bench.reps, note = WARMUP),
            ex("Разводки гантелей 30°", Kind.ACCESSORY, 8.0, 3, 12, perDumbbell = true,
                note = "Наклонная скамья, локти слегка согнуты"),
            ex("Горизонтальная тяга блока", Kind.ACCESSORY, 40.0, 4, 10,
                note = "Тяни к поясу, сводя лопатки"),
            ex("Жим гантелей сидя", Kind.ACCESSORY, 12.0, 3, 8, perDumbbell = true),
            ex("Махи гантелями в стороны", Kind.ACCESSORY, 6.0, 3, 12, perDumbbell = true,
                note = "Без раскачки", rest = 60),
            ex("Французский жим лёжа", Kind.ACCESSORY, 20.0, 3, 10),
            ex("Бицепс со штангой стоя", Kind.ACCESSORY, 20.0, 3, 10, rest = 60)
        )
        list += finisher()
        return Workout(
            number = number,
            title = "Верх · Тяжёлый",
            subtitle = "Жим ${fmtKg(bench.weight)} кг · ${bench.sets}×${bench.reps}",
            legDay = false,
            exercises = list
        )
    }

    private fun upperVolume(number: Int, bench: Scheme): Workout {
        val list = mutableListOf(
            ex("Жим лёжа", Kind.MAIN, bench.weight, bench.sets, bench.reps, note = WARMUP),
            ex("Отжимания на брусьях", Kind.ACCESSORY, sets = 3, reps = 10,
                note = "Легко — повесь блин на пояс"),
            ex("Тяга верхнего блока обратным хватом", Kind.ACCESSORY, 40.0, 3, 10),
            ex("Жим гантелей сидя", Kind.ACCESSORY, 10.0, 3, 10, perDumbbell = true),
            ex("Махи гантелями в стороны", Kind.ACCESSORY, 6.0, 3, 15, perDumbbell = true, rest = 60),
            ex("Разгибания рук на блоке", Kind.ACCESSORY, 20.0, 3, 12, rest = 60),
            ex("Молотки с гантелями", Kind.ACCESSORY, 10.0, 3, 12, perDumbbell = true, rest = 60)
        )
        list += finisher()
        return Workout(
            number = number,
            title = "Верх · Объём",
            subtitle = "Жим ${fmtKg(bench.weight)} кг · ${bench.sets}×${bench.reps}",
            legDay = false,
            exercises = list
        )
    }

    private fun control(number: Int): Workout {
        val bench = Exercise(
            name = "Жим лёжа — контроль",
            note = "Без единичек. Последние подходы по самочувствию: если 62,5 идёт тяжело — оставайся на нём",
            kind = Kind.MAIN,
            rest = 240,
            sets = listOf(
                SetEntry(weight = 60.0, target = 3),
                SetEntry(weight = 62.5, target = 2),
                SetEntry(weight = 65.0, target = 2),
                SetEntry(weight = 52.5, target = 6)
            )
        )
        val list = mutableListOf(
            bench,
            ex("Отжимания на брусьях", Kind.ACCESSORY, sets = 3, reps = 10),
            ex("Горизонтальная тяга блока", Kind.ACCESSORY, 40.0, 3, 10),
            ex("Махи гантелями в стороны", Kind.ACCESSORY, 6.0, 3, 12, perDumbbell = true, rest = 60),
            ex("Французский жим лёжа", Kind.ACCESSORY, 20.0, 2, 10),
            ex("Бицепс со штангой стоя", Kind.ACCESSORY, 20.0, 2, 10, rest = 60)
        )
        list += finisher()
        return Workout(
            number = number,
            title = "Контроль",
            subtitle = "Жим на 2–3 повтора, без максимума",
            legDay = false,
            exercises = list
        )
    }

    fun make(): List<Workout> = listOf(
        legDay(1, Scheme(62.5, 4, 5), Scheme(50.0, 5, 3), "Жим лёжа с паузой",
            "Тяга верхнего блока к груди",
            ex("Жим гантелей на наклонной", Kind.ACCESSORY, 14.0, 3, 10, perDumbbell = true),
            ex("Сгибания ног лёжа", Kind.ACCESSORY, 25.0, 3, 12)),
        upperHeavy(2, Scheme(55.0, 5, 3)),
        legDay(3, Scheme(65.0, 4, 5), Scheme(52.5, 4, 6), "Жим лёжа",
            "Тяга верхнего блока обратным хватом",
            ex("Отжимания на брусьях", Kind.ACCESSORY, sets = 3, reps = 10),
            ex("Выпады с гантелями", Kind.ACCESSORY, 8.0, 3, 10, perDumbbell = true,
                note = "10 на каждую ногу")),
        upperVolume(4, Scheme(47.5, 4, 8)),
        legDay(5, Scheme(67.5, 4, 4), Scheme(52.5, 5, 3), "Жим лёжа с паузой",
            "Тяга верхнего блока к груди",
            ex("Жим гантелей на наклонной", Kind.ACCESSORY, 14.0, 3, 10, perDumbbell = true),
            ex("Разгибания ног", Kind.ACCESSORY, 30.0, 3, 12)),
        upperHeavy(6, Scheme(57.5, 5, 3)),
        legDay(7, Scheme(70.0, 4, 4), Scheme(55.0, 4, 5), "Жим лёжа",
            "Тяга верхнего блока обратным хватом",
            ex("Жим гантелей на наклонной", Kind.ACCESSORY, 16.0, 3, 8, perDumbbell = true),
            ex("Сгибания ног лёжа", Kind.ACCESSORY, 30.0, 3, 12)),
        control(8)
    )
}
