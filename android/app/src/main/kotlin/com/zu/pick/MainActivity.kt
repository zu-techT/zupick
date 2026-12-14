package com.zu.pick

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val channelName = "com.zu.pick/accessibility"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences(ZupickAccessibilityService.PREFS, Context.MODE_PRIVATE)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isServiceEnabled" -> result.success(isAccessibilityServiceEnabled())

                    "openAccessibilitySettings" -> {
                        startActivity(
                            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            },
                        )
                        result.success(true)
                    }

                    "openBatterySettings" -> {
                        val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        try {
                            startActivity(intent)
                        } catch (_: Exception) {
                            startActivity(
                                Intent(Settings.ACTION_SETTINGS).apply {
                                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                                },
                            )
                        }
                        result.success(true)
                    }

                    "openAppSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName"),
                            ).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK },
                        )
                        result.success(true)
                    }

                    "updateConfig" -> {
                        val raw = call.argument<String>("config_json")
                        if (raw.isNullOrBlank()) {
                            result.error("bad_config", "config_json missing", null)
                        } else {
                            prefs.edit().putString(ZupickAccessibilityService.KEY_CONFIG, raw).apply()
                            result.success(true)
                        }
                    }

                    "getLogs" -> {
                        val raw = prefs.getString(ZupickAccessibilityService.KEY_LOGS, "") ?: ""
                        result.success(if (raw.isEmpty()) emptyList<String>() else raw.split("||"))
                    }

                    "clearLogs" -> {
                        prefs.edit().remove(ZupickAccessibilityService.KEY_LOGS).apply()
                        result.success(true)
                    }

                    "getAcceptedHistory" -> {
                        val raw = prefs.getString(ZupickAccessibilityService.KEY_HISTORY, "[]") ?: "[]"
                        result.success(readHistory(raw))
                    }

                    "clearAcceptedHistory" -> {
                        prefs.edit().remove(ZupickAccessibilityService.KEY_HISTORY).apply()
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun readHistory(raw: String): List<Map<String, Any?>> {
        val out = mutableListOf<Map<String, Any?>>()
        try {
            val array = JSONArray(raw)
            for (i in 0 until array.length()) {
                val item = array.optJSONObject(i) ?: continue
                val map = mutableMapOf<String, Any?>()
                val keys = item.keys()
                while (keys.hasNext()) {
                    val key = keys.next()
                    map[key] = item.get(key)
                }
                out.add(map)
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return out
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val expectedService = "${packageName}/${ZupickAccessibilityService::class.java.canonicalName}"
        val enabledServices = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ) ?: return false

        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabledServices)
        while (splitter.hasNext()) {
            if (splitter.next().equals(expectedService, ignoreCase = true)) return true
        }
        return false
    }
}
