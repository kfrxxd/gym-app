package com.odiljon.sportwith

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object C {
    val orange = Color(0xFFFF6B00)
    val amber = Color(0xFFFF9E29)
    val bg = Color(0xFFF1EFEA)
    val ink = Color(0xFF141417)
    val muted = Color(0x73141417)
    val soft = Color(0x0D000000)
    val grad: Brush = Brush.linearGradient(listOf(Color(0xFFFF9E29), Color(0xFFFF6B00)))
}

enum class Tab { PROGRAM, HACKS, LIBRARY, STATS }

@Composable
fun App(store: Store) {
    MaterialTheme(
        colorScheme = lightColorScheme(
            primary = C.orange,
            onPrimary = Color.Black,
            background = C.bg,
            surface = Color.White,
            onSurface = C.ink
        )
    ) {
        var tab by remember { mutableStateOf(Tab.PROGRAM) }
        var openId by remember { mutableStateOf<String?>(null) }

        Box(
            Modifier
                .fillMaxSize()
                .background(C.bg)
        ) {
            val id = openId
            if (id != null && store.workout(id) != null) {
                BackHandler { openId = null }
                WorkoutScreen(store, id, onBack = { openId = null })
            } else {
                when (tab) {
                    Tab.PROGRAM -> HomeScreen(store, onOpen = { openId = it })
                    Tab.HACKS -> HacksScreen(store)
                    Tab.LIBRARY -> LibraryScreen(store)
                    Tab.STATS -> StatsScreen(store)
                }
                FloatingBar(
                    tab = tab,
                    onTab = { tab = it },
                    onPlay = {
                        store.nextWorkout?.let {
                            tab = Tab.PROGRAM
                            openId = it.id
                        }
                    },
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .padding(horizontal = 18.dp, vertical = 14.dp)
                )
            }
            if (store.alarmRinging) {
                AlarmScreen(store.restName) { store.stopAlarm() }
            }
        }
    }
}

@Composable
fun FloatingBar(tab: Tab, onTab: (Tab) -> Unit, onPlay: () -> Unit, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Row(
            Modifier
                .shadow(12.dp, CircleShape)
                .clip(CircleShape)
                .background(C.ink)
                .padding(6.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            BarButton(tab == Tab.PROGRAM, Icons.Filled.Home, "Программа") { onTab(Tab.PROGRAM) }
            BarButton(tab == Tab.HACKS, Icons.Filled.PlayArrow, "Лайфхаки") { onTab(Tab.HACKS) }
            BarButton(tab == Tab.LIBRARY, Icons.Filled.Search, "База") { onTab(Tab.LIBRARY) }
            BarButton(tab == Tab.STATS, Icons.Filled.DateRange, "Прогресс") { onTab(Tab.STATS) }
        }
        Spacer(Modifier.weight(1f))
        Box(
            Modifier
                .size(60.dp)
                .shadow(12.dp, CircleShape)
                .clip(CircleShape)
                .background(C.grad)
                .clickable { onPlay() },
            contentAlignment = Alignment.Center
        ) {
            Icon(Icons.Filled.PlayArrow, contentDescription = "Следующая тренировка", tint = Color.Black,
                modifier = Modifier.size(30.dp))
        }
    }
}

@Composable
private fun BarButton(selected: Boolean, icon: ImageVector, title: String, onClick: () -> Unit) {
    Row(
        Modifier
            .height(46.dp)
            .clip(CircleShape)
            .background(if (selected) C.bg else Color.Transparent)
            .clickable { onClick() }
            .padding(horizontal = if (selected) 13.dp else 10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(icon, contentDescription = title, tint = if (selected) C.ink else Color.White.copy(alpha = 0.7f),
            modifier = Modifier.size(20.dp))
        if (selected) {
            Spacer(Modifier.width(6.dp))
            Text(title, color = C.ink, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, softWrap = false)
        }
    }
}

@Composable
fun TechLabel(text: String, color: Color = C.muted) {
    Text(
        text.uppercase(),
        fontSize = 11.sp,
        fontWeight = FontWeight.SemiBold,
        fontFamily = FontFamily.Monospace,
        letterSpacing = 1.5.sp,
        color = color
    )
}

@Composable
fun BrandLabel() {
    Text("SPORTWITH", color = C.orange, fontSize = 13.sp, fontWeight = FontWeight.Black, letterSpacing = 3.sp)
}

@Composable
fun BigTitle(text: String, color: Color = C.ink, size: Int = 38) {
    Text(text, color = color, fontSize = size.sp, fontWeight = FontWeight.SemiBold,
        letterSpacing = (-1).sp, lineHeight = (size + 4).sp)
}

fun Modifier.lightCard(radius: Dp = 26.dp): Modifier =
    this
        .shadow(6.dp, RoundedCornerShape(radius), ambientColor = Color(0x22000000), spotColor = Color(0x22000000))
        .clip(RoundedCornerShape(radius))
        .background(Color.White)
        .padding(18.dp)

fun Modifier.darkCard(radius: Dp = 28.dp): Modifier =
    this
        .clip(RoundedCornerShape(radius))
        .background(C.ink)
        .padding(20.dp)

@Composable
fun CheckSquare(done: Boolean, dark: Boolean, size: Dp = 40.dp, onClick: (() -> Unit)? = null) {
    val shape = RoundedCornerShape(size * 0.3f)
    var m = Modifier
        .size(size)
        .clip(shape)
    m = if (done) m.background(C.grad)
    else m
        .background(if (dark) Color.White.copy(alpha = 0.1f) else C.soft)
        .border(1.dp, if (dark) Color.White.copy(alpha = 0.18f) else Color(0x14000000), shape)
    if (onClick != null) m = m.clickable { onClick() }
    Box(m, contentAlignment = Alignment.Center) {
        Icon(
            Icons.Filled.Check, contentDescription = null,
            tint = if (done) Color.Black else if (dark) Color.White.copy(alpha = 0.35f) else C.muted,
            modifier = Modifier.size(size * 0.5f)
        )
    }
}

@Composable
fun BlockColumns(heights: List<Int>, filled: Int, size: Dp = 26.dp, base: Color = Color.White.copy(alpha = 0.12f)) {
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.Bottom) {
        var offset = 0
        heights.forEach { h ->
            val start = offset
            offset += h
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                for (r in 0 until h) {
                    val index = start + (h - 1 - r)
                    val m = Modifier
                        .size(size)
                        .clip(RoundedCornerShape(7.dp))
                    Box(if (index < filled) m.background(C.grad) else m.background(base))
                }
            }
        }
    }
}

@Composable
fun PrimaryButton(text: String, modifier: Modifier = Modifier, dark: Boolean = false, onClick: () -> Unit) {
    val bgMod = if (dark) Modifier.background(C.ink) else Modifier.background(C.grad)
    Box(
        modifier
            .fillMaxWidth()
            .height(58.dp)
            .clip(RoundedCornerShape(20.dp))
            .then(bgMod)
            .clickable { onClick() },
        contentAlignment = Alignment.Center
    ) {
        Text(text, color = if (dark) Color.White else Color.Black, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
fun Pill(text: String, dark: Boolean = true, onClick: () -> Unit) {
    Box(
        Modifier
            .height(38.dp)
            .clip(CircleShape)
            .background(if (dark) Color.White.copy(alpha = 0.12f) else Color.Black.copy(alpha = 0.06f))
            .clickable { onClick() }
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(text, color = if (dark) Color.White else C.ink, fontSize = 15.sp, fontWeight = FontWeight.Bold)
    }
}

fun russianDayTitle(): String {
    val s = SimpleDateFormat("EEEE, d", Locale("ru")).format(Date())
    return s.replaceFirstChar { it.uppercase() }
}

fun russianDate(ms: Long, pattern: String = "d MMMM yyyy"): String =
    SimpleDateFormat(pattern, Locale("ru")).format(Date(ms))

@Suppress("unused")
val noRipple = MutableInteractionSource()
