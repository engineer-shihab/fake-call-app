package com.example.fake_call_app

import java.util.concurrent.CopyOnWriteArrayList

/**
 * حالة المكالمة الحالية (نسخة واحدة داخل العملية).
 * الخدمة CallService هي المالك، والـ Activity تقرأ منها وتستمع للتغييرات.
 */
object CallSession {
    const val IDLE = "idle"
    const val RINGING = "ringing"
    const val ANSWERED = "answered"
    const val ENDED = "ended"

    // أسباب الإنهاء (ستُستخدم لاحقاً لسجل المكالمات)
    const val END_DECLINED = 1
    const val END_MISSED = 2
    const val END_HANGUP = 3

    @Volatile var state: String = IDLE
    @Volatile var itemId: Int = 0
    @Volatile var name: String = ""
    @Volatile var number: String = ""
    @Volatile var device: String = ""
    @Volatile var vibrate: Boolean = true
    @Volatile var ringtone: String = ""
    @Volatile var voice: String = ""
    @Volatile var startedAt: Long = 0L
    @Volatile var answeredAt: Long = 0L
    @Volatile var speaker: Boolean = false
    @Volatile var muted: Boolean = false
    @Volatile var endReason: Int = 0
    @Volatile var durationSec: Int = 0

    private val listeners = CopyOnWriteArrayList<Runnable>()

    fun addListener(r: Runnable) {
        listeners.addIfAbsent(r)
    }

    fun removeListener(r: Runnable) {
        listeners.remove(r)
    }

    fun notifyChanged() {
        for (l in listeners) {
            try {
                l.run()
            } catch (e: Exception) {
                // تجاهل أخطاء المستمعين
            }
        }
    }

    fun active(): Boolean = state == RINGING || state == ANSWERED

    fun begin(
        id: Int,
        name: String,
        number: String,
        device: String,
        vibrate: Boolean,
        ringtone: String,
        voice: String
    ) {
        this.itemId = id
        this.name = name
        this.number = number
        this.device = device
        this.vibrate = vibrate
        this.ringtone = ringtone
        this.voice = voice
        this.startedAt = System.currentTimeMillis()
        this.answeredAt = 0L
        this.speaker = false
        this.muted = false
        this.endReason = 0
        this.durationSec = 0
        this.state = RINGING
        notifyChanged()
    }

    fun markAnswered() {
        answeredAt = System.currentTimeMillis()
        state = ANSWERED
        notifyChanged()
    }

    fun markEnded(reason: Int, duration: Int) {
        endReason = reason
        durationSec = duration
        state = ENDED
        notifyChanged()
    }

    fun toMap(): HashMap<String, Any> = hashMapOf(
        "state" to state,
        "name" to name,
        "number" to number,
        "device" to device,
        "answeredAt" to answeredAt,
        "speaker" to speaker,
        "muted" to muted
    )
}
