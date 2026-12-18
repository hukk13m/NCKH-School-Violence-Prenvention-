package com.example.flutter_application_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import com.google.gson.Gson
import com.google.gson.reflect.TypeToken
import org.vosk.Model
import org.vosk.Recognizer
import org.vosk.android.RecognitionListener
import org.vosk.android.SpeechService
import java.io.IOException

class CadeBotWakeWordService : Service(), RecognitionListener {

    private var wakeLock: PowerManager.WakeLock? = null
    private var nativeShakeDetector: NativeShakeDetector? = null
    private var model: Model? = null
    private var speechService: SpeechService? = null
    private var isEnglish: Boolean = false
    private var isProcessing: Boolean = false
    private var mediaPlayer: MediaPlayer? = null
    private var lastTriggerAt: Long = 0L

    companion object {
        private const val TAG = "CadeBotService"
        private const val CHANNEL_ID = "CadebotWakeWordChannel"
        private const val NOTIFICATION_ID = 1001
        private const val TRIGGER_COOLDOWN_MS = 8_000L

        private const val PREFS_NAME = "FlutterSharedPreferences"
        private const val KEY_AUTO_ENABLED = "flutter.sos_auto_enabled_v1"
        private const val KEY_SHAKE_ENABLED = "flutter.sos_auto_shake_enabled_v1"
        private const val KEY_VOICE_ENABLED = "flutter.sos_auto_voice_enabled_v1"

        const val ACTION_CHANGE_LANGUAGE = "com.example.flutter_application_mobile.CHANGE_LANGUAGE"
        const val ACTION_SOS_TRIGGERED_EVENT = "com.example.flutter_application_mobile.SOS_TRIGGERED"
        const val EXTRA_IS_ENGLISH = "is_english"

        var isRunning: Boolean = false
            private set

        var instance: CadeBotWakeWordService? = null
            private set

        var eventSinkListener: ((String) -> Unit)? = null

        @JvmStatic
        fun isAutoEnabled(context: Context): Boolean {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getBoolean(KEY_AUTO_ENABLED, true)
        }
    }

    private val languageReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == ACTION_CHANGE_LANGUAGE) {
                val newLangEn = intent.getBooleanExtra(EXTRA_IS_ENGLISH, false)
                if (newLangEn != isEnglish) {
                    isEnglish = newLangEn
                    Log.d(TAG, "Language changed to isEnglish = $isEnglish. Re-initializing Vosk...")
                    restartVoskEngine()
                }
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        isRunning = true
        acquireWakeLock()
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification("CadeBot đang bảo vệ (Background Lắc & Giọng nói)"))

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_AUTO_ENABLED, true)) {
            Log.d(TAG, "SOS tự động đang tắt, dừng service nền.")
            stopSelf()
            return
        }
        val shakeEnabled = prefs.getBoolean(KEY_SHAKE_ENABLED, true)
        val voiceEnabled = prefs.getBoolean(KEY_VOICE_ENABLED, true)

        // 1. Khởi tạo Cảm biến Lắc 5 lần với Slop Time 350ms (nếu người dùng bật)
        if (shakeEnabled) {
            nativeShakeDetector = NativeShakeDetector(this) {
                Log.d(TAG, "NativeShakeDetector: Lắc 6 lần thành công!")
                triggerSosAndLaunchApp("shake_6_times")
            }
            nativeShakeDetector?.start()
        }

        // 2. Đăng ký Receiver đổi ngôn ngữ từ Flutter
        val filter = IntentFilter(ACTION_CHANGE_LANGUAGE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(languageReceiver, filter, RECEIVER_EXPORTED)
        } else {
            registerReceiver(languageReceiver, filter)
        }

        // 3. Khởi tạo Vosk Engine (nếu người dùng bật nhận diện giọng nói)
        if (voiceEnabled) {
            restartVoskEngine()
        }
    }

    /** Áp dụng cấu hình bật/tắt từng kênh SOS tự động từ Flutter. */
    fun applyAutoSettings(shakeEnabled: Boolean, voiceEnabled: Boolean) {
        if (shakeEnabled) {
            if (nativeShakeDetector == null) {
                nativeShakeDetector = NativeShakeDetector(this) {
                    Log.d(TAG, "NativeShakeDetector: Lắc 6 lần thành công!")
                    triggerSosAndLaunchApp("shake_6_times")
                }
                nativeShakeDetector?.start()
            }
        } else {
            nativeShakeDetector?.stop()
            nativeShakeDetector = null
        }

        if (voiceEnabled) {
            resumeVoiceListening()
        } else {
            stopVosk()
        }
    }

    /** Tạm dừng micro để ưu tiên ghi âm/quay video bằng chứng. */
    fun pauseVoiceListening() {
        try {
            speechService?.stop()
            Log.d(TAG, "Vosk tạm dừng để nhường micro.")
        } catch (e: Exception) {
            Log.e(TAG, "pauseVoiceListening error: ${e.message}")
        }
    }

    /** Bật lại micro sau khi ghi âm/quay video xong. */
    fun resumeVoiceListening() {
        try {
            val service = speechService
            if (service == null) {
                restartVoskEngine()
            } else {
                service.startListening(this)
                Log.d(TAG, "Vosk đã bật lại sau khi nhường micro.")
            }
        } catch (e: Exception) {
            Log.e(TAG, "resumeVoiceListening error: ${e.message}")
            restartVoskEngine()
        }
    }

    private fun acquireWakeLock() {
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = powerManager.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "CadeBotService::WakeLock").apply {
            acquire(10 * 60 * 1000L) // 10 minutes timeout per acquire session
        }
    }

    private fun restartVoskEngine() {
        stopVosk()
        Thread {
            try {
                val loadedModel = VoskModelManager.loadModel(this, isEnglish)
                if (loadedModel != null) {
                    this.model = loadedModel
                    initVoskRecognizer()
                } else {
                    Log.e(TAG, "Vosk model load returned null")
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error loading Vosk model: ${e.message}")
            }
        }.start()
    }

    private fun initVoskRecognizer() {
        try {
            val currentModel = model ?: return
            val commands = if (isEnglish) CadeBotCommandProcessor.COMMANDS_EN else CadeBotCommandProcessor.COMMANDS_VI
            val grammar = CadeBotCommandProcessor.getVoskGrammar(commands)

            val rec = Recognizer(currentModel, 16000.0f, grammar)
            rec.setWords(true)

            speechService = SpeechService(rec, 16000.0f)
            speechService?.startListening(this)
            Log.i(TAG, "Vosk Service đã khởi tạo thành công (EN=$isEnglish)")
        } catch (e: IOException) {
            Log.e(TAG, "Lỗi khởi tạo Recognizer: ${e.message}")
        }
    }

    override fun onResult(hypothesis: String?) {
        if (hypothesis.isNullOrBlank()) return
        try {
            val gson = Gson()
            val mapType = object : TypeToken<Map<String, Any>>() {}.type
            val resultMap: Map<String, Any> = gson.fromJson(hypothesis, mapType) ?: return

            val detectedText = resultMap["text"] as? String ?: ""
            if (detectedText.isEmpty()) return

            val wordItems = parseVoskWords(resultMap["result"])
            val commands = if (isEnglish) CadeBotCommandProcessor.COMMANDS_EN else CadeBotCommandProcessor.COMMANDS_VI
            val result = CadeBotCommandProcessor.findBestMatch(detectedText, wordItems, commands)

            Log.d(
                TAG,
                "Vosk Result: text='$detectedText', matched=${result.command}, " +
                    "similarity=${result.similarity}, confidence=${result.confidence}, score=${result.score}"
            )

            val now = System.currentTimeMillis()
            if (result.isMatched && !isProcessing && now - lastTriggerAt >= TRIGGER_COOLDOWN_MS) {
                isProcessing = true
                lastTriggerAt = now
                Log.d(TAG, "CADEBOT VOICE SOS TRIGGERED! Command='${result.command}', score=${result.score}")
                triggerSosAndLaunchApp("voice_keyword: ${result.command}")
                isProcessing = false
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error parsing Vosk result: ${e.message}")
        }
    }

    private fun parseVoskWords(raw: Any?): List<CadeBotCommandProcessor.VoskWordItem>? {
        val items = raw as? List<*> ?: return null
        return items.mapNotNull { item ->
            val map = item as? Map<*, *> ?: return@mapNotNull null
            val word = map["word"] as? String ?: return@mapNotNull null
            val conf = (map["conf"] as? Number)?.toDouble() ?: return@mapNotNull null
            CadeBotCommandProcessor.VoskWordItem(word, conf)
        }.takeIf { it.isNotEmpty() }
    }

    override fun onPartialResult(hypothesis: String?) {}
    override fun onFinalResult(hypothesis: String?) {}

    override fun onError(e: Exception?) {
        Log.e(TAG, "Vosk Error: ${e?.message}")
    }

    override fun onTimeout() {}

    private fun triggerSosAndLaunchApp(reason: String) {
        Log.d(TAG, "triggerSosAndLaunchApp: reason=$reason")
        // Không phát âm thanh native tại đây: Flutter sẽ mở màn hình SOS,
        // đếm ngược 5 giây rồi mới phát tiếng báo động.

        // Bắn sự kiện sang EventChannel cho Flutter (nếu app đang chạy)
        eventSinkListener?.invoke(reason)

        // Bật Activity Flutter ra trước màn hình để hiển thị SOS + đếm ngược
        try {
            val launchIntent = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                putExtra("sos_triggered", true)
                putExtra("sos_reason", reason)
                putExtra("sos_auto_countdown", true)
            }
            startActivity(launchIntent)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to launch MainActivity from background: ${e.message}")
        }
    }

    private fun playSirenAlarm() {
        try {
            if (mediaPlayer?.isPlaying == true) return
            val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

            mediaPlayer = MediaPlayer().apply {
                setDataSource(applicationContext, alarmUri)
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                isLooping = false
                prepare()
                start()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to play siren alarm: ${e.message}")
        }
    }

    fun stopSirenAlarm() {
        try {
            if (mediaPlayer != null) {
                if (mediaPlayer?.isPlaying == true) {
                    mediaPlayer?.stop()
                }
                mediaPlayer?.reset()
                mediaPlayer?.release()
                mediaPlayer = null
            }
            Log.d(TAG, "Siren alarm stopped.")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to stop siren alarm: ${e.message}")
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "CadeBot SOS Defense Channel",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Lắng nghe câu lệnh SOS giọng nói & Lắc 5 lần khẩn cấp"
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(contentText: String): Notification {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Bảo vệ SOS Khẩn cấp CadeBot")
            .setContentText(contentText)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentIntent(pendingIntent)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .build()
    }

    private fun stopVosk() {
        speechService?.let {
            it.stop()
            it.shutdown()
        }
        speechService = null
    }

    override fun onDestroy() {
        if (instance == this) instance = null
        isRunning = false
        stopSirenAlarm()
        stopVosk()
        nativeShakeDetector?.stop()
        try {
            unregisterReceiver(languageReceiver)
        } catch (_: Exception) {}
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (_: Exception) {}
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
