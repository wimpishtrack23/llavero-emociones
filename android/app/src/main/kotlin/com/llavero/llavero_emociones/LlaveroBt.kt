package com.llavero.llavero_emociones

import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.Context
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.CopyOnWriteArrayList

// Unica conexion Bluetooth (SPP) con el llavero. La usan el servicio y la app.
object LlaveroBt {
    private val sppUuid: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    private val lock = Any()

    @Volatile private var socket: BluetoothSocket? = null
    @Volatile private var salida: OutputStream? = null

    // Quien quiera enterarse de las lineas que manda el llavero se agrega aqui.
    val escuchas = CopyOnWriteArrayList<(String) -> Unit>()

    fun conectado(): Boolean = socket != null && salida != null

    private fun prefs(ctx: Context) =
        ctx.applicationContext.getSharedPreferences("llavero_nativo", Context.MODE_PRIVATE)

    fun guardarDireccion(ctx: Context, dir: String?) {
        val e = prefs(ctx).edit()
        if (dir == null) e.remove("direccion") else e.putString("direccion", dir)
        e.apply()
    }

    fun direccionGuardada(ctx: Context): String? = prefs(ctx).getString("direccion", null)

    private fun avisar(t: String) {
        for (f in escuchas) {
            try { f(t) } catch (_: Exception) {}
        }
    }

    // Bloqueante: llamar desde un hilo. Devuelve null si conecto, o el mensaje de error.
    fun conectar(ctx: Context, direccion: String): String? {
        synchronized(lock) {
            if (conectado()) return null
            var s: BluetoothSocket? = null
            try {
                val ad = (ctx.applicationContext.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager).adapter
                    ?: throw Exception("Este celular no tiene Bluetooth")
                ad.cancelDiscovery()
                s = ad.getRemoteDevice(direccion).createRfcommSocketToServiceRecord(sppUuid)
                s.connect()
            } catch (e: Exception) {
                try { s?.close() } catch (_: Exception) {}
                return e.message ?: "fallo la conexion"
            }
            val sock = s!!
            socket = sock
            salida = sock.outputStream
            guardarDireccion(ctx, direccion)
            Thread { leer(sock) }.start()
            return null
        }
    }

    private fun leer(s: BluetoothSocket) {
        val buf = ByteArray(256)
        val linea = StringBuilder()
        try {
            val entrada = s.inputStream
            while (true) {
                val n = entrada.read(buf)
                if (n < 0) break
                for (i in 0 until n) {
                    val c = buf[i].toInt().toChar()
                    if (c == '\n') {
                        val t = linea.toString().trim()
                        linea.setLength(0)
                        if (t.isNotEmpty()) avisar(t)
                    } else {
                        linea.append(c)
                    }
                }
            }
        } catch (_: Exception) {
        }
        if (socket === s) {
            cerrar()
            avisar("#DESCONECTADO")
        }
    }

    fun cerrar() {
        val s = socket
        socket = null
        salida = null
        try { s?.close() } catch (_: Exception) {}
    }

    fun enviar(texto: String): Boolean {
        val o = salida ?: return false
        return try {
            o.write(texto.toByteArray())
            o.flush()
            true
        } catch (_: Exception) {
            false
        }
    }
}