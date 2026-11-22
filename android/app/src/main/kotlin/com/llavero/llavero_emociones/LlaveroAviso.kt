package com.llavero.llavero_emociones

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

// Aviso normal de movimiento (modo reposo). Sin alarma, sin vibracion en bucle, sin WakeLock.
object LlaveroAviso {
    private const val CANAL = "llavero_movimiento2"
    private const val NOTIF_ID = 4 // 1 = servicio, 2 = alarma

    // true mientras MainActivity esta visible; si es true, Dart ya muestra y registra el aviso.
    @Volatile var appVisible = false

    // Una sola notificacion por rafaga de movimientos.
    private const val ENFRIAMIENTO_MS = 60_000L
    @Volatile private var ultimo = 0L

    private fun reposoActivo(ctx: Context): Boolean =
        ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getBoolean("flutter.reposo", false)

    fun movimiento(ctx0: Context) {
        val ctx = ctx0.applicationContext
        if (appVisible) return
        if (!reposoActivo(ctx)) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return

        val ahora = System.currentTimeMillis()
        if (ahora - ultimo < ENFRIAMIENTO_MS) return
        ultimo = ahora

        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.deleteNotificationChannel("llavero_movimiento")
            nm.createNotificationChannel(
                NotificationChannel(CANAL, "Movimiento del llavero", NotificationManager.IMPORTANCE_HIGH)
            )
        }
        val abrir = Intent(ctx, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pi = PendingIntent.getActivity(
            ctx, 4, abrir, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(ctx, CANAL) else Notification.Builder(ctx)
        b.setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Movimiento detectado")
            .setContentText("El llavero detectó movimiento")
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(pi)
        try { nm.notify(NOTIF_ID, b.build()) } catch (_: Exception) {}
    }
}