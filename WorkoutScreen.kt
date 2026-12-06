package com.odiljon.sportwith

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.delay
import kotlin.math.ceil

private data class EditTarget(val exercise: Exercise, val set: SetEntry)

@Composable
fun WorkoutScreen(store: Store, workoutId: String, onBack: () -> Unit) {
    val ctx = LocalContext.current
    var editing by remember { mutableStateOf<EditTarget?>(null) }
    var renameFor by remember { mutableStateOf<Exercise?>(null) }
    var videoFor by remember { mutableStateOf<Exercise?>(null) }
    var hacksFor by remember { mutableStateOf<String?>(null) }
    var libFor by remember { mutableStateOf<String?>(null) }
    var showAdd by remember { mutableStateOf(false) }

    val w = store.workout(workoutId) ?: return

    Box(Modifier.fillMaxSize()) {
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 18.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            // Верхняя панель
            Row(Modifier.fillMaxWidth().padding(top = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onBack) {
                    Icon(Icons.Filled.ArrowBack, contentDescription = "Назад", tint = C.ink)
                }
                Spacer(Modifier.weight(1f))
                BrandLabel()
                Spacer(Modifier.weight(1f))
                IconButton(onClick = { sharePdf(ctx, w) }) {
                    Icon(Icons.Filled.Share, contentDescription = "Поделиться", tint = C.orange)
                }
                IconButton(onClick = { showAdd = true }) {
                    Icon(Icons.Filled.Add, contentDescription = "Добавить упражнение", tint = C.orange)
                }
            }

            WorkoutHeader(w)

            Kind.values().forEach { kind ->
                val list = w.exercises.filter { it.kind == kind }
                if (list.isNotEmpty()) {
                    Box(Modifier.padding(top = 8.dp)) { TechLabel(kind.title) }
                    list.forEach { e ->
                        ExerciseCard(
                            store = store,
                            workoutId = w.id,
                            exercise = e,
                            dark = kind == Kind.MAIN,
                            onEditSet = { s -> editing = EditTarget(e, s) },
                            onRename = { renameFor = e },
                            onVideo = { videoFor = e },
                            onHacks = { hacksFor = e.name },
                            onLibrary = { libFor = e.name }
                        )
                    }
                }
            }

            // Низ
            Column(
                Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                val completed = w.completedAt
                if (completed != null) {
                    Text("✓ Выполнена ${russianDate(completed)}", color = C.ink, fontSize = 15.sp,
                        fontWeight = FontWeight.SemiBold)
                    PrimaryButton("Поделиться тренировкой (PDF)") { sharePdf(ctx, w) }
                    TextButton(onClick = { store.reopen(w.id) }) {
                        Text("Отметить как невыполненную", color = C.orange, fontSize = 13.sp)
                    }
                } else {
                    PrimaryButton("Завершить тренировку") {
                        vibrate(ctx, 120)
                        store.complete(w.id)
                    }
                    PrimaryButton("Поделиться (PDF)", dark = true) { sharePdf(ctx, w) }
                }
            }
            Spacer(Modifier.height(150.dp))
        }

        RestTimerBar(
            store,
            Modifier
                .align(Alignment.BottomCenter)
                .padding(horizontal = 14.dp, vertical = 10.dp)
        )
    }

    // ---------- Диалоги ----------

    editing?.let { t ->
        SetEditorDialog(
            exercise = t.exercise,
            set = t.set,
            onDismiss = { editing = null },
            onSave = { weight, reps, applyNext ->
                store.updateSet(w.id, t.exercise.id, t.set.id, weight, reps, applyNext)
                editing = null
            }
        )
    }

    renameFor?.let { e ->
        TextInputDialog(
            title = "Переименовать",
            initial = e.name,
            placeholder = "Название",
            onDismiss = { renameFor = null },
            onSave = { store.rename(w.id, e.id, it); renameFor = null }
        )
    }

    videoFor?.let { e ->
        TextInputDialog(
            title = "Видео с техникой",
            message = "Открой видео в YouTube → «Поделиться» → «Копировать ссылку» и вставь сюда. Пусто — вернуть поиск.",
            initial = e.video ?: "",
            placeholder = "Ссылка на YouTube",
            onDismiss = { videoFor = null },
            onSave = { store.setVideo(w.id, e.id, it); videoFor = null }
        )
    }

    if (showAdd) {
        TextInputDialog(
            title = "Новое упражнение",
            initial = "",
            placeholder = "Название",
            onDismiss = { showAdd = false },
            onSave = { store.addExercise(w.id, it); showAdd = false }
        )
    }

    libFor?.let { name ->
        Dialog(onDismissRequest = { libFor = null }, properties = DialogProperties(usePlatformDefaultWidth = false)) {
            LibraryScreen(store, initialQuery = Library.query(name), onClose = { libFor = null })
        }
    }

    hacksFor?.let { name ->
        ExerciseHacksDialog(store, name, onDismiss = { hacksFor = null })
    }
}

@Composable
private fun WorkoutHeader(w: Workout) {
    val progress = if (w.totalSets == 0) 0f else w.doneSets.toFloat() / w.totalSets
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row {
            TechLabel("Тренировка ${two(w.number)}", color = C.orange)
            Spacer(Modifier.width(8.dp))
            TechLabel(if (w.legDay) "· день ног" else "· верх тела")
        }
        BigTitle(w.title, size = 38)
        Text(w.subtitle, color = C.muted, fontSize = 15.sp)
        Box(
            Modifier
                .fillMaxWidth()
                .height(8.dp)
                .clip(CircleShape)
                .background(Color.Black.copy(alpha = 0.07f))
        ) {
            Box(
                Modifier
                    .fillMaxWidth(progress.coerceIn(0.02f, 1f))
                    .fillMaxHeight()
                    .clip(CircleShape)
                    .background(C.grad)
            )
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            StatBox("Подходы", "${w.doneSets}/${w.totalSets}", Modifier.weight(1f))
            StatBox("Тоннаж", "${w.tonnage.toInt()} кг", Modifier.weight(1f))
            StatBox("Упражн.", "${w.exercises.size}", Modifier.weight(1f))
        }
    }
}

@Composable
private fun StatBox(title: String, value: String, modifier: Modifier) {
    Column(
        modifier
            .clip(RoundedCornerShape(16.dp))
            .background(Color.White)
            .padding(12.dp)
    ) {
        TechLabel(title)
        Spacer(Modifier.height(4.dp))
        Text(value, color = C.ink, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
    }
}

@Composable
private fun ExerciseCard(
    store: Store,
    workoutId: String,
    exercise: Exercise,
    dark: Boolean,
    onEditSet: (SetEntry) -> Unit,
    onRename: () -> Unit,
    onVideo: () -> Unit,
    onHacks: () -> Unit,
    onLibrary: () -> Unit
) {
    val ctx = LocalContext.current
    val textColor = if (dark) Color.White else C.ink
    val subColor = if (dark) Color.White.copy(alpha = 0.5f) else C.muted
    val allDone = exercise.doneCount == exercise.sets.size
    val hackCount = store.hacksFor(exercise.name).size
    var menu by remember { mutableStateOf(false) }
    var showRest by remember { mutableStateOf(false) }

    Column(
        Modifier
            .fillMaxWidth()
            .shadow(if (dark) 10.dp else 4.dp, RoundedCornerShape(26.dp))
            .clip(RoundedCornerShape(26.dp))
            .background(if (dark) C.ink else Color.White)
            .border(1.5.dp, if (allDone) C.orange else Color.Transparent, RoundedCornerShape(26.dp))
            .padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(verticalAlignment = Alignment.Top) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(exercise.name, color = textColor, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                    if (exercise.custom) {
                        Spacer(Modifier.width(6.dp))
                        Box(
                            Modifier
                                .clip(CircleShape)
                                .background(C.grad)
                                .padding(horizontal = 6.dp, vertical = 2.dp)
                        ) {
                            Text("НОВОЕ", color = Color.Black, fontSize = 9.sp, fontWeight = FontWeight.Bold,
                                fontFamily = FontFamily.Monospace)
                        }
                    }
                }
                exercise.bestE1RM?.let { m ->
                    Text("Макс. на 1 раз ≈ ${Math.round(m)} кг", color = C.orange, fontSize = 12.sp,
                        fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace)
                }
                if (exercise.note.isNotEmpty()) {
                    Text(exercise.note, color = subColor, fontSize = 13.sp)
                }
                Row(Modifier.padding(top = 4.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (exercise.kind != Kind.STRETCH || exercise.video != null) {
                        Box(
                            Modifier
                                .clip(CircleShape)
                                .then(if (dark) Modifier.background(C.grad) else Modifier.background(C.ink))
                                .clickable { openUrl(ctx, exercise.techniqueUrl) }
                                .padding(horizontal = 10.dp, vertical = 6.dp)
                        ) {
                            Text(if (exercise.video == null) "▶ Техника" else "▶ Моё видео",
                                color = if (dark) Color.Black else Color.White, fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold)
                        }
                    }
                    if (exercise.kind != Kind.STRETCH) {
                        Box(
                            Modifier
                                .clip(CircleShape)
                                .border(1.dp, subColor, CircleShape)
                                .clickable { showRest = true }
                                .padding(horizontal = 10.dp, vertical = 6.dp)
                        ) {
                            Text("⏱ ${timeStr(exercise.rest)}", color = subColor, fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold)
                        }
                    }
                    Box(
                        Modifier
                            .clip(CircleShape)
                            .border(1.dp, if (hackCount > 0) C.orange else subColor, CircleShape)
                            .clickable { onHacks() }
                            .padding(horizontal = 10.dp, vertical = 6.dp)
                    ) {
                        Text(if (hackCount > 0) "💡 Лайфхаки $hackCount" else "💡 Лайфхаки",
                            color = if (hackCount > 0) C.orange else subColor, fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold)
                    }
                }
            }
            Text("${exercise.doneCount}/${exercise.sets.size}", color = if (allDone) C.orange else subColor,
                fontSize = 13.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace,
                modifier = Modifier.padding(top = 4.dp))
            Box {
                IconButton(onClick = { menu = true }, modifier = Modifier.size(32.dp)) {
                    Icon(Icons.Filled.MoreVert, contentDescription = "Меню", tint = subColor)
                }
                DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                    DropdownMenuItem(text = { Text("Переименовать") }, onClick = { menu = false; onRename() })
                    DropdownMenuItem(text = { Text("Своё видео с техникой") }, onClick = { menu = false; onVideo() })
                    DropdownMenuItem(text = { Text("Найти в справочнике (фото, мышцы)") },
                        onClick = { menu = false; onLibrary() })
                    DropdownMenuItem(
                        text = { Text(if (exercise.kind == Kind.MAIN) "Перенести в аксессуары" else "Перенести в основу") },
                        onClick = { menu = false; store.toggleMain(workoutId, exercise.id) }
                    )
                    DropdownMenuItem(text = { Text("Добавить подход") },
                        onClick = { menu = false; store.addSet(workoutId, exercise.id) })
                    DropdownMenuItem(text = { Text("Убрать подход") },
                        onClick = { menu = false; store.removeSet(workoutId, exercise.id) })
                    DropdownMenuItem(text = { Text("Удалить упражнение", color = Color(0xFFD32F2F)) },
                        onClick = { menu = false; store.deleteExercise(workoutId, exercise.id) })
                }
            }
        }

        exercise.sets.forEachIndexed { i, s ->
            SetRow(
                index = i + 1,
                set = s,
                exercise = exercise,
                dark = dark,
                onToggle = {
                    vibrate(ctx, 30)
                    store.toggleSet(workoutId, exercise.id, s.id)
                },
                onEdit = { onEditSet(s) }
            )
        }
    }

    if (showRest) {
        RestPickerDialog(
            title = exercise.name,
            initial = exercise.rest,
            onDismiss = { showRest = false },
            onSave = { store.setRest(workoutId, exercise.id, it); showRest = false },
            onStart = { sec ->
                store.setRest(workoutId, exercise.id, sec)
                store.startRest(sec, workoutId, exercise.id, exercise.name)
                showRest = false
            }
        )
    }
}

@Composable
private fun SetRow(
    index: Int,
    set: SetEntry,
    exercise: Exercise,
    dark: Boolean,
    onToggle: () -> Unit,
    onEdit: () -> Unit
) {
    val textColor = if (dark) Color.White else C.ink
    val subColor = if (dark) Color.White.copy(alpha = 0.45f) else C.muted
    val v = set.value
    val valueText = when {
        v == null -> "МАКС"
        exercise.unit == SetUnit.SECONDS && v >= 60 -> timeStr(v)
        else -> "$v"
    }
    val valueUnit = when {
        exercise.unit == SetUnit.SECONDS -> if (v != null && v >= 60) "мин" else "сек"
        v == null -> ""
        else -> "раз"
    }
    val bg = when {
        set.done -> C.orange.copy(alpha = if (dark) 0.18f else 0.1f)
        dark -> Color.White.copy(alpha = 0.06f)
        else -> Color.Black.copy(alpha = 0.035f)
    }

    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(bg)
            .padding(horizontal = 12.dp, vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(two(index), color = subColor, fontSize = 12.sp, fontFamily = FontFamily.Monospace,
            modifier = Modifier.width(26.dp))
        Row(
            Modifier
                .weight(1f)
                .clickable { onEdit() }
                .padding(vertical = 6.dp),
            verticalAlignment = Alignment.Bottom
        ) {
            if (exercise.unit == SetUnit.REPS) {
                if (set.weight > 0) {
                    Text(fmtKg(set.weight), color = textColor, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
                    Text(if (exercise.perDumbbell) " кг×2" else " кг", color = subColor, fontSize = 12.sp,
                        fontFamily = FontFamily.Monospace, modifier = Modifier.padding(bottom = 3.dp))
                } else {
                    Text("СВ", color = subColor, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
                }
                Text("  ×  ", color = subColor, fontSize = 18.sp)
            }
            Text(valueText, color = textColor, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
            if (valueUnit.isNotEmpty()) {
                Text(" $valueUnit", color = subColor, fontSize = 12.sp, fontFamily = FontFamily.Monospace,
                    modifier = Modifier.padding(bottom = 3.dp))
            }
        }
        CheckSquare(done = set.done, dark = dark, onClick = onToggle)
    }
}

// ---------- Редактор подхода ----------

@Composable
private fun SetEditorDialog(
    exercise: Exercise,
    set: SetEntry,
    onDismiss: () -> Unit,
    onSave: (Double, Int, Boolean) -> Unit
) {
    var weight by remember { mutableStateOf(set.weight) }
    var reps by remember { mutableStateOf(set.value ?: 0) }
    var applyNext by remember { mutableStateOf(true) }
    val wStep = if (exercise.perDumbbell) 1.0 else 2.5
    val rStep = if (exercise.unit == SetUnit.SECONDS) 5 else 1

    Dialog(onDismissRequest = onDismiss) {
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(28.dp))
                .background(C.bg)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            TechLabel("Подход")
            Text(exercise.name, color = C.ink, fontSize = 21.sp, fontWeight = FontWeight.SemiBold,
                textAlign = TextAlign.Center)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                if (exercise.unit == SetUnit.REPS) {
                    StepperColumn(
                        title = if (exercise.perDumbbell) "кг / гантель" else "Вес, кг",
                        value = if (weight == 0.0) "СВ" else fmtKg(weight),
                        onMinus = { weight = maxOf(0.0, weight - wStep) },
                        onPlus = { weight += wStep },
                        modifier = Modifier.weight(1f)
                    )
                }
                StepperColumn(
                    title = if (exercise.unit == SetUnit.SECONDS) "Секунды" else "Повторы",
                    value = if (exercise.unit == SetUnit.SECONDS && reps >= 60) timeStr(reps) else "$reps",
                    onMinus = { reps = maxOf(0, reps - rStep) },
                    onPlus = { reps += rStep },
                    modifier = Modifier.weight(1f)
                )
            }
            if (!set.isMax) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text("Применить к следующим подходам", color = C.ink, fontSize = 14.sp,
                        modifier = Modifier.weight(1f))
                    Switch(
                        checked = applyNext,
                        onCheckedChange = { applyNext = it },
                        colors = SwitchDefaults.colors(checkedTrackColor = C.orange)
                    )
                }
            }
            PrimaryButton("Сохранить", dark = true) { onSave(weight, reps, applyNext && !set.isMax) }
        }
    }
}

@Composable
private fun StepperColumn(title: String, value: String, onMinus: () -> Unit, onPlus: () -> Unit, modifier: Modifier) {
    Column(
        modifier
            .clip(RoundedCornerShape(24.dp))
            .background(C.ink)
            .padding(vertical = 16.dp, horizontal = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        TechLabel(title, color = Color.White.copy(alpha = 0.5f))
        Text(value, color = Color.White, fontSize = 38.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Pill("−", onClick = onMinus)
            Pill("+", onClick = onPlus)
        }
    }
}

@Composable
fun TextInputDialog(
    title: String,
    initial: String,
    placeholder: String,
    message: String? = null,
    onDismiss: () -> Unit,
    onSave: (String) -> Unit
) {
    var text by remember { mutableStateOf(initial) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                if (message != null) Text(message, fontSize = 13.sp, color = C.muted)
                OutlinedTextField(
                    value = text,
                    onValueChange = { text = it },
                    placeholder = { Text(placeholder) },
                    singleLine = true
                )
            }
        },
        confirmButton = {
            TextButton(onClick = { onSave(text) }) { Text("Сохранить", color = C.orange) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Отмена", color = C.ink) }
        }
    )
}

// ---------- Таймер отдыха ----------

@Composable
fun RestTimerBar(store: Store, modifier: Modifier = Modifier) {
    val end = store.restEnd ?: return
    val ctx = LocalContext.current
    var now by remember { mutableStateOf(System.currentTimeMillis()) }
    var showPicker by remember { mutableStateOf(false) }

    LaunchedEffect(end) {
        while (true) {
            now = System.currentTimeMillis()
            if (now >= end) {
                if (AppState.foreground) {
                    vibrate(ctx, 500)
                    store.finishRest()
                } else {
                    store.clearRestSilently()
                }
                break
            }
            delay(250)
        }
    }

    val leftMs = (end - now).coerceAtLeast(0)
    val leftSec = ceil(leftMs / 1000.0).toInt()
    val progress = if (store.restTotal > 0) (leftMs / 1000f) / store.restTotal else 0f

    Row(
        modifier
            .fillMaxWidth()
            .shadow(16.dp, RoundedCornerShape(26.dp))
            .clip(RoundedCornerShape(26.dp))
            .background(C.ink)
            .padding(14.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(Modifier.size(42.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.fillMaxSize()) {
                val stroke = 4.dp.toPx()
                drawArc(
                    color = Color.White.copy(alpha = 0.12f), startAngle = 0f, sweepAngle = 360f, useCenter = false,
                    topLeft = Offset(stroke / 2, stroke / 2),
                    size = Size(size.width - stroke, size.height - stroke),
                    style = Stroke(stroke)
                )
                drawArc(
                    brush = C.grad, startAngle = -90f, sweepAngle = 360f * progress.coerceIn(0f, 1f),
                    useCenter = false,
                    topLeft = Offset(stroke / 2, stroke / 2),
                    size = Size(size.width - stroke, size.height - stroke),
                    style = Stroke(stroke, cap = StrokeCap.Round)
                )
            }
            Text("⏱", fontSize = 14.sp)
        }
        Spacer(Modifier.width(14.dp))
        Column(
            Modifier
                .weight(1f)
                .clickable { showPicker = true }
        ) {
            TechLabel(if (store.restName.isEmpty()) "Отдых" else "Отдых · ${store.restName}",
                color = Color.White.copy(alpha = 0.5f))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(timeStr(leftSec), color = Color.White, fontSize = 28.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.width(6.dp))
                Text("✎", color = C.orange, fontSize = 16.sp)
            }
        }
        Pill("Стоп") { store.stopRest() }
    }

    if (showPicker) {
        RestPickerDialog(
            title = store.restName.ifEmpty { "Текущий отдых" },
            initial = store.restTotal,
            startLabel = "Запустить заново",
            onDismiss = { showPicker = false },
            onSave = { store.setCurrentRest(it); showPicker = false },
            onStart = { store.setCurrentRest(it); showPicker = false }
        )
    }
}

/** Выбор точного времени отдыха: минуты и секунды */
@Composable
fun RestPickerDialog(
    title: String,
    initial: Int,
    startLabel: String = "Сохранить и запустить",
    onDismiss: () -> Unit,
    onSave: (Int) -> Unit,
    onStart: ((Int) -> Unit)? = null
) {
    var minutes by remember { mutableStateOf((initial / 60).coerceIn(0, 59)) }
    var seconds by remember { mutableStateOf(initial % 60) }
    val total = minutes * 60 + seconds

    Dialog(onDismissRequest = onDismiss) {
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(28.dp))
                .background(C.bg)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            TechLabel("Таймер отдыха", color = C.orange)
            Text(title, color = C.ink, fontSize = 19.sp, fontWeight = FontWeight.SemiBold,
                textAlign = TextAlign.Center, maxLines = 2)
            Text(timeStr(total), color = C.ink, fontSize = 52.sp, fontWeight = FontWeight.SemiBold)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                TimeField("Минуты", minutes, 59, Modifier.weight(1f)) { minutes = it }
                TimeField("Секунды", seconds, 59, Modifier.weight(1f)) { seconds = it }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf(60, 90, 120, 180, 300).forEach { v ->
                    Pill(timeStr(v), dark = false) {
                        minutes = v / 60
                        seconds = v % 60
                    }
                }
            }
            if (onStart != null) {
                PrimaryButton(startLabel) { onStart(total) }
            }
            PrimaryButton("Сохранить", dark = true) { onSave(total) }
        }
    }
}

@Composable
private fun TimeField(label: String, value: Int, max: Int, modifier: Modifier, onChange: (Int) -> Unit) {
    Column(
        modifier
            .clip(RoundedCornerShape(20.dp))
            .background(C.ink)
            .padding(vertical = 12.dp, horizontal = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        TechLabel(label, color = Color.White.copy(alpha = 0.5f))
        Text(two(value), color = Color.White, fontSize = 34.sp, fontWeight = FontWeight.SemiBold)
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Pill("−") { onChange(if (value <= 0) max else value - 1) }
            Pill("+") { onChange(if (value >= max) 0 else value + 1) }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Pill("−10") { onChange((value - 10).coerceAtLeast(0)) }
            Pill("+10") { onChange((value + 10).coerceAtMost(max)) }
        }
    }
}
