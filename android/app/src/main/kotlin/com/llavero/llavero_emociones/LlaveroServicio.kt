package com.llavero.llavero_emociones

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.bluetooth.BluetoothManager
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log

// Servicio en primer plano: es el dueno de la conexion con el llavero.
// Se conecta solo, escucha las alertas y hace sonar la alarma aunque la app nunca se abra.
class LlaveroServicio : Service() {
    @Volatile private var activo = false
    private var hilo: Thread? = null
    private val regex = Regex("""^\W*(E[123]|A|M)(?:\s*,\s*(\d+))?\W*$""")
    private val escucha: (String) -> Unit = { linea -> procesar(linea) }

    override fun onBind(intent: Intent?): IBinder? = null

    @Suppress("DEPRECATION")
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel("llavero_fijo", "Llavero activo", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val pi = PendingIntent.getActivity(
            this, 1, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(this, "llavero_fijo") else Notification.Builder(this)
        val n = b.setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Llavero de Emociones activo")
            .setContentText("Escuchando alertas")
            .setOngoing(true)
            .setContentIntent(pi)
            .build()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
            } else {
                startForeground(1, n)
            }
        } catch (e: Exception) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (!activo) {
            activo = true
            LlaveroBt.escuchas.add(escucha)
            hilo = Thread { bucle() }.also { it.start() }
        }
        return START_STICKY
    }

    private fun puedeConectar(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED
        ) return false
        val ad = (getSystemService(BLUETOOTH_SERVICE) as BluetoothManager).adapter
        return ad != null && ad.isEnabled
    }

    // Cada 6 s, si no hay conexion, intenta conectar con el llavero guardado.
    private fun bucle() {
        while (activo) {
            try {
                if (!LlaveroBt.conectado()) {
                    Log.d("Llavero", "sin conexion, dir=" + LlaveroBt.direccionGuardada(this) + " puede=" + puedeConectar())
                    val dir = LlaveroBt.direccionGuardada(this)
                    if (dir != null && puedeConectar() && this.getSharedPreferences("FlutterSharedPreferences", android.content.Context.MODE_PRIVATE).getBoolean("flutter.autoConectar", true)) {
                        val err = LlaveroBt.conectar(this, dir)
                        Log.d("Llavero", "conectar: " + (err ?: "OK"))
                        if (err == null) {
                            LlaveroBt.enviar("R\n") // "app lista": el llavero manda lo pendiente
                        }
                    }
                }
            } catch (_: Exception) {}
            try { Thread.sleep(6000) } catch (_: InterruptedException) {}
        }
    }

    private fun procesar(linea: String) {
        Log.d("Llavero", "linea: " + linea)
        val m = regex.find(linea.trim()) ?: return
        val hace = m.groupValues[2].toIntOrNull() ?: 0
        when (m.groupValues[1]) {
            "A" -> if (hace <= 300) {
                LlaveroAlarma.sonar(this, "ALERTA MAXIMA", "El llavero mando una alerta. Abre la app para ver la ubicacion.")
            }
            "E1", "E2", "E3" -> LlaveroAlarma.parar(this)
            "M" -> if (hace <= 300) LlaveroAviso.movimiento(this)
        }
    }

    override fun onDestroy() {
        activo = false
        LlaveroBt.escuchas.remove(escucha)
        hilo?.interrupt()
        super.onDestroy()
    }
}