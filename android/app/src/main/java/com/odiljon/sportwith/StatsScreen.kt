package com.odiljon.sportwith

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import java.util.Locale

private val palette = listOf(
    Color(0xFFFF6B00), Color.White, Color(0xFFFFC75A), Color(0xFF8CC7FF), Color(0xFF99E699), Color(0xFFF2809A)
)

private fun colorAt(i: Int) = palette[i % palette.size]

@Composable
fun StatsScreen(store: Store) {
    val stats = store.liftStats
    val keyLifts = stats.filter { it.target != null }
    val keyWithData = keyLifts.filter { it.entries.isNotEmpty() }
    val history = store.completedHistory
    var editing by remember { mutableStateOf<LiftStat?>(null) }
    var showBody by remember { mutableStateOf(false) }
    var showAll by remember { mutableStateOf(false) }
    val profile = store.progress.profile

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

        // Вес и рост — одна строка
        Row(
            Modifier
                .fillMaxWidth()
                .height(52.dp)
                .clip(CircleShape)
                .background(Color.White)
                .clickable { showBody = true }
                .padding(horizontal = 16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("🏋️", fontSize = 18.sp)
            Spacer(Modifier.width(10.dp))
            Text(profile.weight?.let { "${fmtKg(it)} кг" } ?: "Указать вес",
                color = if (profile.weight == null) C.orange else C.ink, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
            profile.height?.let {
                Text("  · ${it.toInt()} см", color = C.muted, fontSize = 15.sp)
            }
            Spacer(Modifier.weight(1f))
            Text("✎", color = C.muted, fontSize = 16.sp)
        }

        // Акцентные упражнения
        Column(Modifier.fillMaxWidth().darkCard(), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            TechLabel("Акцентные упражнения · макс. на 1 раз", color = Color.White.copy(alpha = 0.5f))
            if (keyLifts.isEmpty()) {
                Text("Выбери главные упражнения и поставь им цель — здесь появится их общий график.",
                    color = Color.White.copy(alpha = 0.65f), fontSize = 13.sp)
                PrimaryButton("Выбрать упражнения") { showAll = true }
            } else {
                if (keyWithData.isEmpty()) {
                    Text("График появится после первой завершённой тренировки с этими упражнениями.",
                        color = Color.White.copy(alpha = 0.65f), fontSize = 13.sp)
                } else {
                    MultiLineChart(keyWithData)
                }
                keyLifts.forEachIndexed { i, s ->
                    val idx = keyWithData.indexOfFirst { it.key == s.key }.let { if (it >= 0) it else i }
                    KeyRow(s, colorAt(idx)) { editing = s }
                }
            }
        }

        // Общий прогресс
        Column(Modifier.fillMaxWidth().lightCard(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            TechLabel("Общий прогресс · тоннаж за тренировку")
            if (history.isEmpty()) {
                Text("Заверши первую тренировку — здесь появится график.", color = C.muted, fontSize = 13.sp)
            } else {
                TonnageBars(history)
            }
            val grows = stats.mapNotNull { s ->
                val first = s.entries.firstOrNull()?.max1 ?: return@mapNotNull null
                val best = s.current ?: return@mapNotNull null
                if (s.entries.size < 2 || first <= 0) null else (best - first) / first
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                MiniStat("Тренировок", "${history.size}", Modifier.weight(1f))
                MiniStat("Тоннаж", "${(history.sumOf { it.tonnage } / 1000).toInt()} т", Modifier.weight(1f))
                MiniStat("Рост макс.", if (grows.isEmpty()) "—" else "+${Math.round(grows.average() * 100)}%", Modifier.weight(1f))
            }
        }

        // Все упражнения — спрятаны
        Row(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(18.dp))
                .background(Color.White)
                .clickable { showAll = !showAll }
                .padding(16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("Все упражнения", color = C.ink, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.width(8.dp))
            Text("${stats.size}", color = C.muted, fontSize = 13.sp, fontFamily = FontFamily.Monospace)
            Spacer(Modifier.weight(1f))
            Text(if (showAll) "▲" else "▼", color = C.ink, fontSize = 14.sp)
        }
        if (showAll) {
            stats.forEach { s ->
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(Color.White)
                        .clickable { editing = s }
                        .padding(12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(Modifier.weight(1f)) {
                        Text(s.name, color = C.ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                        Text(s.current?.let { "≈ ${Math.round(it)} кг на раз" } ?: "нет данных",
                            color = C.muted, fontSize = 12.sp)
                    }
                    if (s.entries.size >= 2) {
                        Sparkline(s, Modifier.width(70.dp).height(28.dp))
                        Spacer(Modifier.width(8.dp))
                    }
                    val t = s.target
                    Box(
                        Modifier
                            .clip(CircleShape)
                            .background(if (t == null) C.orange.copy(alpha = 0.12f) else C.ink)
                            .padding(horizontal = 10.dp, vertical = 6.dp)
                    ) {
                        Text(if (t == null) "+ цель" else "цель ${Math.round(t)}",
                            color = if (t == null) C.orange else Color.White, fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
        Spacer(Modifier.height(100.dp))
    }

    editing?.let { s -> GoalEditorDialog(store, s, onDismiss = { editing = null }) }
    if (showBody) BodyEditorDialog(store, onDismiss = { showBody = false })
}

@Composable
private fun KeyRow(s: LiftStat, color: Color, onClick: () -> Unit) {
    Column(
        Modifier
            .fillMaxWidth()
            .clickable { onClick() },
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                Modifier
                    .size(9.dp)
                    .clip(CircleShape)
                    .background(color)
            )
            Spacer(Modifier.width(8.dp))
            Text(s.name, color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1,
                modifier = Modifier.weight(1f))
            Text("${s.current?.let { Math.round(it).toString() } ?: "—"} / ${s.target?.let { Math.round(it).toString() } ?: "—"} кг",
                color = Color.White.copy(alpha = 0.75f), fontSize = 13.sp, fontFamily = FontFamily.Monospace)
            s.ratio?.let {
                Text("${Math.round(it * 100)}%", color = C.orange, fontSize = 13.sp, fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Monospace, modifier = Modifier.padding(start = 8.dp))
            }
        }
        Box(
            Modifier
                .fillMaxWidth()
                .height(5.dp)
                .clip(CircleShape)
                .background(Color.White.copy(alpha = 0.1f))
        ) {
            Box(
                Modifier
                    .fillMaxWidth((s.ratio ?: 0.0).toFloat().coerceAtLeast(0.02f))
                    .fillMaxHeight()
                    .clip(CircleShape)
                    .background(color)
            )
        }
    }
}

@Composable
private fun MiniStat(title: String, value: String, modifier: Modifier) {
    Column(
        modifier
            .clip(RoundedCornerShape(14.dp))
            .background(Color.Black.copy(alpha = 0.035f))
            .padding(10.dp)
    ) {
        TechLabel(title)
        Text(value, color = C.ink, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
    }
}

/** Несколько линий на одной оси времени */
@Composable
private fun MultiLineChart(series: List<LiftStat>) {
    val all = series.flatMap { it.entries }
    val minT = all.minOf { it.date }
    val maxT = all.maxOf { it.date }
    val minV = all.minOf { it.max1 } - 5
    val maxV = all.maxOf { it.max1 } + 5
    Column {
        Text("${maxV.toInt()}", color = Color.White.copy(alpha = 0.5f), fontSize = 10.sp)
        Canvas(
            Modifier
                .fillMaxWidth()
                .height(200.dp)
        ) {
            fun xAt(t: Long): Float =
                if (maxT == minT) size.width / 2 else ((t - minT).toFloat() / (maxT - minT)) * (size.width - 20f) + 10f
            fun yAt(v: Double): Float = (size.height - ((v - minV) / (maxV - minV)) * size.height).toFloat()
            for (g in 0..3) {
                val y = size.height * g / 3f
                drawLine(Color.White.copy(alpha = 0.08f), Offset(0f, y), Offset(size.width, y), 1f)
            }
            series.forEachIndexed { i, s ->
                val c = colorAt(i)
                val path = Path()
                s.entries.forEachIndexed { k, e ->
                    val x = xAt(e.date)
                    val y = yAt(e.max1)
                    if (k == 0) path.moveTo(x, y) else path.lineTo(x, y)
                }
                drawPath(path, c, style = Stroke(width = 3.dp.toPx(), cap = StrokeCap.Round))
                s.entries.forEach { e -> drawCircle(c, radius = 4.dp.toPx(), center = Offset(xAt(e.date), yAt(e.max1))) }
            }
        }
        Text("${minV.toInt()}", color = Color.White.copy(alpha = 0.5f), fontSize = 10.sp)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(russianDate(minT, "d MMM"), color = Color.White.copy(alpha = 0.6f), fontSize = 10.sp)
            if (maxT != minT) Text(russianDate(maxT, "d MMM"), color = Color.White.copy(alpha = 0.6f), fontSize = 10.sp)
        }
    }
}

/** Столбики тоннажа по тренировкам */
@Composable
private fun TonnageBars(history: List<Workout>) {
    val maxV = history.maxOf { it.tonnage }.coerceAtLeast(1.0)
    Column {
        Canvas(
            Modifier
                .fillMaxWidth()
                .height(140.dp)
        ) {
            val n = history.size
            val gap = 6.dp.toPx()
            val w = ((size.width - gap * (n - 1)) / n).coerceAtMost(40.dp.toPx())
            history.forEachIndexed { i, wk ->
                val h = (wk.tonnage / maxV).toFloat() * size.height
                drawRoundRect(
                    brush = C.grad,
                    topLeft = Offset(i * (w + gap), size.height - h),
                    size = androidx.compose.ui.geometry.Size(w, h.coerceAtLeast(2f)),
                    cornerRadius = androidx.compose.ui.geometry.CornerRadius(5.dp.toPx())
                )
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            history.firstOrNull()?.completedAt?.let { Text(russianDate(it, "d MMM"), color = C.muted, fontSize = 10.sp) }
            if (history.size > 1) history.last().completedAt?.let { Text(russianDate(it, "d MMM"), color = C.muted, fontSize = 10.sp) }
        }
    }
}

/** Мини-график максимума */
@Composable
private fun Sparkline(s: LiftStat, modifier: Modifier) {
    val vals = s.entries.map { it.max1 }
    val minV = vals.min()
    val maxV = vals.max()
    Canvas(modifier) {
        val n = vals.size
        val path = Path()
        vals.forEachIndexed { i, v ->
            val x = if (n <= 1) size.width / 2 else i * size.width / (n - 1)
            val y = if (maxV == minV) size.height / 2 else (size.height - ((v - minV) / (maxV - minV)) * size.height).toFloat()
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        drawPath(path, C.orange, style = Stroke(width = 2.dp.toPx(), cap = StrokeCap.Round))
    }
}

@Composable
private fun GoalCard(s: LiftStat, bodyWeight: Double?, onClick: () -> Unit) {
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(26.dp))
            .clickable { onClick() }
            .lightCard(),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(s.name, color = C.ink, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, maxLines = 1,
                modifier = Modifier.weight(1f))
            s.ratio?.let {
                Text("${Math.round(it * 100)}%", color = C.orange, fontSize = 15.sp, fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Monospace)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            NumberBox("Старт", s.start, false, Modifier.weight(1f))
            NumberBox("Сейчас", s.current, true, Modifier.weight(1f))
            NumberBox("Цель", s.target, false, Modifier.weight(1f))
        }
        Box(
            Modifier
                .fillMaxWidth()
                .height(8.dp)
                .clip(CircleShape)
                .background(Color.Black.copy(alpha = 0.07f))
        ) {
            Box(
                Modifier
                    .fillMaxWidth((s.ratio ?: 0.0).toFloat().coerceAtLeast(0.02f))
                    .fillMaxHeight()
                    .clip(CircleShape)
                    .background(C.grad)
            )
        }
        Row {
            val t = s.target
            val c = s.current
            Text(
                when {
                    c == null -> "Старт появится после первой тренировки с этим упражнением"
                    t != null && c >= t -> "Цель достигнута 🔥"
                    t != null -> "Осталось ${fmtKg(t - c)} кг"
                    else -> ""
                },
                color = C.muted, fontSize = 12.sp, modifier = Modifier.weight(1f)
            )
            if (bodyWeight != null && bodyWeight > 0 && c != null) {
                Text("×" + String.format(Locale.US, "%.2f", c / bodyWeight).replace('.', ',') + " веса тела",
                    color = C.muted, fontSize = 12.sp)
            }
        }
    }
}

@Composable
private fun NumberBox(title: String, v: Double?, accent: Boolean, modifier: Modifier) {
    Column(
        modifier
            .clip(RoundedCornerShape(14.dp))
            .background(Color.Black.copy(alpha = 0.035f))
            .padding(10.dp)
    ) {
        TechLabel(title)
        Row(verticalAlignment = Alignment.Bottom) {
            Text(v?.let { "${Math.round(it)}" } ?: "—", color = if (accent) C.orange else C.ink,
                fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
            if (v != null) Text(" кг", color = C.muted, fontSize = 12.sp, modifier = Modifier.padding(bottom = 3.dp))
        }
    }
}

@Composable
private fun MaxChart(s: LiftStat) {
    val values = s.entries.map { it.max1 } + listOfNotNull(s.target)
    val minV = (values.minOrNull() ?: 0.0) - 5
    val maxV = (values.maxOrNull() ?: 100.0) + 5
    Column {
        Text("${maxV.toInt()}", color = Color.White.copy(alpha = 0.5f), fontSize = 10.sp)
        Canvas(
            Modifier
                .fillMaxWidth()
                .height(190.dp)
        ) {
            val n = s.entries.size
            fun xAt(i: Int): Float = if (n <= 1) size.width / 2 else i * (size.width - 20f) / (n - 1) + 10f
            fun yAt(v: Double): Float = (size.height - ((v - minV) / (maxV - minV)) * size.height).toFloat()
            for (g in 0..3) {
                val y = size.height * g / 3f
                drawLine(Color.White.copy(alpha = 0.08f), Offset(0f, y), Offset(size.width, y), 1f)
            }
            s.target?.let { t ->
                val y = yAt(t)
                drawLine(
                    Color.White.copy(alpha = 0.5f), Offset(0f, y), Offset(size.width, y), 2f,
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(12f, 10f))
                )
            }
            val path = Path()
            s.entries.forEachIndexed { i, e ->
                val o = Offset(xAt(i), yAt(e.max1))
                if (i == 0) path.moveTo(o.x, o.y) else path.lineTo(o.x, o.y)
            }
            drawPath(path, C.orange, style = Stroke(width = 3.dp.toPx(), cap = StrokeCap.Round))
            s.entries.forEachIndexed { i, e ->
                drawCircle(C.orange, radius = 5.dp.toPx(), center = Offset(xAt(i), yAt(e.max1)))
            }
        }
        Text("${minV.toInt()}", color = Color.White.copy(alpha = 0.5f), fontSize = 10.sp)
        if (s.entries.isNotEmpty()) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(russianDate(s.entries.first().date, "d MMM"), color = Color.White.copy(alpha = 0.6f), fontSize = 10.sp)
                if (s.entries.size > 1) {
                    Text(russianDate(s.entries.last().date, "d MMM"), color = Color.White.copy(alpha = 0.6f), fontSize = 10.sp)
                }
            }
        }
        s.target?.let {
            Text("пунктир — цель ${fmtKg(it)} кг", color = Color.White.copy(alpha = 0.5f), fontSize = 10.sp)
        }
    }
}

@Composable
private fun NumberField(label: String, value: String, placeholder: String, onChange: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        TechLabel(label)
        OutlinedTextField(
            value = value,
            onValueChange = onChange,
            placeholder = { Text(placeholder) },
            singleLine = true,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
            modifier = Modifier.fillMaxWidth()
        )
    }
}

@Composable
private fun GoalEditorDialog(store: Store, s: LiftStat, onDismiss: () -> Unit) {
    var target by remember { mutableStateOf(s.goal?.target?.let { fmtKg(it) } ?: "") }
    var start by remember { mutableStateOf(s.goal?.start?.let { fmtKg(it) } ?: "") }
    Dialog(onDismissRequest = onDismiss) {
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(28.dp))
                .background(C.bg)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            TechLabel("Цель · максимум на 1 раз", color = C.orange)
            Text(s.name, color = C.ink, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
            Text(s.current?.let { "Сейчас ≈ ${Math.round(it)} кг на раз" }
                ?: "Пока нет данных — старт возьмётся из первой тренировки", color = C.muted, fontSize = 13.sp)
            NumberField("Желанный вес на 1 раз, кг", target, "например 70") { target = it }
            NumberField("Старт, кг (необязательно)", start,
                s.autoStart?.let { "авто: ${Math.round(it)}" } ?: "из первой тренировки") { start = it }
            PrimaryButton("Сохранить", dark = true) {
                store.setGoal(s.name, parseNumber(target), parseNumber(start))
                onDismiss()
            }
            if (s.goal != null) {
                TextButton(onClick = { store.setGoal(s.name, null, null); onDismiss() },
                    modifier = Modifier.align(Alignment.CenterHorizontally)) {
                    Text("Убрать цель", color = Color(0xFFD32F2F))
                }
            }
        }
    }
}

@Composable
private fun BodyEditorDialog(store: Store, onDismiss: () -> Unit) {
    val p = store.progress.profile
    var weight by remember { mutableStateOf(p.weight?.let { fmtKg(it) } ?: "") }
    var height by remember { mutableStateOf(p.height?.let { fmtKg(it) } ?: "") }
    Dialog(onDismissRequest = onDismiss) {
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(28.dp))
                .background(C.bg)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            TechLabel("Профиль", color = C.orange)
            NumberField("Вес тела, кг", weight, "например 54") { weight = it }
            NumberField("Рост, см (необязательно)", height, "например 175") { height = it }
            PrimaryButton("Сохранить", dark = true) {
                store.setBody(parseNumber(weight), parseNumber(height))
                onDismiss()
            }
        }
    }
}
