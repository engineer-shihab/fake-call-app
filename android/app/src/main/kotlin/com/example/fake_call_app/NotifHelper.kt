package com.example.fake_call_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.provider.Settings

object NotifHelper {
    const val CH_CALL = "call_incoming_v2"
    const val CH_MISSED = "call_missed_v2"
    const val CH_SMS = "fake_sms_v2"
    const val CH_SMS_QUIET = "fake_sms_quiet_v2"

    /** بادئة قنوات الرسائل ذات الصوت المخصص (قناة لكل صوت، لأن صوت القناة لا يتغيّر بعد إنشائها). */
    private const val CH_SMS_CUSTOM = "fake_sms_s_"

    const val PI_FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    fun manager(ctx: Context): NotificationManager =
        ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = manager(ctx)

        // قناة المكالمة: بدون صوت ولا اهتزاز من النظام، لأن الخدمة تشغّل النغمة والاهتزاز بنفسها
        val call = NotificationChannel(
            CH_CALL, "مكالمات واردة", NotificationManager.IMPORTANCE_HIGH
        )
        call.setSound(null, null)
        call.enableVibration(false)
        call.setShowBadge(false)
        call.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(call)

        val missed = NotificationChannel(
            CH_MISSED, "مكالمات فائتة", NotificationManager.IMPORTANCE_HIGH
        )
        missed.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(missed)

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val sms = NotificationChannel(
            CH_SMS, "رسائل وهمية", NotificationManager.IMPORTANCE_HIGH
        )
        sms.setSound(Settings.System.DEFAULT_NOTIFICATION_URI, attrs)
        sms.enableVibration(true)
        sms.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(sms)

        val smsQuiet = NotificationChannel(
            CH_SMS_QUIET, "رسائل وهمية (بدون اهتزاز)", NotificationManager.IMPORTANCE_HIGH
        )
        smsQuiet.setSound(Settings.System.DEFAULT_NOTIFICATION_URI, attrs)
        smsQuiet.enableVibration(false)
        smsQuiet.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(smsQuiet)
    }

    /**
     * قناة الرسالة المناسبة. في أندرويد 8+ الصوت جزء من القناة ولا يمكن تغييره بعد إنشائها،
     * لذلك نُنشئ قناة مستقلة لكل صوت مخصص (معرّفها من هاش الـ URI) ونحذف القنوات القديمة
     * غير المستعملة حتى لا تتراكم في إعدادات النظام.
     */
    private fun smsChannel(ctx: Context, vibrate: Boolean, sound: String): String {
        if (Build.VERSION.SDK_INT < 26 || sound.isEmpty()) {
            return if (vibrate) CH_SMS else CH_SMS_QUIET
        }
        val nm = manager(ctx)
        val id = CH_SMS_CUSTOM + Integer.toHexString(sound.hashCode()) +
            (if (vibrate) "_v" else "_q")
        if (nm.getNotificationChannel(id) == null) {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val ch = NotificationChannel(
                id,
                if (vibrate) "رسائل وهمية (صوت مخصص)" else "رسائل وهمية (صوت مخصص، بدون اهتزاز)",
                NotificationManager.IMPORTANCE_HIGH
            )
            ch.setSound(Uri.parse(sound), attrs)
            ch.enableVibration(vibrate)
            ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            nm.createNotificationChannel(ch)
        }
        cleanupSmsChannels(nm, keep = id)
        return id
    }

    private fun cleanupSmsChannels(nm: NotificationManager, keep: String) {
        if (Build.VERSION.SDK_INT < 26) return
        try {
            val busy = HashSet<String>()
            for (n in nm.activeNotifications) busy.add(n.notification.channelId ?: "")
            for (c in nm.notificationChannels) {
                if (c.id.startsWith(CH_SMS_CUSTOM) && c.id != keep && !busy.contains(c.id)) {
                    nm.deleteNotificationChannel(c.id)
                }
            }
        } catch (e: Exception) {
            // التنظيف اختياري
        }
    }

    @Suppress("DEPRECATION")
    fun builder(ctx: Context, channel: String): Notification.Builder {
        return if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(ctx, channel)
        } else {
            Notification.Builder(ctx)
        }
    }

    private fun openAppIntent(ctx: Context, code: Int): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(ctx, code, i, PI_FLAGS)
    }

    @Suppress("DEPRECATION")
    fun showSms(
        ctx: Context,
        id: Int,
        name: String,
        message: String,
        vibrate: Boolean,
        contentIntent: PendingIntent? = null,
        sound: String = ""
    ) {
        ensureChannels(ctx)
        val b = builder(ctx, smsChannel(ctx, vibrate, sound))
            .setSmallIcon(R.drawable.ic_stat_brand)
            .setContentTitle(name)
            .setContentText(message)
            .setStyle(Notification.BigTextStyle().bigText(message))
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setPriority(Notification.PRIORITY_HIGH)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setShowWhen(true)
            .setWhen(System.currentTimeMillis())
            .setContentIntent(contentIntent ?: openAppIntent(ctx, 5000 + (id and 0xFFFF)))
        if (Build.VERSION.SDK_INT < 26) {
            if (sound.isNotEmpty()) {
                b.setSound(Uri.parse(sound))
                b.setDefaults(if (vibrate) Notification.DEFAULT_VIBRATE else 0)
            } else {
                b.setDefaults(
                    if (vibrate) Notification.DEFAULT_ALL else Notification.DEFAULT_SOUND
                )
            }
        }
        manager(ctx).notify(id, b.build())
    }

    @Suppress("DEPRECATION")
    fun showMissedCall(ctx: Context, name: String, number: String) {
        ensureChannels(ctx)
        val text = if (number.isEmpty()) name else "$name • $number"
        val b = builder(ctx, CH_MISSED)
            .setSmallIcon(R.drawable.ic_stat_call)
            .setContentTitle("مكالمة فائتة")
            .setContentText(text)
            .setCategory(Notification.CATEGORY_CALL)
            .setPriority(Notification.PRIORITY_HIGH)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setShowWhen(true)
            .setWhen(System.currentTimeMillis())
            .setContentIntent(openAppIntent(ctx, 6000))
        if (Build.VERSION.SDK_INT < 26) {
            b.setDefaults(Notification.DEFAULT_ALL)
        }
        val nid = 10000 + ((System.currentTimeMillis() / 1000) % 100000).toInt()
        manager(ctx).notify(nid, b.build())
    }
}
