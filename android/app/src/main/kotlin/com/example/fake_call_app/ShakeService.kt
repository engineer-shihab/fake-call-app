package com.example.fake_call_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import kotlin.math.sqrt

/**
 * خدمة "الهز لبدء مكالمة". اختيارية ومعطّلة افتراضياً.
 *
 * لماذا خدمة مقدّمة؟ منذ أندرويد 9 لا يصل مستشعر الحركة لتطبيق في الخلفية، والخدمة المقدّمة
 * هي الطريقة المسموحة الوحيدة لذلك. وتفرض أندرويد إشعاراً دائماً لها (نجعله صامتاً وصغيراً).
 *
 * توفير البطارية: المستشعر لا يعمل إلا والشاشة مضاءة، ويُوقف عند إطفائها.
 * وضع "الشاشة المطفأة" الاختياري يمسك WakeLock جزئياً ليبقى المعالج مستيقظاً (أغلى بكثير).
 */
class ShakeService : Service(), SensorEventListener {

    companion object {
        private const val NOTIF_ID = 7101
        private const val CHANNEL = "quick_shake_v1"
        private const val TYPE_SPECIAL_USE = 0x40000000 // ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE (أندرويد 14)

        @Volatile
        var running = false

        fun start(ctx: Context) {
            val i = Intent(ctx, ShakeService::class.java)
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        }

        fun stop(ctx: Context) {
            ctx.stopService(Intent(ctx, ShakeService::class.java))
        }
    }

    private var sm: SensorManager? = null
    private var accel: Sensor? = null
    private var listening = false
    private var wakeLock: PowerManager.WakeLock? = null
    private var screenReceiver: BroadcastReceiver? = null

    // عتبة الهز بوحدة g وكشف: 3 ضربات قوية خلال 1.5 ثانية
    private var threshold = 2.6f
    private var count = 0
    private var firstAt = 0L
    private var lastPeak = 0L
    private var lastFire = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        accel = sm?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        running = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // يجب استدعاء startForeground بسرعة بعد startForegroundService حتى لو سنتوقف بعدها
        startFg(buildNotification())

        if (!QuickCall.shakeEnabled(this) || accel == null) {
            stopSelf()
            return START_NOT_STICKY
        }

        threshold = when (QuickCall.shakeSensitivity(this)) {
            1 -> 3.2f
            3 -> 2.0f
            else -> 2.6f
        }

        val screenOffMode = QuickCall.shakeScreenOff(this)
        setWakeLock(screenOffMode)
        registerScreenReceiver()

        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (screenOffMode || pm.isInteractive) startListening() else stopListening()
        return START_STICKY
    }

    override fun onDestroy() {
        stopListening()
        setWakeLock(false)
        screenReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (e: Exception) {
                // لم يكن مسجّلاً
            }
        }
        screenReceiver = null
        running = false
        super.onDestroy()
    }

    // ───────────────────────── المستشعر ─────────────────────────

    private fun startListening() {
        if (listening) return
        val a = accel ?: return
        count = 0
        listening = sm?.registerListener(this, a, SensorManager.SENSOR_DELAY_UI) ?: false
    }

    private fun stopListening() {
        if (!listening) return
        sm?.unregisterListener(this)
        listening = false
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    override fun onSensorChanged(e: SensorEvent) {
        val x = e.values[0]
        val y = e.values[1]
        val z = e.values[2]
        val g = sqrt(x * x + y * y + z * z) / SensorManager.GRAVITY_EARTH
        if (g < threshold) return

        val now = SystemClock.elapsedRealtime()
        if (now - lastPeak < 150) return // نفس الضربة
        lastPeak = now

        if (count == 0 || now - firstAt > 1500) {
            count = 1
            firstAt = now
        } else {
            count++
        }
        if (count >= 3) {
            count = 0
            onShake(now)
        }
    }

    private fun onShake(now: Long) {
        if (now - lastFire < 10_000) return // لا نكرر خلال 10 ثوانٍ
        lastFire = now
        val d = QuickCall.trigger(this)
        if (d >= 0) tick()
    }

    /** اهتزازة قصيرة تؤكد أن الهزة التُقطت (بدون أي ظهور على الشاشة). */
    @Suppress("DEPRECATION")
    private fun tick() {
        try {
            val vib = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
            if (Build.VERSION.SDK_INT >= 26) {
                vib.vibrate(VibrationEffect.createOneShot(70, VibrationEffect.DEFAULT_AMPLITUDE))
            } else {
                vib.vibrate(70)
            }
        } catch (e: Exception) {
            // تجاهل
        }
    }

    // ───────────────────────── الشاشة و WakeLock ─────────────────────────

    private fun registerScreenReceiver() {
        if (screenReceiver != null) return
        val r = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                when (intent.action) {
                    Intent.ACTION_SCREEN_ON -> startListening()
                    Intent.ACTION_SCREEN_OFF ->
                        if (!QuickCall.shakeScreenOff(context)) stopListening()
                }
            }
        }
        val f = IntentFilter()
        f.addAction(Intent.ACTION_SCREEN_ON)
        f.addAction(Intent.ACTION_SCREEN_OFF)
        registerReceiver(r, f)
        screenReceiver = r
    }

    private fun setWakeLock(on: Boolean) {
        try {
            if (on) {
                if (wakeLock == null) {
                    val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                    wakeLock = pm.newWakeLock(
                        PowerManager.PARTIAL_WAKE_LOCK, "fakecall:shake"
                    ).also { it.setReferenceCounted(false) }
                }
                if (wakeLock?.isHeld == false) wakeLock?.acquire()
            } else {
                wakeLock?.let { if (it.isHeld) it.release() }
                wakeLock = null
            }
        } catch (e: Exception) {
            // تجاهل
        }
    }

    // ───────────────────────── الإشعار ─────────────────────────

    private fun startFg(n: Notification) {
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIF_ID, n, TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, n)
        }
    }

    @Suppress("DEPRECATION")
    private fun buildNotification(): Notification {
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = NotifHelper.manager(this)
            if (nm.getNotificationChannel(CHANNEL) == null) {
                val ch = NotificationChannel(
                    CHANNEL, "الهز السريع", NotificationManager.IMPORTANCE_MIN
                )
                ch.setSound(null, null)
                ch.enableVibration(false)
                ch.setShowBadge(false)
                nm.createNotificationChannel(ch)
            }
        }
        val open = PendingIntent.getActivity(
            this, 7102,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            NotifHelper.PI_FLAGS
        )
        val stop = PendingIntent.getBroadcast(
            this, 7103,
            Intent(this, QuickCallReceiver::class.java).setAction(QuickCall.ACTION_STOP_SHAKE),
            NotifHelper.PI_FLAGS
        )
        return NotifHelper.builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_brand)
            .setContentTitle("الهز السريع مفعّل")
            .setContentText("اهزز الجوال لبدء مكالمة وهمية")
            .setOngoing(true)
            .setShowWhen(false)
            .setPriority(Notification.PRIORITY_MIN)
            .setContentIntent(open)
            .addAction(R.drawable.ic_stat_brand, "إيقاف", stop)
            .build()
    }
}
