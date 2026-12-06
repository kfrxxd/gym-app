package com.odiljon.sportwith

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Вкладки программ на главном экране */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun PlanTabsBar(store: Store, onImport: () -> Unit) {
    var menuFor by remember { mutableStateOf<PlanTab?>(null) }
    var renameFor by remember { mutableStateOf<PlanTab?>(null) }
    var deleteFor by remember { mutableStateOf<PlanTab?>(null) }
    var addMenu by remember { mutableStateOf(false) }

    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(
            Modifier.horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            store.planTabs.forEach { t ->
                Box(
                    Modifier
                        .height(36.dp)
                        .clip(CircleShape)
                        .background(if (t.isCurrent) C.ink else Color.White)
                        .border(1.5.dp, if (t.isCurrent) C.orange else Color.Transparent, CircleShape)
                        .combinedClickable(
                            onClick = { store.switchTab(t.id) },
                            onLongClick = { menuFor = t }
                        )
                        .padding(horizontal = 14.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(t.name, color = if (t.isCurrent) Color.White else C.ink, fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold, maxLines = 1)
                }
            }
            Box {
                Box(
                    Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(C.grad)
                        .clickable { addMenu = true },
                    contentAlignment = Alignment.Center
                ) {
                    Text("+", color = Color.Black, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                }
                DropdownMenu(expanded = addMenu, onDismissRequest = { addMenu = false }) {
                    DropdownMenuItem(text = { Text("Пустой план") }, onClick = { addMenu = false; store.newEmptyPlan() })
                    DropdownMenuItem(text = { Text("Стандартный план") }, onClick = { addMenu = false; store.resetProgram() })
                    DropdownMenuItem(text = { Text("Импорт (файл, Word, PDF, текст)") }, onClick = { addMenu = false; onImport() })
                }
            }
        }
        if (store.planTabs.size > 1) {
            Text("Удерживай вкладку — переименовать, переставить или удалить", color = C.muted, fontSize = 11.sp)
        }
    }

    menuFor?.let { t ->
        AlertDialog(
            onDismissRequest = { menuFor = null },
            title = { Text(t.name) },
            text = {
                Column {
                    TextButton(onClick = { menuFor = null; renameFor = t }) { Text("Переименовать", color = C.ink) }
                    TextButton(onClick = { store.moveTab(t.id, -1); menuFor = null }) { Text("Левее", color = C.ink) }
                    TextButton(onClick = { store.moveTab(t.id, 1); menuFor = null }) { Text("Правее", color = C.ink) }
                    TextButton(onClick = { menuFor = null; deleteFor = t }) {
                        Text("Удалить вкладку", color = Color(0xFFD32F2F))
                    }
                }
            },
            confirmButton = { TextButton(onClick = { menuFor = null }) { Text("Закрыть", color = C.orange) } }
        )
    }

    renameFor?.let { t ->
        TextInputDialog(
            title = "Название вкладки",
            initial = t.name,
            placeholder = "Название",
            onDismiss = { renameFor = null },
            onSave = { store.renameTab(t.id, it); renameFor = null }
        )
    }

    deleteFor?.let { t ->
        ConfirmDialog(
            "Удалить «${t.name}»?",
            "План и отметки в нём удалятся. Прогресс (максимумы) сохранится.",
            "Удалить",
            onConfirm = { store.deleteTab(t.id); deleteFor = null },
            onDismiss = { deleteFor = null }
        )
    }
}

/** Подтверждение полного сброса */
@Composable
fun FullResetDialog(store: Store, onDismiss: () -> Unit) {
    ConfirmDialog(
        "Полный сброс?",
        "Удалятся ВСЕ программы и вкладки, отметки, прогресс и максимумы, цели, вес тела и лайфхаки. " +
            "Отменить нельзя. Если нужно — сначала сделай «Резервную копию» в «Мой план».",
        "Удалить всё",
        onConfirm = { store.fullReset(); onDismiss() },
        onDismiss = onDismiss
    )
}
