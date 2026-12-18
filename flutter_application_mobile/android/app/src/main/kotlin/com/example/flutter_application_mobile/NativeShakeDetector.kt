package com.example.flutter_application_mobile

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import kotlin.math.sqrt

class NativeShakeDetector(
    context: Context,
    private val onShake5Times: () -> Unit
) : SensorEventListener {

    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

    private var shakeCount = 0
    private var firstShakeTime = 0L
    private var lastShakeTime = 0L
    private var cooldownUntil = 0L

    companion object {
        private const val SHAKE_THRESHOLD = 22.0f // m/s^2 (cao hơn để tránh rung lắc thường ngày)
        private const val SHAKE_SLOP_TIME_MS = 350L // Thời gian nghỉ tối thiểu giữa 2 cú lắc
        private const val WINDOW_MS = 3500L // 6 lần lắc phải nằm trong 3.5 giây
        private const val REQUIRED_SHAKES = 6
        private const val COOLDOWN_MS = 8000L
    }

    fun start() {
        accelerometer?.let {
            sensorManager?.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
    }

    fun stop() {
        sensorManager?.unregisterListener(this)
        reset()
    }

    private fun reset() {
        shakeCount = 0
        firstShakeTime = 0L
        lastShakeTime = 0L
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null || event.sensor.type != Sensor.TYPE_ACCELEROMETER) return

        val now = System.currentTimeMillis()
        if (now < cooldownUntil) return

        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]

        val magnitude = sqrt((x * x + y * y + z * z).toDouble()).toFloat()

        if (magnitude >= SHAKE_THRESHOLD) {
            // Kiểm tra thời gian slop 350ms chống đếm dồn ảo do vung tay/bỏ balo
            if (lastShakeTime > 0 && (now - lastShakeTime) < SHAKE_SLOP_TIME_MS) {
                return
            }

            if (firstShakeTime == 0L || (now - firstShakeTime) > WINDOW_MS) {
                firstShakeTime = now
                shakeCount = 0
            }

            lastShakeTime = now
            shakeCount++

            if (shakeCount >= REQUIRED_SHAKES) {
                reset()
                cooldownUntil = now + COOLDOWN_MS
                onShake5Times()
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
