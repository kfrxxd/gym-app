package com.odiljon.sportwith

import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Экран будильника поверх блокировки: большая кнопка «СТОП» */
class AlarmActivity : ComponentActivity() {

    private val handler = android.os.Handler(android.os.Looper.getMainLooper())
    private val check = object : Runnable {
        override fun run() {
            if (!isRinging()) finish() else handler.postDelayed(this, 1000)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        @Suppress("DEPRECATION")
        window.addFlags(
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
        )
        val name = intent.getStringExtra("name") ?: ""
        setContent {
            AlarmScreen(name) {
                stopAlarmEverywhere(this)
                finish()
            }
        }
        handler.postDelayed(check, 1500)
        handler.postDelayed({ finish() }, 70_000)
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    private fun isRinging(): Boolean = try {
        val nm = getSystemService(NotificationManager::class.java)
        nm?.activeNotifications?.any { it.id == ALARM_NOTIFICATION_ID } == true
    } catch (e: Exception) {
        false
    }
}

@Composable
fun AlarmScreen(name: String, onStop: () -> Unit) {
    Box(
        Modifier
            .fillMaxSize()
            .background(Color(0xF0000000))
            .clickable { onStop() },
        contentAlignment = Alignment.Center
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(26.dp),
            modifier = Modifier.padding(30.dp)
        ) {
            Text("Отдых окончен", color = Color.White, fontSize = 34.sp, fontWeight = FontWeight.SemiBold)
            if (name.isNotEmpty()) {
                Text("Следующий подход: $name", color = Color.White.copy(alpha = 0.7f), fontSize = 17.sp,
                    textAlign = TextAlign.Center)
            }
            Box(
                Modifier
                    .size(190.dp)
                    .shadow(30.dp, CircleShape, ambientColor = C.orange, spotColor = C.orange)
                    .clip(CircleShape)
                    .background(C.grad)
                    .clickable { onStop() },
                contentAlignment = Alignment.Center
            ) {
                Text("СТОП", color = Color.Black, fontSize = 34.sp, fontWeight = FontWeight.Black)
            }
            Text("Нажми в любом месте", color = Color.White.copy(alpha = 0.5f), fontSize = 13.sp)
        }
    }
}
