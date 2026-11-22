package com.llavero.llavero_emociones

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

// Arranca el servicio al encender el celular o actualizar la app, y atiende el boton "Detener".
class LlaveroReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> {
                try {
                    val i = Intent(context, LlaveroServicio::class.java)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(i)
                    else context.startService(i)
                } catch (_: Exception) {}
            }
            "llavero.DETENER" -> LlaveroAlarma.parar(context)
        }
    }
}