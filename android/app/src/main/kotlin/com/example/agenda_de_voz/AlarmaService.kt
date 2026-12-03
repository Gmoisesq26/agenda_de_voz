
package com.example.agenda_de_voz

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.content.pm.ServiceInfo

class AlarmaService : Service() {

    companion object {
        const val ACTION_START =
            "com.example.agenda_de_voz.ALARM_START"

        const val ACTION_STOP =
            "com.example.agenda_de_voz.ALARM_STOP"

        const val ACTION_SNOOZE =
            "com.example.agenda_de_voz.ALARM_SNOOZE"

        const val CHANNEL_ID = "alarma_matutina_nativa"
        const val NOTIFICATION_ID = 7001
    }

    private var reproductor: MediaPlayer? = null
    private var vibrador: Vibrator? = null

    override fun onCreate() {
        super.onCreate()
        crearCanal()
    }

    override fun onStartCommand(
        intent: Intent?,
        flags: Int,
        startId: Int
    ): Int {

        when (intent?.action) {

            ACTION_STOP -> {
                detenerAlarma()
                return START_NOT_STICKY
            }

            ACTION_SNOOZE -> {
                val programada = AlarmaScheduler(this).posponer()

                if (!programada) {
                    detenerAlarma()
                }

                return START_NOT_STICKY
            }

            ACTION_START, null -> {
                iniciarServicio()
                iniciarSonido()
                iniciarVibracion()
            }

            else -> return START_NOT_STICKY
        }

        return START_STICKY
    }

    private fun iniciarServicio() {
        val notificacion = crearNotificacion()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notificacion,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(
                NOTIFICATION_ID,
                notificacion
            )
        }
    }

    private fun iniciarSonido() {
        try {
            detenerSonido()

            val uri = RingtoneManager.getDefaultUri(
                RingtoneManager.TYPE_ALARM
            ) ?: RingtoneManager.getDefaultUri(
                RingtoneManager.TYPE_RINGTONE
            ) ?: return

            reproductor = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(
                            AudioAttributes.CONTENT_TYPE_SONIFICATION
                        )
                        .build()
                )

                setDataSource(this@AlarmaService, uri)
                isLooping = true
                prepare()
                start()
            }

        } catch (e: Exception) {
            e.printStackTrace()
            detenerSonido()
        }
    }

    private fun iniciarVibracion() {
        try {
            vibrador = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = getSystemService(
                    VIBRATOR_MANAGER_SERVICE
                ) as VibratorManager

                manager.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(VIBRATOR_SERVICE) as Vibrator
            }

            val patron = longArrayOf(0, 800, 400, 800, 400)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrador?.vibrate(
                    VibrationEffect.createWaveform(patron, 0)
                )
            } else {
                @Suppress("DEPRECATION")
                vibrador?.vibrate(patron, 0)
            }

        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun detenerSonido() {
        try {
            reproductor?.let {
                if (it.isPlaying) {
                    it.stop()
                }
                it.release()
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }

        reproductor = null
    }

    private fun detenerAlarma() {
        detenerSonido()

        vibrador?.cancel()
        vibrador = null

        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun crearCanal() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val canal = NotificationChannel(
                CHANNEL_ID,
                "Alarma matutina",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alarma continua de Agenda de Voz"
                setSound(null, null)
                enableVibration(false)
            }

            val manager = getSystemService(
                NotificationManager::class.java
            )

            manager.createNotificationChannel(canal)
        }
    }

    
private fun crearNotificacion(): Notification {

    val abrirApp = Intent(
        this,
        MainActivity::class.java
    ).apply {
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or
            Intent.FLAG_ACTIVITY_CLEAR_TOP or
            Intent.FLAG_ACTIVITY_SINGLE_TOP

        putExtra("abrir_alarma", true)
    }

    val pendingAbrir = PendingIntent.getActivity(
        this,
        7002,
        abrirApp,
        PendingIntent.FLAG_UPDATE_CURRENT or
            PendingIntent.FLAG_IMMUTABLE
    )

    return Notification.Builder(this, CHANNEL_ID)
        .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
        .setContentTitle("Agenda de Voz")
        .setContentText("Tu alarma matutina está activa")
        .setCategory(Notification.CATEGORY_ALARM)
        .setVisibility(Notification.VISIBILITY_PUBLIC)
        .setOngoing(true)
        .setContentIntent(pendingAbrir)
        .setFullScreenIntent(pendingAbrir, true)
        .build()
}


    override fun onDestroy() {
        detenerSonido()

        vibrador?.cancel()
        vibrador = null

        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
