package com.example.fake_call_app

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.widget.Toast
import org.json.JSONObject

/**
 * التشغيل السريع لمكالمة وهمية بدون فتح واجهة التطبيق:
 * اختصارات الشاشة الرئيسية، الويدجت، والهز. كلها تمرّ من هنا.
 *
 * الإعدادات تُحفظ في SharedPreferences أصلية (fakecall_quick) لتعمل والتطبيق مغلق:
 *   config  = بيانات المتصل الجاهزة (name, number, device, vibrate, ringtone, voice) يدفعها Dart
 *   delay   = التأخير بالثواني (افتراضي 10)
 *   shake / shake_off / shake_sens = إعدادات الهز
 */
object QuickCall {
    const val ACTION_TRIGGER = "com.example.fake_call_app.action.QUICK_CALL"
    const val ACTION_STOP_SHAKE = "com.example.fake_call_app.action.STOP_SHAKE"

    /** قيمة التأخير داخل Intent. -1 = استخدم التأخير المحفوظ في الإعدادات. */
    const val EXTRA_DELAY = "delay_sec"

    private const val PREFS = "fakecall_quick"
    private const val KEY_CONFIG = "config"
    private const val KEY_DELAY = "delay"
    private const val KEY_SHAKE = "shake"
    private const val KEY_SHAKE_OFF = "shake_off"
    private const val KEY_SHAKE_SENS = "shake_sens"
    private const val KEY_PENDING = "pending_id"
    private const val KEY_LAST = "last_trigger"

    private const val DEFAULT_DELAY = 10

    private fun prefs(ctx: Context) =
        ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ───────────────────────── الإعدادات ─────────────────────────

    fun delaySec(ctx: Context): Int = prefs(ctx).getInt(KEY_DELAY, DEFAULT_DELAY)

    fun shakeEnabled(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_SHAKE, false)

    fun shakeScreenOff(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_SHAKE_OFF, false)

    /** 1 = منخفضة (هزّ قوي)، 2 = متوسطة، 3 = عالية (هزّ خفيف). */
    fun shakeSensitivity(ctx: Context): Int = prefs(ctx).getInt(KEY_SHAKE_SENS, 2)

    fun setShakeEnabled(ctx: Context, v: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_SHAKE, v).apply()
    }

    fun setConfig(ctx: Context, json: String) {
        prefs(ctx).edit().putString(KEY_CONFIG, json).apply()
        QuickCallWidget.refreshAll(ctx)
    }

    /** يحفظ الخيارات الموجودة في الخريطة فقط (delay, shakeScreenOff, shakeSens). */
    fun setOptions(ctx: Context, m: Map<*, *>) {
        val e = prefs(ctx).edit()
        (m["delay"] as? Number)?.let { e.putInt(KEY_DELAY, it.toInt().coerceIn(1, 3600)) }
        (m["shakeScreenOff"] as? Boolean)?.let { e.putBoolean(KEY_SHAKE_OFF, it) }
        (m["shakeSens"] as? Number)?.let { e.putInt(KEY_SHAKE_SENS, it.toInt().coerceIn(1, 3)) }
        e.apply()
        QuickCallWidget.refreshAll(ctx)
        // تغيير وضع الشاشة المطفأة أو الحساسية يسري على الخدمة العاملة
        if (shakeEnabled(ctx)) ShakeService.start(ctx)
    }

    private fun config(ctx: Context): JSONObject = try {
        JSONObject(prefs(ctx).getString(KEY_CONFIG, "{}") ?: "{}")
    } catch (e: Exception) {
        JSONObject()
    }

    // ───────────────────────── التشغيل ─────────────────────────

    /**
     * يبدأ مكالمة وهمية بعد [delay] ثانية (أو التأخير المحفوظ إن كان -1).
     * يُرجع التأخير المستعمل، أو -1 إن أُهمل الطلب (مكالمة جارية أو ضغطتان متتاليتان).
     * ضغطة جديدة أثناء الانتظار تستبدل المؤقت السابق بدل أن تُنتج مكالمتين.
     */
    fun trigger(ctx: Context, delay: Int = -1): Int {
        val app = ctx.applicationContext
        val now = System.currentTimeMillis()
        val p = prefs(app)
        if (CallSession.active()) return -1
        if (now - p.getLong(KEY_LAST, 0L) < 1500L) return -1

        val d = (if (delay >= 0) delay else delaySec(app)).coerceIn(0, 3600)

        val prev = p.getInt(KEY_PENDING, 0)
        if (prev != 0) AlarmScheduler.cancel(app, prev)

        val cfg = config(app)
        val id = (now / 1000L).toInt()
        val item = JSONObject()
        item.put("id", id)
        item.put("type", "call")
        item.put("name", cfg.optString("name").ifEmpty { "غير معروف" })
        item.put("number", cfg.optString("number"))
        item.put("message", "")
        item.put("inbox", true)
        item.put("time", now + d * 1000L)
        item.put("vibrate", cfg.optBoolean("vibrate", true))
        item.put("device", cfg.optString("device"))
        item.put("ringtone", cfg.optString("ringtone"))
        item.put("voice", cfg.optString("voice"))
        item.put("callKind", "incoming")
        item.put("outSeconds", 0)
        item.put("repeatDays", 0)

        p.edit().putLong(KEY_LAST, now).putInt(KEY_PENDING, if (d > 1) id else 0).apply()
        if (d <= 1) {
            AlarmReceiver.fire(app, item)
        } else {
            AlarmScheduler.add(app, item)
        }
        return d
    }

    fun label(sec: Int): String = when {
        sec <= 1 -> "الآن"
        sec < 60 -> if (sec in 3..10) "$sec ثوانٍ" else "$sec ثانية"
        sec == 60 -> "دقيقة"
        sec % 60 == 0 -> "${sec / 60} دقائق"
        else -> "$sec ثانية"
    }

    fun toast(ctx: Context, d: Int) {
        if (d < 0) return
        val msg = if (d <= 1) "المكالمة الآن" else "ستصلك المكالمة بعد ${label(d)}"
        Toast.makeText(ctx.applicationContext, msg, Toast.LENGTH_SHORT).show()
    }

    /** بعد الإقلاع أو تحديث التطبيق: نعيد تشغيل خدمة الهز إن كانت مفعّلة. */
    fun restoreOnBoot(ctx: Context, action: String?) {
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != "android.intent.action.QUICKBOOT_POWERON" &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) return
        if (!shakeEnabled(ctx)) return
        try {
            ShakeService.start(ctx)
        } catch (e: Exception) {
            // أندرويد 12+ قد يمنع بدء خدمة مقدّمة من الخلفية؛ تبدأ عند فتح التطبيق
        }
    }

    // ───────────────────────── اختصارات الشاشة الرئيسية ─────────────────────────

    /**
     * اختصارات ديناميكية (ضغطة مطوّلة على أيقونة التطبيق). الاختصار الثابت "مكالمة سريعة"
     * معرّف في res/xml/shortcuts.xml ويستعمل التأخير المحفوظ. نُعيد نشرها عند كل تشغيل.
     */
    fun publishShortcuts(ctx: Context) {
        if (Build.VERSION.SDK_INT < 25) return
        try {
            val sm = ctx.getSystemService(ShortcutManager::class.java) ?: return
            val list = ArrayList<ShortcutInfo>()
            val delays = intArrayOf(10, 30, 60)
            for ((rank, sec) in delays.withIndex()) {
                val intent = Intent(ctx, QuickCallActivity::class.java)
                    .setAction(ACTION_TRIGGER)
                    .putExtra(EXTRA_DELAY, sec)
                list.add(
                    ShortcutInfo.Builder(ctx, "quick_$sec")
                        .setShortLabel("بعد ${label(sec)}")
                        .setLongLabel("مكالمة وهمية بعد ${label(sec)}")
                        .setIcon(Icon.createWithResource(ctx, R.drawable.ic_shortcut_call))
                        .setIntent(intent)
                        .setRank(rank)
                        .build()
                )
            }
            sm.setDynamicShortcuts(list)
        } catch (e: Exception) {
            // الاختصارات ميزة إضافية: فشلها لا يؤثر على التطبيق
        }
    }
}

/**
 * نشاط شفاف يستقبل ضغطة الاختصار، يبدأ المكالمة، ثم يُغلق نفسه فوراً
 * فتبقى على الشاشة الرئيسية بدون أن يظهر التطبيق.
 */
class QuickCallActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            val d = QuickCall.trigger(this, intent?.getIntExtra(QuickCall.EXTRA_DELAY, -1) ?: -1)
            QuickCall.toast(this, d)
        } catch (e: Exception) {
            // لا شيء
        }
        finish()
        overridePendingTransition(0, 0)
    }
}

/** ضغطة الويدجت وزر "إيقاف" في إشعار الهز. */
class QuickCallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            QuickCall.ACTION_TRIGGER -> {
                val d = QuickCall.trigger(context, intent.getIntExtra(QuickCall.EXTRA_DELAY, -1))
                QuickCall.toast(context, d)
            }
            QuickCall.ACTION_STOP_SHAKE -> {
                QuickCall.setShakeEnabled(context, false)
                ShakeService.stop(context)
            }
        }
    }
}
