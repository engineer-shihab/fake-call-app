package com.example.fake_call_app

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject

/** يُستدعى من AlarmManager عند حلول وقت العنصر. */
class AlarmReceiver : BroadcastReceiver() {
    companion object {
        const val EXTRA_ID = "id"

        /** تنفيذ العنصر فوراً: مكالمة => خدمة الرنين، رسالة => إدراج في الصندوق (إن أمكن) + إشعار. */
        fun fire(ctx: Context, item: JSONObject) {
            if (item.optString("type") == "call") {
                if (item.optString("callKind") == "outgoing") {
                    CallLogStore.logOutgoing(ctx, item)
                } else {
                    CallService.start(ctx, item.toString())
                }
            } else {
                SmsStore.deliver(ctx, item)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, -1)
        val item = AlarmScheduler.take(context, id) ?: return
        // نجدول الموعد القادم أولاً (للمتكرر) حتى لا يضيع إن تعثّر التنفيذ
        AlarmScheduler.scheduleNextOccurrence(context, item, System.currentTimeMillis() + 1000)
        fire(context, item)
    }
}

/** إعادة جدولة كل شيء بعد إعادة التشغيل أو تحديث التطبيق أو تغيير الوقت. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AlarmScheduler.rescheduleAll(context)
        QuickCall.restoreOnBoot(context, intent.action)
    }
}

/** أزرار الإشعار (رفض / إنهاء). */
class CallActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_END = "com.example.fake_call_app.action.CALL_END"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_END) return
        val svc = CallService.instance
        if (svc != null) {
            svc.hangUp()
        } else {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(CallService.NOTIF_ID)
        }
    }
}
