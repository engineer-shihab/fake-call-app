package com.example.fake_call_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * يحفظ العناصر المجدولة في SharedPreferences الأصلية (حتى تُعاد جدولتها بعد إعادة التشغيل
 * بدون الحاجة لتشغيل Flutter) ويضبط AlarmManager.
 *
 * حقول العنصر: id, type ("call"|"sms"), name, number, message, inbox, time (ms), vibrate,
 * device, ringtone, voice, repeatDays (0 = بدون تكرار، 1 = يومي، 7 = أسبوعي)
 */
object AlarmScheduler {
    private const val PREFS = "fakecall_alarms"
    private const val KEY_ITEMS = "items"
    private const val KEY_CLOCK = "use_alarm_clock"

    private fun prefs(ctx: Context) =
        ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun clockMode(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_CLOCK, false)

    fun setClockMode(ctx: Context, v: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_CLOCK, v).apply()
        rescheduleAll(ctx) // لتطبيق الوضع الجديد على العناصر الحالية
    }

    @Synchronized
    private fun load(ctx: Context): JSONArray {
        return try {
            JSONArray(prefs(ctx).getString(KEY_ITEMS, "[]"))
        } catch (e: Exception) {
            JSONArray()
        }
    }

    @Synchronized
    private fun save(ctx: Context, arr: JSONArray) {
        prefs(ctx).edit().putString(KEY_ITEMS, arr.toString()).apply()
    }

    @Synchronized
    fun add(ctx: Context, item: JSONObject) {
        val id = item.optInt("id")
        val old = load(ctx)
        val arr = JSONArray()
        for (i in 0 until old.length()) {
            val o = old.getJSONObject(i)
            if (o.optInt("id") != id) arr.put(o)
        }
        arr.put(item)
        save(ctx, arr)
        setAlarm(ctx, item)
    }

    /** عدد العناصر المجدولة التي لم يحن وقتها بعد من نوع معيّن ("call" أو "sms"). */
    @Synchronized
    fun countType(ctx: Context, type: String): Int {
        val arr = load(ctx)
        var n = 0
        for (i in 0 until arr.length()) {
            if (arr.getJSONObject(i).optString("type") == type) n++
        }
        return n
    }

    /** يُرجع العنصر ويحذفه من التخزين (يُستدعى عند وقت التنفيذ). */
    @Synchronized
    fun take(ctx: Context, id: Int): JSONObject? {
        val old = load(ctx)
        val arr = JSONArray()
        var found: JSONObject? = null
        for (i in 0 until old.length()) {
            val o = old.getJSONObject(i)
            if (o.optInt("id") == id) found = o else arr.put(o)
        }
        save(ctx, arr)
        return found
    }

    /** يلغي عنصراً واحداً (إنذاره + سجله). */
    @Synchronized
    fun cancel(ctx: Context, id: Int) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(operation(ctx, id))
        val old = load(ctx)
        val arr = JSONArray()
        for (i in 0 until old.length()) {
            val o = old.getJSONObject(i)
            if (o.optInt("id") != id) arr.put(o)
        }
        save(ctx, arr)
    }

    /**
     * الموعد القادم لعنصر متكرر بعد اللحظة after (يحافظ على نفس الساعة من اليوم).
     * يُرجع -1 إن لم يكن العنصر متكرراً.
     */
    fun nextTime(item: JSONObject, after: Long): Long {
        val days = item.optInt("repeatDays", 0)
        if (days <= 0) return -1
        val c = Calendar.getInstance()
        c.timeInMillis = item.optLong("time")
        while (c.timeInMillis <= after) c.add(Calendar.DAY_OF_YEAR, days)
        return c.timeInMillis
    }

    /** ينسخ العنصر بموعده القادم ويجدوله. يُرجع true إن كان متكرراً. */
    fun scheduleNextOccurrence(ctx: Context, item: JSONObject, after: Long): Boolean {
        val next = nextTime(item, after)
        if (next <= 0) return false
        val copy = JSONObject(item.toString())
        copy.put("time", next)
        add(ctx, copy)
        return true
    }

    @Synchronized
    fun cancelAll(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val old = load(ctx)
        for (i in 0 until old.length()) {
            am.cancel(operation(ctx, old.getJSONObject(i).optInt("id")))
        }
        save(ctx, JSONArray())
    }

    /** بعد الإقلاع / التحديث / تغيير الوقت: نعيد ضبط كل ما لم يحن وقته بعد. */
    @Synchronized
    fun rescheduleAll(ctx: Context) {
        val now = System.currentTimeMillis()
        val old = load(ctx)
        val arr = JSONArray()
        for (i in 0 until old.length()) {
            val o = old.getJSONObject(i)
            if (o.optLong("time") > now + 1000) {
                arr.put(o)
                setAlarm(ctx, o)
            } else {
                // العنصر المتكرر الفائت (الجوال كان مطفأً مثلاً) ينتقل لموعده القادم
                val next = nextTime(o, now + 1000)
                if (next > 0) {
                    o.put("time", next)
                    arr.put(o)
                    setAlarm(ctx, o)
                }
            }
        }
        save(ctx, arr)
    }

    private fun operation(ctx: Context, id: Int): PendingIntent {
        val i = Intent(ctx, AlarmReceiver::class.java).putExtra(AlarmReceiver.EXTRA_ID, id)
        return PendingIntent.getBroadcast(ctx, id, i, NotifHelper.PI_FLAGS)
    }

    fun setAlarm(ctx: Context, item: JSONObject) {
        val id = item.optInt("id")
        val at = item.optLong("time")
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val op = operation(ctx, id)
        val canExact = Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()

        if (clockMode(ctx) || !canExact) {
            setClock(ctx, am, at, op)
            return
        }
        try {
            if (Build.VERSION.SDK_INT >= 23) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, op)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, at, op)
            }
        } catch (e: SecurityException) {
            setClock(ctx, am, at, op)
        }
    }

    /** setAlarmClock لا يحتاج إذن SCHEDULE_EXACT_ALARM ومعفى من قيود Doze، لكنه يُظهر رمز منبّه. */
    private fun setClock(ctx: Context, am: AlarmManager, at: Long, op: PendingIntent) {
        val show = PendingIntent.getActivity(
            ctx, 0, Intent(ctx, MainActivity::class.java), NotifHelper.PI_FLAGS
        )
        am.setAlarmClock(AlarmManager.AlarmClockInfo(at, show), op)
    }
}
