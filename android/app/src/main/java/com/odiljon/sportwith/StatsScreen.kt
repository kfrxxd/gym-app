package com.odiljon.sportwith

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private data class LiftPoint(val label: String, val bench: Double?, val squat: Double?)

private fun liftName(name: String): String? {
    val n = name.lowercase()
    if (n.contains("присед")) return "squat"
    if (n.contains("жим лёжа") || n.contains("жим лежа")) return "bench"
    return null
}

@Composable
fun StatsScreen(store: Store) {
    val benchStart = 60.0 * (1.0 + 4.0 / 30.0)
    val squatStart = 72.5 * (1.0 + 4.0 / 30.0)

    val points = mutableListOf(LiftPoint("Старт", benchStart, squatStart))
    for (w in store.workouts) {
        if (w.completedAt == null) continue
        var b: Double? = null
        var s: Double? = null
        for (e in w.exercises) {
            if (e.kind != Kind.MAIN) continue
            val v = e.bestE1RM ?: continue
            when (liftName(e.name)) {
                "bench" -> b = maxOf(b ?: 0.0, v)
                "squat" -> s = maxOf(s ?: 0.0, v)
            }
        }
        if (b != null || s != null) points.add(LiftPoint("#${w.number}", b, s))
    }
    val bestBench = points.mapNotNull { it.bench }.maxOrNull() ?: 0.0
    val bestSquat = points.mapNotNull { it.squat }.maxOrNull() ?: 0.0
    val completed = store.workouts.filter { it.completedAt != null }

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Spacer(Modifier.height(10.dp))
        BrandLabel()
        BigTitle("Прогресс", size = 38)

        // График
        Column(
            Modifier
                .fillMaxWidth()
                .darkCard(),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            TechLabel("Расчётный максимум, кг", color = Color.White.copy(alpha = 0.5f))
            LiftChart(points)
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                ChartLegend(C.orange, "Жим")
                ChartLegend(Color.White, "Присед")
            }
            Text("По формуле Эпли из выполненных подходов. Единички делать не нужно.",
                color = Color.White.copy(alpha = 0.5f), fontSize = 12.sp)
        }

        // Рекорды
        Column(
            Modifier
                .fillMaxWidth()
                .lightCard(),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            TechLabel("Возврат к прошлым рекордам")
            RecordRow("Жим лёжа", bestBench, 120.0)
            RecordRow("Присед", bestSquat, 145.0)
            RecordRow("Становая тяга", 0.0, 150.0)
        }

        // История
        Column(
            Modifier
                .fillMaxWidth()
                .lightCard(),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            TechLabel("История")
            if (completed.isEmpty()) {
                Text("Пока нет завершённых тренировок", color = C.muted)
            } else {
                completed.forEach { w ->
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(two(w.number), color = C.orange, fontSize = 15.sp, fontWeight = FontWeight.Bold,
                            fontFamily = FontFamily.Monospace)
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text(w.title, color = C.ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                            w.completedAt?.let { Text(russianDate(it), color = C.muted, fontSize = 12.sp) }
                        }
                        Text("${w.tonnage.toInt()} кг", color = C.ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
        Spacer(Modifier.height(100.dp))
    }
}

@Composable
private fun LiftChart(points: List<LiftPoint>) {
    val values = points.flatMap { listOfNotNull(it.bench, it.squat) }
    val minV = (values.minOrNull() ?: 0.0) - 5
    val maxV = (values.maxOrNull() ?: 100.0) + 5
    Column {
        Row {
            Text("${maxV.toInt()}", color = Color.White.copy(alpha = 0.5f), fontSize = 10.sp)
        }
        Canvas(
            Modifier
                .fillMaxWidth()
                .height(200.dp)
        ) {
            val n = points.size
            fun xAt(i: Int): Float = if (n <= 1) size.width / 2 else i * (size.width - 20f) / (n - 1) + 10f
            fun yAt(v: Double): Float = (size.height - ((v - minV) / (maxV - minV)) * size.height).toFloat()

            for (g in 0..3) {
                val y = size.height * g / 3f
                drawLine(Color.White.copy(alpha = 0.08f), Offset(0f, y), Offset(size.width, y), 1f)
            }

            fun series(sel: (LiftPoint) -> Double?, color: Color) {
                val path = Path()
                var started = false
                points.forEachIndexed { i, p ->
                    val v = sel(p) ?: return@forEachIndexed
                    val o = Offset(xAt(i), yAt(v))
                    if (!started) {
                        path.moveTo(o.x, o.y); started = true
                    } else path.lineTo(o.x, o.y)
                }
                drawPath(path, color, style = Stroke(width = 3.dp.toPx(), cap = StrokeCap.Round))
                points.forEachIndexed { i, p ->
                    val v = sel(p) ?: return@forEachIndexed
                    drawCircle(color, radius = 5.dp.toPx(), center = Offset(xAt(i), yAt(v)))
                }
            }
            series({ it.squat }, Color.White)
            series({ it.bench }, C.orange)
        }
        Row {
            Text("${minV.toInt()}", color = Color.White.copy(alpha = 0.5f), fontSize = 10.sp)
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            points.forEach {
                Text(it.label, color = Color.White.copy(alpha = 0.6f), fontSize = 10.sp,
                    fontFamily = FontFamily.Monospace)
            }
        }
    }
}

@Composable
private fun ChartLegend(c: Color, t: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            Modifier
                .size(10.dp)
                .clip(CircleShape)
                .background(c)
        )
        Spacer(Modifier.width(6.dp))
        Text(t, color = Color.White.copy(alpha = 0.7f), fontSize = 12.sp)
    }
}

@Composable
private fun RecordRow(name: String, current: Double, record: Double) {
    val ratio = if (record > 0) (current / record).coerceIn(0.0, 1.0).toFloat() else 0f
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row {
            Text(name, color = C.ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
            Text(
                if (current > 0) "${current.toInt()} / ${record.toInt()} кг" else "— / ${record.toInt()} кг",
                color = C.muted, fontSize = 14.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace
            )
        }
        Box(
            Modifier
                .fillMaxWidth()
                .height(6.dp)
                .clip(CircleShape)
                .background(Color.Black.copy(alpha = 0.07f))
        ) {
            Box(
                Modifier
                    .fillMaxWidth(ratio.coerceAtLeast(0.02f))
                    .fillMaxHeight()
                    .clip(CircleShape)
                    .background(C.grad)
            )
        }
        Text(if (current > 0) "${(ratio * 100).toInt()}% от рекорда" else "Нет в этом блоке",
            color = C.muted, fontSize = 12.sp)
    }
}

@Suppress("unused")
private val unusedShape = RoundedCornerShape(1.dp)
