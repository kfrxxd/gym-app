package com.odiljon.sportwith

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.ceil
import kotlin.math.roundToInt

@Composable
fun HomeScreen(store: Store, onOpen: (String) -> Unit) {
    var showReset by remember { mutableStateOf(false) }
    var showPlan by remember { mutableStateOf(false) }
    val ctx = LocalContext.current

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Spacer(Modifier.height(10.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            BrandLabel()
            Spacer(Modifier.weight(1f))
            Row(
                Modifier
                    .height(34.dp)
                    .clip(CircleShape)
                    .background(C.ink)
                    .clickable { showPlan = true }
                    .padding(horizontal = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Filled.Menu, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(6.dp))
                Text("Мой план", color = Color.White, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
            }
        }
        Text(store.planName, color = C.muted, fontSize = 13.sp, maxLines = 1)
        Row(verticalAlignment = Alignment.Top) {
            BigTitle(russianDayTitle(), size = 38)
            Spacer(Modifier.width(6.dp))
            Text("${store.doneCount}/${store.workouts.size}", color = C.muted, fontSize = 15.sp,
                modifier = Modifier.padding(top = 6.dp))
        }

        val next = store.nextWorkout
        if (next != null) {
            HeroCard(next) { onOpen(next.id) }
        } else if (store.workouts.isEmpty()) {
            Column(Modifier.fillMaxWidth().darkCard(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("📝", fontSize = 30.sp)
                BigTitle("План пуст", color = Color.White, size = 30)
                Text("Добавь тренировки или загрузи готовый план в разделе «Мой план».",
                    color = Color.White.copy(alpha = 0.55f))
                PrimaryButton("Открыть «Мой план»") { showPlan = true }
            }
        } else {
            Column(Modifier.fillMaxWidth().darkCard()) {
                Text("🏆", fontSize = 30.sp)
                BigTitle("Блок пройден", color = Color.White, size = 30)
                Text("Загляни во вкладку «Прогресс».", color = Color.White.copy(alpha = 0.55f))
            }
        }

        BlocksCard(store)

        if (store.planNotes.isNotEmpty()) NotesCard(store.planNotes)

        BigTitle("Программа", size = 28)

        store.workouts.forEach { w ->
            WorkoutRow(w, isNext = w.id == next?.id) { onOpen(w.id) }
        }

        // Кнопка «Написать»
        Row(
            Modifier
                .fillMaxWidth()
                .lightCard()
                .clickable { openUrl(ctx, TELEGRAM_URL) },
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                Modifier
                    .size(50.dp)
                    .clip(CircleShape)
                    .background(C.grad),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Filled.Send, contentDescription = null, tint = Color.Black)
            }
            Spacer(Modifier.width(14.dp))
            Column(Modifier.weight(1f)) {
                Text("Написать", color = C.ink, fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
                Text("Telegram · $TELEGRAM", color = C.muted, fontSize = 13.sp)
            }
            Icon(Icons.Filled.KeyboardArrowRight, contentDescription = null, tint = C.ink)
        }

        TextButton(onClick = { showReset = true }, modifier = Modifier.align(Alignment.CenterHorizontally)) {
            Text("Сбросить программу", color = Color(0xFFD32F2F), fontSize = 13.sp)
        }
        Spacer(Modifier.height(100.dp))
    }

    if (showPlan) {
        PlanDialog(store, onDismiss = { showPlan = false })
    }

    if (showReset) {
        AlertDialog(
            onDismissRequest = { showReset = false },
            title = { Text("Сбросить программу?") },
            text = { Text("Все отметки и веса во всех тренировках вернутся к началу.") },
            confirmButton = {
                TextButton(onClick = { store.resetProgram(); showReset = false }) {
                    Text("Сбросить", color = Color(0xFFD32F2F))
                }
            },
            dismissButton = {
                TextButton(onClick = { showReset = false }) { Text("Отмена", color = C.ink) }
            }
        )
    }
}

@Composable
fun HeroCard(w: Workout, onClick: () -> Unit) {
    val filled = if (w.totalSets == 0) 0 else (12.0 * w.doneSets / w.totalSets).roundToInt()
    Box(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 240.dp)
            .shadow(14.dp, RoundedCornerShape(32.dp))
            .clip(RoundedCornerShape(32.dp))
            .background(C.ink)
            .clickable { onClick() }
    ) {
        Column(
            Modifier
                .fillMaxWidth()
                .padding(22.dp)
        ) {
            Row(verticalAlignment = Alignment.Top) {
                Text("ТРЕНИРОВКА ${two(w.number)}", color = C.orange, fontSize = 11.sp,
                    fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace, letterSpacing = 2.sp)
                Spacer(Modifier.weight(1f))
                Box(
                    Modifier
                        .size(44.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(C.bg),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Filled.ArrowForward, contentDescription = null, tint = C.ink)
                }
            }
            Spacer(Modifier.height(8.dp))
            BigTitle(w.title, color = Color.White, size = 36)
            Spacer(Modifier.height(6.dp))
            Text("${w.subtitle} / ${w.exercises.size} упр.", color = Color.White.copy(alpha = 0.55f), fontSize = 14.sp)
            Spacer(Modifier.height(90.dp))
        }
        Box(
            Modifier
                .align(Alignment.BottomEnd)
                .padding(end = 18.dp)
                .offset(y = 8.dp)
        ) {
            BlockColumns(listOf(1, 3, 2, 4, 2), filled)
        }
    }
}

@Composable
fun BlocksCard(store: Store) {
    val totalDone = store.workouts.sumOf { it.doneSets }
    Column(
        Modifier
            .fillMaxWidth()
            .lightCard(),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Row(verticalAlignment = Alignment.Bottom) {
            Text("$totalDone", color = C.ink, fontSize = 44.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-1.5).sp)
            Spacer(Modifier.width(8.dp))
            Text("подходов", color = C.muted, fontSize = 30.sp, letterSpacing = (-1).sp,
                modifier = Modifier.padding(bottom = 4.dp))
        }
        Text(
            if (totalDone == 0) "Начни первую тренировку блока" else "Закрыто в этом блоке. Так держать!",
            color = C.muted, fontSize = 13.sp
        )
        Row(
            Modifier
                .fillMaxWidth()
                .height(180.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.Bottom
        ) {
            store.workouts.forEach { w ->
                val n = maxOf(1, ceil(w.doneSets / 4.0).toInt()).coerceAtMost(7)
                val color = when {
                    w.doneSets == 0 -> Color.Black.copy(alpha = 0.06f)
                    w.legDay -> C.orange
                    else -> C.ink
                }
                Column(
                    Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    repeat(n) {
                        Box(
                            Modifier
                                .fillMaxWidth()
                                .height(18.dp)
                                .clip(RoundedCornerShape(6.dp))
                                .background(color)
                        )
                    }
                    Text(two(w.number), color = C.muted, fontSize = 10.sp, fontFamily = FontFamily.Monospace)
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Legend(C.orange, "Ноги + жим")
            Legend(C.ink, "Верх")
        }
    }
}

@Composable
private fun Legend(c: Color, t: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            Modifier
                .size(10.dp)
                .clip(RoundedCornerShape(3.dp))
                .background(c)
        )
        Spacer(Modifier.width(6.dp))
        Text(t, color = C.muted, fontSize = 12.sp)
    }
}

@Composable
fun WorkoutRow(w: Workout, isNext: Boolean, onClick: () -> Unit) {
    val done = w.completedAt != null
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(26.dp))
            .clickable { onClick() }
            .darkCard(26.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(two(w.number), color = if (isNext) C.orange else Color.White.copy(alpha = 0.4f),
                    fontSize = 12.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace)
                if (isNext) {
                    Spacer(Modifier.width(8.dp))
                    Box(
                        Modifier
                            .clip(CircleShape)
                            .background(C.grad)
                            .padding(horizontal = 7.dp, vertical = 2.dp)
                    ) {
                        Text("ДАЛЕЕ", color = Color.Black, fontSize = 10.sp, fontWeight = FontWeight.Bold,
                            fontFamily = FontFamily.Monospace)
                    }
                }
                w.completedAt?.let {
                    Spacer(Modifier.width(8.dp))
                    Text(russianDate(it, "d MMM"), color = Color.White.copy(alpha = 0.4f), fontSize = 11.sp,
                        fontFamily = FontFamily.Monospace)
                }
            }
            Text(w.title, color = if (done) Color.White.copy(alpha = 0.5f) else Color.White, fontSize = 24.sp,
                fontWeight = FontWeight.SemiBold, letterSpacing = (-0.6).sp)
            Text(w.subtitle, color = Color.White.copy(alpha = 0.45f), fontSize = 13.sp)
        }
        CheckSquare(done = done, dark = true)
    }
}
