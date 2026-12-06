package com.odiljon.sportwith

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider

const val REST_CHANNEL = "rest_alarm_v3"
const val ALARM_NOTIFICATION_ID = 7
const val TELEGRAM = "@kojnn"
const val TELEGRAM_URL = "https://t.me/kojnn"

object AppState {
    @Volatile
    var foreground = false

    /** Сообщить открытому приложению, что звонок выключен */
    var alarmStopped: (() -> Unit)? = null
}

class MainActivity : ComponentActivity() {
    override fun onResume() {
        super.onResume()
        AppState.foreground = true
    }

    override fun onPause() {
        super.onPause()
        AppState.foreground = false
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createChannel(this)
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
        val store = Store(applicationContext)
        setContent {
            App(store)
        }
    }
}

fun createChannel(ctx: Context) {
    val nm = ctx.getSystemService(NotificationManager::class.java) ?: return
    nm.deleteNotificationChannel("rest")
    nm.deleteNotificationChannel("rest_sound_v2")
    val ch = NotificationChannel(REST_CHANNEL, "Будильник отдыха", NotificationManager.IMPORTANCE_HIGH)
    ch.description = "Громкий сигнал, когда отдых между подходами закончился"
    val sound = Uri.parse("android.resource://${ctx.packageName}/${R.raw.timer_sound}")
    val attrs = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()
    ch.setSound(sound, attrs)
    ch.enableVibration(true)
    ch.vibrationPattern = longArrayOf(0, 700, 400, 700, 400, 700, 400, 700)
    ch.lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
    nm.createNotificationChannel(ch)
}

/** Звук окончания отдыха внутри приложения */
object TimerSound {
    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private val handler = android.os.Handler(android.os.Looper.getMainLooper())
    private val autoStop = Runnable { stop() }

    /** Громко (громкость будильника), по кругу, с вибрацией — до «Стоп» или 1 минуты */
    fun play(ctx: Context) {
        stop()
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            mp.setDataSource(ctx, Uri.parse("android.resource://${ctx.packageName}/${R.raw.timer_sound}"))
            mp.isLooping = true
            mp.prepare()
            mp.start()
            player = mp
        } catch (_: Exception) {
        }
        try {
            val v = ctx.getSystemService(Vibrator::class.java)
            v?.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 700, 400), 0))
            vibrator = v
        } catch (_: Exception) {
        }
        handler.postDelayed(autoStop, 60_000)
    }

    fun stop() {
        handler.removeCallbacks(autoStop)
        try {
            player?.stop()
            player?.release()
        } catch (_: Exception) {
        }
        player = null
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
        vibrator = null
    }
}

class RestReceiver : BroadcastReceiver() {
    @SuppressLint("MissingPermission")
    override fun onReceive(context: Context, intent: Intent) {
        if (AppState.foreground) return
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) return
        createChannel(context)
        val name = intent.getStringExtra("name") ?: ""
        val alarmScreen = Intent(context, AlarmActivity::class.java)
            .putExtra("name", name)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_USER_ACTION)
        val fullScreen = android.app.PendingIntent.getActivity(
            context, 4, alarmScreen,
            android.app.PendingIntent.FLAG_IMMUTABLE or android.app.PendingIntent.FLAG_UPDATE_CURRENT
        )
        val stop = android.app.PendingIntent.getBroadcast(
            context, 5, Intent(context, StopAlarmReceiver::class.java),
            android.app.PendingIntent.FLAG_IMMUTABLE or android.app.PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = NotificationCompat.Builder(context, REST_CHANNEL)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Отдых окончен")
            .setContentText(if (name.isEmpty()) "Пора на следующий подход" else "Следующий подход: $name")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setFullScreenIntent(fullScreen, true)
            .setContentIntent(fullScreen)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "СТОП", stop)
            .setDeleteIntent(stop)
            .setAutoCancel(true)
            .setTimeoutAfter(60_000)
        val n = builder.build()
        n.flags = n.flags or android.app.Notification.FLAG_INSISTENT
        NotificationManagerCompat.from(context).notify(ALARM_NOTIFICATION_ID, n)
    }
}

/** Кнопка «СТОП» в уведомлении */
class StopAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        stopAlarmEverywhere(context)
    }
}

fun stopAlarmEverywhere(ctx: Context) {
    TimerSound.stop()
    NotificationManagerCompat.from(ctx).cancel(ALARM_NOTIFICATION_ID)
    AppState.alarmStopped?.invoke()
}

fun openUrl(ctx: Context, url: String) {
    try {
        ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    } catch (e: Exception) {
        Toast.makeText(ctx, "Не удалось открыть ссылку", Toast.LENGTH_SHORT).show()
    }
}

fun vibrate(ctx: Context, ms: Long = 350) {
    try {
        val v = ctx.getSystemService(Vibrator::class.java) ?: return
        v.vibrate(VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE))
    } catch (_: Exception) {
    }
}

fun sharePdf(ctx: Context, w: Workout) {
    val file = PdfExporter.make(ctx, w)
    if (file == null) {
        Toast.makeText(ctx, "Не удалось создать PDF", Toast.LENGTH_SHORT).show()
        return
    }
    val uri = FileProvider.getUriForFile(ctx, "com.odiljon.sportwith.files", file)
    val send = Intent(Intent.ACTION_SEND).apply {
        type = "application/pdf"
        putExtra(Intent.EXTRA_STREAM, uri)
        putExtra(Intent.EXTRA_SUBJECT, "SPORTWITH · Тренировка ${two(w.number)}")
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }
    ctx.startActivity(Intent.createChooser(send, "Поделиться тренировкой").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
}

fun shareFile(ctx: Context, file: java.io.File, mime: String, title: String) {
    val uri = FileProvider.getUriForFile(ctx, "com.odiljon.sportwith.files", file)
    val send = Intent(Intent.ACTION_SEND).apply {
        type = mime
        putExtra(Intent.EXTRA_STREAM, uri)
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }
    ctx.startActivity(Intent.createChooser(send, title).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
}
