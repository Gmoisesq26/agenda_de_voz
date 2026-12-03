package com.example.agenda_de_voz

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

class AlarmaScheduler(private val context: Context) {

    companion object {
        private const val PREFS = "agenda_alarma"
        private const val KEY_ALARM_IDS = "alarm_ids"

        private const val SNOOZE_REQUEST_CODE = 8199
        private const val TEST_REQUEST_CODE = 8200
        private const val LEGACY_REQUEST_CODE = 8100

        private const val SNOOZE_MINUTES = 5L
    }

    private val alarmManager =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private val preferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // Programa una alarma diaria identificada por su fecha.
    fun programar(timestamp: Long): Boolean {
        val calendar = Calendar.getInstance().apply {
            timeInMillis = timestamp
        }

        val requestCode =
            calendar.get(Calendar.YEAR) * 10000 +
            (calendar.get(Calendar.MONTH) + 1) * 100 +
            calendar.get(Calendar.DAY_OF_MONTH)

        return programar(timestamp, requestCode)
    }

    // Programa una alarma de prueba independiente.
    fun programarPrueba(timestamp: Long): Boolean {
        return programar(timestamp, TEST_REQUEST_CODE)
    }

    private fun programar(
        timestamp: Long,
        requestCode: Int
    ): Boolean {

        if (timestamp <= System.currentTimeMillis()) return false
        if (!puedeProgramarExactas()) return false

        val intent = Intent(
            context,
            AlarmaReceiver::class.java
        ).apply {
            action = AlarmaService.ACTION_START
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                PendingIntent.FLAG_IMMUTABLE
        )

        val info = AlarmManager.AlarmClockInfo(
            timestamp,
            null
        )

        alarmManager.setAlarmClock(info, pendingIntent)

        guardarIdentificador(requestCode)

        return true
    }

    // Cancela las alarmas diarias, prueba y posposición.
    fun cancelar() {
        val ids = obtenerIdentificadores().toMutableSet()

        ids.add(LEGACY_REQUEST_CODE)
        ids.add(SNOOZE_REQUEST_CODE)
        ids.add(TEST_REQUEST_CODE)

        for (id in ids) {
            cancelarPorIdentificador(id)
        }

        preferences.edit()
            .remove(KEY_ALARM_IDS)
            .apply()
    }

    // Detiene la alarma actual y programa otra en cinco minutos.
    fun posponer(): Boolean {
        detenerServicio()

        val nuevoHorario = System.currentTimeMillis() +
            SNOOZE_MINUTES * 60_000L

        return programar(
            nuevoHorario,
            SNOOZE_REQUEST_CODE
        )
    }

    fun programarPosponer(): Boolean {
        return posponer()
    }

    fun detenerServicio() {
        val intent = Intent(
            context,
            AlarmaService::class.java
        )

        context.stopService(intent)
    }

    fun puedeProgramarExactas(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }
    }

    private fun guardarIdentificador(id: Int) {
        val ids = obtenerIdentificadores().toMutableSet()
        ids.add(id)

        preferences.edit()
            .putStringSet(
                KEY_ALARM_IDS,
                ids.map { it.toString() }.toSet()
            )
            .apply()
    }

    private fun obtenerIdentificadores(): Set<Int> {
        return preferences.getStringSet(
            KEY_ALARM_IDS,
            emptySet()
        )?.mapNotNull { it.toIntOrNull() }?.toSet()
            ?: emptySet()
    }

    private fun cancelarPorIdentificador(id: Int) {
        val intent = Intent(
            context,
            AlarmaReceiver::class.java
        ).apply {
            action = AlarmaService.ACTION_START
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_NO_CREATE or
                PendingIntent.FLAG_IMMUTABLE
        )

        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
    }
}
