package com.zu.pick

import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.zu.pick/accessibility"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isServiceEnabled" -> {
                        result.success(isAccessibilityServiceEnabled())
                    }
                    "openAccessibilitySettings" -> {
                        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(intent)
                        result.success(true)
                    }
                    "updateConfig" -> {
                        val prefs = getSharedPreferences("zupick_prefs", Context.MODE_PRIVATE)
                        prefs.edit().apply {
                            putBoolean("master_enabled", call.argument<Boolean>("master_enabled") ?: false)
                            putBoolean("porter_enabled", call.argument<Boolean>("porter_enabled") ?: true)
                            putBoolean("rapido_enabled", call.argument<Boolean>("rapido_enabled") ?: true)
                            putFloat("min_fare", (call.argument<Double>("min_fare") ?: 0.0).toFloat())
                            putFloat("max_pickup_km", (call.argument<Double>("max_pickup_km") ?: 10.0).toFloat())
                            putFloat("max_drop_km", (call.argument<Double>("max_drop_km") ?: 30.0).toFloat())
                            putString("include_keywords", call.argument<String>("include_keywords") ?: "")
                            putString("exclude_keywords", call.argument<String>("exclude_keywords") ?: "")
                            apply()
                        }
                        result.success(true)
                    }
                    "getLogs" -> {
                        val prefs = getSharedPreferences("zupick_prefs", Context.MODE_PRIVATE)
                        val raw = prefs.getString("order_logs", "") ?: ""
                        val list = if (raw.isEmpty()) emptyList<String>() else raw.split("||")
                        result.success(list)
                    }
                    "clearLogs" -> {
                        val prefs = getSharedPreferences("zupick_prefs", Context.MODE_PRIVATE)
                        prefs.edit().remove("order_logs").apply()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val expectedService = "${packageName}/${ZupickAccessibilityService::class.java.canonicalName}"
        val enabledServices = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false

        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabledServices)
        while (splitter.hasNext()) {
            if (splitter.next().equals(expectedService, ignoreCase = true)) {
                return true
            }
        }
        return false
    }
}
