package com.luozhuoli.luo_zhuoli

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout

/**
 * 屏幕滤镜：通过 TYPE_APPLICATION_OVERLAY 悬浮窗叠加半透明色层。
 *
 * 需要 SYSTEM_ALERT_WINDOW 权限（由 MainActivity.startScreenFilter 预检）。
 * 前台服务常驻，切换页面后滤镜仍生效；用户可在通知栏看到「屏幕滤镜运行中」。
 */
class ScreenFilterService : Service() {

    companion object {
        private const val TAG = "LuoScreenFilter"
        private const val CHANNEL_ID = "luo_screen_filter"
        private const val NOTIFICATION_ID = 4610

        const val EXTRA_COLOR = "color"
        const val EXTRA_ALPHA = "alpha"

        /** 当前滤镜是否正在运行（供 Dart 侧查询）。 */
        @Volatile
        var isRunning: Boolean = false
            private set
    }

    private var overlayView: View? = null
    private var windowManager: WindowManager? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val color = intent?.getIntExtra(EXTRA_COLOR, Color.parseColor("#FFAA00"))
            ?: Color.parseColor("#FFAA00")
        val alpha = intent?.getFloatExtra(EXTRA_ALPHA, 0.25f) ?: 0.25f
        try {
            startForeground(NOTIFICATION_ID, buildNotification())
        } catch (t: Throwable) {
            Log.w(TAG, "startForeground failed", t)
        }
        applyOverlay(color, alpha)
        isRunning = true
        return START_STICKY
    }

    private fun applyOverlay(color: Int, alpha: Float) {
        try {
            if (overlayView == null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                    return
                }
                val view = FrameLayout(this)
                @Suppress("DEPRECATION")
                val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                } else {
                    WindowManager.LayoutParams.TYPE_PHONE
                }
                val lp = WindowManager.LayoutParams(
                    WindowManager.LayoutParams.MATCH_PARENT,
                    WindowManager.LayoutParams.MATCH_PARENT,
                    overlayType,
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                        WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                        WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                    PixelFormat.TRANSLUCENT,
                )
                lp.gravity = Gravity.TOP or Gravity.START
                windowManager?.addView(view, lp)
                overlayView = view
            }
            val a = (alpha.coerceIn(0f, 1f) * 255).toInt()
            overlayView?.setBackgroundColor(Color.argb(a, Color.red(color), Color.green(color), Color.blue(color)))
        } catch (t: Throwable) {
            Log.w(TAG, "applyOverlay failed", t)
        }
    }

    private fun removeOverlay() {
        try {
            overlayView?.let { windowManager?.removeView(it) }
        } catch (_: Throwable) {
        }
        overlayView = null
    }

    override fun onDestroy() {
        removeOverlay()
        isRunning = false
        super.onDestroy()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "屏幕滤镜",
                    NotificationManager.IMPORTANCE_LOW,
                )
                channel.description = "屏幕护眼滤镜运行中"
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(): Notification {
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0,
        )
        return builder
            .setContentTitle("落·卓理")
            .setContentText("屏幕滤镜运行中")
            .setSmallIcon(android.R.drawable.ic_menu_view)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .build()
    }
}
