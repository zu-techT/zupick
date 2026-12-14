package com.zu.pick

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.Context
import android.graphics.Path
import android.graphics.Rect
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.regex.Pattern

/**
 * Reads incoming ride-offer screens on supported driver apps and taps accept or
 * reject based on the filters stored by the Flutter app in [PREFS].
 *
 * Everything here runs on the device. Only a small ride summary is stored for
 * the History tab, and that summary is uploaded only when the user is logged in.
 */
class ZupickAccessibilityService : AccessibilityService() {

    companion object {
        const val PREFS = "zupick_prefs"
        const val KEY_CONFIG = "config_json"
        const val KEY_LOGS = "order_logs"
        const val KEY_HISTORY = "accepted_history"
        private const val COOLDOWN_MS = 3200L
    }

    private var lastActionTime = 0L
    private var lastSignature: String? = null

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val pkg = event.packageName?.toString()?.lowercase(Locale.getDefault()) ?: return

        val platform = detectPlatform(pkg) ?: return
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val config = readConfig(prefs) ?: return
        if (!config.master) return
        val rules = config.platforms[platform] ?: return
        if (!rules.enabled) return

        val now = System.currentTimeMillis()
        if (now - lastActionTime < COOLDOWN_MS) return

        val root = rootInActiveWindow ?: return
        val lines = collectLines(root).filter { it.isNotBlank() }
        if (lines.isEmpty()) return
        val allText = lines.joinToString(" ")
        val lower = allText.lowercase(Locale.getDefault())

        if (!looksLikeOffer(lower)) return

        val fare = extractFare(allText)
        val distances = extractDistances(allText)
        val pickupKm = distances.getOrNull(0)
        val dropKm = distances.getOrNull(1)
        val pickupLine = lines.firstOrNull { it.contains("pickup", true) && it.length < 90 }
        val dropLine = lines.firstOrNull {
            (it.contains("drop", true) || it.contains("deliver", true)) && it.length < 90
        }

        val signature = "$platform|$fare|$pickupLine|$dropLine|${lower.take(90)}"
        if (signature == lastSignature && now - lastActionTime < 12_000) return

        val skipReason = evaluate(
            rules = rules,
            allText = lower,
            fare = fare,
            pickupKm = pickupKm,
            dropKm = dropKm,
        )

        lastActionTime = now
        lastSignature = signature

        if (skipReason != null) {
            if (rules.autoReject) {
                val rejected = performReject(root, platform)
                if (rejected) {
                    appendLog("REJECTED [$platform]: $skipReason")
                    recordRide(platform, "auto_reject", fare, pickupLine, dropLine, pickupKm, dropKm)
                } else {
                    appendLog("SKIP [$platform]: $skipReason (no reject button)")
                    recordRide(platform, "rejected", fare, pickupLine, dropLine, pickupKm, dropKm)
                }
            } else {
                appendLog("SKIP [$platform]: $skipReason")
                recordRide(platform, "rejected", fare, pickupLine, dropLine, pickupKm, dropKm)
            }
            return
        }

        val accepted = when (platform) {
            "porter" -> performSwipeAccept(root)
            "uber" -> performSwipeAccept(root) || performAcceptTap(root)
            else -> performAcceptTap(root) || performSwipeAccept(root)
        }

        if (accepted) {
            appendLog("ACCEPTED [$platform]: ₹${fare ?: "?"} · pickup ${pickupKm ?: "?"}km")
            recordRide(platform, "accepted", fare, pickupLine, dropLine, pickupKm, dropKm)
        } else {
            appendLog("FAILED [$platform]: accept action not found")
        }
    }

    override fun onInterrupt() {}

    // ---------------------------------------------------------------- detection

    private fun detectPlatform(pkg: String): String? {
        return when {
            pkg.contains("rapido") && !pkg.contains("rider") -> "rapido"
            pkg.contains("uber.driver") || pkg.contains("ubercab.driver") || pkg.contains("uberdriver") -> "uber"
            pkg.contains("porter") && !pkg.contains("customer") && !pkg.contains("user") -> "porter"
            else -> null
        }
    }

    private fun looksLikeOffer(lower: String): Boolean {
        val hasAction = lower.contains("accept") || lower.contains("swipe") ||
            lower.contains("decline") || lower.contains("reject") || lower.contains("skip")
        val hasContext = lower.contains("new order") || lower.contains("trip") ||
            lower.contains("pickup") || lower.contains("ride") || lower.contains("delivery") ||
            lower.contains("drop")
        return hasAction && hasContext
    }

    private fun evaluate(
        rules: PlatformRules,
        allText: String,
        fare: Double?,
        pickupKm: Double?,
        dropKm: Double?,
    ): String? {
        if (rules.minFare > 0 && fare != null && fare < rules.minFare) {
            return "Fare ₹$fare < min ₹${rules.minFare}"
        }
        if (rules.maxFare > 0 && fare != null && fare > rules.maxFare) {
            return "Fare ₹$fare > max ₹${rules.maxFare}"
        }
        if (rules.maxPickupKm > 0 && pickupKm != null && pickupKm > rules.maxPickupKm) {
            return "Pickup ${pickupKm}km > max ${rules.maxPickupKm}km"
        }
        if (rules.maxDropKm > 0 && dropKm != null && dropKm > rules.maxDropKm) {
            return "Drop ${dropKm}km > max ${rules.maxDropKm}km"
        }
        val exclude = splitKeywords(rules.exclude)
        for (keyword in exclude) {
            if (allText.contains(keyword)) return "Excluded area '$keyword'"
        }
        val include = splitKeywords(rules.include)
        if (include.isNotEmpty() && include.none { allText.contains(it) }) {
            return "No include area matched"
        }
        return null
    }

    private fun splitKeywords(raw: String): List<String> =
        raw.split(",", "\n").map { it.trim().lowercase(Locale.getDefault()) }.filter { it.isNotEmpty() }

    // ---------------------------------------------------------------- actions

    private fun performSwipeAccept(root: AccessibilityNodeInfo): Boolean {
        val dm = resources.displayMetrics
        val node = findNodeByKeywords(root, listOf("swipe to accept", "slide to accept", "accept")) ?: return false
        val rect = Rect()
        node.getBoundsInScreen(rect)

        // Walk up until we reach the full-width slider pill.
        var parent = node.parent
        var steps = 0
        while (parent != null && rect.width() < dm.widthPixels * 0.55f && steps < 5) {
            val pRect = Rect()
            parent.getBoundsInScreen(pRect)
            if (pRect.width() >= dm.widthPixels * 0.55f && pRect.height() < dm.heightPixels * 0.3f) {
                rect.set(pRect)
                break
            }
            parent = parent.parent
            steps++
        }

        // A tiny "Accept" chip is not a swipe control; tap it instead.
        if (rect.width() < dm.widthPixels * 0.3f || rect.height() > dm.heightPixels * 0.3f) {
            return false
        }

        val startX = maxOf(rect.left + 40f, dm.widthPixels * 0.10f)
        val endX = minOf(rect.right - 24f, dm.widthPixels * 0.92f)
        val centerY = rect.exactCenterY()

        val path = Path().apply {
            moveTo(startX, centerY)
            lineTo(endX, centerY)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 340))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    private fun performAcceptTap(root: AccessibilityNodeInfo): Boolean {
        val node = findNodeByKeywords(root, listOf("accept", "accept ride", "accept trip", "go online"))
            ?: return false
        if (node.isClickable && node.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return true

        // Some driver apps put the label inside a non-clickable view; tap its centre.
        val clickable = findClickableParent(node)
        if (clickable != null && clickable.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return true

        val rect = Rect()
        node.getBoundsInScreen(rect)
        if (rect.width() <= 0 || rect.height() <= 0) return false
        return dispatchTap(rect.exactCenterX(), rect.exactCenterY())
    }

    private fun performReject(root: AccessibilityNodeInfo, platform: String): Boolean {
        val keywords = when (platform) {
            "uber" -> listOf("decline", "reject", "skip", "not now", "no thanks")
            "rapido" -> listOf("reject", "decline", "skip", "ignore")
            else -> listOf("reject", "decline", "skip", "cancel", "no thanks")
        }
        val node = findNodeByKeywords(root, keywords) ?: return false
        if (node.isClickable && node.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return true
        val clickable = findClickableParent(node)
        if (clickable != null && clickable.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return true
        val rect = Rect()
        node.getBoundsInScreen(rect)
        if (rect.width() <= 0 || rect.height() <= 0) return false
        return dispatchTap(rect.exactCenterX(), rect.exactCenterY())
    }

    private fun dispatchTap(x: Float, y: Float): Boolean {
        val path = Path().apply { moveTo(x, y) }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 80))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    // ---------------------------------------------------------------- node utils

    private fun findNodeByKeywords(node: AccessibilityNodeInfo?, keywords: List<String>): AccessibilityNodeInfo? {
        if (node == null) return null
        val text = ((node.text?.toString() ?: "") + " " + (node.contentDescription?.toString() ?: ""))
            .lowercase(Locale.getDefault())
        if (text.isNotBlank() && keywords.any { text.contains(it) }) {
            // Prefer nodes that users can actually interact with.
            if (node.isClickable) return node
        }
        for (i in 0 until node.childCount) {
            findNodeByKeywords(node.getChild(i), keywords)?.let { return it }
        }
        if (text.isNotBlank() && keywords.any { text.contains(it) }) return node
        return null
    }

    private fun findClickableParent(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        var current = node?.parent
        var depth = 0
        while (current != null && depth < 4) {
            if (current.isClickable) return current
            current = current.parent
            depth++
        }
        return null
    }

    private fun collectLines(node: AccessibilityNodeInfo?): List<String> {
        if (node == null) return emptyList()
        val out = mutableListOf<String>()
        node.text?.toString()?.takeIf { it.isNotBlank() }?.let { out.add(it) }
        node.contentDescription?.toString()?.takeIf { it.isNotBlank() }?.let { out.add(it) }
        for (i in 0 until node.childCount) {
            out.addAll(collectLines(node.getChild(i)))
        }
        return out
    }

    private fun extractFare(text: String): Double? {
        val matcher = Pattern.compile(
            "(?:₹|Rs\\.?|INR)\\s*([\\d,]+(?:\\.\\d+)?)",
            Pattern.CASE_INSENSITIVE,
        ).matcher(text)
        return if (matcher.find()) matcher.group(1)?.replace(",", "")?.toDoubleOrNull() else null
    }

    private fun extractDistances(text: String): List<Double> {
        val list = mutableListOf<Double>()
        val matcher = Pattern.compile("(\\d+(?:\\.\\d+)?)\\s*km", Pattern.CASE_INSENSITIVE).matcher(text)
        while (matcher.find()) {
            matcher.group(1)?.toDoubleOrNull()?.let { list.add(it) }
        }
        return list
    }

    // ---------------------------------------------------------------- config & storage

    private data class PlatformRules(
        val enabled: Boolean,
        val minFare: Double,
        val maxFare: Double,
        val maxPickupKm: Double,
        val maxDropKm: Double,
        val autoReject: Boolean,
        val include: String,
        val exclude: String,
    )

    private data class ServiceConfig(
        val master: Boolean,
        val platforms: Map<String, PlatformRules>,
    )

    private fun readConfig(prefs: android.content.SharedPreferences): ServiceConfig? {
        val raw = prefs.getString(KEY_CONFIG, null) ?: return null
        return try {
            val json = JSONObject(raw)
            val platformsJson = json.optJSONObject("platforms") ?: JSONObject()
            val platforms = mutableMapOf<String, PlatformRules>()
            for (id in listOf("rapido", "uber", "porter")) {
                val p = platformsJson.optJSONObject(id) ?: continue
                platforms[id] = PlatformRules(
                    enabled = p.optBoolean("enabled", false),
                    minFare = p.optDouble("min_fare", 0.0),
                    maxFare = p.optDouble("max_fare", 0.0),
                    maxPickupKm = p.optDouble("max_pickup_km", 0.0),
                    maxDropKm = p.optDouble("max_drop_km", 0.0),
                    autoReject = p.optBoolean("auto_reject", true),
                    include = p.optString("include", ""),
                    exclude = p.optString("exclude", ""),
                )
            }
            ServiceConfig(json.optBoolean("master", false), platforms)
        } catch (_: Exception) {
            null
        }
    }

    private fun recordRide(
        platform: String,
        outcome: String,
        fare: Double?,
        pickup: String?,
        dropoff: String?,
        pickupKm: Double?,
        dropKm: Double?,
    ) {
        try {
            val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val existing = prefs.getString(KEY_HISTORY, "[]") ?: "[]"
            val array = try {
                JSONArray(existing)
            } catch (_: Exception) {
                JSONArray()
            }
            val moment = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
                timeZone = TimeZone.getTimeZone("UTC")
            }.format(Date())
            val item = JSONObject().apply {
                put("platform", platform)
                put("outcome", outcome)
                fare?.let { put("fare", it) }
                pickup?.let { put("pickup", it) }
                dropoff?.let { put("dropoff", it) }
                pickupKm?.let { put("pickupKm", it) }
                dropKm?.let { put("dropKm", it) }
                put("externalId", "$platform-$moment")
                put("createdAt", moment)
            }
            array.put(item)
            while (array.length() > 100) {
                array.remove(0)
            }
            prefs.edit().putString(KEY_HISTORY, array.toString()).apply()
        } catch (_: Exception) {
            // History sync is best-effort; never break auto accept for it.
        }
    }

    private fun appendLog(message: String) {
        val time = SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date())
        val entry = "[$time] $message"
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val existing = prefs.getString(KEY_LOGS, "") ?: ""
        val items = if (existing.isEmpty()) mutableListOf() else existing.split("||").toMutableList()
        items.add(0, entry)
        if (items.size > 30) items.subList(30, items.size).clear()
        prefs.edit().putString(KEY_LOGS, items.joinToString("||")).apply()
    }
}
