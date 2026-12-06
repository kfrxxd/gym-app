package com.odiljon.sportwith

import java.io.ByteArrayInputStream
import java.util.zip.ZipInputStream

/** Результат импорта: тренировки + название и примечания плана (если были в документе) */
data class ImportResult(
    val workouts: List<Workout>,
    val name: String? = null,
    val notes: String? = null
)

/** Планы с режимами (ГМВ / ОМВ / ВПДЕ) и примечаниями */
object PlanParser {

    private val IC = setOf(RegexOption.IGNORE_CASE)
    private const val MODE_RE = "(?<![а-яёa-z])(гмв|омв|впде)(?![а-яёa-z])"
    private const val GLOSS_RE = "^([А-ЯЁA-Z]{2,6})\\s*\\(([^)]{3,80})\\)\\s*[–—\\-]\\s*(.+)$"
    private val splitNames = listOf("пресс", "растяжка", "заминка", "планка", "вис")

    private val modeHints = mapOf(
        "гмв" to "Медленно 30–40 сек, неполная амплитуда, ровное дыхание. Вес такой, чтобы к 30–40 сек наступил отказ. Отдых до полного восстановления.",
        "омв" to "30 сек работа / 30 сек отдых ×3 в серии, медленно, неполная амплитуда. Вес очень лёгкий: дыхание ровное, жжение в мышцах, без отказа.",
        "впде" to "Соревновательное движение с максимальным и около максимальным весом. Отдых между подходами до полного восстановления."
    )

    private fun String.g(p: String): List<String>? = Regex(p, IC).find(this)?.groupValues
    private fun String.rep(p: String, r: String): String = Regex(p, IC).replace(this, r)

    fun parsePlan(raw: String): ImportResult {
        val lines = raw.lines().map { it.trim() }.filter { it.isNotEmpty() }
        val hasModes = raw.lowercase().g(MODE_RE) != null
        val fh = lines.indexOfFirst { ImportExport.headerTitle(it.lowercase(), it) != null }

        var name: String? = null
        val notes = mutableListOf<String>()
        val gloss = mutableMapOf<String, String>()
        if (fh > 0) {
            val pre = lines.subList(0, fh)
            val hasNoteWord = pre.any { it.lowercase().contains("примечан") }
            for (l in pre) {
                val low = l.lowercase()
                if (name == null && l.length < 80 && !low.contains("sportwith") && low.g("план|программ") != null) {
                    name = l.trim(' ', '.', ':')
                    continue
                }
                if (low.g("^примечани[ея]\\s*:?$") != null) continue
                val gl = l.g(GLOSS_RE)
                if (gl != null) gloss[gl[1].lowercase()] = gl[3]
                if (hasModes || hasNoteWord) notes.add(l)
            }
        }
        val notesText = if (notes.isEmpty()) null else notes.joinToString("\n\n")

        if (!hasModes || fh < 0) {
            return ImportResult(ImportExport.parseText(raw), name, notesText)
        }

        val titles = mutableListOf<String>()
        val groups = mutableListOf<MutableList<Exercise>>()
        for (l in lines.subList(fh, lines.size)) {
            val t = ImportExport.headerTitle(l.lowercase(), l)
            if (t != null) {
                titles.add(t)
                groups.add(mutableListOf())
                continue
            }
            if (groups.isEmpty()) continue
            groups.last().addAll(modeExercises(l, gloss))
        }

        val result = mutableListOf<Workout>()
        groups.forEachIndexed { i, ex ->
            if (ex.isEmpty()) return@forEachIndexed
            val n = result.size + 1
            result.add(
                Workout(
                    number = n,
                    title = titles[i].ifEmpty { "Тренировка $n" },
                    subtitle = subtitleFor(ex),
                    legDay = ImportExport.isLegDay(ex),
                    exercises = ex
                )
            )
        }
        return ImportResult(result, name, notesText)
    }

    private fun subtitleFor(ex: List<Exercise>): String {
        val modes = ex.mapNotNull { it.note.g("^(ГМВ|ОМВ|ВПДЕ)")?.get(1)?.uppercase() }.distinct()
        val m = if (modes.isEmpty()) "" else " · " + modes.joinToString(", ")
        return "${ex.size} упр.$m"
    }

    private fun cleanName(s: String): String {
        var n = s.rep("^\\s*(\\d{1,2}[.)]|[-•*–—])\\s*", "")
        n = n.rep("гиппер", "гипер")
        n = n.rep("\\s+", " ")
        n = n.trim(' ', ':', ';', ',', '.', '·', '—', '–', '-')
        return n.replaceFirstChar { it.uppercase() }
    }

    private fun firstSentences(t: String, limit: Int = 230): String {
        var out = ""
        for (s in t.split(Regex("(?<=[.!?])\\s+"))) {
            if (out.isNotEmpty() && out.length + s.length > limit) break
            out += (if (out.isEmpty()) "" else " ") + s
        }
        return out.replaceFirstChar { it.uppercase() }
    }

    /** −1 — по умолчанию для режима, −2 — проходка до максимума, 0 — на максимум */
    private fun parseScheme(rest: String): Pair<List<Int>, String> {
        var label = rest.trim(' ', '.')
        label = label.rep("(\\d)\\s*[–—\\-]\\s*(\\d)", "\$1–\$2")
        label = label.rep("(\\d)\\s*[xх×]\\s*(?=\\d)", "\$1×")
        label = label.rep("(мах|max|макс)\\s*[xх×]\\s*", "макс × ")
        label = label.rep("^[xх×]\\s*(?=\\d)", "")
        val r = label.lowercase()

        if (r.g("до\\s*верх|проходк") != null) return List(5) { -2 } to "проходка до максимума"
        r.g("макс\\s*×\\s*(\\d+)")?.let { g -> return List(maxOf(1, g[1].toIntOrNull() ?: 3)) { 0 } to label }
        r.g("^(\\d+)(?:–\\d+)?\\s*сер")?.let { g -> return List(maxOf(1, g[1].toIntOrNull() ?: 3)) { -1 } to label }
        val pairs = Regex("(\\d+)×(\\d+)").findAll(r).toList()
        if (pairs.isNotEmpty()) {
            val out = mutableListOf<Int>()
            for (m in pairs) {
                val reps = m.groupValues[1].toIntOrNull() ?: 1
                val n = (m.groupValues[2].toIntOrNull() ?: 1).coerceIn(1, 20)
                repeat(n) { out.add(reps) }
            }
            return out to label
        }
        return emptyList<Int>() to label
    }

    private fun modeExercises(line: String, gloss: Map<String, String>): List<Exercise> {
        val body = line.rep("^\\s*(\\d{1,2}[.)]|[-•*–—])\\s*", "").trim()

        // «Пресс, растяжка» → два упражнения
        val parts = body.split(",").map { it.trim() }
        if (parts.size > 1 && parts.all { p -> splitNames.any { p.lowercase().startsWith(it) } }) {
            return parts.map { p ->
                val low = p.lowercase()
                val stretch = low.startsWith("растяж") || low.startsWith("заминк")
                Exercise(
                    name = cleanName(p),
                    kind = if (stretch) Kind.STRETCH else Kind.FINISHER,
                    unit = if (stretch) SetUnit.SECONDS else SetUnit.REPS,
                    rest = if (stretch) 0 else 60,
                    sets = if (stretch) listOf(SetEntry(weight = 0.0, target = 480))
                    else listOf(SetEntry(weight = 0.0, target = 0), SetEntry(weight = 0.0, target = 0))
                )
            }
        }

        var mode: String? = null
        var namePart = body
        var rest = ""
        val mm = Regex(MODE_RE, IC).find(body)
        if (mm != null) {
            mode = mm.value.lowercase()
            namePart = body.substring(0, mm.range.first)
            rest = body.substring(mm.range.last + 1)
        } else {
            val dm = Regex("\\d|(?<![а-яёa-z])(мах|max|макс)(?![а-яёa-z])", IC).find(body)
            if (dm != null) {
                namePart = body.substring(0, dm.range.first)
                rest = body.substring(dm.range.first)
            }
        }
        val name = cleanName(namePart)
        if (name.length < 2) return emptyList()

        val (scheme, label) = parseScheme(rest)
        val pairHint = if (label.g("\\d×\\d") != null) " (повторы × подходы)" else ""
        val noteParts = mutableListOf<String>()
        if (mode != null) {
            noteParts.add(mode.uppercase() + (if (label.isEmpty()) "" else " · $label") + pairHint + ".")
            val d = gloss[mode]
            if (d != null) noteParts.add(firstSentences(d)) else modeHints[mode]?.let { noteParts.add(it) }
        } else if (label.isNotEmpty()) {
            noteParts.add("Схема: $label$pairHint.")
        }

        var kind = ImportExport.kindFor(name.lowercase())
        var unit = SetUnit.REPS
        val targets: List<Int>
        val restSec: Int
        when (mode) {
            "гмв", "омв" -> {
                unit = SetUnit.SECONDS
                val def = if (mode == "гмв") 40 else 90
                val base = scheme.ifEmpty { listOf(-1, -1, -1) }
                targets = base.map { if (it < 0) def else it }
                restSec = 180
            }
            "впде" -> {
                val base = scheme.ifEmpty { listOf(1, 1, 1) }
                targets = base.map { if (it == -2) 0 else if (it < 0) 1 else it }
                restSec = 300
                if (kind == Kind.ACCESSORY) kind = Kind.MAIN
            }
            else -> {
                val base = scheme.ifEmpty { listOf(10, 10, 10) }
                targets = base.map { if (it == -2) 0 else if (it < 0) 10 else it }
                restSec = ImportExport.defaultRest(kind)
            }
        }

        return listOf(
            Exercise(
                name = name,
                note = noteParts.joinToString(" "),
                kind = kind,
                unit = unit,
                perDumbbell = name.lowercase().contains("гантел"),
                rest = restSec,
                sets = targets.map { SetEntry(weight = 0.0, target = it) }
            )
        )
    }
}

/** Word (.docx): достаём текст из word/document.xml */
object DocxReader {

    fun isZip(b: ByteArray): Boolean =
        b.size > 4 && b[0] == 0x50.toByte() && b[1] == 0x4B.toByte() && b[2] == 3.toByte() && b[3] == 4.toByte()

    fun text(b: ByteArray): String? = try {
        var found: String? = null
        ZipInputStream(ByteArrayInputStream(b)).use { z ->
            var e = z.nextEntry
            while (e != null && found == null) {
                if (e.name == "word/document.xml") {
                    found = z.readBytes().toString(Charsets.UTF_8)
                }
                e = z.nextEntry
            }
        }
        found?.let { clean(it) }
    } catch (e: Exception) {
        null
    }

    private fun clean(xml: String): String = xml
        .replace(Regex("</w:p>"), "\n")
        .replace(Regex("<w:tab\\s*/>"), " ")
        .replace(Regex("<w:br\\s*/>"), "\n")
        .replace(Regex("<[^>]+>"), "")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&apos;", "'")
        .replace("&amp;", "&")
}
