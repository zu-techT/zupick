package com.zu.pick

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.Context
import android.graphics.Path
import android.graphics.Rect
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.regex.Pattern

class ZupickAccessibilityService : AccessibilityService() {

    companion object {
        private const val COOLDOWN_MS = 3500L
    }

    private var lastActionTime = 0L

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val pkg = event.packageName?.toString()?.lowercase(Locale.getDefault()) ?: return
        val isPorter = pkg.contains("porter")
        val isRapido = pkg.contains("rapido")
        if (!isPorter && !isRapido) return

        val prefs = getSharedPreferences("zupick_prefs", Context.MODE_PRIVATE)
        if (!prefs.getBoolean("master_enabled", false)) return

        if (isPorter && !prefs.getBoolean("porter_enabled", true)) return
        if (isRapido && !prefs.getBoolean("rapido_enabled", true)) return

        val now = System.currentTimeMillis()
        if (now - lastActionTime < COOLDOWN_MS) return

        val root = rootInActiveWindow ?: return
        val allText = collectAllText(root)
        if (allText.isBlank()) return

        // Check if this screen looks like an incoming order screen
        val lower = allText.lowercase(Locale.getDefault())
        val isOrderScreen = lower.contains("accept") ||
            lower.contains("swipe") ||
            lower.contains("new order") ||
            lower.contains("trip") ||
            lower.contains("pickup")
        if (!isOrderScreen) return

        val minFare = prefs.getFloat("min_fare", 0f).toDouble()
        val maxPickupKm = prefs.getFloat("max_pickup_km", 10f).toDouble()
        val maxDropKm = prefs.getFloat("max_drop_km", 30f).toDouble()
        val includeRaw = prefs.getString("include_keywords", "") ?: ""
        val excludeRaw = prefs.getString("exclude_keywords", "") ?: ""

        val fare = extractFare(allText)
        val distances = extractDistances(allText)
        val pickupKm = distances.getOrNull(0)
        val dropKm = distances.getOrNull(1)

        // Evaluate filters
        if (minFare > 0 && fare != null && fare < minFare) {
            appendLog("SKIP [$pkg]: Fare ₹$fare < min ₹$minFare")
            lastActionTime = now
            return
        }
        if (pickupKm != null && pickupKm > maxPickupKm) {
            appendLog("SKIP [$pkg]: Pickup ${pickupKm}km > max ${maxPickupKm}km")
            lastActionTime = now
            return
        }
        if (dropKm != null && dropKm > maxDropKm) {
            appendLog("SKIP [$pkg]: Drop ${dropKm}km > max ${maxDropKm}km")
            lastActionTime = now
            return
        }

        val excludeList = excludeRaw.split(",").map { it.trim().lowercase() }.filter { it.isNotEmpty() }
        for (ex in excludeList) {
            if (lower.contains(ex)) {
                appendLog("SKIP [$pkg]: Excluded keyword '$ex'")
                lastActionTime = now
                return
            }
        }

        val includeList = includeRaw.split(",").map { it.trim().lowercase() }.filter { it.isNotEmpty() }
        if (includeList.isNotEmpty()) {
            val matchedInclude = includeList.any { lower.contains(it) }
            if (!matchedInclude) {
                appendLog("SKIP [$pkg]: No include keyword matched")
                lastActionTime = now
                return
            }
        }

        // Perform Accept Action
        lastActionTime = now
        if (isPorter) {
            val swiped = performPorterSwipe(root)
            appendLog(if (swiped) "ACCEPTED [Porter] via Swipe (₹${fare ?: "?"})" else "FAILED [Porter] Swipe")
        } else {
            val tapped = performRapidoTap(root)
            appendLog(if (tapped) "ACCEPTED [Rapido] via Tap (₹${fare ?: "?"})" else "FAILED [Rapido] Tap")
        }
    }

    override fun onInterrupt() {}

    /**
     * Porter requires a left-to-right swipe gesture on the accept slider.
     */
    private fun performPorterSwipe(root: AccessibilityNodeInfo): Boolean {
        val dm = resources.displayMetrics
        var targetNode = findNodeByKeywords(root, listOf("accept", "swipe"))
        val rect = Rect()
        if (targetNode != null) {
            targetNode.getBoundsInScreen(rect)
            // If we matched only the inner text (e.g. "Accept in 9s"), walk up to the full slider pill
            var parent = targetNode.parent
            var steps = 0
            while (parent != null && rect.width() < dm.widthPixels * 0.55f && steps < 4) {
                val pRect = Rect()
                parent.getBoundsInScreen(pRect)
                if (pRect.width() >= dm.widthPixels * 0.55f && pRect.height() < dm.heightPixels * 0.25f) {
                    rect.set(pRect)
                    break
                }
                parent = parent.parent
                steps++
            }
        } else {
            return false
        }

        val startX = maxOf(rect.left + 40f, dm.widthPixels * 0.10f)
        val endX = minOf(rect.right - 20f, dm.widthPixels * 0.90f)
        val centerY = rect.exactCenterY()

        val path = Path().apply {
            moveTo(startX, centerY)
            lineTo(endX, centerY)
        }

        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 350))
            .build()

        return dispatchGesture(gesture, null, null)
    }

    /**
     * Rapido requires a tap on the Accept button.
     */
    private fun performRapidoTap(root: AccessibilityNodeInfo): Boolean {
        val targetNode = findNodeByKeywords(root, listOf("accept"))
        if (targetNode != null) {
            if (targetNode.isClickable && targetNode.performAction(AccessibilityNodeInfo.ACTION_CLICK)) {
                return true
            }
            val rect = Rect()
            targetNode.getBoundsInScreen(rect)
            return dispatchTap(rect.exactCenterX(), rect.exactCenterY())
        }
        return false
    }

    private fun dispatchTap(x: Float, y: Float): Boolean {
        val path = Path().apply {
            moveTo(x, y)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 80))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    private fun findNodeByKeywords(node: AccessibilityNodeInfo?, keywords: List<String>): AccessibilityNodeInfo? {
        if (node == null) return null
        val text = (node.text?.toString() ?: "") + " " + (node.contentDescription?.toString() ?: "")
        val lower = text.lowercase(Locale.getDefault())
        if (keywords.any { lower.contains(it) }) {
            return node
        }
        for (i in 0 until node.childCount) {
            val found = findNodeByKeywords(node.getChild(i), keywords)
            if (found != null) return found
        }
        return null
    }

    private fun collectAllText(node: AccessibilityNodeInfo?): String {
        if (node == null) return ""
        val sb = StringBuilder()
        node.text?.let { sb.append(it).append(" ") }
        node.contentDescription?.let { sb.append(it).append(" ") }
        for (i in 0 until node.childCount) {
            sb.append(collectAllText(node.getChild(i)))
        }
        return sb.toString()
    }

    private fun extractFare(text: String): Double? {
        val matcher = Pattern.compile("(?:₹|Rs\\.?|INR)\\s*(\\d+(?:\\.\\d+)?)", Pattern.CASE_INSENSITIVE).matcher(text)
        return if (matcher.find()) matcher.group(1)?.toDoubleOrNull() else null
    }

    private fun extractDistances(text: String): List<Double> {
        val list = mutableListOf<Double>()
        val matcher = Pattern.compile("(\\d+(?:\\.\\d+)?)\\s*km", Pattern.CASE_INSENSITIVE).matcher(text)
        while (matcher.find()) {
            matcher.group(1)?.toDoubleOrNull()?.let { list.add(it) }
        }
        return list
    }

    private fun appendLog(message: String) {
        val time = SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date())
        val entry = "[$time] $message"
        val prefs = getSharedPreferences("zupick_prefs", Context.MODE_PRIVATE)
        val existing = prefs.getString("order_logs", "") ?: ""
        val items = if (existing.isEmpty()) mutableListOf() else existing.split("||").toMutableList()
        items.add(0, entry)
        if (items.size > 30) {
            items.subList(30, items.size).clear()
        }
        prefs.edit().putString("order_logs", items.joinToString("||")).apply()
    }
}
