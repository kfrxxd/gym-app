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

const val REST_CHANNEL = "rest_sound_v2"
const val TELEGRAM = "@kojnn"
const val TELEGRAM_URL = "https://t.me/kojnn"

object AppState {
    @Volatile
    var foreground = false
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
    val ch = NotificationChannel(REST_CHANNEL, "Таймер отдыха", NotificationManager.IMPORTANCE_HIGH)
    ch.description = "Сигнал, когда отдых между подходами закончился"
    val sound = Uri.parse("android.resource://${ctx.packageName}/${R.raw.timer_sound}")
    val attrs = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()
    ch.setSound(sound, attrs)
    ch.enableVibration(true)
    nm.createNotificationChannel(ch)
}

/** Звук окончания отдыха внутри приложения */
object TimerSound {
    private var player: MediaPlayer? = null

    fun play(ctx: Context) {
        stop()
        try {
            val mp = MediaPlayer.create(ctx, R.raw.timer_sound) ?: return
            mp.setOnCompletionListener { stop() }
            player = mp
            mp.start()
        } catch (_: Exception) {
        }
    }

    fun stop() {
        try {
            player?.stop()
            player?.release()
        } catch (_: Exception) {
        }
        player = null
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
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val pi = if (open != null) android.app.PendingIntent.getActivity(
            context, 2, open, android.app.PendingIntent.FLAG_IMMUTABLE
        ) else null
        val builder = NotificationCompat.Builder(context, REST_CHANNEL)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("Отдых окончен")
            .setContentText("Пора на следующий подход")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
        if (pi != null) builder.setContentIntent(pi)
        NotificationManagerCompat.from(context).notify(7, builder.build())
    }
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
