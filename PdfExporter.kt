package com.odiljon.sportwith

import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import java.io.File
import java.io.FileOutputStream

/** Отчёт о тренировке в PDF + блок оценки для тренера/друга */
object PdfExporter {

    private const val ORANGE = 0xFFFF6B00.toInt()
    private const val INK = 0xFF141417.toInt()
    private const val MUTED = 0xFF737373.toInt()
    private const val LINE = 0xFFE0E0E0.toInt()
    private const val CREAM = 0xFFF1EFEA.toInt()
    private const val WHITE = 0xFFFFFFFF.toInt()
    private const val WHITE_DIM = 0x8CFFFFFF.toInt()

    private class Writer(val doc: PdfDocument) {
        val pageW = 595
        val pageH = 842
        val margin = 40f
        val contentW = pageW - margin * 2
        var page: PdfDocument.Page? = null
        lateinit var canvas: Canvas
        var y = 0f
        var number = 0

        fun newPage() {
            page?.let { doc.finishPage(it) }
            number += 1
            val p = doc.startPage(PdfDocument.PageInfo.Builder(pageW, pageH, number).create())
            page = p
            canvas = p.canvas
            canvas.drawColor(CREAM)
            y = margin
        }

        fun ensure(h: Float) {
            if (y + h > pageH - margin) newPage()
        }

        fun finish() {
            page?.let { doc.finishPage(it) }
            page = null
        }

        fun text(
            s: String, x: Float, top: Float, width: Float, size: Float, color: Int,
            bold: Boolean = false, mono: Boolean = false,
            align: Layout.Alignment = Layout.Alignment.ALIGN_NORMAL, spacing: Float = 0f
        ): Float {
            val tp = TextPaint(Paint.ANTI_ALIAS_FLAG)
            tp.textSize = size
            tp.color = color
            val base = if (mono) Typeface.MONOSPACE else Typeface.DEFAULT
            tp.typeface = Typeface.create(base, if (bold) Typeface.BOLD else Typeface.NORMAL)
            tp.letterSpacing = spacing
            val layout = StaticLayout.Builder.obtain(s, 0, s.length, tp, width.toInt().coerceAtLeast(10))
                .setAlignment(align)
                .build()
            canvas.save()
            canvas.translate(x, top)
            layout.draw(canvas)
            canvas.restore()
            return layout.height.toFloat()
        }

        fun roundRect(r: RectF, radius: Float, color: Int, stroke: Boolean = false) {
            val p = Paint(Paint.ANTI_ALIAS_FLAG)
            p.color = color
            if (stroke) {
                p.style = Paint.Style.STROKE
                p.strokeWidth = 1f
            }
            canvas.drawRoundRect(r, radius, radius, p)
        }

        fun hLine(x1: Float, x2: Float, yy: Float, color: Int = LINE) {
            val p = Paint(Paint.ANTI_ALIAS_FLAG)
            p.color = color
            p.strokeWidth = 0.8f
            canvas.drawLine(x1, yy, x2, yy, p)
        }
    }

    private fun setText(s: SetEntry, e: Exercise): String {
        val v = s.value
        val value = when {
            v == null -> if (e.unit == SetUnit.SECONDS) "макс. время" else "макс."
            e.unit == SetUnit.SECONDS -> if (v >= 60) "${timeStr(v)} мин" else "$v сек"
            else -> "$v повт."
        }
        if (e.unit == SetUnit.REPS) {
            val w = when {
                s.weight <= 0 -> "свой вес"
                e.perDumbbell -> "${fmtKg(s.weight)} кг ×2"
                else -> "${fmtKg(s.weight)} кг"
            }
            return "$w  ×  $value"
        }
        return value
    }

    /** Кратко про подходы: «4×5 · 62,5 кг», «1×3 · 60 кг + 1×2 · 62,5 кг», «3×макс» */
    fun setsSummary(e: Exercise): String {
        val groups = mutableListOf<Pair<SetEntry, Int>>()
        for (s in e.sets) {
            val last = groups.lastOrNull()
            if (last != null && last.first.weight == s.weight && last.first.target == s.target) {
                groups[groups.size - 1] = last.first to (last.second + 1)
            } else {
                groups.add(s to 1)
            }
        }
        return groups.joinToString("   +   ") { (s, n) ->
            val reps = when {
                s.isMax -> "макс"
                e.unit == SetUnit.SECONDS -> if (s.target >= 60) "${timeStr(s.target)} мин" else "${s.target} сек"
                else -> "${s.target}"
            }
            var text = "$n×$reps"
            if (e.unit == SetUnit.REPS) {
                text += when {
                    s.weight <= 0 -> " · свой вес"
                    e.perDumbbell -> " · ${fmtKg(s.weight)} кг ×2"
                    else -> " · ${fmtKg(s.weight)} кг"
                }
            }
            text
        }
    }

    /** Весь план одним PDF — чтобы делиться полностью, а не по одной тренировке */
    fun makePlan(ctx: Context, workouts: List<Workout>, name: String, notes: String = "", telegram: String = TELEGRAM): File? {
        val doc = PdfDocument()
        return try {
            val p = Writer(doc)
            val m = p.margin
            val cw = p.contentW
            p.newPage()

            val header = RectF(m, m, m + cw, m + 118f)
            p.roundRect(header, 22f, INK)
            p.text("SPORTWITH · ПЛАН ТРЕНИРОВОК", m + 22, m + 20, cw - 44, 11f, ORANGE, bold = true, spacing = 0.2f)
            p.text(name, m + 22, m + 42, cw - 44, 24f, WHITE, bold = true)
            val total = workouts.sumOf { it.exercises.size }
            p.text("${workouts.size} тренировок · $total упражнений   ·   Telegram $telegram",
                m + 22, m + 84, cw - 44, 12f, WHITE_DIM)
            p.y = header.bottom + 20f

            val trimmedNotes = notes.trim()
            if (trimmedNotes.isNotEmpty()) {
                p.ensure(60f)
                p.text("ПРИМЕЧАНИЯ", m, p.y, cw, 10f, ORANGE, bold = true, mono = true, spacing = 0.15f)
                p.y += 18f
                for (para in trimmedNotes.split("\n")) {
                    if (para.isBlank()) continue
                    p.ensure(14f * (1 + para.length / 95) + 8f)
                    p.y += p.text(para, m, p.y, cw, 10.5f, INK) + 7f
                }
                p.y += 12f
            }

            for (w in workouts) {
                p.ensure(70f)
                val card = RectF(m, p.y, m + cw, p.y + 44f)
                p.roundRect(card, 14f, WHITE)
                p.text(two(w.number), m + 14, p.y + 13, 30f, 14f, ORANGE, bold = true, mono = true)
                p.text(w.title, m + 46, p.y + 12, cw - 200, 15f, INK, bold = true)
                p.text(if (w.legDay) "ДЕНЬ НОГ" else "ВЕРХ", m, p.y + 16, cw - 14, 9f, MUTED, bold = true,
                    mono = true, align = Layout.Alignment.ALIGN_OPPOSITE)
                p.y += 54f

                if (w.exercises.isEmpty()) {
                    p.text("Пока без упражнений", m + 14, p.y, cw - 28, 11f, MUTED)
                    p.y += 20f
                }
                for (e in w.exercises) {
                    val noteH = if (e.note.isEmpty()) 0f else 14f
                    p.ensure(36f + noteH)
                    val nameH = p.text(e.name, m + 14, p.y, 210f, 12f, INK, bold = e.kind == Kind.MAIN)
                    val sumH = p.text(setsSummary(e), m + 230, p.y, cw - 244, 11f,
                        if (e.kind == Kind.MAIN) ORANGE else INK, mono = true)
                    p.y += maxOf(nameH, sumH) + 2f
                    if (e.note.isNotEmpty()) {
                        p.y += p.text(e.note, m + 14, p.y, cw - 28, 9.5f, MUTED)
                    }
                    p.y += 6f
                    p.hLine(m + 14, m + cw - 14, p.y)
                    p.y += 7f
                }
                p.y += 14f
            }

            p.ensure(30f)
            p.text("Импорт в приложение: файл .sportwith из «Мой план → Файл плана».  Сделано в SPORTWITH · $telegram",
                m, p.y, cw, 9f, MUTED, align = Layout.Alignment.ALIGN_CENTER)

            p.finish()
            val safe = name.replace(Regex("[\\\\/:*?\"<>|]"), "-")
            val file = File(ctx.cacheDir, "SPORTWITH — $safe.pdf")
            FileOutputStream(file).use { doc.writeTo(it) }
            file
        } catch (e: Exception) {
            null
        } finally {
            doc.close()
        }
    }

    fun make(ctx: Context, w: Workout, telegram: String = TELEGRAM): File? {
        val doc = PdfDocument()
        return try {
            val p = Writer(doc)
            val m = p.margin
            val cw = p.contentW
            p.newPage()

            // ---------- Шапка ----------
            val header = RectF(m, m, m + cw, m + 132f)
            p.roundRect(header, 22f, INK)
            p.text("SPORTWITH", m + 22, m + 20, 300f, 12f, ORANGE, bold = true, spacing = 0.25f)
            p.text(russianDate(w.completedAt ?: System.currentTimeMillis()), m + 22, m + 20, cw - 44, 11f,
                WHITE_DIM, align = Layout.Alignment.ALIGN_OPPOSITE)
            p.text("Тренировка ${two(w.number)} · ${w.title}", m + 22, m + 44, cw - 44, 24f, WHITE, bold = true)
            p.text("${w.subtitle}   ·   Telegram $telegram", m + 22, m + 96, cw - 44, 12f, WHITE_DIM)
            p.y = header.bottom + 16

            // ---------- Сводка ----------
            var bestBench = 0.0
            var bestSquat = 0.0
            for (e in w.exercises) {
                if (e.kind != Kind.MAIN) continue
                val v = e.bestE1RM ?: continue
                val n = e.name.lowercase()
                if (n.contains("присед")) bestSquat = maxOf(bestSquat, v)
                if (n.contains("жим")) bestBench = maxOf(bestBench, v)
            }
            val boxes = mutableListOf(
                "ПОДХОДЫ" to "${w.doneSets} / ${w.totalSets}",
                "ТОННАЖ" to "${w.tonnage.toInt()} кг"
            )
            if (bestBench > 0) boxes.add("ЖИМ ~1ПМ" to "${bestBench.toInt()} кг")
            if (bestSquat > 0) boxes.add("ПРИСЕД ~1ПМ" to "${bestSquat.toInt()} кг")
            if (boxes.size == 2) boxes.add("УПРАЖНЕНИЙ" to "${w.exercises.size}")
            val gap = 10f
            val boxW = (cw - gap * (boxes.size - 1)) / boxes.size
            boxes.forEachIndexed { i, b ->
                val r = RectF(m + i * (boxW + gap), p.y, m + i * (boxW + gap) + boxW, p.y + 62f)
                p.roundRect(r, 14f, WHITE)
                p.text(b.first, r.left + 12, r.top + 11, boxW - 24, 8.5f, MUTED, bold = true, mono = true)
                p.text(b.second, r.left + 12, r.top + 28, boxW - 24, 17f, INK, bold = true)
            }
            p.y += 62f + 22f

            // ---------- Упражнения ----------
            p.text("ЧТО СДЕЛАНО", m, p.y, cw, 10f, MUTED, bold = true, mono = true, spacing = 0.15f)
            p.y += 20f

            for (e in w.exercises) {
                p.ensure(30f + e.sets.size * 17f + 14f)
                val titleH = p.text(e.name, m, p.y, cw - 140, 14f, INK, bold = true)
                p.text("${e.doneCount}/${e.sets.size}", m, p.y, cw, 12f,
                    if (e.doneCount == e.sets.size) ORANGE else MUTED, bold = true, mono = true,
                    align = Layout.Alignment.ALIGN_OPPOSITE)
                if (e.custom) {
                    p.text("ДОБАВЛЕНО", m, p.y + 2, cw - 44, 8.5f, ORANGE, bold = true, mono = true,
                        align = Layout.Alignment.ALIGN_OPPOSITE)
                }
                p.y += titleH + 6
                e.sets.forEachIndexed { i, s ->
                    val c = if (s.done) INK else MUTED
                    p.text(two(i + 1), m + 4, p.y, 30f, 11f, c, mono = true)
                    p.text(setText(s, e), m + 34, p.y, 320f, 11f, c, mono = true)
                    p.text(if (s.done) "✓ выполнено" else "— пропущено", m, p.y, cw, 10.5f,
                        if (s.done) ORANGE else MUTED, align = Layout.Alignment.ALIGN_OPPOSITE)
                    p.y += 17f
                }
                p.y += 7f
                p.hLine(m, m + cw, p.y)
                p.y += 12f
            }

            // ---------- Оценка ----------
            val criteria = listOf("Техника", "Интенсивность", "Объём работы", "Прогресс", "Общая оценка")
            val ratingH = 70f + criteria.size * 34f + 150f
            p.ensure(ratingH)
            p.y += 6f
            val card = RectF(m, p.y, m + cw, p.y + ratingH - 10f)
            p.roundRect(card, 20f, WHITE)
            p.roundRect(card, 20f, ORANGE, stroke = true)

            var cy = card.top + 18f
            p.text("ОЦЕНКА ТРЕНИРОВКИ", card.left + 20, cy, cw - 40, 15f, INK, bold = true, spacing = 0.1f)
            cy += 22f
            p.text("Для тренера или друга: обведи оценку от 1 до 5 и оставь комментарий (в любом редакторе PDF или после печати).",
                card.left + 20, cy, cw - 40, 10f, MUTED)
            cy += 30f

            val circle = Paint(Paint.ANTI_ALIAS_FLAG)
            circle.style = Paint.Style.STROKE
            circle.strokeWidth = 1f
            for (c in criteria) {
                val main = c == "Общая оценка"
                p.text(c, card.left + 20, cy + 5, 200f, 13f, INK, bold = main)
                for (n in 1..5) {
                    val d = 24f
                    val x = card.right - 20 - (6 - n) * (d + 10) + 10
                    circle.color = if (main) ORANGE else MUTED
                    p.canvas.drawOval(RectF(x, cy, x + d, cy + d), circle)
                    p.text("$n", x, cy + 5, d, 11f, MUTED, bold = true, align = Layout.Alignment.ALIGN_CENTER)
                }
                cy += 34f
            }
            cy += 6f
            p.text("Комментарий:", card.left + 20, cy, 200f, 12f, INK, bold = true)
            cy += 22f
            repeat(3) {
                cy += 20f
                p.hLine(card.left + 20, card.right - 20, cy)
            }
            cy += 22f
            p.text("Оценил: ______________________          Дата: ______________",
                card.left + 20, cy, cw - 40, 11f, MUTED)

            p.y = card.bottom + 14f
            p.ensure(16f)
            p.text("Сделано в SPORTWITH · Telegram $telegram", m, p.y, cw, 9f, MUTED,
                align = Layout.Alignment.ALIGN_CENTER)

            p.finish()
            val file = File(ctx.cacheDir, "SPORTWITH_trenirovka_${two(w.number)}.pdf")
            FileOutputStream(file).use { doc.writeTo(it) }
            file
        } catch (e: Exception) {
            null
        } finally {
            doc.close()
        }
    }
}
