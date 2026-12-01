package com.odiljon.sportwith

import android.annotation.SuppressLint
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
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
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import coil.compose.AsyncImage

@Composable
fun HacksScreen(store: Store) {
    var filter by remember { mutableStateOf<String?>(null) }
    var showAdd by remember { mutableStateOf(false) }
    var playing by remember { mutableStateOf<Hack?>(null) }
    var deleting by remember { mutableStateOf<Hack?>(null) }

    val tags = store.hacks.mapNotNull { it.exercise }.distinct()
    val visible = filter?.let { f -> store.hacks.filter { it.exercise == f } } ?: store.hacks

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Spacer(Modifier.height(10.dp))
        Row(verticalAlignment = Alignment.Bottom) {
            Column(Modifier.weight(1f)) {
                BrandLabel()
                BigTitle("Лайфхаки", size = 38)
            }
            Box(
                Modifier
                    .size(50.dp)
                    .clip(CircleShape)
                    .background(C.ink)
                    .clickable { showAdd = true },
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Filled.Add, contentDescription = "Добавить", tint = Color.White)
            }
        }

        if (tags.isNotEmpty()) {
            Row(
                Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                FilterChipX("Все", filter == null) { filter = null }
                tags.forEach { t -> FilterChipX(t, filter == t) { filter = t } }
            }
        }

        if (visible.isEmpty()) {
            Column(
                Modifier
                    .fillMaxWidth()
                    .darkCard(),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("🎬", fontSize = 30.sp)
                BigTitle("Пока пусто", color = Color.White, size = 26)
                Text(
                    "Нажми «+» и вставь ссылку на видео из YouTube или Instagram. Привяжи его к упражнению — оно появится и в карточке тренировки.",
                    color = Color.White.copy(alpha = 0.55f), fontSize = 13.sp
                )
            }
        } else {
            visible.forEach { h ->
                HackCard(h, onClick = { playing = h }, onLongClick = { deleting = h })
            }
            Text("Долгое нажатие на карточку — удалить", color = C.muted, fontSize = 12.sp,
                modifier = Modifier.align(Alignment.CenterHorizontally))
        }
        Spacer(Modifier.height(100.dp))
    }

    if (showAdd) AddHackDialog(store, preset = null, onDismiss = { showAdd = false })
    playing?.let { HackPlayerDialog(it, onDismiss = { playing = null }) }
    deleting?.let { h ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text("Удалить видео?") },
            text = { Text(h.title) },
            confirmButton = {
                TextButton(onClick = { store.deleteHack(h.id); deleting = null }) {
                    Text("Удалить", color = Color(0xFFD32F2F))
                }
            },
            dismissButton = { TextButton(onClick = { deleting = null }) { Text("Отмена", color = C.ink) } }
        )
    }
}

@Composable
private fun FilterChipX(text: String, selected: Boolean, onClick: () -> Unit) {
    Box(
        Modifier
            .height(36.dp)
            .clip(CircleShape)
            .background(if (selected) C.ink else Color.White)
            .clickable { onClick() }
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(text, color = if (selected) Color.White else C.ink, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun HackCard(h: Hack, onClick: () -> Unit, onLongClick: (() -> Unit)? = null) {
    Column(
        Modifier
            .fillMaxWidth()
            .shadow(10.dp, RoundedCornerShape(26.dp))
            .clip(RoundedCornerShape(26.dp))
            .background(C.ink)
            .combinedClickable(onClick = onClick, onLongClick = onLongClick)
    ) {
        Box(
            Modifier
                .fillMaxWidth()
                .height(190.dp),
            contentAlignment = Alignment.Center
        ) {
            val thumb = h.thumbnail
            if (thumb != null) {
                AsyncImage(
                    model = thumb,
                    contentDescription = h.title,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
            } else {
                Box(
                    Modifier
                        .fillMaxSize()
                        .background(
                            Brush.linearGradient(
                                listOf(C.ink, Color(0xFF5A1F00), C.orange)
                            )
                        ),
                    contentAlignment = Alignment.Center
                ) {
                    Text(if (h.isInstagram) "📷 Instagram" else "🔗 Видео", color = Color.White,
                        fontSize = 15.sp, fontWeight = FontWeight.Bold)
                }
            }
            Box(
                Modifier
                    .size(58.dp)
                    .clip(CircleShape)
                    .background(C.grad),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Filled.PlayArrow, contentDescription = null, tint = Color.Black,
                    modifier = Modifier.size(30.dp))
            }
        }
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    if (h.isInstagram) "INSTAGRAM" else if (h.youtubeId != null) "YOUTUBE" else "ССЫЛКА",
                    color = C.orange, fontSize = 10.sp, fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Monospace, letterSpacing = 1.sp
                )
                h.exercise?.let {
                    Text("  · $it", color = Color.White.copy(alpha = 0.5f), fontSize = 11.sp, maxLines = 1)
                }
            }
            Text(h.title, color = Color.White, fontSize = 19.sp, fontWeight = FontWeight.SemiBold, maxLines = 2)
        }
    }
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
fun HackPlayerDialog(h: Hack, onDismiss: () -> Unit) {
    val ctx = LocalContext.current
    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Column(
            Modifier
                .fillMaxSize()
                .background(Color.Black)
        ) {
            Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    TechLabel(h.exercise ?: "Лайфхак", color = C.orange)
                    Text(h.title, color = Color.White, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                }
                Pill("✕") { onDismiss() }
            }
            AndroidView(
                factory = { c ->
                    WebView(c).apply {
                        settings.javaScriptEnabled = true
                        settings.domStorageEnabled = true
                        settings.mediaPlaybackRequiresUserGesture = false
                        webViewClient = WebViewClient()
                        webChromeClient = WebChromeClient()
                        setBackgroundColor(android.graphics.Color.BLACK)
                        loadUrl(h.playerUrl)
                    }
                },
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
            )
            PrimaryButton(
                if (h.isInstagram) "Открыть в Instagram" else "Открыть в YouTube",
                modifier = Modifier.padding(16.dp)
            ) { openUrl(ctx, h.fullUrl) }
        }
    }
}

@Composable
fun AddHackDialog(store: Store, preset: String?, onDismiss: () -> Unit) {
    val clipboard = LocalClipboardManager.current
    var link by remember { mutableStateOf("") }
    var title by remember { mutableStateOf("") }
    var exercise by remember { mutableStateOf(preset) }
    var menu by remember { mutableStateOf(false) }
    val ok = link.lowercase().let { it.contains("youtu") || it.contains("instagram.com") }

    Dialog(onDismissRequest = onDismiss) {
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(28.dp))
                .background(C.bg)
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            TechLabel("Новый лайфхак", color = C.orange)
            Text("Видео из YouTube или Instagram", color = C.ink, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)

            TechLabel("Ссылка")
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedTextField(
                    value = link,
                    onValueChange = { link = it },
                    placeholder = { Text("https://…") },
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
                TextButton(onClick = { clipboard.getText()?.text?.let { link = it } }) {
                    Text("Вставить", color = C.orange)
                }
            }
            Text("В YouTube или Instagram: «Поделиться» → «Копировать ссылку».", color = C.muted, fontSize = 12.sp)

            TechLabel("Название")
            OutlinedTextField(
                value = title,
                onValueChange = { title = it },
                placeholder = { Text("Например: как не заваливать колени") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )

            TechLabel("Упражнение")
            Box {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(Color.White)
                        .clickable { menu = true }
                        .padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(exercise ?: "Без привязки", color = C.ink, modifier = Modifier.weight(1f))
                    Icon(Icons.Filled.ArrowDropDown, contentDescription = null, tint = C.muted)
                }
                DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                    DropdownMenuItem(text = { Text("Без привязки") }, onClick = { exercise = null; menu = false })
                    store.allExerciseNames.forEach { name ->
                        DropdownMenuItem(text = { Text(name) }, onClick = { exercise = name; menu = false })
                    }
                }
            }

            Box(Modifier.alpha(if (ok) 1f else 0.4f)) {
                PrimaryButton("Сохранить", dark = true) {
                    if (ok) {
                        store.addHack(title, link, exercise)
                        onDismiss()
                    }
                }
            }
        }
    }
}

@Composable
fun ExerciseHacksDialog(store: Store, exerciseName: String, onDismiss: () -> Unit) {
    var playing by remember { mutableStateOf<Hack?>(null) }
    var showAdd by remember { mutableStateOf(false) }

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Column(
            Modifier
                .fillMaxSize()
                .background(C.bg)
                .verticalScroll(rememberScrollState())
                .padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    TechLabel("Лайфхаки", color = C.orange)
                    BigTitle(exerciseName, size = 26)
                }
                Pill("✕", dark = false) { onDismiss() }
            }
            store.hacksFor(exerciseName).forEach { h ->
                HackCard(h, onClick = { playing = h })
            }
            PrimaryButton("+ Добавить видео", dark = true) { showAdd = true }
        }
    }

    playing?.let { HackPlayerDialog(it, onDismiss = { playing = null }) }
    if (showAdd) AddHackDialog(store, preset = exerciseName, onDismiss = { showAdd = false })
}
