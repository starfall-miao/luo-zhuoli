package com.luozhuoli.luo_zhuoli

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.os.Build
import android.view.accessibility.AccessibilityEvent

/**
 * Minimal accessibility service.
 *
 * The only job of this class is to hold an accessibility connection so the app can
 * (a) perform global actions such as BACK / LOCK_SCREEN and
 * (b) satisfy the "accessibility enabled" toggle in the permission manager UI.
 *
 * It deliberately does **not** inspect window content – no events are consumed.
 */
class LuoAccessibilityService : AccessibilityService() {

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        try {
            serviceInfo = serviceInfo.apply {
                eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
                feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
                flags = AccessibilityServiceInfo.FLAG_INCLUDE_NOT_IMPORTANT_VIEWS or
                    AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS
                notificationTimeout = 100
            }
        } catch (_: Throwable) {
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Intentionally empty: we never read user content.
    }

    override fun onInterrupt() {
        // no-op
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    /** Performs a global action; returns false when unavailable. */
    fun performGlobal(id: Int): Boolean = try {
        performGlobalAction(id)
    } catch (t: Throwable) {
        false
    }

    fun lockScreenNow(): Boolean {
        val action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            GLOBAL_ACTION_LOCK_SCREEN
        } else {
            GLOBAL_ACTION_POWER_DIALOG
        }
        return performGlobal(action)
    }

    companion object {
        @Volatile
        var instance: LuoAccessibilityService? = null
            private set

        @JvmStatic
        val isRunning: Boolean
            get() = instance != null
    }
}
