package com.llavero.llavero_emociones

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.util.Log
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

// Alarma invasiva: tono en bucle al maximo, vibracion continua, pantalla encendida.
object LlaveroAlarma {
    private var player: MediaPlayer? = null
    private var wake: PowerManager.WakeLock? = null

    private fun vibrador(ctx: Context): Vibrator =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S)
            (ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        else
            @Suppress("DEPRECATION") (ctx.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator)

    @Synchronized
    @Suppress("DEPRECATION")
    fun sonar(ctx0: Context, titulo: String, texto: String) {
        Log.d("Llavero", "sonar() llamado, ya suena=" + (player != null))
        if (player != null) return // ya esta sonando
        val ctx = ctx0.applicationContext
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel("llavero_alarma2", "Alertas del llavero", NotificationManager.IMPORTANCE_HIGH)
            ch.description = "Alarma cuando llega una alerta"
            ch.enableVibration(false)
            ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            ch.setSound(null, null)
            nm.createNotificationChannel(ch)
        }
        val abrir = Intent(ctx, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("alarma", true)
        }
        val pi = PendingIntent.getActivity(
            ctx, 2, abrir, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val detener = Intent(ctx, LlaveroReceiver::class.java).setAction("llavero.DETENER")
        val piDetener = PendingIntent.getBroadcast(
            ctx, 3, detener, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(ctx, "llavero_alarma2") else Notification.Builder(ctx)
        b.setSmallIcon(android.R.drawable.ic_dialog_alert)
            .setContentTitle(titulo)
            .setContentText(texto)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .setFullScreenIntent(pi, true)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Detener", piDetener)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            b.setPriority(Notification.PRIORITY_MAX)
        }
        nm.notify(2, b.build())
        Log.d("Llavero", "notificacion publicada")

        try {
            val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.setStreamVolume(AudioManager.STREAM_ALARM, am.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0)
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            mp.setDataSource(ctx, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM))
            mp.isLooping = true
            mp.prepare()
            mp.start()
            Log.d("Llavero", "MediaPlayer iniciado")
            player = mp
        } catch (_: Exception) {}
        try {
            val patron = longArrayOf(0, 800, 400, 800, 400, 800)
            val v = vibrador(ctx)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) v.vibrate(VibrationEffect.createWaveform(patron, 0))
            else v.vibrate(patron, 0)
        } catch (_: Exception) {}
        try {
            val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
            wake = pm.newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
                "llavero:alarma"
            )
            wake?.acquire(60000)
        } catch (_: Exception) {}
    }

    @Synchronized
    fun parar(ctx0: Context) {
        val ctx = ctx0.applicationContext
        try { player?.stop() } catch (_: Exception) {}
        try { player?.release() } catch (_: Exception) {}
        player = null
        try { vibrador(ctx).cancel() } catch (_: Exception) {}
        try { if (wake?.isHeld == true) wake?.release() } catch (_: Exception) {}
        wake = null
        try {
            (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(2)
        } catch (_: Exception) {}
    }
}