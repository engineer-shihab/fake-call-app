package com.example.fake_call_app

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * شاشة المكالمة الواردة: Activity منفصلة (مهمة مستقلة) تظهر فوق شاشة القفل وتُشغّل الشاشة.
 * تستخدم واجهة Flutter نفسها عبر نقطة دخول Dart اسمها callMain.
 */
@Suppress("DEPRECATION")
class CallActivity : FlutterActivity() {

    companion object {
        fun intent(ctx: Context, answer: Boolean = false): Intent =
            Intent(ctx, CallActivity::class.java)
                .addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
                .putExtra("answer", answer)
    }

    private var channel: MethodChannel? = null

    private val listener = Runnable { runOnUiThread { onSessionChanged() } }

    override fun getDartEntrypointFunctionName(): String = "callMain"

    override fun onCreate(savedInstanceState: Bundle?) {
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onCreate(savedInstanceState)
        CallSession.addListener(listener)
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        if (!CallSession.active()) finishAndRemoveTask()
    }

    override fun onDestroy() {
        CallSession.removeListener(listener)
        super.onDestroy()
    }

    private fun handleIntent(i: Intent?) {
        if (!CallSession.active()) {
            finishAndRemoveTask()
            return
        }
        if (i != null && i.getBooleanExtra("answer", false)) {
            i.removeExtra("answer")
            CallService.instance?.answer()
        }
    }

    private fun onSessionChanged() {
        if (!CallSession.active()) {
            finishAndRemoveTask()
            return
        }
        channel?.invokeMethod("state", CallSession.toMap())
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fakecall/call")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "getState" -> result.success(CallSession.toMap())
                "answer" -> {
                    CallService.instance?.answer()
                    result.success(null)
                }
                "end" -> {
                    val svc = CallService.instance
                    if (svc != null) svc.hangUp() else finishAndRemoveTask()
                    result.success(null)
                }
                "speaker" -> {
                    CallService.instance?.setSpeaker((call.arguments as? Boolean) ?: false)
                    result.success(null)
                }
                "mute" -> {
                    CallSession.muted = (call.arguments as? Boolean) ?: false
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
