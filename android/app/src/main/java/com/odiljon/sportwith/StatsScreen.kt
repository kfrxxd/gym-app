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

@Composable
fun StatsScreen(store: Store) {
    val stats = store.liftStats
    val keyLifts = stats.filter { it.target != null }
    val others = stats.filter { it.target == null }
    val withData = stats.filter { it.entries.isNotEmpty() }
    var chartKey by remember { mutableStateOf<String?>(null) }
    var editing by remember { mutableStateOf<LiftStat?>(null) }
    var showBody by remember { mutableStateOf(false) }
    var chartMenu by remember { mutableStateOf(false) }
    val chartStat = withData.firstOrNull { it.key == chartKey }
        ?: keyLifts.firstOrNull { it.entries.isNotEmpty() } ?: withData.firstOrNull()
    val completed = store.workouts.filter { it.completedAt != null }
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

        // Вес тела
        Row(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(28.dp))
                .clickable { showBody = true }
                .darkCard(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(Modifier.weight(1f)) {
                TechLabel("Вес тела", color = Color.White.copy(alpha = 0.5f))
                Text(profile.weight?.let { "${fmtKg(it)} кг" } ?: "Указать",
                    color = if (profile.weight == null) C.orange else Color.White,
                    fontSize = 30.sp, fontWeight = FontWeight.SemiBold)
            }
            Column(horizontalAlignment = Alignment.End) {
                TechLabel("Рост", color = Color.White.copy(alpha = 0.5f))
                Text(profile.height?.let { "${it.toInt()} см" } ?: "—", color = Color.White.copy(alpha = 0.8f),
                    fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
            }
            Spacer(Modifier.width(10.dp))
            Text("✎", color = C.orange, fontSize = 18.sp)
        }

        // Цели
        TechLabel("Цели · максимум на 1 раз")
        if (keyLifts.isEmpty()) {
            Column(Modifier.fillMaxWidth().lightCard(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("Задай цель для главных упражнений", color = C.ink, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                Text("Например: жим лёжа — 120 кг на раз. Старт возьмётся из первой тренировки. Нажми на упражнение в списке ниже.",
                    color = C.muted, fontSize = 13.sp)
            }
        }
        keyLifts.forEach { s -> GoalCard(s, profile.weight) { editing = s } }

        // График
        Column(Modifier.fillMaxWidth().darkCard(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.weight(1f)) { TechLabel("Максимум на 1 раз, кг", color = Color.White.copy(alpha = 0.5f)) }
                if (withData.size > 1) {
                    Box {
                        Text("${chartStat?.name ?: ""} ▾", color = C.orange, fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold, maxLines = 1,
                            modifier = Modifier.clickable { chartMenu = true })
                        DropdownMenu(expanded = chartMenu, onDismissRequest = { chartMenu = false }) {
                            withData.forEach { s ->
                                DropdownMenuItem(text = { Text(s.name) }, onClick = { chartKey = s.key; chartMenu = false })
                            }
                        }
                    }
                }
            }
            if (chartStat != null) {
                if (withData.size <= 1) {
                    Text(chartStat.name, color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                }
                MaxChart(chartStat)
                chartStat.entries.lastOrNull()?.let { last ->
                    Text("Последний лучший подход: ${fmtKg(last.weight)} кг × ${last.reps} ≈ ${Math.round(last.max1)} кг на раз",
                        color = Color.White.copy(alpha = 0.6f), fontSize = 12.sp)
                }
            } else {
                Text("Заверши тренировку — здесь появится график максимума. Например, 60 кг × 5 ≈ 70 кг на раз.",
                    color = Color.White.copy(alpha = 0.6f), fontSize = 13.sp)
            }
        }

        // Все упражнения
        TechLabel("Все упражнения")
        if (others.isEmpty()) Text("Все упражнения уже с целями.", color = C.muted, fontSize = 13.sp)
        others.forEach { s ->
            Row(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(Color.White)
                    .clickable { editing = s }
                    .padding(14.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(Modifier.weight(1f)) {
                    Text(s.name, color = C.ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                    Text(s.current?.let { "Макс. ≈ ${Math.round(it)} кг на раз" } ?: "Пока нет данных",
                        color = C.muted, fontSize = 12.sp)
                }
                Text("+ цель", color = C.orange, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
            }
        }

        // История
        Column(Modifier.fillMaxWidth().lightCard(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            TechLabel("История · ${store.planName}")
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

    editing?.let { s -> GoalEditorDialog(store, s, onDismiss = { editing = null }) }
    if (showBody) BodyEditorDialog(store, onDismiss = { showBody = false })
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
