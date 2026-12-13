package com.example.fake_call_app

import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Telephony
import android.telephony.SubscriptionManager
import org.json.JSONArray
import org.json.JSONObject

/**
 * كل ما يخص الرسائل في صندوق الهاتف الحقيقي (Telephony.Sms).
 * الكتابة في المزوّد مسموحة فقط للتطبيق الذي هو "تطبيق الرسائل الافتراضي" حالياً.
 * إن لم نكن الافتراضي نحفظ العنصر في قائمة "بانتظار الإدخال" ونُظهر الإشعار فقط.
 */
object SmsStore {
    private const val PREFS = "fakecall_sms"
    private const val KEY_PREV = "prev_default"
    private const val KEY_PENDING = "pending"

    private fun prefs(ctx: Context) =
        ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ───────────────────────── الحالة ─────────────────────────

    fun isDefault(ctx: Context): Boolean = try {
        Telephony.Sms.getDefaultSmsPackage(ctx) == ctx.packageName
    } catch (e: Exception) {
        false
    }

    /** نحفظ تطبيق الرسائل الحالي قبل أن نطلب أن نصبح الافتراضي، لنعيده لاحقاً. */
    fun rememberPrevious(ctx: Context) {
        val cur = try {
            Telephony.Sms.getDefaultSmsPackage(ctx)
        } catch (e: Exception) {
            null
        }
        if (!cur.isNullOrEmpty() && cur != ctx.packageName) {
            prefs(ctx).edit().putString(KEY_PREV, cur).apply()
        }
    }

    private fun installed(ctx: Context, pkg: String): Boolean = try {
        ctx.packageManager.getApplicationInfo(pkg, 0)
        true
    } catch (e: Exception) {
        false
    }

    /** أي تطبيق رسائل آخر يستقبل sms: (احتياطي إن لم نكن حفظنا الافتراضي السابق). */
    private fun guessPrevious(ctx: Context): String? = try {
        val i = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:"))
        ctx.packageManager.queryIntentActivities(i, 0)
            .map { it.activityInfo.packageName }
            .firstOrNull { it != ctx.packageName }
    } catch (e: Exception) {
        null
    }

    fun previousPackage(ctx: Context): String? {
        val saved = prefs(ctx).getString(KEY_PREV, null)
        if (!saved.isNullOrEmpty() && saved != ctx.packageName && installed(ctx, saved)) {
            return saved
        }
        return guessPrevious(ctx)
    }

    fun appLabel(ctx: Context, pkg: String): String = try {
        val pm = ctx.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
    } catch (e: Exception) {
        pkg
    }

    // ───────────────────────── الإدراج ─────────────────────────

    /** يُدرج رسالة في صندوق الوارد أو المرسلة. يُرجع true عند النجاح. */
    fun insert(
        ctx: Context,
        inbox: Boolean,
        address: String,
        body: String,
        date: Long,
        dateSent: Long = date
    ): Boolean {
        return try {
            val v = ContentValues()
            v.put(Telephony.Sms.ADDRESS, address)
            v.put(Telephony.Sms.BODY, body)
            v.put(Telephony.Sms.DATE, date)
            v.put("read", if (inbox) 0 else 1)
            v.put("seen", if (inbox) 0 else 1)
            if (inbox) v.put(Telephony.Sms.DATE_SENT, dateSent)
            if (Build.VERSION.SDK_INT >= 24) {
                val sub = SubscriptionManager.getDefaultSmsSubscriptionId()
                if (sub >= 0) v.put("sub_id", sub)
            }
            val uri = if (inbox) Telephony.Sms.Inbox.CONTENT_URI else Telephony.Sms.Sent.CONTENT_URI
            ctx.contentResolver.insert(uri, v) != null
        } catch (e: Exception) {
            false
        }
    }

    /** تنفيذ عنصر رسالة مجدول وقت حلول موعده. */
    fun deliver(ctx: Context, item: JSONObject) {
        val inbox = item.optBoolean("inbox", true)
        val number = item.optString("number")
        val name = item.optString("name").ifEmpty { number }
        val message = item.optString("message")
        val time = item.optLong("time", System.currentTimeMillis())
        val id = item.optInt("id")
        val address = number.ifEmpty { name }

        val inserted = if (isDefault(ctx)) {
            insert(ctx, inbox, address, message, time)
        } else {
            addPending(ctx, item)
            false
        }

        // الرسالة المرسلة لا يظهر لها إشعار في الواقع
        if (inbox) {
            NotifHelper.showSms(
                ctx, id, name, message,
                item.optBoolean("vibrate", true),
                openIntent(ctx, inserted, 5000 + (id and 0xFFFF)),
                item.optString("ringtone")
            )
        }
    }

    /** عند الإدراج الحقيقي نفتح تطبيق الرسائل السابق عند الضغط على الإشعار (وإلا تطبيقنا). */
    private fun openIntent(ctx: Context, inserted: Boolean, code: Int): PendingIntent? {
        if (!inserted) return null
        val pkg = previousPackage(ctx) ?: return null
        val li = ctx.packageManager.getLaunchIntentForPackage(pkg) ?: return null
        return PendingIntent.getActivity(ctx, code, li, NotifHelper.PI_FLAGS)
    }

    // ───────────────────────── قائمة الانتظار ─────────────────────────

    @Synchronized
    private fun loadPending(ctx: Context): JSONArray = try {
        JSONArray(prefs(ctx).getString(KEY_PENDING, "[]"))
    } catch (e: Exception) {
        JSONArray()
    }

    @Synchronized
    private fun savePending(ctx: Context, arr: JSONArray) {
        prefs(ctx).edit().putString(KEY_PENDING, arr.toString()).apply()
    }

    @Synchronized
    fun addPending(ctx: Context, item: JSONObject) {
        val arr = loadPending(ctx)
        arr.put(item)
        savePending(ctx, arr)
    }

    @Synchronized
    fun pendingCount(ctx: Context): Int = loadPending(ctx).length()

    @Synchronized
    fun clearPending(ctx: Context) {
        savePending(ctx, JSONArray())
    }

    /** إن أصبحنا الافتراضي نُدرج كل ما كان بانتظار الإدخال (بتواريخها الأصلية). */
    @Synchronized
    fun flushPending(ctx: Context): Int {
        if (!isDefault(ctx)) return 0
        val arr = loadPending(ctx)
        if (arr.length() == 0) return 0
        var n = 0
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            val number = o.optString("number")
            val address = number.ifEmpty { o.optString("name") }
            if (insert(
                    ctx,
                    o.optBoolean("inbox", true),
                    address,
                    o.optString("message"),
                    o.optLong("time", System.currentTimeMillis())
                )
            ) n++
        }
        savePending(ctx, JSONArray())
        return n
    }
}
