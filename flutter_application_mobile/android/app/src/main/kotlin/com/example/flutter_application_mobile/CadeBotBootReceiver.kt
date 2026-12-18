package com.example.flutter_application_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

class CadeBotBootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context?, intent: Intent?) {
        if (intent?.action == Intent.ACTION_BOOT_COMPLETED && context != null) {
            if (!CadeBotWakeWordService.isAutoEnabled(context)) {
                Log.d("CadeBotBootReceiver", "SOS tự động đang tắt, không khởi động service.")
                return
            }
            Log.d("CadeBotBootReceiver", "Boot completed detected. Starting CadeBotWakeWordService...")
            val serviceIntent = Intent(context, CadeBotWakeWordService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        }
    }
}
