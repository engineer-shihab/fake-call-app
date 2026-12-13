package com.example.fake_call_app

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.role.RoleManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.content.ContentValues
import android.provider.ContactsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.provider.Telephony
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File

@Suppress("DEPRECATION")
class MainActivity : FlutterActivity() {

    companion object {
        /** هل واجهة التطبيق ظاهرة الآن؟ تستخدمها الخدمة لتقرر فتح شاشة المكالمة مباشرة. */
        @Volatile
        var visible = false

        private const val REQ_RINGTONE = 2001
        private const val REQ_FILE_RINGTONE = 2002
        private const val REQ_FILE_VOICE = 2003
        private const val REQ_FILE_SMS = 2004
        private const val SMS_SOUND_NAME = "fakecall_sms_sound"
        private const val REQ_NOTIF = 1001
        private const val REQ_CALLLOG_PERM = 1002
        private const val REQ_DEFAULT_SMS = 2010
        private const val REQ_RESTORE_SMS = 2011
        private const val REQ_CONTACT = 2012
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingPermResult: MethodChannel.Result? = null

    override fun onResume() {
        super.onResume()
        visible = true
        // إن كنا الافتراضي وهناك رسائل كانت بانتظار الإدخال نُدرجها الآن
        val n = SmsStore.flushPending(this)
        if (n > 0) toastFlushed(n)
    }

    override fun onPause() {
        visible = false
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NotifHelper.ensureChannels(this)
        LockChannel.register(flutterEngine, this) // قفل التطبيق (كلمة سر + بصمة)
        QuickCall.publishShortcuts(this) // اختصارات الشاشة الرئيسية

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fakecall/native")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "schedule" -> {
                            val m = call.arguments as Map<*, *>
                            val item = JSONObject()
                            item.put("id", (m["id"] as Number).toInt())
                            item.put("type", m["type"] as? String ?: "call")
                            item.put("name", m["name"] as? String ?: "")
                            item.put("number", m["number"] as? String ?: "")
                            item.put("message", m["message"] as? String ?: "")
                            item.put("inbox", m["inbox"] as? Boolean ?: true)
                            item.put("time", (m["time"] as Number).toLong())
                            item.put("vibrate", m["vibrate"] as? Boolean ?: true)
                            item.put("device", m["device"] as? String ?: "")
                            item.put("ringtone", m["ringtone"] as? String ?: "")
                            item.put("voice", m["voice"] as? String ?: "")
                            item.put("callKind", m["callKind"] as? String ?: "incoming")
                            item.put("outSeconds", (m["outSeconds"] as? Number)?.toInt() ?: 0)
                            item.put("repeatDays", (m["repeatDays"] as? Number)?.toInt() ?: 0)
                            if (item.getLong("time") <= System.currentTimeMillis() + 800) {
                                // المتكرر: نجدول موعده القادم ثم ننفّذ الآن
                                AlarmScheduler.scheduleNextOccurrence(
                                    this, item, System.currentTimeMillis() + 800
                                )
                                AlarmReceiver.fire(this, item)
                            } else {
                                AlarmScheduler.add(this, item)
                            }
                            result.success(true)
                        }
                        "cancel" -> {
                            AlarmScheduler.cancel(this, (call.arguments as Number).toInt())
                            result.success(null)
                        }
                        "cancelAll" -> {
                            AlarmScheduler.cancelAll(this)
                            SmsStore.clearPending(this)
                            result.success(null)
                        }
                        "status" -> result.success(status())
                        "setClockMode" -> {
                            AlarmScheduler.setClockMode(this, call.arguments as? Boolean ?: false)
                            result.success(null)
                        }
                        "requestNotifications" -> {
                            if (Build.VERSION.SDK_INT >= 33) {
                                requestPermissions(
                                    arrayOf("android.permission.POST_NOTIFICATIONS"), REQ_NOTIF
                                )
                            }
                            result.success(null)
                        }
                        "openSettings" -> {
                            openSettings(call.arguments as? String ?: "")
                            result.success(null)
                        }
                        "pickRingtone" -> {
                            val i = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_RINGTONE)
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "اختر النغمة")
                            val cur = call.arguments as? String
                            if (cur != null && cur.startsWith("content:")) {
                                i.putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(cur))
                            }
                            startPick(result, i, REQ_RINGTONE)
                        }
                        "pickNotificationSound" -> {
                            // منتقي أصوات الإشعارات في النظام (يعيد نفس صيغة منتقي النغمات)
                            val i = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_NOTIFICATION)
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "اختر صوت الرسالة")
                            val cur = call.arguments as? String
                            if (cur != null && cur.startsWith("content:")) {
                                i.putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(cur))
                            }
                            startPick(result, i, REQ_RINGTONE)
                        }
                        "pickAudioFile" -> {
                            val kind = call.arguments as? String ?: "ringtone"
                            if (kind == "sms" && Build.VERSION.SDK_INT < 29) {
                                result.error(
                                    "unsupported",
                                    "ملف صوتي مخصص للرسائل يحتاج أندرويد 10 أو أحدث",
                                    null
                                )
                                return@setMethodCallHandler
                            }
                            val i = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            i.addCategory(Intent.CATEGORY_OPENABLE)
                            i.type = "audio/*"
                            startPick(
                                result, i,
                                when (kind) {
                                    "voice" -> REQ_FILE_VOICE
                                    "sms" -> REQ_FILE_SMS
                                    else -> REQ_FILE_RINGTONE
                                }
                            )
                        }
                        "setQuickConfig" -> {
                            QuickCall.setConfig(this, call.arguments as? String ?: "{}")
                            result.success(null)
                        }
                        "setQuickOptions" -> {
                            QuickCall.setOptions(
                                this, call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                            )
                            result.success(null)
                        }
                        "setShake" -> {
                            val on = call.arguments as? Boolean ?: false
                            if (on) {
                                QuickCall.setShakeEnabled(this, true)
                                try {
                                    ShakeService.start(this)
                                } catch (e: Exception) {
                                    QuickCall.setShakeEnabled(this, false)
                                    throw e
                                }
                            } else {
                                QuickCall.setShakeEnabled(this, false)
                                ShakeService.stop(this)
                            }
                            result.success(true)
                        }
                        "quickTrigger" -> result.success(QuickCall.trigger(this))
                        "shareText" -> {
                            // مشاركة نص (تقرير مشكلة) عبر نافذة اختيار التطبيق: بريد، واتساب...
                            val m = call.arguments as Map<*, *>
                            val send = Intent(Intent.ACTION_SEND)
                            send.type = "text/plain"
                            send.putExtra(Intent.EXTRA_SUBJECT, m["subject"] as? String ?: "")
                            send.putExtra(Intent.EXTRA_TEXT, m["text"] as? String ?: "")
                            startActivity(
                                Intent.createChooser(send, m["title"] as? String ?: "إرسال")
                            )
                            result.success(true)
                        }
                        "openUrl" -> {
                            // فتح رابط خارجي (واتساب/تيليجرام/متصفح/بريد) عبر التطبيق المناسب
                            val url = call.arguments as? String ?: ""
                            val uri = Uri.parse(url)
                            val okScheme = uri.scheme in listOf("https", "http", "mailto", "tel")
                            val opened = okScheme && try {
                                startActivity(
                                    Intent(Intent.ACTION_VIEW, uri)
                                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                )
                                true
                            } catch (e: Exception) {
                                false
                            }
                            result.success(opened)
                        }
                        "requestDefaultSms" -> requestDefaultSms(result)
                        "restoreSms" -> restoreSms(call.arguments as? String ?: "app", result)
                        "flushSms" -> result.success(SmsStore.flushPending(this))
                        "setCallLog" -> {
                            CallLogStore.setEnabled(this, call.arguments as? Boolean ?: false)
                            result.success(null)
                        }
                        "requestCallLogPermission" -> requestCallLogPermission(result)
                        "pickContact" -> {
                            // منتقي جهات الاتصال في النظام: لا يحتاج إذن READ_CONTACTS
                            val i = Intent(
                                Intent.ACTION_PICK,
                                ContactsContract.CommonDataKinds.Phone.CONTENT_URI
                            )
                            startPick(result, i, REQ_CONTACT)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("native_error", e.message, null)
                }
            }
    }

    // ───────────────────────── الحالة والأذونات ─────────────────────────

    private fun status(): HashMap<String, Any> {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val prev = SmsStore.previousPackage(this)
        return hashMapOf(
            "sdk" to Build.VERSION.SDK_INT,
            "release" to (Build.VERSION.RELEASE ?: ""),
            "model" to (Build.MODEL ?: ""),
            "manufacturer" to Build.MANUFACTURER,
            "notifications" to nm.areNotificationsEnabled(),
            "fullScreen" to (Build.VERSION.SDK_INT < 34 || nm.canUseFullScreenIntent()),
            "overlay" to (Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(this)),
            "battery" to (Build.VERSION.SDK_INT < 23 || pm.isIgnoringBatteryOptimizations(packageName)),
            "exactAlarm" to (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()),
            "clockMode" to AlarmScheduler.clockMode(this),
            "smsDefault" to SmsStore.isDefault(this),
            "smsPrevPkg" to (prev ?: ""),
            "smsPrevLabel" to (if (prev != null) SmsStore.appLabel(this, prev) else ""),
            "smsPending" to SmsStore.pendingCount(this),
            "smsFuture" to AlarmScheduler.countType(this, "sms"),
            "callLogPerm" to CallLogStore.hasPermission(this),
            "callLogEnabled" to CallLogStore.enabled(this),
            "quickDelay" to QuickCall.delaySec(this),
            "shake" to QuickCall.shakeEnabled(this),
            "shakeRunning" to ShakeService.running,
            "shakeScreenOff" to QuickCall.shakeScreenOff(this),
            "shakeSens" to QuickCall.shakeSensitivity(this)
        )
    }

    private fun openSettings(target: String) {
        val pkg = Uri.parse("package:$packageName")
        val i: Intent = when (target) {
            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            "fullScreen" -> Intent("android.settings.MANAGE_APP_USE_FULL_SCREEN_INTENT", pkg)
            "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, pkg)
            "battery" -> Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, pkg)
            "exactAlarm" -> Intent("android.settings.REQUEST_SCHEDULE_EXACT_ALARM", pkg)
            else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg)
        }
        try {
            startActivity(i)
        } catch (e: Exception) {
            // احتياطياً: صفحة معلومات التطبيق
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg))
        }
    }

    // ───────────────────────── إذن سجل المكالمات ─────────────────────────

    private fun requestCallLogPermission(result: MethodChannel.Result) {
        if (CallLogStore.hasPermission(this)) {
            result.success(true)
            return
        }
        pendingPermResult?.success(false)
        pendingPermResult = result
        requestPermissions(arrayOf(Manifest.permission.WRITE_CALL_LOG), REQ_CALLLOG_PERM)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_CALLLOG_PERM) {
            val r = pendingPermResult
            pendingPermResult = null
            val ok = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            r?.success(ok)
        }
    }

    // ───────────────────────── تطبيق الرسائل الافتراضي ─────────────────────────

    private fun toastFlushed(n: Int) {
        Toast.makeText(this, "تمت إضافة $n رسالة إلى صندوق الرسائل", Toast.LENGTH_SHORT).show()
    }

    /** يطلب أن يصبح التطبيق هو الافتراضي (نافذة النظام تطلب موافقتك). */
    private fun requestDefaultSms(result: MethodChannel.Result) {
        if (SmsStore.isDefault(this)) {
            SmsStore.flushPending(this)
            result.success(true)
            return
        }
        SmsStore.rememberPrevious(this)
        var roleIntent: Intent? = null
        if (Build.VERSION.SDK_INT >= 29) {
            val rm = getSystemService(RoleManager::class.java)
            if (rm != null && rm.isRoleAvailable(RoleManager.ROLE_SMS)) {
                roleIntent = rm.createRequestRoleIntent(RoleManager.ROLE_SMS)
            }
        }
        val i = roleIntent
            ?: Intent(Telephony.Sms.Intents.ACTION_CHANGE_DEFAULT)
                .putExtra(Telephony.Sms.Intents.EXTRA_PACKAGE_NAME, packageName)
        startPick(result, i, REQ_DEFAULT_SMS)
    }

    /**
     * mode = "change": نافذة تغيير الافتراضي لتطبيقك السابق (تعمل غالباً حتى أندرويد 9 فقط).
     *        "app": فتح تطبيق الرسائل السابق (يعرض هو نافذة "تعيين كافتراضي").
     *        غير ذلك: فتح إعدادات التطبيقات الافتراضية في النظام.
     * من أندرويد 10 لا يستطيع تطبيق أن يعيّن تطبيقاً آخر كافتراضي بنفسه.
     */
    private fun restoreSms(mode: String, result: MethodChannel.Result) {
        val prev = SmsStore.previousPackage(this)
        when (mode) {
            "change" -> {
                if (prev == null) {
                    result.success(false)
                    return
                }
                val i = Intent(Telephony.Sms.Intents.ACTION_CHANGE_DEFAULT)
                    .putExtra(Telephony.Sms.Intents.EXTRA_PACKAGE_NAME, prev)
                startPick(result, i, REQ_RESTORE_SMS)
            }
            "app" -> {
                val li = if (prev != null) packageManager.getLaunchIntentForPackage(prev) else null
                if (li == null) {
                    result.success(false)
                    return
                }
                startActivity(li)
                result.success(true)
            }
            else -> {
                try {
                    startActivity(Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS))
                } catch (e: Exception) {
                    startActivity(Intent(Settings.ACTION_SETTINGS))
                }
                result.success(true)
            }
        }
    }

    // ───────────────────────── اختيار النغمة / الملفات ─────────────────────────

    private fun startPick(result: MethodChannel.Result, intent: Intent, code: Int) {
        pendingResult?.success(null)
        pendingResult = result
        try {
            startActivityForResult(intent, code)
        } catch (e: Exception) {
            pendingResult = null
            throw e
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == REQ_DEFAULT_SMS || requestCode == REQ_RESTORE_SMS) {
            val r = pendingResult
            pendingResult = null
            val isDef = SmsStore.isDefault(this)
            if (isDef) {
                val n = SmsStore.flushPending(this)
                if (n > 0) toastFlushed(n)
            }
            // طلب الافتراضي: النجاح = أصبحنا الافتراضي. الاستعادة: النجاح = لم نعد الافتراضي.
            r?.success(if (requestCode == REQ_DEFAULT_SMS) isDef else !isDef)
            return
        }

        if (requestCode == REQ_CONTACT) {
            val r = pendingResult
            pendingResult = null
            var out: HashMap<String, String>? = null
            val uri = data?.data
            if (resultCode == RESULT_OK && uri != null) {
                try {
                    contentResolver.query(
                        uri,
                        arrayOf(
                            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                            ContactsContract.CommonDataKinds.Phone.NUMBER
                        ),
                        null, null, null
                    )?.use { c ->
                        if (c.moveToFirst()) {
                            out = hashMapOf(
                                "name" to (c.getString(0) ?: ""),
                                "number" to (c.getString(1) ?: "")
                            )
                        }
                    }
                } catch (e: Exception) {
                    out = null
                }
            }
            r?.success(out)
            return
        }

        if (requestCode != REQ_RINGTONE && requestCode != REQ_FILE_RINGTONE &&
            requestCode != REQ_FILE_VOICE && requestCode != REQ_FILE_SMS
        ) return
        val res = pendingResult ?: return
        pendingResult = null

        if (resultCode != RESULT_OK || data == null) {
            res.success(null)
            return
        }

        if (requestCode == REQ_RINGTONE) {
            val uri = data.getParcelableExtra<Uri>(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            if (uri == null) {
                res.success(null)
                return
            }
            val title = try {
                RingtoneManager.getRingtone(this, uri).getTitle(this)
            } catch (e: Exception) {
                "نغمة"
            }
            res.success(hashMapOf("value" to uri.toString(), "title" to title))
            return
        }

        val uri = data.data
        if (uri == null) {
            res.success(null)
            return
        }
        if (requestCode == REQ_FILE_SMS) {
            Thread {
                try {
                    val r = publishSmsSound(uri)
                    runOnUiThread { res.success(r) }
                } catch (e: Exception) {
                    runOnUiThread { res.error("copy_failed", e.message, null) }
                }
            }.start()
            return
        }
        val prefix = if (requestCode == REQ_FILE_VOICE) "caller_voice" else "custom_ringtone"
        Thread {
            try {
                val r = copyPicked(uri, prefix)
                runOnUiThread { res.success(r) }
            } catch (e: Exception) {
                runOnUiThread { res.error("copy_failed", e.message, null) }
            }
        }.start()
    }

    /**
     * صوت إشعار الرسالة المخصص: النظام (SystemUI) لا يستطيع قراءة مجلد التطبيق الخاص،
     * فننشر الملف في MediaStore (مجلد Notifications) ليصبح له URI من نوع content://
     * يقرأه النظام. على أندرويد 10 يكفي هذا بلا أي إذن تخزين. نحذف نسختنا السابقة أولاً.
     */
    @android.annotation.TargetApi(29)
    private fun publishSmsSound(src: Uri): HashMap<String, String> {
        var display = "ملف صوتي"
        contentResolver.query(src, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { c ->
                if (c.moveToFirst()) {
                    val n = c.getString(0)
                    if (!n.isNullOrEmpty()) display = n
                }
            }
        val ext = display.substringAfterLast('.', "")
            .lowercase().filter { it.isLetterOrDigit() }.take(5).ifEmpty { "mp3" }
        val mime = contentResolver.getType(src) ?: "audio/mpeg"
        val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)

        // حذف ما نشرناه سابقاً (ملفاتنا فقط)
        try {
            contentResolver.delete(
                collection,
                MediaStore.MediaColumns.DISPLAY_NAME + " LIKE ?",
                arrayOf("$SMS_SOUND_NAME%")
            )
        } catch (e: Exception) {
            // قد لا يوجد شيء للحذف
        }

        val values = ContentValues()
        values.put(MediaStore.MediaColumns.DISPLAY_NAME, "$SMS_SOUND_NAME.$ext")
        values.put(MediaStore.MediaColumns.MIME_TYPE, mime)
        values.put(MediaStore.MediaColumns.RELATIVE_PATH, "Notifications/")
        values.put(MediaStore.Audio.Media.TITLE, display.substringBeforeLast('.'))
        values.put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
        values.put(MediaStore.MediaColumns.IS_PENDING, 1)
        val dest = contentResolver.insert(collection, values)
            ?: throw IllegalStateException("تعذّر حفظ الصوت")
        try {
            contentResolver.openInputStream(src)?.use { input ->
                contentResolver.openOutputStream(dest)?.use { out -> input.copyTo(out) }
                    ?: throw IllegalStateException("تعذّر الكتابة")
            } ?: throw IllegalStateException("تعذّر فتح الملف")
        } catch (e: Exception) {
            contentResolver.delete(dest, null, null)
            throw e
        }
        val done = ContentValues()
        done.put(MediaStore.MediaColumns.IS_PENDING, 0)
        contentResolver.update(dest, done, null, null)

        return hashMapOf("value" to dest.toString(), "title" to display)
    }

    /** ننسخ الملف المختار إلى مجلد التطبيق حتى لا نعتمد على صلاحيات المصدر. */
    private fun copyPicked(uri: Uri, prefix: String): HashMap<String, String> {
        var display = "ملف صوتي"
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { c ->
                if (c.moveToFirst()) {
                    val n = c.getString(0)
                    if (!n.isNullOrEmpty()) display = n
                }
            }
        val ext = display.substringAfterLast('.', "")
            .lowercase()
            .filter { it.isLetterOrDigit() }
            .take(5)
            .ifEmpty { "mp3" }

        filesDir.listFiles()?.forEach {
            if (it.name.startsWith(prefix)) it.delete()
        }
        val dest = File(filesDir, "$prefix.$ext")
        contentResolver.openInputStream(uri)?.use { input ->
            dest.outputStream().use { out -> input.copyTo(out) }
        } ?: throw IllegalStateException("تعذّر فتح الملف")

        return hashMapOf("value" to Uri.fromFile(dest).toString(), "title" to display)
    }
}
