package com.odiljon.sportwith

import android.content.Context
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.text.PDFTextStripper
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.ByteArrayInputStream
import java.io.File
import java.nio.charset.Charset

// ---------- Формат файла .sportwith (одинаковый для iPhone и Android) ----------

@Serializable
data class ExSet(val weight: Double = 0.0, val target: Int = 0, val actual: Int? = null, val done: Boolean? = null)

@Serializable
data class ExExercise(
    val name: String,
    val note: String? = null,
    val kind: String = "accessory",
    val unit: String? = null,
    val perDumbbell: Boolean? = null,
    val rest: Int? = null,
    val custom: Boolean? = null,
    val video: String? = null,
    val sets: List<ExSet> = emptyList()
)

@Serializable
data class ExWorkout(
    val number: Int = 1,
    val title: String = "Тренировка",
    val subtitle: String? = null,
    val legDay: Boolean? = null,
    val completedAt: Long? = null,
    val exercises: List<ExExercise> = emptyList()
)

@Serializable
data class ExFile(
    val format: String = "sportwith",
    val version: Int = 1,
    val workouts: List<ExWorkout> = emptyList(),
    val name: String? = null,
    val notes: String? = null
)

object ImportExport {

    private val json = Json {
        ignoreUnknownKeys = true
        prettyPrint = true
        encodeDefaults = true
    }

    // ---------- Экспорт ----------

    fun toExchange(list: List<Workout>): ExFile = ExFile(
        workouts = list.map { w ->
            ExWorkout(
                number = w.number,
                title = w.title,
                subtitle = w.subtitle,
                legDay = w.legDay,
                completedAt = w.completedAt,
                exercises = w.exercises.map { e ->
                    ExExercise(
                        name = e.name,
                        note = e.note,
                        kind = e.kind.name.lowercase(),
                        unit = e.unit.name.lowercase(),
                        perDumbbell = e.perDumbbell,
                        rest = e.rest,
                        custom = e.custom,
                        video = e.video,
                        sets = e.sets.map { ExSet(it.weight, it.target, it.actual, it.done) }
                    )
                }
            )
        }
    )

    fun fromExchange(f: ExFile): List<Workout> = f.workouts.map { w ->
        val ex = w.exercises.map { e ->
            val kind = Kind.values().firstOrNull { it.name.equals(e.kind, ignoreCase = true) } ?: Kind.ACCESSORY
            val unit = SetUnit.values().firstOrNull { it.name.equals(e.unit ?: "reps", ignoreCase = true) } ?: SetUnit.REPS
            Exercise(
                name = e.name,
                note = e.note ?: "",
                kind = kind,
                unit = unit,
                perDumbbell = e.perDumbbell ?: false,
                rest = e.rest ?: defaultRest(kind),
                sets = e.sets.map { SetEntry(weight = it.weight, target = it.target, actual = it.actual, done = it.done ?: false) },
                custom = e.custom ?: false,
                video = e.video
            )
        }
        Workout(
            number = w.number,
            title = w.title,
            subtitle = w.subtitle ?: "${ex.size} упр.",
            legDay = w.legDay ?: isLegDay(ex),
            exercises = ex,
            completedAt = w.completedAt
        )
    }

    /** Чистый план без отметок — чтобы делиться с другими */
    fun cleaned(list: List<Workout>): List<Workout> = list.map { w ->
        w.copy(
            completedAt = null,
            exercises = w.exercises.map { e ->
                e.copy(sets = e.sets.map { s -> s.copy(done = false, actual = if (s.isMax) null else s.actual) })
            }
        )
    }

    fun exportFile(
        ctx: Context,
        list: List<Workout>,
        clean: Boolean = true,
        name: String? = null,
        notes: String? = null
    ): File? = try {
        val f = File(ctx.cacheDir, "SPORTWITH_programma.sportwith")
        val ex = toExchange(if (clean) cleaned(list) else list)
            .copy(name = name, notes = notes?.ifBlank { null })
        f.writeText(json.encodeToString(ex))
        f
    } catch (e: Exception) {
        null
    }

    // ---------- Импорт ----------

    /** PDF, файл .sportwith (JSON) или обычный текст */
    fun importBytes(ctx: Context, bytes: ByteArray): ImportResult {
        if (bytes.size > 4 && String(bytes, 0, 4, Charsets.US_ASCII) == "%PDF") {
            return try {
                PDFBoxResourceLoader.init(ctx.applicationContext)
                PDDocument.load(ByteArrayInputStream(bytes)).use { doc ->
                    PlanParser.parsePlan(PDFTextStripper().getText(doc))
                }
            } catch (e: Exception) {
                ImportResult(emptyList())
            }
        }
        if (DocxReader.isZip(bytes)) {
            val t = DocxReader.text(bytes) ?: return ImportResult(emptyList())
            return PlanParser.parsePlan(t)
        }
        val text = try {
            String(bytes, Charsets.UTF_8)
        } catch (e: Exception) {
            String(bytes, Charset.forName("windows-1251"))
        }
        if (text.trimStart().startsWith("{")) {
            try {
                val f = json.decodeFromString<ExFile>(text)
                if (f.workouts.isNotEmpty()) return ImportResult(fromExchange(f), f.name, f.notes)
            } catch (_: Exception) {
            }
        }
        return PlanParser.parsePlan(text)
    }

    // ---------- Разбор текста ----------

    private class Draft(val title: String, val exercises: MutableList<Exercise> = mutableListOf())

    private fun rx(p: String) = Regex(p)

    private fun String.groups(p: String): List<String>? {
        val m = rx(p).find(this) ?: return null
        return m.groupValues
    }

    private fun String.removeFirstPart(part: String): String {
        if (part.isEmpty()) return this
        val i = indexOf(part)
        if (i < 0) return this
        return substring(0, i) + " " + substring(i + part.length)
    }

    private val noise = listOf(
        "sportwith", "что сделано", "подходы", "тоннаж", "~1пм", "упражнений", "telegram",
        "сделано в", "добавлено", "оценил", "комментарий", "для тренера", "расчётный", "старт:"
    )

    private fun isNoise(low: String): Boolean {
        if (noise.any { low.contains(it) }) return true
        if (!rx("[a-zа-яё]").containsMatchIn(low)) return true
        if (rx("^\\d{1,2}\\s+[а-яё]+\\s+\\d{4}").containsMatchIn(low)) return true
        return false
    }

    fun headerTitle(low: String, original: String): String? {
        if (rx("^(i|ii|iii|iv|v|vi|vii|viii|ix|x|xi|xii)[.)]?$").matches(low)) return ""
        val trimChars = " :.·—–-"
        // «1 – ая тренировка», «2-й день», «3 занятие: спина»
        low.groups("^(\\d{1,2})\\s*[–—\\-]?\\s*(?:ая|я|ой|ое|й|ый|ий)?\\s*(?:тренировк[а-яё]*|занят[а-яё]*|день)\\s*[:.·—–\\-]*\\s*(.*)$")?.let { g ->
            val rest = g[2]
            if (rest.isEmpty()) return ""
            return original.takeLast(rest.length).trim { it in trimChars }
        }
        low.groups("^(тренировка|трен\\.|день|day|workout|занятие)\\s*(№|#)?\\s*(\\d+)?\\s*[:.·—–\\-]*\\s*(.*)$")?.let { g ->
            val rest = g[4]
            if (rest.isEmpty()) return ""
            return original.takeLast(rest.length).trim { it in trimChars }
        }
        low.groups("^#\\s*\\d+\\s*[:.·—–\\-]*\\s*(.*)$")?.let { g ->
            return original.takeLast(g[1].length).trim { it in trimChars }
        }
        return null
    }

    private fun parseSetLine(low: String): Pair<SetEntry, Boolean> {
        val s = low.replace(rx("(\\d),(\\d)"), "$1.$2")
        var weight = 0.0
        s.groups("^\\s*\\d{1,2}\\s+(\\d+(?:\\.\\d+)?)\\s*кг")?.let { weight = it[1].toDoubleOrNull() ?: 0.0 }
        var value: Int? = null
        var seconds = false
        val mm = s.groups("(\\d+):(\\d{2})\\s*мин")
        if (mm != null) {
            value = (mm[1].toIntOrNull() ?: 0) * 60 + (mm[2].toIntOrNull() ?: 0)
            seconds = true
        } else {
            val sec = s.groups("(\\d+)\\s*сек")
            if (sec != null) {
                value = sec[1].toIntOrNull()
                seconds = true
            } else {
                s.groups("(\\d+)\\s*повт")?.let { value = it[1].toIntOrNull() }
            }
        }
        val done = s.contains("✓") || s.contains("выполн")
        return Pair(SetEntry(weight = weight, target = value ?: 0, done = done), seconds)
    }

    private fun parseExercise(low: String): Exercise? {
        var s = low
        s = s.replace(rx("\\s+\\d+/\\d+\\s*$"), "")
        s = s.replace(rx("^\\s*(\\d{1,2}[.)]|[-•*–—])\\s*"), "")
        s = s.replace(rx("(\\d),(\\d)"), "$1.$2")
        s = s.replace(rx("(\\d)\\s*п(одх[а-яё]*\\.?)?(?=\\s*[xх×*])"), "$1")
        s = s.replace(rx("(?<=[\\d∞])\\s*[xх×*]\\s*(?=[\\d∞]|макс)"), "x")
        s = s.replace(rx("x(∞|макс[а-яё]*\\.?)"), "x0")

        var name = s
        var weight = 0.0
        var sets = 0
        var reps = 10
        var found = false
        var unit = SetUnit.REPS
        var note = ""

        val three = s.groups("(\\d+(?:\\.\\d+)?)\\s*(?:кг)?\\s*x(\\d+)x(\\d+)")
        if (three != null) {
            weight = three[1].toDoubleOrNull() ?: 0.0
            reps = three[2].toIntOrNull() ?: 10
            sets = three[3].toIntOrNull() ?: 3
            found = true
            name = name.removeFirstPart(three[0])
        } else {
            val two = s.groups("(\\d+)x(\\d+)")
            if (two != null) {
                sets = two[1].toIntOrNull() ?: 3
                reps = two[2].toIntOrNull() ?: 10
                found = true
                name = name.removeFirstPart(two[0])
                val kg = name.groups("(\\d+(?:\\.\\d+)?)\\s*кг")
                if (kg != null) {
                    weight = kg[1].toDoubleOrNull() ?: 0.0
                    name = name.removeFirstPart(kg[0])
                } else {
                    val n = name.groups("(?<![\\d.])(\\d+(?:\\.\\d+)?)(?![\\d.%°])")
                    val v = n?.get(1)?.toDoubleOrNull()
                    if (n != null && v != null && v >= 2 && v <= 400) {
                        weight = v
                        name = name.removeFirstPart(n[0])
                    }
                }
            }
        }

        name.groups("(\\d+)\\s*%")?.let {
            note = "${it[1]}% от максимума"
            name = name.removeFirstPart(it[0])
        }
        if (s.contains("мин") && found) {
            unit = SetUnit.SECONDS
            reps *= 60
        } else if (s.contains("сек")) {
            unit = SetUnit.SECONDS
        }
        if (!found && s.contains("макс")) reps = 0

        name = name.replace(rx("(?<![а-яёa-z])(кг|сек[а-яё]*|мин[а-яё]*|повт[а-яё]*\\.?|раза?)(?![а-яёa-z])"), " ")
        name = name.replace(rx("\\s+"), " ").trim { it in " :;,.·—–-!" }
        if (name.length < 3) return null
        name = name.replaceFirstChar { it.uppercase() }

        val kind = kindFor(name.lowercase())
        val list = if (found) List(maxOf(1, sets)) { SetEntry(weight = weight, target = reps) } else emptyList()
        return Exercise(
            name = name,
            note = note,
            kind = kind,
            unit = unit,
            perDumbbell = name.lowercase().contains("гантел"),
            rest = defaultRest(kind),
            sets = list
        )
    }

    fun parseText(raw: String): List<Workout> {
        val drafts = mutableListOf<Draft>()

        for (rawLine in raw.lines()) {
            val line = rawLine.trim()
            if (line.isEmpty()) continue
            val low = line.lowercase()

            if (low.contains("оценка тренировки")) break

            if (rx("^[✓—\\-]?\\s*(выполнено|пропущено)$").matches(low)) {
                if (low.contains("выполн")) {
                    val d = drafts.lastOrNull()
                    val e = d?.exercises?.lastOrNull()
                    if (d != null && e != null && e.sets.isNotEmpty()) {
                        val sets = e.sets.toMutableList()
                        sets[sets.size - 1] = sets.last().copy(done = true)
                        d.exercises[d.exercises.size - 1] = e.copy(sets = sets)
                    }
                }
                continue
            }

            if (isNoise(low)) continue

            val title = headerTitle(low, line)
            if (title != null) {
                drafts.add(Draft(title))
                continue
            }

            if (rx("^\\d{2}\\s").containsMatchIn(low) &&
                listOf("кг", "повт", "сек", "мин", "свой вес", "макс").any { low.contains(it) }
            ) {
                val d = drafts.lastOrNull()
                val e = d?.exercises?.lastOrNull()
                if (d != null && e != null) {
                    val (set, seconds) = parseSetLine(low)
                    d.exercises[d.exercises.size - 1] =
                        e.copy(sets = e.sets + set, unit = if (seconds) SetUnit.SECONDS else e.unit)
                }
                continue
            }

            val ex = parseExercise(low) ?: continue
            if (drafts.isEmpty()) drafts.add(Draft(""))
            drafts.last().exercises.add(ex)
        }

        val result = mutableListOf<Workout>()
        for (d in drafts) {
            if (d.exercises.isEmpty()) continue
            val ex = d.exercises.map { e ->
                when {
                    e.sets.isNotEmpty() -> e
                    e.kind == Kind.STRETCH -> e.copy(unit = SetUnit.SECONDS, sets = listOf(SetEntry(weight = 0.0, target = 480)))
                    else -> e.copy(sets = List(3) { SetEntry(weight = 0.0, target = 10) })
                }
            }
            val n = result.size + 1
            result.add(
                Workout(
                    number = n,
                    title = d.title.ifEmpty { "Тренировка $n" },
                    subtitle = "${ex.size} упр. · импорт",
                    legDay = isLegDay(ex),
                    exercises = ex
                )
            )
        }
        return result
    }

    fun kindFor(n: String): Kind = when {
        n.contains("растяж") || n.contains("заминк") -> Kind.STRETCH
        n.contains("присед") || n.contains("жим лёжа") || n.contains("жим лежа") || n.contains("становая") -> Kind.MAIN
        n.contains("пресс") || n.contains("гиперэкст") || n.contains("вис") || n.contains("планк") ||
            n.contains("н.ч.к") || n.contains("нчк") -> Kind.FINISHER
        else -> Kind.ACCESSORY
    }

    fun defaultRest(k: Kind): Int = when (k) {
        Kind.MAIN -> 180
        Kind.ACCESSORY -> 90
        Kind.FINISHER -> 60
        Kind.STRETCH -> 0
    }

    fun isLegDay(ex: List<Exercise>): Boolean = ex.any { e ->
        val n = e.name.lowercase()
        n.contains("присед") || n.contains("выпад") || n.contains("икр") || n.contains("ног")
    }
}
