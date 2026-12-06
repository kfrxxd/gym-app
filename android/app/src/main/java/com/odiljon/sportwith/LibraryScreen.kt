package com.odiljon.sportwith

import android.content.Context
import android.net.Uri
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import coil.ImageLoader
import coil.compose.AsyncImage
import coil.disk.DiskCache
import kotlinx.coroutines.delay
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

// Справочник упражнений: free-exercise-db (общественное достояние)

@Serializable
data class LibExercise(
    val id: String,
    val n: String,
    val r: String,
    val p: List<String> = emptyList(),
    val s: List<String> = emptyList(),
    val e: String = "",
    val l: String = "",
    val c: String = "",
    val i: List<String> = emptyList(),
    val img: List<String> = emptyList()
) {
    val imageUrls: List<String>
        get() = img.map { "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/$it" }
}

object Library {
    @Volatile private var cache: List<LibExercise>? = null
    @Volatile private var loader: ImageLoader? = null

    fun all(ctx: Context): List<LibExercise> {
        cache?.let { return it }
        val list = try {
            val text = ctx.resources.openRawResource(R.raw.exercises_lib).bufferedReader().use { it.readText() }
            Json { ignoreUnknownKeys = true }.decodeFromString<List<LibExercise>>(text)
        } catch (e: Exception) {
            emptyList()
        }
        cache = list
        return list
    }

    /** Фото сохраняются на телефоне и потом открываются без интернета */
    fun images(ctx: Context): ImageLoader {
        loader?.let { return it }
        val l = ImageLoader.Builder(ctx.applicationContext)
            .diskCache {
                DiskCache.Builder()
                    .directory(ctx.applicationContext.cacheDir.resolve("exercise_images"))
                    .maxSizeBytes(300L * 1024 * 1024)
                    .build()
            }
            .respectCacheHeaders(false)
            .crossfade(true)
            .build()
        loader = l
        return l
    }

    val muscleRu = mapOf(
        "abdominals" to "Пресс", "abductors" to "Отводящие бедра", "adductors" to "Приводящие бедра",
        "biceps" to "Бицепс", "calves" to "Икры", "chest" to "Грудь", "forearms" to "Предплечья",
        "glutes" to "Ягодицы", "hamstrings" to "Бицепс бедра", "lats" to "Широчайшие",
        "lower back" to "Поясница", "middle back" to "Середина спины", "neck" to "Шея",
        "quadriceps" to "Квадрицепс", "shoulders" to "Плечи", "traps" to "Трапеции", "triceps" to "Трицепс"
    )
    val equipmentRu = mapOf(
        "barbell" to "Штанга", "dumbbell" to "Гантели", "other" to "Другое", "body only" to "Свой вес",
        "cable" to "Блок", "machine" to "Тренажёр", "kettlebells" to "Гири", "bands" to "Резинки",
        "medicine ball" to "Медбол", "exercise ball" to "Фитбол", "foam roll" to "Ролик", "e-z curl bar" to "EZ-гриф"
    )
    val levelRu = mapOf("beginner" to "Новичок", "intermediate" to "Средний", "expert" to "Опытный")
    val categoryRu = mapOf(
        "strength" to "Сила", "stretching" to "Растяжка", "plyometrics" to "Плиометрика",
        "powerlifting" to "Пауэрлифтинг", "olympic weightlifting" to "Тяжёлая атлетика",
        "strongman" to "Стронгмен", "cardio" to "Кардио"
    )

    data class Group(val id: String, val title: String, val muscles: List<String>)

    val groups = listOf(
        Group("all", "Все", emptyList()),
        Group("chest", "Грудь", listOf("chest")),
        Group("back", "Спина", listOf("lats", "middle back", "lower back", "traps")),
        Group("shoulders", "Плечи", listOf("shoulders")),
        Group("arms", "Руки", listOf("biceps", "triceps", "forearms")),
        Group("legs", "Ноги", listOf("quadriceps", "hamstrings", "calves", "glutes", "adductors", "abductors")),
        Group("abs", "Пресс", listOf("abdominals")),
        Group("stretch", "Растяжка", emptyList())
    )

    fun muscles(list: List<String>): String = list.joinToString(", ") { muscleRu[it] ?: it }

    private fun norm(t: String) = t.lowercase().replace('ё', 'е')

    /** Поисковая строка из названия упражнения в программе */
    fun query(name: String): String {
        val stop = setOf("с", "на", "в", "к", "и", "лёжа", "лежа", "сидя", "стоя")
        return norm(name).split(Regex("[^\\p{L}\\p{N}]+"))
            .filter { it.length > 1 && it !in stop }
            .take(2)
            .joinToString(" ")
    }

    fun matches(e: LibExercise, q: String): Boolean {
        val words = norm(q).split(' ').filter { it.isNotBlank() }
        if (words.isEmpty()) return true
        val hay = norm(e.r + " " + e.n)
        return words.all { hay.contains(it) }
    }
}

@Composable
fun LibraryScreen(store: Store, initialQuery: String = "", onClose: (() -> Unit)? = null) {
    val ctx = LocalContext.current
    val all = remember { Library.all(ctx) }
    var query by remember { mutableStateOf(initialQuery) }
    var group by remember { mutableStateOf("all") }
    var selected by remember { mutableStateOf<LibExercise?>(null) }

    val results = remember(query, group) {
        val g = Library.groups.firstOrNull { it.id == group }
        all.filter { e ->
            val okGroup = when {
                group == "stretch" -> e.c == "stretching"
                g != null && g.muscles.isNotEmpty() -> e.p.any { it in g.muscles }
                else -> true
            }
            okGroup && Library.matches(e, query)
        }
    }

    LazyColumn(
        Modifier
            .fillMaxSize()
            .background(C.bg)
            .padding(horizontal = 18.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
        contentPadding = PaddingValues(bottom = 120.dp)
    ) {
        item {
            Spacer(Modifier.height(10.dp))
            Row(verticalAlignment = Alignment.Bottom) {
                Column(Modifier.weight(1f)) {
                    BrandLabel()
                    BigTitle("Справочник")
                }
                if (onClose != null) {
                    IconButton(onClick = onClose) {
                        Icon(Icons.Filled.Close, contentDescription = "Закрыть", tint = C.ink)
                    }
                }
            }
        }
        item {
            Row(
                Modifier
                    .fillMaxWidth()
                    .height(46.dp)
                    .clip(CircleShape)
                    .background(Color.White)
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Filled.Search, contentDescription = null, tint = C.muted, modifier = Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
                Box(Modifier.weight(1f)) {
                    if (query.isEmpty()) {
                        Text("Поиск: ${all.size} упражнений", color = C.muted, fontSize = 16.sp)
                    }
                    BasicTextField(
                        value = query,
                        onValueChange = { query = it },
                        singleLine = true,
                        textStyle = TextStyle(color = C.ink, fontSize = 16.sp),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
                if (query.isNotEmpty()) {
                    Icon(Icons.Filled.Close, contentDescription = "Очистить", tint = C.muted,
                        modifier = Modifier
                            .size(20.dp)
                            .clickable { query = "" })
                }
            }
        }
        item {
            Row(
                Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Library.groups.forEach { g ->
                    val on = g.id == group
                    Box(
                        Modifier
                            .height(34.dp)
                            .clip(CircleShape)
                            .background(if (on) C.ink else Color.White)
                            .clickable { group = g.id }
                            .padding(horizontal = 14.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(g.title, color = if (on) Color.White else C.ink, fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
        item {
            Text("Найдено: ${results.size}", color = C.muted, fontSize = 12.sp)
        }
        items(results, key = { it.id }) { e ->
            LibRow(e) { selected = e }
        }
        item {
            Text(
                "Фото и описания: free-exercise-db (общественное достояние). Фото загружаются из интернета и сохраняются на телефоне.",
                color = C.muted, fontSize = 11.sp, modifier = Modifier.padding(top = 8.dp)
            )
        }
    }

    selected?.let { e ->
        LibDetailDialog(store, e) { selected = null }
    }
}

@Composable
private fun LibRow(e: LibExercise, onClick: () -> Unit) {
    val ctx = LocalContext.current
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(Color.White)
            .clickable { onClick() }
            .padding(10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        AsyncImage(
            model = e.imageUrls.firstOrNull(),
            imageLoader = Library.images(ctx),
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier
                .size(width = 66.dp, height = 48.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(C.soft)
        )
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(e.r, color = C.ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 2)
            val eq = if (e.e.isEmpty()) "" else " · " + (Library.equipmentRu[e.e] ?: e.e)
            Text(Library.muscles(e.p) + eq, color = C.muted, fontSize = 12.sp, maxLines = 1)
        }
        Text("›", color = C.muted, fontSize = 20.sp)
    }
}

/** Два фото сменяют друг друга — получается движение */
@Composable
private fun FlipImages(urls: List<String>, modifier: Modifier = Modifier) {
    val ctx = LocalContext.current
    var index by remember { mutableStateOf(0) }
    LaunchedEffect(urls) {
        while (urls.size > 1) {
            delay(900)
            index = (index + 1) % urls.size
        }
    }
    Box(modifier, contentAlignment = Alignment.Center) {
        urls.forEachIndexed { i, u ->
            AsyncImage(
                model = u,
                imageLoader = Library.images(ctx),
                contentDescription = null,
                contentScale = ContentScale.Fit,
                modifier = Modifier
                    .fillMaxSize()
                    .alpha(if (i == index) 1f else 0f)
            )
        }
    }
}

@Composable
private fun LibDetailDialog(store: Store, e: LibExercise, onClose: () -> Unit) {
    val ctx = LocalContext.current
    var addMenu by remember { mutableStateOf(false) }
    var ru by remember(e.id) { mutableStateOf(AutoTranslator.cached(ctx, e.id, e.i.size)) }
    var showOriginal by remember { mutableStateOf(false) }
    var translating by remember { mutableStateOf(false) }
    var retry by remember { mutableStateOf(0) }

    LaunchedEffect(e.id, retry) {
        if (ru == null && e.i.isNotEmpty()) {
            translating = true
            ru = AutoTranslator.translate(ctx, e.id, e.i)
            translating = false
        }
    }

    Dialog(onDismissRequest = onClose, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Column(
            Modifier
                .fillMaxSize()
                .background(C.bg)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 18.dp, vertical = 20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Row(verticalAlignment = Alignment.Top) {
                Column(Modifier.weight(1f)) {
                    Text(e.r, color = C.ink, fontSize = 26.sp, fontWeight = FontWeight.SemiBold)
                    Text(e.n, color = C.muted, fontSize = 13.sp)
                }
                IconButton(onClick = onClose) {
                    Icon(Icons.Filled.Close, contentDescription = "Закрыть", tint = C.ink)
                }
            }

            FlipImages(
                e.imageUrls,
                Modifier
                    .fillMaxWidth()
                    .height(230.dp)
                    .clip(RoundedCornerShape(22.dp))
                    .background(Color.White)
            )

            Row(
                Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                Library.levelRu[e.l]?.let { Tag(it) }
                if (e.e.isNotEmpty()) Tag(Library.equipmentRu[e.e] ?: e.e)
                Library.categoryRu[e.c]?.let { Tag(it) }
            }

            Column(Modifier.fillMaxWidth().lightCard(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                TechLabel("Мышцы")
                MuscleMap(e.p.toSet(), e.s.toSet(), Modifier.fillMaxWidth().height(220.dp))
                Legend(C.orange, "Основные: " + Library.muscles(e.p))
                if (e.s.isNotEmpty()) Legend(C.amber.copy(alpha = 0.55f), "Помогают: " + Library.muscles(e.s))
            }

            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(Modifier.weight(1f)) {
                    PrimaryButton("+ В тренировку") { addMenu = true }
                    DropdownMenu(expanded = addMenu, onDismissRequest = { addMenu = false }) {
                        store.workouts.forEach { w ->
                            DropdownMenuItem(
                                text = { Text(String.format("%02d · %s", w.number, w.title)) },
                                onClick = {
                                    addMenu = false
                                    store.addExercise(w.id, e.r)
                                    android.widget.Toast.makeText(ctx, "Добавлено в «${w.title}»",
                                        android.widget.Toast.LENGTH_SHORT).show()
                                }
                            )
                        }
                    }
                }
                Box(Modifier.weight(1f)) {
                    PrimaryButton("▶ Видео", dark = true) {
                        openUrl(ctx, "https://www.youtube.com/results?search_query=" + Uri.encode(e.r + " техника"))
                    }
                }
            }

            if (e.i.isNotEmpty()) {
                Column(Modifier.fillMaxWidth().lightCard(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.weight(1f)) {
                            TechLabel(if (ru != null && !showOriginal) "Как делать" else "Как делать (англ.)")
                        }
                        when {
                            translating -> CircularProgressIndicator(color = C.orange, strokeWidth = 2.dp,
                                modifier = Modifier.size(16.dp))
                            ru != null -> Text(if (showOriginal) "По-русски" else "Оригинал", color = C.orange,
                                fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.clickable { showOriginal = !showOriginal })
                            else -> Text("Перевести", color = C.orange, fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.clickable { retry++ })
                        }
                    }
                    val steps = (if (showOriginal) null else ru) ?: e.i
                    steps.forEachIndexed { idx, line ->
                        Row {
                            Text("${idx + 1}", color = C.orange, fontSize = 12.sp, fontWeight = FontWeight.Bold,
                                fontFamily = FontFamily.Monospace, modifier = Modifier.width(20.dp))
                            Text(line, color = C.ink, fontSize = 14.sp)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun Tag(t: String) {
    Box(
        Modifier
            .clip(CircleShape)
            .background(Color.White)
            .padding(horizontal = 10.dp, vertical = 6.dp)
    ) {
        Text(t, color = C.ink, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun Legend(c: Color, t: String) {
    Row(verticalAlignment = Alignment.Top) {
        Box(
            Modifier
                .padding(top = 4.dp)
                .size(10.dp)
                .clip(RoundedCornerShape(3.dp))
                .background(c)
        )
        Spacer(Modifier.width(6.dp))
        Text(t, color = C.ink.copy(alpha = 0.8f), fontSize = 12.sp)
    }
}

// Схема мышц: силуэт 100×200, овалы мышц

private class Spot(val muscle: String, val x: Float, val y: Float, val rx: Float, val ry: Float)

private fun pair(m: String, dx: Float, y: Float, rx: Float, ry: Float) =
    listOf(Spot(m, 50 - dx, y, rx, ry), Spot(m, 50 + dx, y, rx, ry))

private val frontSpots: List<Spot> =
    listOf(Spot("neck", 50f, 25f, 4f, 4f), Spot("traps", 50f, 30f, 10f, 3f)) +
        pair("shoulders", 17f, 36f, 7f, 6f) +
        pair("chest", 8f, 43f, 8f, 6.5f) +
        pair("biceps", 23f, 54f, 4.5f, 9f) +
        pair("forearms", 26f, 76f, 4f, 11f) +
        listOf(Spot("abdominals", 50f, 66f, 8f, 15f)) +
        pair("abductors", 15f, 96f, 3.5f, 7f) +
        pair("adductors", 4f, 108f, 3f, 11f) +
        pair("quadriceps", 9f, 118f, 6f, 19f) +
        pair("calves", 9f, 160f, 4.5f, 14f)

private val backSpots: List<Spot> =
    listOf(
        Spot("neck", 50f, 25f, 4f, 4f), Spot("traps", 50f, 34f, 13f, 8f),
        Spot("middle back", 50f, 50f, 6f, 8f), Spot("lower back", 50f, 74f, 7f, 7f)
    ) +
        pair("shoulders", 17f, 36f, 7f, 6f) +
        pair("lats", 11f, 56f, 6.5f, 13f) +
        pair("triceps", 23f, 54f, 4.5f, 9f) +
        pair("forearms", 26f, 76f, 4f, 11f) +
        pair("glutes", 8f, 93f, 8f, 8f) +
        pair("hamstrings", 9f, 122f, 6f, 17f) +
        pair("calves", 9f, 158f, 5f, 13f)

@Composable
fun MuscleMap(primary: Set<String>, secondary: Set<String>, modifier: Modifier = Modifier) {
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(24.dp, Alignment.CenterHorizontally)) {
        Figure(frontSpots, primary, secondary, "Спереди")
        Figure(backSpots, primary, secondary, "Сзади")
    }
}

@Composable
private fun Figure(spots: List<Spot>, primary: Set<String>, secondary: Set<String>, title: String) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Canvas(
            Modifier
                .weight(1f)
                .aspectRatio(0.5f)
        ) {
            val sx = size.width / 100f
            val sy = size.height / 200f
            val body = Color.Black.copy(alpha = 0.05f)
            fun rr(x: Float, y: Float, w: Float, h: Float) {
                drawRoundRect(body, Offset(x * sx, y * sy), Size(w * sx, h * sy), CornerRadius(6 * sx, 6 * sx))
            }
            drawOval(body, Offset(41 * sx, 2 * sy), Size(18 * sx, 20 * sy))
            rr(31f, 28f, 38f, 66f)
            rr(16f, 30f, 11f, 62f)
            rr(73f, 30f, 11f, 62f)
            rr(33f, 90f, 16f, 104f)
            rr(51f, 90f, 16f, 104f)
            spots.forEach { s ->
                val c = when (s.muscle) {
                    in primary -> C.orange
                    in secondary -> C.amber.copy(alpha = 0.55f)
                    else -> Color.Black.copy(alpha = 0.07f)
                }
                drawOval(c, Offset((s.x - s.rx) * sx, (s.y - s.ry) * sy), Size(s.rx * 2 * sx, s.ry * 2 * sy))
            }
        }
        Text(title, color = C.muted, fontSize = 11.sp)
    }
}

// Автоперевод инструкций на русский (сохраняется на телефоне)
object AutoTranslator {
    private fun file(ctx: Context, id: String): java.io.File {
        val d = ctx.cacheDir.resolve("exercise_ru")
        d.mkdirs()
        return d.resolve("$id.json")
    }

    fun cached(ctx: Context, id: String, count: Int): List<String>? = try {
        val f = file(ctx, id)
        if (!f.exists()) null
        else Json.decodeFromString<List<String>>(f.readText()).takeIf { it.size == count }
    } catch (e: Exception) {
        null
    }

    suspend fun translate(ctx: Context, id: String, lines: List<String>): List<String>? =
        kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            try {
                val out = lines.map { translateOne(it) ?: return@withContext null }
                file(ctx, id).writeText(Json.encodeToString(out))
                out
            } catch (e: Exception) {
                null
            }
        }

    private fun translateOne(text: String): String? {
        val url = java.net.URL(
            "https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=ru&dt=t&q=" +
                java.net.URLEncoder.encode(text, "UTF-8")
        )
        val conn = url.openConnection() as java.net.HttpURLConnection
        conn.connectTimeout = 10000
        conn.readTimeout = 10000
        return try {
            val body = conn.inputStream.bufferedReader().use { it.readText() }
            val root = Json.parseToJsonElement(body) as kotlinx.serialization.json.JsonArray
            val parts = root[0] as kotlinx.serialization.json.JsonArray
            val sb = StringBuilder()
            for (p in parts) {
                val arr = p as? kotlinx.serialization.json.JsonArray ?: continue
                val prim = arr.getOrNull(0) as? kotlinx.serialization.json.JsonPrimitive ?: continue
                if (prim.isString) sb.append(prim.content)
            }
            sb.toString().ifBlank { null }
        } finally {
            conn.disconnect()
        }
    }
}
