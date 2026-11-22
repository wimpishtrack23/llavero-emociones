package com.llavero.llavero_emociones

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

// La conexion Bluetooth y la alarma viven en LlaveroBt, LlaveroAlarma y LlaveroServicio.
class MainActivity : FlutterActivity() {
    override fun onStart() {
        super.onStart()
        LlaveroAviso.appVisible = true
    }
    override fun onStop() {
        LlaveroAviso.appVisible = false
        super.onStop()
    }
    private val canal = "llavero/bt"
    private val canalEventos = "llavero/bt_eventos"
    private val main = Handler(Looper.getMainLooper())

    private var sink: EventChannel.EventSink? = null
    private var permisoPendiente: MethodChannel.Result? = null
    private var permisoNotifPendiente: MethodChannel.Result? = null
    private val escucha: (String) -> Unit = { t -> main.post { sink?.success(t) } }

    private fun adaptador(): BluetoothAdapter? =
        (getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager).adapter

    private fun tienePermiso(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                (checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED &&
                        checkSelfPermission(Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED)

    private fun tienePermisoNotif(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    private fun pedirPermiso(result: MethodChannel.Result) {
        if (tienePermiso()) {
            result.success(true)
            return
        }
        permisoPendiente = result
        requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.BLUETOOTH_SCAN), 77)
    }

    private fun pedirPermisoNotif(result: MethodChannel.Result) {
        if (tienePermisoNotif()) {
            result.success(true)
            return
        }
        permisoNotifPendiente = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 78)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 77) {
            val ok = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            permisoPendiente?.success(ok)
            permisoPendiente = null
        }
        if (requestCode == 78) {
            val ok = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            permisoNotifPendiente?.success(ok)
            permisoNotifPendiente = null
        }
    }

    // Si la app se abre desde la alarma, se enciende la pantalla y se muestra sobre el bloqueo.
    @Suppress("DEPRECATION")
    private fun sobreBloqueo(i: Intent?) {
        if (i?.getBooleanExtra("alarma", false) == true) {
            if (Build.VERSION.SDK_INT >= 27) {
                setShowWhenLocked(true)
                setTurnScreenOn(true)
            } else {
                window.addFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        sobreBloqueo(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        sobreBloqueo(intent)
    }

    override fun onDestroy() {
        LlaveroBt.escuchas.remove(escucha)
        super.onDestroy()
    }

    // Si el servicio ya conecto, esto responde true al instante.
    private fun conectar(direccion: String, result: MethodChannel.Result) {
        Thread {
            val error = LlaveroBt.conectar(this, direccion)
            main.post {
                if (error == null) result.success(true) else result.error("conexion", error, null)
            }
        }.start()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, canalEventos).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink?) {
                    sink = events
                    LlaveroBt.escuchas.remove(escucha)
                    LlaveroBt.escuchas.add(escucha)
                }
                override fun onCancel(args: Any?) {
                    sink = null
                    LlaveroBt.escuchas.remove(escucha)
                }
            }
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, canal).setMethodCallHandler { call, result ->
            when (call.method) {
                "permiso" -> pedirPermiso(result)
                "permisoNotif" -> pedirPermisoNotif(result)
                "encendido" -> result.success(adaptador()?.isEnabled == true)
                "emparejados" -> {
                    try {
                        val lista = adaptador()?.bondedDevices?.map {
                            mapOf("nombre" to (it.name ?: ""), "direccion" to it.address)
                        } ?: emptyList()
                        result.success(lista)
                    } catch (e: SecurityException) {
                        result.error("permiso", "Falta el permiso de Bluetooth", null)
                    }
                }
                "conectar" -> {
                    val dir = call.argument<String>("direccion")
                    if (dir == null) result.error("args", "Falta la direccion", null) else conectar(dir, result)
                }
                "enviar" -> {
                    result.success(LlaveroBt.enviar(call.argument<String>("texto") ?: ""))
                }
                "desconectar" -> {
                    LlaveroBt.cerrar()
                    LlaveroBt.guardarDireccion(this, null)
                    result.success(true)
                }
                "ajustes" -> {
                    startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                    result.success(true)
                }
                "servicio" -> {
                    try {
                        val activo = call.argument<Boolean>("activo") ?: true
                        val i = Intent(this, LlaveroServicio::class.java)
                        if (activo) {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(i)
                            else startService(i)
                        } else {
                            stopService(i)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "alarma" -> {
                    try {
                        LlaveroAlarma.sonar(
                            this,
                            call.argument<String>("titulo") ?: "ALERTA",
                            call.argument<String>("texto") ?: ""
                        )
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "alarmaOff" -> {
                    LlaveroAlarma.parar(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}