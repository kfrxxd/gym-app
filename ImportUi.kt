package com.odiljon.sportwith

import android.content.Intent
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private const val EXAMPLE = """Тренировка 1: Ноги + Жим
Приседания со штангой 62,5 4x5
Жим лёжа 50 5x3
Гиперэкстензия 3x12
Пресс 2x макс

Тренировка 2: Верх
Жим лёжа 55 5x3
Махи гантелями 6 3x12"""

@Composable
fun ImportExportCard(store: Store) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var preview by remember { mutableStateOf<ImportResult?>(null) }
    var showText by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }

    fun showResult(list: ImportResult) {
        if (list.workouts.isEmpty()) {
            Toast.makeText(ctx, "Не нашёл тренировок. Формат: «Жим лёжа 60 5x3»", Toast.LENGTH_LONG).show()
        } else {
            preview = list
        }
    }

    val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            busy = true
            scope.launch {
                val list = withContext(Dispatchers.IO) {
                    try {
                        val bytes = ctx.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                        if (bytes == null) ImportResult(emptyList()) else ImportExport.importBytes(ctx, bytes)
                    } catch (e: Exception) {
                        ImportResult(emptyList())
                    }
                }
                busy = false
                showResult(list)
            }
        }
    }

    Column(
        Modifier
            .fillMaxWidth()
            .lightCard(),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        TechLabel("Загрузить план")
        Text(
            "Из файла .sportwith (от друга или резервной копии), Word (.docx), PDF или текста — с примечаниями и подсказками. Можно заменить текущий план или добавить к нему.",
            color = C.muted, fontSize = 13.sp
        )
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            SmallAction(if (busy) "Читаю…" else "📄 Файл / Word / PDF", Modifier.weight(1f)) {
                if (!busy) picker.launch(arrayOf("*/*"))
            }
            SmallAction("✏️ Текст", Modifier.weight(1f)) { showText = true }
        }
    }

    if (showText) {
        TextImportDialog(
            onDismiss = { showText = false },
            onParsed = { list ->
                showText = false
                showResult(list)
            }
        )
    }

    preview?.let { r ->
        ImportPreviewDialog(
            result = r,
            onReplace = { store.applyImport(r, replace = true); preview = null },
            onAppend = { store.applyImport(r, replace = false); preview = null },
            onDismiss = { preview = null }
        )
    }
}

@Composable
private fun SmallAction(text: String, modifier: Modifier, onClick: () -> Unit) {
    Box(
        modifier
            .height(64.dp)
            .clip(RoundedCornerShape(18.dp))
            .background(Color.Black.copy(alpha = 0.05f))
            .clickable { onClick() },
        contentAlignment = Alignment.Center
    ) {
        Text(text, color = C.ink, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun TextImportDialog(onDismiss: () -> Unit, onParsed: (ImportResult) -> Unit) {
    val clipboard = LocalClipboardManager.current
    var text by remember { mutableStateOf("") }
    var failed by remember { mutableStateOf(false) }

    Dialog(onDismissRequest = onDismiss) {
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(28.dp))
                .background(C.bg)
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            TechLabel("Импорт из текста", color = C.orange)
            Text("Вставь программу", color = C.ink, fontSize = 24.sp, fontWeight = FontWeight.SemiBold)
            Text(
                "Каждое упражнение — отдельной строкой: название, вес, подходы×повторы. Новая тренировка — строка «Тренировка 2» или «II». Пример:",
                color = C.muted, fontSize = 12.sp
            )
            Text(
                EXAMPLE, color = C.ink.copy(alpha = 0.7f), fontSize = 11.sp, fontFamily = FontFamily.Monospace,
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(Color.White.copy(alpha = 0.6f))
                    .padding(12.dp)
            )
            OutlinedTextField(
                value = text,
                onValueChange = { text = it; failed = false },
                placeholder = { Text("Вставь сюда программу") },
                minLines = 8,
                modifier = Modifier.fillMaxWidth()
            )
            Row {
                TextButton(onClick = { clipboard.getText()?.text?.let { text = it } }) {
                    Text("Вставить из буфера", color = C.orange)
                }
                Spacer(Modifier.weight(1f))
                TextButton(onClick = { text = EXAMPLE }) { Text("Пример", color = C.muted) }
            }
            if (failed) {
                Text("Не нашёл упражнений — проверь формат.", color = Color(0xFFD32F2F), fontSize = 13.sp)
            }
            PrimaryButton("Распознать", dark = true) {
                val list = PlanParser.parsePlan(text)
                if (list.workouts.isEmpty()) failed = true else onParsed(list)
            }
        }
    }
}

@Composable
private fun ImportPreviewDialog(
    result: ImportResult,
    onReplace: () -> Unit,
    onAppend: () -> Unit,
    onDismiss: () -> Unit
) {
    val list = result.workouts
    val exCount = list.sumOf { it.exercises.size }
    Dialog(onDismissRequest = onDismiss) {
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(28.dp))
                .background(C.bg)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            TechLabel("Найдена программа", color = C.orange)
            result.name?.let { Text("«$it»", color = C.ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold) }
            if (result.notes != null) Text("С примечаниями и подсказками", color = C.orange, fontSize = 13.sp)
            Text("Тренировок: ${list.size}, упражнений: $exCount", color = C.ink, fontSize = 20.sp,
                fontWeight = FontWeight.SemiBold)
            list.take(5).forEach { w ->
                Text("• ${w.title} — ${w.exercises.size} упр.", color = C.muted, fontSize = 14.sp)
            }
            if (list.size > 5) Text("…", color = C.muted)
            Spacer(Modifier.height(4.dp))
            PrimaryButton("Сделать новым текущим планом") { onReplace() }
            PrimaryButton("Добавить к программе", dark = true) { onAppend() }
            TextButton(onClick = onDismiss, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                Text("Отмена", color = C.ink)
            }
        }
    }
}
