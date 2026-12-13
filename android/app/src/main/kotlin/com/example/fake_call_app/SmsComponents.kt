package com.example.fake_call_app

import android.app.Activity
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.IBinder
import android.provider.Telephony
import android.widget.Toast

/**
 * المكوّنات التي يشترطها النظام كي يسمح للتطبيق بأن يكون "تطبيق الرسائل الافتراضي".
 * الاستقبال الحقيقي للرسائل النصية (SMS) مُنفّذ كاملاً حتى لا تضيع رسائلك الحقيقية
 * أثناء كون التطبيق هو الافتراضي. أما MMS فلا نعالجه (يضيع أثناء ذلك).
 */
class SmsDeliverReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_DELIVER_ACTION) return
        try {
            val msgs = Telephony.Sms.Intents.getMessagesFromIntent(intent)
            if (msgs == null || msgs.isEmpty()) return
            val first = msgs[0]
            val address = first.displayOriginatingAddress ?: first.originatingAddress ?: return
            val body = StringBuilder()
            for (m in msgs) body.append(m.displayMessageBody ?: "")
            val text = body.toString()
            SmsStore.insert(
                context, true, address, text,
                System.currentTimeMillis(), first.timestampMillis
            )
            val nid = 20000 + ((System.currentTimeMillis() / 1000) % 100000).toInt()
            NotifHelper.showSms(context, nid, address, text, true, null)
        } catch (e: Exception) {
            // تجاهل
        }
    }
}

/** MMS غير مدعوم: وُجد فقط لاستيفاء شروط التطبيق الافتراضي. */
class MmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // لا شيء
    }
}

/** خدمة "الرد برسالة" التي يشترطها النظام. لا ترسل شيئاً. */
class RespondViaMessageService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        stopSelf(startId)
        return START_NOT_STICKY
    }
}

/**
 * يستقبل نوايا sms:/smsto:/mms:/mmsto: (مثل الضغط على رقم هاتف ثم "رسالة").
 * لا نرسل رسائل حقيقية، لذلك نحوّل الطلب إلى تطبيق الرسائل السابق إن أمكن.
 */
class ComposeSmsActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        forward()
        finish()
    }

    private fun forward() {
        val prev = SmsStore.previousPackage(this)
        if (prev != null && prev != packageName) {
            try {
                val fwd = Intent(intent.action ?: Intent.ACTION_SENDTO, intent.data)
                fwd.setPackage(prev)
                intent.extras?.let { fwd.putExtras(it) }
                startActivity(fwd)
                return
            } catch (e: Exception) {
                // نجرّب فتح التطبيق مباشرة
            }
            try {
                val li = packageManager.getLaunchIntentForPackage(prev)
                if (li != null) {
                    startActivity(li)
                    return
                }
            } catch (e: Exception) {
                // تجاهل
            }
        }
        Toast.makeText(this, "هذا التطبيق لا يرسل رسائل حقيقية", Toast.LENGTH_LONG).show()
    }
}
