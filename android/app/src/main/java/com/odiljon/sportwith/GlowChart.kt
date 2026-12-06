package com.odiljon.sportwith

import android.graphics.BlurMaskFilter
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.util.Calendar
import kotlin.math.abs
import kotlin.math.roundToInt

// Тёмная карточка с «горящим» графиком тоннажа

private val monthsRu = listOf("ЯНВ", "ФЕВ", "МАР", "АПР", "МАЙ", "ИЮН", "ИЮЛ", "АВГ", "СЕН", "ОКТ", "НОЯ", "ДЕК")

fun fmtTon(kg: Double): String =
    if (kg >= 1000) String.format("%.1f т", kg / 1000) else "${kg.roundToInt()} кг"

@Composable
fun TonnageGlowCard(history: List<Workout>) {
    var byMonth by remember { mutableStateOf(false) }
    var selected by remember { mutableStateOf<Int?>(null) }
    val total = history.sumOf { it.tonnage }

    val (values, labels) = remember(history, byMonth) {
        if (byMonth) {
            val vals = mutableListOf<Double>()
            val labs = mutableListOf<String>()
            for (back in 11 downTo 0) {
                val c = Calendar.getInstance().apply { add(Calendar.MONTH, -back) }
                val m = c.get(Calendar.MONTH)
                val y = c.get(Calendar.YEAR)
                val sum = history.filter { w ->
                    val t = w.completedAt ?: return@filter false
                    val cc = Calendar.getInstance().apply { timeInMillis = t }
                    cc.get(Calendar.MONTH) == m && cc.get(Calendar.YEAR) == y
                }.sumOf { it.tonnage }
                vals.add(sum)
                labs.add(monthsRu[m])
            }
            vals.toList() to labs.toList()
        } else {
            val last = history.takeLast(12)
            last.map { it.tonnage } to last.map { russianDate(it.completedAt ?: 0L, "d.MM") }
        }
    }

    Column(
        Modifier
            .fillMaxWidth()
            .shadow(16.dp, RoundedCornerShape(30.dp), ambientColor = C.orange, spotColor = C.orange)
            .clip(RoundedCornerShape(30.dp))
            .background(Brush.verticalGradient(listOf(Color(0xFF17171A), Color(0xFF2A0F08))))
            .border(1.dp, Color.White.copy(alpha = 0.07f), RoundedCornerShape(30.dp))
    ) {
        Column(Modifier.padding(start = 20.dp, end = 20.dp, top = 20.dp)) {
            Text("ПОДНЯТО ЗА ВСЁ ВРЕМЯ", color = Color.White.copy(alpha = 0.85f), fontSize = 12.sp,
                fontWeight = FontWeight.SemiBold, letterSpacing = 1.5.sp)
            Row(verticalAlignment = Alignment.Bottom) {
                Text(if (total >= 1000) String.format("%.1f", total / 1000) else "${total.roundToInt()}",
                    color = Color.White, fontSize = 52.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                Text(if (total >= 1000) " т" else " кг", color = Color.White.copy(alpha = 0.55f), fontSize = 20.sp,
                    fontWeight = FontWeight.SemiBold, modifier = Modifier.padding(bottom = 10.dp))
            }
            Row(
                Modifier
                    .padding(top = 6.dp)
                    .clip(CircleShape)
                    .background(Color.White.copy(alpha = 0.08f))
                    .padding(3.dp)
            ) {
                ModeChip("Тренировки", !byMonth) { byMonth = false; selected = null }
                ModeChip("Месяцы", byMonth) { byMonth = true; selected = null }
            }
        }

        if (history.isEmpty()) {
            Box(Modifier.fillMaxWidth().height(260.dp).padding(top = 4.dp), contentAlignment = Alignment.Center) {
                GlowLineChart(listOf(3.0, 5.0, 4.0, 6.0, 5.5, 8.0, 7.0, 7.5, 6.0, 6.5, 6.2, 5.0), monthsRu, null, {},
                    Modifier.fillMaxSize().alpha(0.25f), format = { "пример" })
                Text("Заверши первую тренировку —\nи здесь загорится твой график", color = Color.White.copy(alpha = 0.85f),
                    fontSize = 15.sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
            }
        } else {
            GlowLineChart(values, labels, selected, { selected = it },
                Modifier
                    .fillMaxWidth()
                    .height(260.dp)
                    .padding(top = 4.dp))
        }

        Row(Modifier.padding(start = 16.dp, end = 16.dp, top = 14.dp, bottom = 18.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            DarkStat("Тренировок", "${history.size}", Modifier.weight(1f))
            DarkStat("Лучшая", fmtTon(history.maxOfOrNull { it.tonnage } ?: 0.0), Modifier.weight(1f))
            DarkStat("В среднем", fmtTon(if (history.isEmpty()) 0.0 else total / history.size), Modifier.weight(1f))
        }

    }
}

@Composable
private fun ModeChip(t: String, on: Boolean, onClick: () -> Unit) {
    Box(
        Modifier
            .height(28.dp)
            .clip(CircleShape)
            .background(if (on) C.orange else Color.Transparent)
            .clickable { onClick() }
            .padding(horizontal = 10.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(t, color = if (on) Color.Black else Color.White.copy(alpha = 0.7f), fontSize = 12.sp,
            fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun DarkStat(title: String, value: String, modifier: Modifier) {
    Column(
        modifier
            .clip(RoundedCornerShape(14.dp))
            .background(Color.White.copy(alpha = 0.06f))
            .padding(10.dp)
    ) {
        Text(title.uppercase(), color = Color.White.copy(alpha = 0.45f), fontSize = 10.sp,
            fontWeight = FontWeight.SemiBold, letterSpacing = 1.sp, maxLines = 1)
        Text(value, color = Color.White, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
    }
}

@Composable
private fun TickerStrip() {
    val year = Calendar.getInstance().get(Calendar.YEAR)
    Box(
        Modifier
            .fillMaxWidth()
            .height(40.dp)
            .clipToBounds()
            .background(Brush.horizontalGradient(listOf(Color(0xFFBF400D), Color(0xFFF28C59)))),
        contentAlignment = Alignment.CenterStart
    ) {
        Text(
            buildString { repeat(3) { append("SPORTWITH   ГОД В СПОРТЕ $year   ") } },
            color = Color.Black.copy(alpha = 0.85f), fontSize = 14.sp, fontWeight = FontWeight.Black,
            fontStyle = FontStyle.Italic, maxLines = 1, softWrap = false, overflow = TextOverflow.Clip,
            modifier = Modifier
                .wrapContentWidth(Alignment.Start, unbounded = true)
                .padding(start = 18.dp)
        )
    }
}

@Composable
fun GlowLineChart(
    values: List<Double>,
    labels: List<String>,
    selected: Int?,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
    format: (Double) -> String = ::fmtTon
) {
    val n = values.size
    var widthPx by remember { mutableStateOf(0f) }
    val padPx = with(LocalDensity.current) { 26.dp.toPx() }

    fun pick(x: Float) {
        if (n == 0 || widthPx <= 0f) return
        val step = if (n > 1) (widthPx - padPx * 2) / (n - 1) else 0f
        val i = (0 until n).minByOrNull { abs((if (n > 1) padPx + it * step else widthPx / 2) - x) } ?: 0
        onSelect(i)
    }

    Canvas(
        modifier
            .onSizeChanged { widthPx = it.width.toFloat() }
            .pointerInput(n) { detectTapGestures { pick(it.x) } }
            .pointerInput(n) { detectDragGestures(onDragStart = { pick(it.x) }) { change, _ -> pick(change.position.x) } }
    ) {
        if (n == 0) return@Canvas
        val w = size.width
        val labelH = 46.dp.toPx()
        val h = size.height - labelH
        val top = 46.dp.toPx()
        val pad = 26.dp.toPx()
        val maxV = (values.maxOrNull() ?: 1.0).coerceAtLeast(1.0)
        val step = if (n > 1) (w - pad * 2) / (n - 1) else 0f
        val xs = (0 until n).map { if (n > 1) pad + it * step else w / 2 }
        val ys = values.map { h - (it / maxV).toFloat() * (h - top) * 0.92f - 4f }
        val peak = values.indices.maxByOrNull { values[it] } ?: 0
        val sel = (selected ?: peak).coerceIn(0, n - 1)

        val line = Path().apply {
            moveTo(0f, h)
            for (i in 0 until n) lineTo(xs[i], ys[i])
            lineTo(w, h)
        }

        // сетка
        for (i in 0 until n) {
            drawLine(Color.White.copy(alpha = 0.07f), Offset(xs[i], ys[i]), Offset(xs[i], h), strokeWidth = 1.dp.toPx())
        }

        // заливка
        val fill = Path().apply {
            addPath(line)
            close()
        }
        drawPath(fill, Brush.verticalGradient(
            listOf(C.orange.copy(alpha = 0.55f), C.orange.copy(alpha = 0.18f), Color.Transparent),
            startY = top, endY = h))

        // свечение
        drawIntoCanvas { canvas ->
            val p = android.graphics.Paint().apply {
                isAntiAlias = true
                style = android.graphics.Paint.Style.STROKE
                strokeWidth = 10.dp.toPx()
                strokeJoin = android.graphics.Paint.Join.ROUND
                strokeCap = android.graphics.Paint.Cap.ROUND
                color = C.orange.copy(alpha = 0.9f).toArgb()
                maskFilter = BlurMaskFilter(9.dp.toPx(), BlurMaskFilter.Blur.NORMAL)
            }
            val ap = android.graphics.Path().apply {
                moveTo(0f, h)
                for (i in 0 until n) lineTo(xs[i], ys[i])
                lineTo(w, h)
            }
            canvas.nativeCanvas.drawPath(ap, p)
        }
        drawPath(line, C.orange, style = Stroke(width = 5.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))

        // выбранная точка
        val px = xs[sel]
        val py = ys[sel]
        drawLine(C.orange, Offset(px, py), Offset(px, h), strokeWidth = 1.5.dp.toPx())
        drawCircle(C.orange.copy(alpha = 0.22f), radius = 22.dp.toPx(), center = Offset(px, py))
        drawCircle(Color(0xFFFF4D00), radius = 8.dp.toPx(), center = Offset(px, py))

        drawIntoCanvas { canvas ->
            val nc = canvas.nativeCanvas
            val tp = android.graphics.Paint().apply {
                isAntiAlias = true
                color = android.graphics.Color.WHITE
                textSize = 20.sp.toPx()
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            val text = format(values[sel])
            val tw = tp.measureText(text)
            val gap = 28.dp.toPx()
            val tx = if (px + gap + tw > w - 8.dp.toPx()) px - gap - tw else px + gap
            nc.drawText(text, tx, py + tp.textSize * 0.35f, tp)

            // подписи снизу (вертикально)
            val lp = android.graphics.Paint().apply { isAntiAlias = true; textSize = 12.sp.toPx() }
            for (i in 0 until minOf(n, labels.size)) {
                lp.color = if (i == sel) android.graphics.Color.WHITE else Color.White.copy(alpha = 0.55f).toArgb()
                lp.typeface = Typeface.create(Typeface.DEFAULT, if (i == sel) Typeface.BOLD else Typeface.NORMAL)
                nc.save()
                nc.translate(xs[i], h + 8.dp.toPx())
                nc.rotate(90f)
                nc.drawText(labels[i], 0f, lp.textSize * 0.35f, lp)
                nc.restore()
            }
        }
    }
}
