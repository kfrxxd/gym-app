package com.odiljon.sportwith

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties

/** «Мой план»: импорт/экспорт всего плана и редактирование списка тренировок */
@Composable
fun PlanDialog(store: Store, onDismiss: () -> Unit) {
    val ctx = LocalContext.current

    var errorText by remember { mutableStateOf<String?>(null) }
    var showAddWorkout by remember { mutableStateOf(false) }
    var showRenamePlan by remember { mutableStateOf(false) }
    var renameWorkout by remember { mutableStateOf<Workout?>(null) }
    var deleteWorkout by remember { mutableStateOf<Workout?>(null) }
    var confirmEmpty by remember { mutableStateOf(false) }
    var confirmReset by remember { mutableStateOf(false) }
    var showNotes by remember { mutableStateOf(false) }

    fun exportPlan(clean: Boolean) {
        if (store.workouts.isEmpty()) {
            errorText = "План пустой — сначала добавь тренировки."
            return
        }
        val f = ImportExport.exportFile(ctx, store.workouts, clean, store.planName, store.planNotes)
        if (f == null) errorText = "Не удалось создать файл."
        else shareFile(ctx, f, "application/octet-stream", "Поделиться планом")
    }

    fun exportPdf() {
        if (store.workouts.isEmpty()) {
            errorText = "План пустой — сначала добавь тренировки."
            return
        }
        val f = PdfExporter.makePlan(ctx, store.workouts, store.planName, store.planNotes)
        if (f == null) errorText = "Не удалось создать PDF."
        else shareFile(ctx, f, "application/pdf", "Поделиться планом")
    }

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Column(
            Modifier
                .fillMaxSize()
                .background(C.bg)
                .verticalScroll(rememberScrollState())
                .padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                TechLabel("Мой план", color = C.orange)
                Spacer(Modifier.weight(1f))
                Pill("✕", dark = false) { onDismiss() }
            }
            BigTitle(store.planName, size = 30)
            Text("${store.workouts.size} тренировок · ${store.workouts.sumOf { it.exercises.size }} упражнений",
                color = C.muted, fontSize = 14.sp)

            if (store.planNotes.isNotEmpty()) NotesCard(store.planNotes)

            Box(Modifier.padding(top = 8.dp)) { TechLabel("Поделиться планом") }
            ActionRow(Icons.Filled.Share, "Весь план в PDF",
                "Все тренировки одним документом — удобно читать и отправить", accent = true) { exportPdf() }
            ActionRow(Icons.Filled.Send, "Файл плана (.sportwith)",
                "Друг загрузит его в SPORTWITH на Android или iPhone") { exportPlan(true) }
            ActionRow(Icons.Filled.Lock, "Резервная копия", "Тот же файл, но с твоими отметками и датами") {
                exportPlan(false)
            }

            ImportExportCard(store)

            Box(Modifier.padding(top = 8.dp)) { TechLabel("Свой план") }
            ActionRow(Icons.Filled.Add, "Добавить тренировку",
                "Упражнения добавляются внутри тренировки кнопкой «+»") { showAddWorkout = true }
            ActionRow(Icons.Filled.Edit, "Переименовать план", store.planName) { showRenamePlan = true }
            ActionRow(Icons.Filled.Info, "Примечания к плану",
                if (store.planNotes.isEmpty()) "Советы, питание, расшифровка режимов" else "Редактировать") { showNotes = true }
            ActionRow(Icons.Filled.Star, "Новый пустой план", "Начать с чистого листа") { confirmEmpty = true }
            ActionRow(Icons.Filled.Refresh, "Вернуть стандартный план", Store.DEFAULT_PLAN_NAME) { confirmReset = true }

            Box(Modifier.padding(top = 8.dp)) { TechLabel("Тренировки") }
            if (store.workouts.isEmpty()) {
                Text("Пока нет тренировок. Нажми «Добавить тренировку».", color = C.muted, fontSize = 13.sp)
            }
            store.workouts.forEach { w ->
                PlanWorkoutRow(
                    w = w,
                    onRename = { renameWorkout = w },
                    onUp = { store.moveWorkout(w.id, -1) },
                    onDown = { store.moveWorkout(w.id, 1) },
                    onDelete = { deleteWorkout = w }
                )
            }
            Spacer(Modifier.height(30.dp))
        }
    }

    // ---------- диалоги ----------

    if (showNotes) {
        NotesEditorDialog(
            initial = store.planNotes,
            onDismiss = { showNotes = false },
            onSave = { store.saveNotes(it); showNotes = false }
        )
    }

    errorText?.let { msg ->
        AlertDialog(
            onDismissRequest = { errorText = null },
            title = { Text("Не получилось") },
            text = { Text(msg) },
            confirmButton = { TextButton(onClick = { errorText = null }) { Text("OK", color = C.orange) } }
        )
    }

    if (showAddWorkout) {
        AddWorkoutDialog(
            onDismiss = { showAddWorkout = false },
            onSave = { title, leg ->
                store.addWorkout(title, leg)
                showAddWorkout = false
            }
        )
    }

    if (showRenamePlan) {
        TextInputDialog(
            title = "Название плана",
            initial = store.planName,
            placeholder = "Название",
            onDismiss = { showRenamePlan = false },
            onSave = { store.renamePlan(it); showRenamePlan = false }
        )
    }

    renameWorkout?.let { w ->
        TextInputDialog(
            title = "Переименовать тренировку",
            initial = w.title,
            placeholder = "Название",
            onDismiss = { renameWorkout = null },
            onSave = { store.renameWorkout(w.id, it); renameWorkout = null }
        )
    }

    deleteWorkout?.let { w ->
        ConfirmDialog("Удалить тренировку «${w.title}»?", null, "Удалить",
            onConfirm = { store.deleteWorkout(w.id); deleteWorkout = null },
            onDismiss = { deleteWorkout = null })
    }

    if (confirmEmpty) {
        ConfirmDialog("Начать пустой план?",
            "Текущий план и отметки удалятся. Сначала можно сохранить его кнопкой «Поделиться планом».",
            "Начать",
            onConfirm = { store.newEmptyPlan(); confirmEmpty = false },
            onDismiss = { confirmEmpty = false })
    }

    if (confirmReset) {
        ConfirmDialog("Вернуть стандартный план?", "Текущий план и отметки удалятся.", "Вернуть",
            onConfirm = { store.resetProgram(); confirmReset = false },
            onDismiss = { confirmReset = false })
    }
}

@Composable
private fun ActionRow(icon: ImageVector, title: String, subtitle: String, accent: Boolean = false, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(Color.White)
            .clickable { onClick() }
            .padding(12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            Modifier
                .size(44.dp)
                .clip(RoundedCornerShape(14.dp))
                .then(if (accent) Modifier.background(C.grad) else Modifier.background(C.ink)),
            contentAlignment = Alignment.Center
        ) {
            Icon(icon, contentDescription = null, tint = if (accent) Color.Black else Color.White)
        }
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text(title, color = C.ink, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
            Text(subtitle, color = C.muted, fontSize = 12.sp, maxLines = 2)
        }
        Icon(Icons.Filled.KeyboardArrowRight, contentDescription = null, tint = C.muted)
    }
}

@Composable
private fun PlanWorkoutRow(w: Workout, onRename: () -> Unit, onUp: () -> Unit, onDown: () -> Unit, onDelete: () -> Unit) {
    var menu by remember { mutableStateOf(false) }
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(Color.White)
            .padding(14.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(two(w.number), color = C.orange, fontSize = 13.sp, fontWeight = FontWeight.Bold,
            fontFamily = FontFamily.Monospace)
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(w.title, color = C.ink, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
            Text("${w.exercises.size} упр. · ${w.totalSets} подх.", color = C.muted, fontSize = 12.sp)
        }
        Box {
            IconButton(onClick = { menu = true }) {
                Icon(Icons.Filled.MoreVert, contentDescription = "Меню", tint = C.ink)
            }
            DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                DropdownMenuItem(text = { Text("Переименовать") }, onClick = { menu = false; onRename() })
                DropdownMenuItem(text = { Text("Выше") }, onClick = { menu = false; onUp() })
                DropdownMenuItem(text = { Text("Ниже") }, onClick = { menu = false; onDown() })
                DropdownMenuItem(text = { Text("Удалить", color = Color(0xFFD32F2F)) },
                    onClick = { menu = false; onDelete() })
            }
        }
    }
}

@Composable
private fun AddWorkoutDialog(onDismiss: () -> Unit, onSave: (String, Boolean) -> Unit) {
    var title by remember { mutableStateOf("") }
    var leg by remember { mutableStateOf(false) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Новая тренировка") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedTextField(
                    value = title,
                    onValueChange = { title = it },
                    placeholder = { Text("Например «Спина + бицепс»") },
                    singleLine = true
                )
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("День ног", color = C.ink, modifier = Modifier.weight(1f))
                    Switch(checked = leg, onCheckedChange = { leg = it },
                        colors = SwitchDefaults.colors(checkedTrackColor = C.orange))
                }
            }
        },
        confirmButton = { TextButton(onClick = { onSave(title, leg) }) { Text("Добавить", color = C.orange) } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Отмена", color = C.ink) } }
    )
}

@Composable
fun ConfirmDialog(title: String, message: String?, confirm: String, onConfirm: () -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = { if (message != null) Text(message) },
        confirmButton = { TextButton(onClick = onConfirm) { Text(confirm, color = Color(0xFFD32F2F)) } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Отмена", color = C.ink) } }
    )
}

/** Примечания к плану: сворачиваемая карточка */
@Composable
fun NotesCard(notes: String) {
    var expanded by remember { mutableStateOf(false) }
    Column(
        Modifier
            .fillMaxWidth()
            .lightCard(),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text("📌 Примечания к плану", color = C.ink, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
        Text(
            notes,
            color = C.ink.copy(alpha = 0.8f),
            fontSize = 14.sp,
            maxLines = if (expanded) Int.MAX_VALUE else 4
        )
        Text(
            if (expanded) "Свернуть" else "Показать всё",
            color = C.orange, fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
            modifier = Modifier.clickable { expanded = !expanded }
        )
    }
}

@Composable
private fun NotesEditorDialog(initial: String, onDismiss: () -> Unit, onSave: (String) -> Unit) {
    var text by remember { mutableStateOf(initial) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Примечания к плану") },
        text = {
            OutlinedTextField(
                value = text,
                onValueChange = { text = it },
                placeholder = { Text("Советы, питание, расшифровка режимов…") },
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 160.dp, max = 360.dp)
            )
        },
        confirmButton = { TextButton(onClick = { onSave(text) }) { Text("Сохранить", color = C.orange) } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Отмена", color = C.ink) } }
    )
}
