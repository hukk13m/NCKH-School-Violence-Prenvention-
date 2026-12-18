package com.example.flutter_application_mobile

import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val METHOD_CHANNEL = "com.example.flutter_application_mobile/cadebot_voice"
    private val EVENT_CHANNEL = "com.example.flutter_application_mobile/cadebot_events"

    private var eventSink: EventChannel.EventSink? = null
    private var pendingSosReason: String? = null
    private var pendingSosAutoCountdown: Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startService" -> {
                    startCadebotService()
                    result.success(true)
                }
                "stopService" -> {
                    stopCadebotService()
                    result.success(true)
                }
                "isServiceRunning" -> {
                    result.success(CadeBotWakeWordService.isRunning)
                }
                "switchLanguage" -> {
                    val isEnglish = call.argument<Boolean>("isEnglish") ?: false
                    switchLanguageInService(isEnglish)
                    result.success(true)
                }
                "stopAlarm" -> {
                    CadeBotWakeWordService.instance?.stopSirenAlarm()
                    result.success(true)
                }
                "pauseVoiceListening" -> {
                    CadeBotWakeWordService.instance?.pauseVoiceListening()
                    result.success(true)
                }
                "resumeVoiceListening" -> {
                    CadeBotWakeWordService.instance?.resumeVoiceListening()
                    result.success(true)
                }
                "applyAutoSettings" -> {
                    val autoEnabled = call.argument<Boolean>("autoEnabled") ?: true
                    val shakeEnabled = call.argument<Boolean>("shakeEnabled") ?: true
                    val voiceEnabled = call.argument<Boolean>("voiceEnabled") ?: true
                    applyAutoSettings(autoEnabled, shakeEnabled, voiceEnabled)
                    result.success(true)
                }
                "consumePendingSosTrigger" -> {
                    val payload = pendingSosReason?.let {
                        mapOf("triggered" to true, "reason" to it, "autoCountdown" to pendingSosAutoCountdown)
                    }
                    pendingSosReason = null
                    pendingSosAutoCountdown = false
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    CadeBotWakeWordService.eventSinkListener = { reason ->
                        runOnUiThread {
                            eventSink?.success(reason)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    CadeBotWakeWordService.eventSinkListener = null
                }
            }
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        checkLaunchIntentForSos(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        checkLaunchIntentForSos(intent)
    }

    private fun checkLaunchIntentForSos(intent: Intent?) {
        if (intent?.getBooleanExtra("sos_triggered", false) == true) {
            val reason = intent.getStringExtra("sos_reason") ?: "background_sos"
            pendingSosReason = reason
            pendingSosAutoCountdown = intent.getBooleanExtra("sos_auto_countdown", true)
            // Tránh xử lý lặp khi activity được giữ lại
            intent.removeExtra("sos_triggered")
            intent.removeExtra("sos_reason")
            intent.removeExtra("sos_auto_countdown")
            eventSink?.success(reason)
        }
    }

    private fun startCadebotService() {
        val serviceIntent = Intent(this, CadeBotWakeWordService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(serviceIntent)
        } else {
            startService(serviceIntent)
        }
    }

    private fun stopCadebotService() {
        val serviceIntent = Intent(this, CadeBotWakeWordService::class.java)
        stopService(serviceIntent)
    }

    private fun switchLanguageInService(isEnglish: Boolean) {
        val intent = Intent(CadeBotWakeWordService.ACTION_CHANGE_LANGUAGE).apply {
            putExtra(CadeBotWakeWordService.EXTRA_IS_ENGLISH, isEnglish)
        }
        sendBroadcast(intent)
    }

    private fun applyAutoSettings(
        autoEnabled: Boolean,
        shakeEnabled: Boolean,
        voiceEnabled: Boolean
    ) {
        if (!autoEnabled) {
            stopCadebotService()
            return
        }

        if (CadeBotWakeWordService.isRunning) {
            CadeBotWakeWordService.instance?.applyAutoSettings(shakeEnabled, voiceEnabled)
        } else {
            startCadebotService()
        }
    }
}
