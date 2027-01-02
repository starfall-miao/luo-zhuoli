package com.luozhuoli.luo_zhuoli

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.media.AudioManager
import android.os.Build
import android.view.KeyEvent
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
                    AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS or
                    AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS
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

    /** 是否启用「音量键长按切歌」（由 Flutter 侧写入 shared_preferences）。 */
    private fun trackByVolumeEnabled(): Boolean = try {
        getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getBoolean("flutter.volume_key_track", false)
    } catch (_: Throwable) {
        false
    }

    private var lastTrackTime: Long = 0L

    /**
     * 音量键长按切歌：长按音量+ 下一首、长按音量- 上一首。
     * 仅在开启开关后生效；普通短按音量不受影响。
     */
    override fun onKeyEvent(event: KeyEvent): Boolean {
        return try {
            if (!trackByVolumeEnabled()) return false
            if (event.keyCode != KeyEvent.KEYCODE_VOLUME_UP && event.keyCode != KeyEvent.KEYCODE_VOLUME_DOWN) {
                return false
            }
            if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 2) {
                val now = System.currentTimeMillis()
                if (now - lastTrackTime > 700) {
                    lastTrackTime = now
                    val mediaKey = if (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP) {
                        KeyEvent.KEYCODE_MEDIA_NEXT
                    } else {
                        KeyEvent.KEYCODE_MEDIA_PREVIOUS
                    }
                    val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    am?.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, mediaKey))
                    am?.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, mediaKey))
                }
                return true
            }
            false
        } catch (_: Throwable) {
            false
        }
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
