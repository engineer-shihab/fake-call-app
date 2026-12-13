package com.example.fake_call_app

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import org.json.JSONObject

/**
 * خدمة المقدّمة التي تمثّل "المكالمة": تشغّل النغمة بحلقة متكررة والاهتزاز،
 * تنشر إشعار المكالمة (شاشة كاملة)، تشغّل صوت المتصل بعد الرد، وتنهي المكالمة تلقائياً
 * كمكالمة فائتة بعد انتهاء مهلة الرنين.
 */
@Suppress("DEPRECATION")
class CallService : Service() {

    companion object {
        const val ACTION_START = "com.example.fake_call_app.action.CALL_START"
        const val EXTRA_ITEM = "item"
        const val NOTIF_ID = 7001
        const val RING_TIMEOUT_MS = 45_000L

        @Volatile
        var instance: CallService? = null

        fun start(ctx: Context, itemJson: String) {
            val i = Intent(ctx, CallService::class.java)
                .setAction(ACTION_START)
                .putExtra(EXTRA_ITEM, itemJson)
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var ringPlayer: MediaPlayer? = null
    private var voicePlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null
    private var audioModeChanged = false
    private var savedMode = AudioManager.MODE_NORMAL

    private val timeoutRunnable = Runnable { endCall(CallSession.END_MISSED) }

    private val audio: AudioManager
        get() = getSystemService(Context.AUDIO_SERVICE) as AudioManager

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        NotifHelper.ensureChannels(this)
        instance = this

        if (CallSession.active()) {
            // هناك مكالمة جارية: نكتفي بتحديث إشعار المقدّمة
            startFg(buildNotification())
            return START_NOT_STICKY
        }

        val item = try {
            JSONObject(intent?.getStringExtra(EXTRA_ITEM) ?: "{}")
        } catch (e: Exception) {
            JSONObject()
        }

        CallSession.begin(
            id = item.optInt("id"),
            name = item.optString("name").ifEmpty { "غير معروف" },
            number = item.optString("number"),
            device = item.optString("device"),
            vibrate = item.optBoolean("vibrate", true),
            ringtone = item.optString("ringtone"),
            voice = item.optString("voice")
        )

        startFg(buildNotification())
        acquireWakeLock()
        startRinging()
        launchUi()
        handler.postDelayed(timeoutRunnable, RING_TIMEOUT_MS)
        return START_NOT_STICKY
    }

    // ───────────────────────── واجهة التحكم ─────────────────────────

    fun answer() {
        if (CallSession.state != CallSession.RINGING) return
        handler.removeCallbacks(timeoutRunnable)
        stopRinging()
        CallSession.markAnswered()
        startVoice()
        refreshNotification()
    }

    /** رفض إن كانت ترن، أو إنهاء إن كانت مُجابة. */
    fun hangUp() {
        val reason = if (CallSession.state == CallSession.ANSWERED)
            CallSession.END_HANGUP else CallSession.END_DECLINED
        endCall(reason)
    }

    fun setSpeaker(on: Boolean) {
        CallSession.speaker = on
        try {
            audio.isSpeakerphoneOn = on
        } catch (e: Exception) {
            // تجاهل
        }
        CallSession.notifyChanged()
    }

    fun endCall(reason: Int) {
        if (!CallSession.active()) return
        val answered = CallSession.state == CallSession.ANSWERED
        val duration =
            if (answered) ((System.currentTimeMillis() - CallSession.answeredAt) / 1000).toInt() else 0

        handler.removeCallbacks(timeoutRunnable)
        stopRinging()
        stopVoice()
        restoreAudio()
        CallSession.markEnded(reason, duration)

        if (reason == CallSession.END_MISSED) {
            NotifHelper.showMissedCall(this, CallSession.name, CallSession.number)
        }
        // إدراج سجل المكالمات (واردة / فائتة / مرفوضة) إن كان الخيار مفعّلاً والإذن ممنوحاً
        CallLogStore.logEnded(this)

        releaseWakeLock()
        stopForeground(true)
        stopSelf()
    }

    // ───────────────────────── الرنين والاهتزاز ─────────────────────────

    private fun startRinging() {
        val ringer = audio.ringerMode
        if (ringer == AudioManager.RINGER_MODE_NORMAL) playRingtone()
        if (CallSession.vibrate && ringer != AudioManager.RINGER_MODE_SILENT) startVibration()
    }

    private fun parseUri(s: String): Uri? =
        if (s.isEmpty()) null else try {
            Uri.parse(s)
        } catch (e: Exception) {
            null
        }

    private fun playRingtone() {
        val candidates = ArrayList<Uri>()
        parseUri(CallSession.ringtone)?.let { candidates.add(it) }
        try {
            RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_RINGTONE)
                ?.let { candidates.add(it) }
        } catch (e: Exception) {
            // تجاهل
        }
        candidates.add(Settings.System.DEFAULT_RINGTONE_URI)
        candidates.add(Settings.System.DEFAULT_NOTIFICATION_URI)

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        for (u in candidates) {
            val mp = MediaPlayer()
            try {
                mp.setAudioAttributes(attrs)
                mp.setDataSource(this, u)
                mp.isLooping = true
                mp.prepare()
                mp.start()
                ringPlayer = mp
                return
            } catch (e: Exception) {
                try {
                    mp.release()
                } catch (e2: Exception) {
                    // تجاهل
                }
            }
        }
    }

    private fun startVibration() {
        val v: Vibrator? = if (Build.VERSION.SDK_INT >= 31) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (v == null || !v.hasVibrator()) return
        vibrator = v
        val pattern = longArrayOf(0, 1000, 1000)
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                v.vibrate(VibrationEffect.createWaveform(pattern, 0), attrs)
            } else {
                v.vibrate(pattern, 0, attrs)
            }
        } catch (e: Exception) {
            // تجاهل
        }
    }

    private fun stopRinging() {
        ringPlayer?.let {
            try {
                it.stop()
            } catch (e: Exception) {
                // تجاهل
            }
            try {
                it.release()
            } catch (e: Exception) {
                // تجاهل
            }
        }
        ringPlayer = null
        try {
            vibrator?.cancel()
        } catch (e: Exception) {
            // تجاهل
        }
        vibrator = null
    }

    // ───────────────────────── صوت المتصل بعد الرد ─────────────────────────

    private fun startVoice() {
        val am = audio
        try {
            savedMode = am.mode
            am.mode = AudioManager.MODE_IN_COMMUNICATION
            audioModeChanged = true
            am.isSpeakerphoneOn = CallSession.speaker
        } catch (e: Exception) {
            // تجاهل
        }
        requestFocus()

        val uri = parseUri(CallSession.voice) ?: return
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        val mp = MediaPlayer()
        try {
            mp.setAudioAttributes(attrs)
            mp.setDataSource(this, uri)
            mp.isLooping = false
            mp.prepare()
            mp.start()
            voicePlayer = mp
        } catch (e: Exception) {
            try {
                mp.release()
            } catch (e2: Exception) {
                // تجاهل
            }
        }
    }

    private fun stopVoice() {
        voicePlayer?.let {
            try {
                it.stop()
            } catch (e: Exception) {
                // تجاهل
            }
            try {
                it.release()
            } catch (e: Exception) {
                // تجاهل
            }
        }
        voicePlayer = null
    }

    private fun requestFocus() {
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
                val r = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attrs)
                    .build()
                focusRequest = r
                audio.requestAudioFocus(r)
            } else {
                audio.requestAudioFocus(
                    null, AudioManager.STREAM_VOICE_CALL, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
                )
            }
        } catch (e: Exception) {
            // تجاهل
        }
    }

    private fun restoreAudio() {
        val am = audio
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                focusRequest?.let { am.abandonAudioFocusRequest(it) }
            } else {
                am.abandonAudioFocus(null)
            }
            focusRequest = null
            if (audioModeChanged) {
                am.isSpeakerphoneOn = false
                am.mode = savedMode
                audioModeChanged = false
            }
        } catch (e: Exception) {
            // تجاهل
        }
    }

    // ───────────────────────── الإشعار وواجهة المكالمة ─────────────────────────

    private fun startFg(n: Notification) {
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIF_ID, n)
        }
    }

    private fun refreshNotification() {
        NotifHelper.manager(this).notify(NOTIF_ID, buildNotification())
    }

    private fun buildNotification(): Notification {
        val s = CallSession
        val answered = s.state == CallSession.ANSWERED
        val contentPi = PendingIntent.getActivity(
            this, 1, CallActivity.intent(this), NotifHelper.PI_FLAGS
        )
        val answerPi = PendingIntent.getActivity(
            this, 3, CallActivity.intent(this, true), NotifHelper.PI_FLAGS
        )
        val endPi = PendingIntent.getBroadcast(
            this, 2,
            Intent(this, CallActionReceiver::class.java).setAction(CallActionReceiver.ACTION_END),
            NotifHelper.PI_FLAGS
        )

        val b = NotifHelper.builder(this, NotifHelper.CH_CALL)
            .setSmallIcon(R.drawable.ic_stat_call)
            .setContentTitle(s.name)
            .setContentText(
                if (answered) "مكالمة جارية"
                else if (s.number.isEmpty()) "مكالمة واردة" else "مكالمة واردة • ${s.number}"
            )
            .setCategory(Notification.CATEGORY_CALL)
            .setPriority(Notification.PRIORITY_MAX)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setContentIntent(contentPi)

        if (answered) {
            b.setUsesChronometer(true).setShowWhen(true).setWhen(s.answeredAt)
        } else {
            b.setFullScreenIntent(contentPi, true)
        }

        if (Build.VERSION.SDK_INT >= 31) {
            val person = android.app.Person.Builder().setName(s.name).setImportant(true).build()
            b.setStyle(
                if (answered) Notification.CallStyle.forOngoingCall(person, endPi)
                else Notification.CallStyle.forIncomingCall(person, endPi, answerPi)
            )
        } else {
            if (!answered) {
                b.addAction(android.R.drawable.sym_action_call, "رد", answerPi)
            }
            b.addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                if (answered) "إنهاء" else "رفض",
                endPi
            )
        }
        return b.build()
    }

    /**
     * عند حجب الشاشة الكاملة (الجهاز مفتوح): نفتح شاشة المكالمة مباشرة إن كان التطبيق ظاهراً
     * أو كان إذن "العرض فوق التطبيقات" ممنوحاً. وإلا يتكفّل إشعار الشاشة الكاملة بذلك.
     */
    private fun launchUi() {
        val canOverlay = Build.VERSION.SDK_INT >= 23 && Settings.canDrawOverlays(this)
        if (MainActivity.visible || canOverlay) {
            try {
                startActivity(CallActivity.intent(this))
            } catch (e: Exception) {
                // سيتكفّل إشعار الشاشة الكاملة
            }
        }
    }

    // ───────────────────────── قفل التشغيل والتنظيف ─────────────────────────

    private fun acquireWakeLock() {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            val wl = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "fakecall:call")
            wl.acquire(15 * 60 * 1000L)
            wakeLock = wl
        } catch (e: Exception) {
            // تجاهل
        }
    }

    private fun releaseWakeLock() {
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (e: Exception) {
            // تجاهل
        }
        wakeLock = null
    }

    override fun onDestroy() {
        handler.removeCallbacks(timeoutRunnable)
        stopRinging()
        stopVoice()
        restoreAudio()
        releaseWakeLock()
        if (CallSession.active()) {
            CallSession.markEnded(CallSession.END_HANGUP, 0)
        }
        if (instance === this) instance = null
        super.onDestroy()
    }
}
