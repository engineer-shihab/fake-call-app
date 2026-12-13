package com.example.fake_call_app

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.provider.CallLog
import org.json.JSONObject

/**
 * إدراج سجلات في سجل مكالمات الهاتف الحقيقي (CallLog.Calls).
 * يتطلب إذن WRITE_CALL_LOG (وقت التشغيل) ولا يتطلب أن يكون التطبيق هو تطبيق الهاتف الافتراضي.
 * الخيار الرئيسي "أدخل سجل مكالمات" يُزامَن من Flutter إلى هنا حتى يعمل والتطبيق مغلق.
 */
object CallLogStore {
    private const val PREFS = "fakecall_calllog"
    private const val KEY_ENABLED = "enabled"

    private fun prefs(ctx: Context) =
        ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun enabled(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_ENABLED, false)

    fun setEnabled(ctx: Context, v: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_ENABLED, v).apply()
    }

    fun hasPermission(ctx: Context): Boolean =
        Build.VERSION.SDK_INT < 23 ||
            ctx.checkSelfPermission(Manifest.permission.WRITE_CALL_LOG) ==
            PackageManager.PERMISSION_GRANTED

    /** يُرجع true عند نجاح الإدراج. لا يفعل شيئاً إن كان الخيار معطّلاً أو الإذن ناقصاً. */
    fun insert(
        ctx: Context,
        number: String,
        name: String,
        type: Int,
        date: Long,
        durationSec: Int
    ): Boolean {
        if (!enabled(ctx) || !hasPermission(ctx)) return false
        return try {
            val v = ContentValues()
            v.put(CallLog.Calls.NUMBER, number)
            v.put(CallLog.Calls.TYPE, type)
            v.put(CallLog.Calls.DATE, date)
            v.put(CallLog.Calls.DURATION, durationSec)
            val missed = type == CallLog.Calls.MISSED_TYPE
            v.put(CallLog.Calls.NEW, if (missed) 1 else 0)
            if (Build.VERSION.SDK_INT >= 24) v.put("is_read", if (missed) 0 else 1)
            // عمود "presentation": 1 = مسموح، 3 = غير معروف (رقم فارغ)
            v.put("presentation", if (number.isEmpty()) 3 else 1)
            if (name.isNotEmpty()) v.put(CallLog.Calls.CACHED_NAME, name)
            ctx.contentResolver.insert(CallLog.Calls.CONTENT_URI, v) != null
        } catch (e: Exception) {
            false
        }
    }

    private fun rejectedType(): Int =
        if (Build.VERSION.SDK_INT >= 24) CallLog.Calls.REJECTED_TYPE else CallLog.Calls.MISSED_TYPE

    /** يُستدعى من CallService.endCall: واردة (أُجيبت) / فائتة / مرفوضة. */
    fun logEnded(ctx: Context) {
        val s = CallSession
        val type = when (s.endReason) {
            CallSession.END_MISSED -> CallLog.Calls.MISSED_TYPE
            CallSession.END_DECLINED -> rejectedType()
            else -> CallLog.Calls.INCOMING_TYPE
        }
        val duration = if (type == CallLog.Calls.INCOMING_TYPE) s.durationSec else 0
        val name = if (s.name == "غير معروف") "" else s.name
        insert(ctx, s.number, name, type, s.startedAt, duration)
    }

    /** مكالمة صادرة "سجل فقط": بدون رنين، تُدرج بالتاريخ المجدول والمدة المختارة. */
    fun logOutgoing(ctx: Context, item: JSONObject) {
        val name = item.optString("name").let { if (it == "غير معروف") "" else it }
        insert(
            ctx,
            item.optString("number"),
            name,
            CallLog.Calls.OUTGOING_TYPE,
            item.optLong("time", System.currentTimeMillis()),
            item.optInt("outSeconds", 0)
        )
    }
}
