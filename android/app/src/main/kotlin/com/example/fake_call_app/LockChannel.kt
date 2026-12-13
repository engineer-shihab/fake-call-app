package com.example.fake_call_app

import android.annotation.TargetApi
import android.app.Activity
import android.content.Context
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.util.Base64
import android.view.WindowManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.concurrent.Executors
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

/**
 * قفل التطبيق: كلمة سر (PBKDF2 مع ملح) + بصمة (BiometricPrompt من إطار أندرويد، بلا مكتبات).
 * القناة: "fakecall/lock". لا علاقة له بخدمة المكالمة ولا بالجدولة: المكالمات المجدولة تعمل والتطبيق مقفل.
 * كل شيء محلي في SharedPreferences الخاصة بالتطبيق.
 */
object LockChannel {
    private const val CHANNEL = "fakecall/lock"
    private const val PREFS = "app_lock"
    private const val ITERATIONS = 100_000
    private const val FREE_TRIES = 5

    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    fun register(engine: FlutterEngine, activity: Activity) {
        val prefs = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        applySecure(activity, prefs)

        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getConfig" -> {
                            val now = System.currentTimeMillis()
                            val until = prefs.getLong("locked_until", 0L)
                            result.success(
                                mapOf(
                                    "enabled" to prefs.getBoolean("enabled", false),
                                    "biometric" to prefs.getBoolean("biometric", false),
                                    "timeoutSec" to prefs.getInt("timeout_sec", 60),
                                    "hideContent" to prefs.getBoolean("hide_content", false),
                                    "hasPassword" to prefs.contains("pw_hash"),
                                    "bioStatus" to bioStatus(activity),
                                    "lockedMs" to (if (until > now) until - now else 0L)
                                )
                            )
                        }

                        "setPassword" -> {
                            val pw = call.argument<String>("pw") ?: ""
                            worker.execute {
                                try {
                                    val salt = ByteArray(16).also { SecureRandom().nextBytes(it) }
                                    val h = hash(pw, salt)
                                    prefs.edit()
                                        .putString("pw_salt", Base64.encodeToString(salt, Base64.NO_WRAP))
                                        .putString("pw_hash", Base64.encodeToString(h, Base64.NO_WRAP))
                                        .putInt("fails", 0)
                                        .putLong("locked_until", 0L)
                                        .apply()
                                    mainHandler.post { result.success(true) }
                                } catch (e: Exception) {
                                    mainHandler.post { result.error("lock", e.message, null) }
                                }
                            }
                        }

                        "verify" -> {
                            val pw = call.argument<String>("pw") ?: ""
                            worker.execute {
                                try {
                                    val out = verify(prefs, pw)
                                    mainHandler.post { result.success(out) }
                                } catch (e: Exception) {
                                    mainHandler.post { result.error("lock", e.message, null) }
                                }
                            }
                        }

                        "setEnabled" -> {
                            prefs.edit().putBoolean("enabled", call.argument<Boolean>("v") ?: false).apply()
                            applySecure(activity, prefs)
                            result.success(true)
                        }

                        "setBiometric" -> {
                            prefs.edit().putBoolean("biometric", call.argument<Boolean>("v") ?: false).apply()
                            result.success(true)
                        }

                        "setTimeout" -> {
                            prefs.edit().putInt("timeout_sec", call.argument<Int>("v") ?: 60).apply()
                            result.success(true)
                        }

                        "setHideContent" -> {
                            prefs.edit().putBoolean("hide_content", call.argument<Boolean>("v") ?: false).apply()
                            applySecure(activity, prefs)
                            result.success(true)
                        }

                        "clearAll" -> {
                            prefs.edit()
                                .remove("pw_salt").remove("pw_hash")
                                .putBoolean("enabled", false)
                                .putBoolean("biometric", false)
                                .putInt("fails", 0)
                                .putLong("locked_until", 0L)
                                .apply()
                            applySecure(activity, prefs)
                            result.success(true)
                        }

                        "authBiometric" -> authBiometric(activity, result)

                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("lock", e.message, null)
                }
            }
    }

    // ── كلمة السر ──

    private fun hash(pw: String, salt: ByteArray): ByteArray {
        val spec = PBEKeySpec(pw.toCharArray(), salt, ITERATIONS, 256)
        val alg = if (Build.VERSION.SDK_INT >= 26) "PBKDF2WithHmacSHA256" else "PBKDF2WithHmacSHA1"
        return SecretKeyFactory.getInstance(alg).generateSecret(spec).encoded
    }

    private fun verify(prefs: SharedPreferences, pw: String): Map<String, Any> {
        val now = System.currentTimeMillis()
        val until = prefs.getLong("locked_until", 0L)
        if (now < until) return mapOf("ok" to false, "remainingMs" to (until - now))

        val saltB64 = prefs.getString("pw_salt", null)
        val hashB64 = prefs.getString("pw_hash", null)
        if (saltB64 == null || hashB64 == null) return mapOf("ok" to false, "remainingMs" to 0L)

        val expected = Base64.decode(hashB64, Base64.NO_WRAP)
        val actual = hash(pw, Base64.decode(saltB64, Base64.NO_WRAP))
        if (MessageDigest.isEqual(expected, actual)) {
            prefs.edit().putInt("fails", 0).putLong("locked_until", 0L).apply()
            return mapOf("ok" to true, "remainingMs" to 0L)
        }

        // محاولة خاطئة: بعد 5 محاولات حرّة ينتظر المستخدم 30ث ثم يتضاعف الانتظار (حتى 10 دقائق)
        val fails = prefs.getInt("fails", 0) + 1
        var wait = 0L
        val e = prefs.edit().putInt("fails", fails)
        if (fails >= FREE_TRIES) {
            val step = minOf(fails - FREE_TRIES, 5)
            wait = minOf(30_000L * (1L shl step), 600_000L)
            e.putLong("locked_until", now + wait)
        }
        e.apply()
        return mapOf("ok" to false, "remainingMs" to wait)
    }

    // ── منع لقطات الشاشة ومعاينة «الأحدث» ──

    private fun applySecure(activity: Activity, prefs: SharedPreferences) {
        val on = prefs.getBoolean("enabled", false) && prefs.getBoolean("hide_content", false)
        activity.runOnUiThread {
            if (on) {
                activity.window.setFlags(
                    WindowManager.LayoutParams.FLAG_SECURE,
                    WindowManager.LayoutParams.FLAG_SECURE
                )
            } else {
                activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
        }
    }

    // ── البصمة ──

    @Suppress("DEPRECATION")
    @TargetApi(29)
    private fun bioStatus(activity: Activity): String = try {
        bioStatusRaw(activity)
    } catch (e: Exception) {
        // مثلاً SecurityException عند غياب الإذن: لا نُسقط getConfig كله بسبب البصمة
        "unavailable"
    }

    @Suppress("DEPRECATION")
    @TargetApi(29)
    private fun bioStatusRaw(activity: Activity): String {
        if (Build.VERSION.SDK_INT < 29) {
            val hasFp = activity.packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
            return if (Build.VERSION.SDK_INT >= 28 && hasFp) "ok" else "unavailable"
        }
        val bm = activity.getSystemService(BiometricManager::class.java) ?: return "unavailable"
        val r = if (Build.VERSION.SDK_INT >= 30) {
            bm.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK)
        } else {
            bm.canAuthenticate()
        }
        return when (r) {
            BiometricManager.BIOMETRIC_SUCCESS -> "ok"
            BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED -> "none_enrolled"
            else -> "unavailable"
        }
    }

    @TargetApi(28)
    private fun authBiometric(activity: Activity, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 28) {
            result.success("unsupported")
            return
        }
        var done = false
        fun finish(v: String) {
            if (!done) {
                done = true
                result.success(v)
            }
        }
        val exec = activity.mainExecutor
        val prompt = BiometricPrompt.Builder(activity)
            .setTitle("فتح التطبيق")
            .setSubtitle("المس مستشعر البصمة")
            .setNegativeButton("استخدام كلمة السر", exec) { _, _ -> finish("cancel") }
            .build()
        prompt.authenticate(
            CancellationSignal(),
            exec,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) {
                    finish("ok")
                }

                override fun onAuthenticationError(code: Int, msg: CharSequence?) {
                    // 5 = CANCELED، 10 = USER_CANCELED، 13 = NEGATIVE_BUTTON
                    finish(if (code == 5 || code == 10 || code == 13) "cancel" else "error")
                }
            }
        )
    }
}
