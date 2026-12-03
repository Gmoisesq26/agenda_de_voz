
package com.example.agenda_de_voz

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class AlarmaReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {

        if (intent?.action != AlarmaService.ACTION_START) {
            return
        }

        val servicio = Intent(
            context,
            AlarmaService::class.java
        ).apply {
            action = AlarmaService.ACTION_START
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(servicio)
            } else {
                context.startService(servicio)
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }
}
