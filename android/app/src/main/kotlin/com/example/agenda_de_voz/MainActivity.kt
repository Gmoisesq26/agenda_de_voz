
package com.example.agenda_de_voz

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.example.agenda_de_voz/alarma"

    private var abrirAlarmaPendiente = false
    private var canalAlarma: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        abrirAlarmaPendiente =
            intent?.getBooleanExtra("abrir_alarma", false) ?: false

        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        canalAlarma = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        )

        canalAlarma?.setMethodCallHandler { call, result ->

            val scheduler = AlarmaScheduler(this)

            when (call.method) {

                "programarAlarma" -> {
                    val timestamp =
                        call.argument<Number>("timestamp")?.toLong()

                    if (timestamp == null) {
                        result.error(
                            "INVALID_TIMESTAMP",
                            "Fecha inválida",
                            null
                        )
                    } else {
                        try {
                            result.success(scheduler.programar(timestamp))
                        } catch (e: Exception) {
                            result.error("SCHEDULE_ERROR", e.message, null)
                        }
                    }
                }

"programarPrueba" -> {
    val timestamp =
        call.argument<Number>("timestamp")?.toLong()

    if (timestamp == null) {
        result.error(
            "INVALID_TIMESTAMP",
            "Fecha de prueba inválida",
            null
        )
    } else {
        try {
            result.success(scheduler.programarPrueba(timestamp))
        } catch (e: Exception) {
            result.error("TEST_SCHEDULE_ERROR", e.message, null)
        }
    }
}


                "cancelarAlarma" -> {
                    scheduler.cancelar()
                    result.success(true)
                }

                "detenerAlarma" -> {
                    scheduler.detenerServicio()
                    result.success(true)
                }

                "posponerAlarma" -> {
                    try {
                        result.success(scheduler.programarPosponer())
                    } catch (e: Exception) {
                        result.error("SNOOZE_ERROR", e.message, null)
                    }
                }

                "puedeProgramarExactas" -> {
                    result.success(scheduler.puedeProgramarExactas())
                }

                "solicitarPermisoAlarmas" -> {
                    if (
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        !scheduler.puedeProgramarExactas()
                    ) {
                        val permiso = Intent(
                            Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                            Uri.parse("package:$packageName")
                        )

                        startActivity(permiso)
                        result.success(false)
                    } else {
                        result.success(true)
                    }
                }

                "consumirSolicitudAlarma" -> {
                    val pendiente = abrirAlarmaPendiente
                    abrirAlarmaPendiente = false
                    result.success(pendiente)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        val debeAbrir =
            intent.getBooleanExtra("abrir_alarma", false)

        if (debeAbrir) {
            abrirAlarmaPendiente = true

            canalAlarma?.invokeMethod("mostrarAlarma", null)
        }
    }
}
