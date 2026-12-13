package com.example.fake_call_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * ويدجت الشاشة الرئيسية: ضغطة واحدة تبدأ مكالمة وهمية بالتأخير المحفوظ في الإعدادات.
 * الضغطة تذهب إلى QuickCallReceiver مباشرة (بدون فتح التطبيق).
 */
class QuickCallWidget : AppWidgetProvider() {

    companion object {
        /** يعيد رسم كل نسخ الويدجت الموجودة (عند تغيير التأخير مثلاً). */
        fun refreshAll(ctx: Context) {
            try {
                val app = ctx.applicationContext
                val mgr = AppWidgetManager.getInstance(app)
                val ids = mgr.getAppWidgetIds(ComponentName(app, QuickCallWidget::class.java))
                for (id in ids) mgr.updateAppWidget(id, build(app))
            } catch (e: Exception) {
                // الويدجت ميزة إضافية
            }
        }

        fun build(ctx: Context): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.widget_quick_call)
            val d = QuickCall.delaySec(ctx)
            v.setTextViewText(
                R.id.widget_sub,
                if (d <= 1) "الآن" else "بعد ${QuickCall.label(d)}"
            )
            val i = Intent(ctx, QuickCallReceiver::class.java)
                .setAction(QuickCall.ACTION_TRIGGER)
                .putExtra(QuickCall.EXTRA_DELAY, -1)
            val pi = PendingIntent.getBroadcast(ctx, 4100, i, NotifHelper.PI_FLAGS)
            v.setOnClickPendingIntent(R.id.widget_root, pi)
            return v
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, build(context))
    }
}
