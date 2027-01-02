package com.luozhuoli.luo_zhuoli

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.Base64
import android.util.DisplayMetrics
import android.util.Log
import android.view.Display
import androidx.core.content.FileProvider
import com.rosan.dhizuku.api.Dhizuku
import com.rosan.dhizuku.api.DhizukuRequestPermissionListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "LuoZhuoli"
        private const val CHANNEL = "luo_zhuoli/native"
        private const val SENSOR_CHANNEL = "luo_zhuoli/sensors"

        private const val REQ_OVERLAY = 4001
        private const val REQ_DEVICE_ADMIN = 4002
        private const val REQ_INSTALL_PACKAGE = 4003
        private const val REQ_UNINSTALL = 4004

        private const val MAGISK_MODULES_DIR = "/data/adb/modules"
        private const val FILE_PROVIDER_SUFFIX = ".fileprovider"

        private val IO_EXECUTOR: ExecutorService = Executors.newCachedThreadPool { r ->
            Thread(r, "luo-zhuoli-io").apply { isDaemon = true }
        }

        private val NOT_IMPLEMENTED = Any()
    }

    private var channel: MethodChannel? = null

    // ------------------------------------------------------------------
    // Flutter glue
    // ------------------------------------------------------------------

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            handleMethodCall(call, result)
        }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SENSOR_CHANNEL)
            .setStreamHandler(SensorStreamHandler())
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ShizukuHelper.init(this)
        // 初始化自定义 Shizuku 兼容/拦截层（恢复持久化策略）。
        ShizukuCompat.init(this)
    }

    // ------------------------------------------------------------------
    // Dispatch
    // ------------------------------------------------------------------

    private fun handleMethodCall(call: MethodCall, rawResult: MethodChannel.Result?) {
        val result = rawResult ?: return
        val name = call.method
        val args = (call.arguments as? Map<*, *>) ?: emptyMap<Any, Any>()

        // Calls that must run on the UI thread / start an activity.
        when (name) {
            "requestOverlayPermission" -> {
                safeBool { requestOverlayPermission() }
                result.success(null)
                return
            }
            "openAccessibilitySettings" -> {
                safeBool { openAccessibilitySettings() }
                result.success(null)
                return
            }
            "requestDeviceAdmin" -> {
                result.success(safeBool { requestDeviceAdmin() })
                return
            }
            "installApk" -> {
                result.success(safeBool { installApk(args.string("path")) })
                return
            }
            "setFlashlight" -> {
                // CameraManager.setTorchMode 需在主线程调用
                result.success(safeBool { setFlashlight(args.bool("on", false)) })
                return
            }
            "requestAllFilesAccess" -> {
                // 跳系统设置页，需在主线程
                result.success(safeBool { requestAllFilesAccess() })
                return
            }
            "startScreenFilter" -> {
                // 启动前台服务（悬浮窗叠加层）
                val color = (args["color"] as? Number)?.toInt() ?: android.graphics.Color.parseColor("#FFAA00")
                val alpha = (args["alpha"] as? Number)?.toFloat() ?: 0.25f
                result.success(safeBool { startScreenFilter(color, alpha) })
                return
            }
            "openApp" -> {
                // 启动其它应用（需主线程）
                result.success(safeBool { openApp(args.string("packageName")) })
                return
            }
        }

        // Everything else may block – push it to a background thread.
        val future = IO_EXECUTOR.submit<Any?> {
            try {
                when (name) {
                    "isRootAvailable" -> safeBool { isRootAvailable() }
                    "grantRoot" -> safeBool { grantRoot() }
                    "shizukuInstalled" -> ShizukuCompat.isInstalled(applicationContext)
                    "shizukuBinderAlive" -> ShizukuCompat.isBinderAlive()
                    "shizukuCheckPermission" -> ShizukuCompat.checkSelfPermission(applicationContext)
                    "shizukuRequestPermission" -> ShizukuCompat.requestPermission(applicationContext)
                    "shizukuGetStrategy" -> ShizukuCompat.getStrategy()
                    "shizukuSetStrategy" -> safeBool {
                        ShizukuCompat.setStrategy(applicationContext, args.string("strategy") ?: "auto")
                    }
                    "checkOverlayPermission" -> safeBool { checkOverlayPermission() }
                    "isAccessibilityEnabled" -> safeBool { isAccessibilityEnabled() }
                    "isAdminActive" -> DeviceAdminHelper.isAdminActive(this)
                    "removeDeviceAdmin" -> DeviceAdminHelper.removeAdmin(this)
                    "lockScreen" -> DeviceAdminHelper.lockNow(this)
                    "wipeDevice" -> DeviceAdminHelper.wipeData(this, "requested by 落·卓理")
                    "getDeviceInfo" -> safeMap { getDeviceInfo() }
                    "getInstalledApps" -> safeList { getInstalledApps() }
                    "forceStopApp" -> safeBool { forceStopApp(args.string("packageName")) }
                    "clearAppData" -> safeBool { clearAppData(args.string("packageName")) }
                    "uninstallApp" -> safeBool { uninstallApp(args.string("packageName")) }
                    "enableDisableApp" -> safeBool {
                        enableDisableApp(args.string("packageName"), args.bool("enable", true))
                    }
                    "getAppPermissions" -> safeStringList { getAppPermissions(args.string("packageName")) }
                    "grantPermission" -> safeBool {
                        grantPermission(args.string("packageName"), args.string("permission"))
                    }
                    "revokePermission" -> safeBool {
                        revokePermission(args.string("packageName"), args.string("permission"))
                    }
                    "getProp" -> getProp(args.string("key"))
                    "setProp" -> safeBool { setProp(args.string("key"), args.string("value")) }
                    "readFile" -> readFile(args.string("path"))
                    "writeFile" -> safeBool { writeFile(args.string("path"), args.string("content")) }
                    "listFiles" -> safeList { listFiles(args.string("path")) }
                    "listMagiskModules" -> safeList { listMagiskModules() }
                    "setMagiskModuleEnabled" -> safeBool {
                        setMagiskModuleEnabled(args.string("id"), args.bool("enabled", true))
                    }
                    // ---- 工具箱：传感器 / 电池 / 振动 / 屏幕 / 文件操作 ----
                    "getSensorList" -> getSensorList()
                    "getBatteryInfo" -> getBatteryInfo()
                    "vibrate" -> vibrate(
                        (call.argument<Int>("ms") ?: 0).toLong(),
                        call.argument<Int>("amplitude") ?: -1
                    )
                    "getScreenInfo" -> getScreenInfo()
                    "isAllFilesAccess" -> isAllFilesAccess()
                    "getDefaultStorageRoot" -> getDefaultStorageRoot()
                    "mkdirAt" -> safeBool { mkdirAt(args.string("path")) }
                    "renamePath" -> safeBool { renamePath(args.string("path"), args.string("newPath")) }
                    "deletePath" -> safeBool { deletePath(args.string("path")) }
                    "copyPath" -> safeBool { copyPath(args.string("src"), args.string("dst")) }
                    "movePath" -> safeBool { movePath(args.string("src"), args.string("dst")) }
                    "extractApk" -> extractApk(args.string("packageName"))
                    "setAppHidden" -> safeBool { setAppHidden(args.string("packageName"), args.bool("hide", true)) }
                    "getAppComponents" -> safeAnyMap { getAppComponents(args.string("packageName")) }
                    "clearAppCache" -> safeBool { clearAppCache(args.string("packageName")) }
                    "getEnvCheck" -> safeAnyMap { runEnvCheck() }
                    "flashMagiskModule" -> safeBool { flashMagiskModule(args.string("path")) }
                    "stopScreenFilter" -> safeBool { stopScreenFilter() }
                    "isScreenFilterActive" -> ScreenFilterService.isRunning
                    "getAppPermissionStates" -> safeList { getAppPermissionStates(args.string("packageName")) }
                    "areNotificationsEnabled" -> areNotificationsEnabled()
                    "getBatteryWhitelist" -> safeStringList { getBatteryWhitelist() }
                    "setBatteryWhitelist" -> safeBool { setBatteryWhitelist(args.string("packageName"), args.bool("allow", true)) }
                    "getAppIcon" -> getAppIcon(args.string("packageName"))
                    "shizukuManager" -> ShizukuHelper.managerLabel(applicationContext)
                    "dhizukuStatus" -> safeAnyMap { dhizukuStatus() }
                    "dhizukuRequestPermission" -> safeBool { dhizukuRequestPermission() }
                    "runShell" -> runShell(
                        args.string("command"),
                        args.bool("useRoot", false),
                        args.bool("useShizuku", false)
                    )
                    else -> NOT_IMPLEMENTED
                }
            } catch (t: Throwable) {
                Log.w(TAG, "$name failed", t)
                null
            }
        }

        try {
            val value = future.get(90, TimeUnit.SECONDS)
            if (value == NOT_IMPLEMENTED) {
                result.notImplemented()
            } else {
                result.success(value)
            }
        } catch (e: TimeoutException) {
            future.cancel(true)
            Log.w(TAG, "$name timed out")
            result.success(null)
        } catch (t: Throwable) {
            Log.w(TAG, "$name threw", t)
            result.success(null)
        }
    }

    // ------------------------------------------------------------------
    // Small helpers
    // ------------------------------------------------------------------

    private inline fun safeBool(default: Boolean = false, block: () -> Boolean): Boolean =
        try {
            block()
        } catch (t: Throwable) {
            Log.w(TAG, "safeBool: ${t.message}")
            default
        }

    private inline fun safeMap(block: () -> Map<String, String>): Map<String, String> =
        try {
            block()
        } catch (t: Throwable) {
            Log.w(TAG, "safeMap: ${t.message}")
            emptyMap()
        }

    private inline fun safeList(block: () -> List<Map<String, Any?>>): List<Map<String, Any?>> =
        try {
            block()
        } catch (t: Throwable) {
            Log.w(TAG, "safeList: ${t.message}")
            emptyList()
        }

    private inline fun safeStringList(block: () -> List<String>): List<String> =
        try {
            block()
        } catch (t: Throwable) {
            Log.w(TAG, "safeStringList: ${t.message}")
            emptyList()
        }

    private inline fun safeAnyMap(block: () -> Map<String, Any?>): Map<String, Any?> =
        try {
            block()
        } catch (t: Throwable) {
            Log.w(TAG, "safeAnyMap: ${t.message}")
            emptyMap()
        }

    private fun Map<*, *>.string(key: String): String = (this[key] as? String) ?: ""

    private fun Map<*, *>.bool(key: String, default: Boolean): Boolean =
        (this[key] as? Boolean) ?: default

    // ------------------------------------------------------------------
    // Shell execution
    // ------------------------------------------------------------------

    private fun runShell(command: String, useRoot: Boolean, useShizuku: Boolean): Map<String, String> {
        if (command.isBlank()) {
            return mapOf("stdout" to "", "stderr" to "empty command", "exitCode" to "-1")
        }
        return when {
            useShizuku -> ShizukuCompat.runCommand(applicationContext, command).toMap()
            useRoot -> execRoot(command).toMap()
            else -> execPlain(command).toMap()
        }
    }

    private fun ShizukuHelper.ShellResult.toMap(): Map<String, String> = mapOf(
        "stdout" to stdout,
        "stderr" to stderr,
        "exitCode" to exitCode.toString()
    )

    private fun execPlain(command: String): ShizukuHelper.ShellResult = try {
        val proc = Runtime.getRuntime().exec(arrayOf("sh", "-c", command))
        val stdout = proc.inputStream.bufferedReader().use { it.readText() }
        val stderr = proc.errorStream.bufferedReader().use { it.readText() }
        ShizukuHelper.ShellResult(stdout, stderr, waitForQuietly(proc))
    } catch (t: Throwable) {
        ShizukuHelper.ShellResult("", "exec failed: ${t.message}", -1)
    }

    private fun execRoot(command: String): ShizukuHelper.ShellResult = try {
        val proc = Runtime.getRuntime().exec(arrayOf("su", "-c", command))
        val stdout = proc.inputStream.bufferedReader().use { it.readText() }
        val stderr = proc.errorStream.bufferedReader().use { it.readText() }
        ShizukuHelper.ShellResult(stdout, stderr, waitForQuietly(proc))
    } catch (t: Throwable) {
        ShizukuHelper.ShellResult("", "su failed: ${t.message}", -1)
    }

    /**
     * Privileged path used by the app-management / file / module features.
     * Prefers Shizuku (no user prompt), falls back to `su`.
     */
    private fun execPrivileged(command: String): ShizukuHelper.ShellResult {
        if (ShizukuCompat.hasPrivileged(applicationContext)) {
            val r = ShizukuCompat.runCommand(applicationContext, command)
            if (r.exitCode != -1) return r
        }
        if (isRootAvailable()) return execRoot(command)
        return ShizukuHelper.ShellResult("", "no privileged provider available", -1)
    }

    private fun waitForQuietly(proc: Process): Int = try {
        proc.waitFor()
    } catch (t: Throwable) {
        -1
    }

    // ------------------------------------------------------------------
    // Root / Shizuku / overlay / accessibility
    // ------------------------------------------------------------------

    private fun isRootAvailable(): Boolean = ShizukuHelper.hasWorkingSu()

    /** Runs a harmless command as root so the superuser manager shows its prompt. */
    private fun grantRoot(): Boolean {
        val r = execRoot("id -u")
        return r.exitCode == 0 && r.stdout.trim() == "0"
    }

    private fun checkOverlayPermission(): Boolean = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) Settings.canDrawOverlays(this) else true
    } catch (t: Throwable) {
        false
    }

    private fun requestOverlayPermission(): Boolean {
        if (checkOverlayPermission()) return true
        val intent = Intent(
            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
            Uri.parse("package:$packageName")
        )
        return try {
            startActivityForResult(intent, REQ_OVERLAY)
            true
        } catch (t: Throwable) {
            try {
                startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
                true
            } catch (_: Throwable) {
                false
            }
        }
    }

    private fun isAccessibilityEnabled(): Boolean = try {
        val expected = "$packageName/${LuoAccessibilityService::class.java.name}"
        val enabled = Settings.Secure.getString(
            contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: ""
        val anyEnabled = Settings.Secure.getString(
            contentResolver, Settings.Secure.ACCESSIBILITY_ENABLED
        ) == "1"
        val matched = enabled.split(":")
            .map { it.trim() }
            .any { it.equals(expected, ignoreCase = true) || it.endsWith("/${LuoAccessibilityService::class.java.name}") }
        matched || (anyEnabled && LuoAccessibilityService.isRunning)
    } catch (t: Throwable) {
        false
    }

    private fun openAccessibilitySettings(): Boolean = try {
        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
        true
    } catch (t: Throwable) {
        Log.w(TAG, "accessibility settings unavailable", t)
        false
    }

    // ------------------------------------------------------------------
    // Device admin
    // ------------------------------------------------------------------

    private fun requestDeviceAdmin(): Boolean = try {
        val intent = DeviceAdminHelper.requestIntent(this, "用于锁定设备、擦除数据与密码策略")
        startActivityForResult(intent, REQ_DEVICE_ADMIN)
        true // intent dispatched; actual grant is reflected by isAdminActive()
    } catch (t: Throwable) {
        Log.w(TAG, "requestDeviceAdmin failed", t)
        false
    }

    // ------------------------------------------------------------------
    // Device info
    // ------------------------------------------------------------------

    private fun getDeviceInfo(): Map<String, String> {
        val map = LinkedHashMap<String, String>()
        map["brand"] = orBlank(Build.BRAND)
        map["model"] = orBlank(Build.MODEL)
        map["device"] = orBlank(Build.DEVICE)
        map["product"] = orBlank(Build.PRODUCT)
        map["manufacturer"] = orBlank(Build.MANUFACTURER)
        map["board"] = orBlank(Build.BOARD)
        map["hardware"] = orBlank(Build.HARDWARE)
        map["androidVersion"] = orBlank(Build.VERSION.RELEASE)
        map["sdkInt"] = Build.VERSION.SDK_INT.toString()
        map["buildId"] = orBlank(Build.ID)
        map["display"] = orBlank(Build.DISPLAY)
        map["fingerprint"] = orBlank(Build.FINGERPRINT)
        map["securityPatch"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            orBlank(Build.VERSION.SECURITY_PATCH)
        } else ""
        map["bootloader"] = orBlank(Build.BOOTLOADER)
        map["tags"] = orBlank(Build.TAGS)
        map["type"] = orBlank(Build.TYPE)

        map["kernel"] = readKernelVersion()
        map["abi"] = Build.SUPPORTED_ABIS.firstOrNull() ?: ""
        map["abiList"] = Build.SUPPORTED_ABIS.joinToString(", ")

        val uptimeMs = SystemClock.elapsedRealtime()
        map["uptime"] = formatDuration(uptimeMs)
        map["uptimeMillis"] = uptimeMs.toString()
        map["bootCount"] = try {
            Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT).toString()
        } catch (t: Throwable) {
            ""
        }

        val bm = getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
        if (bm != null) {
            map["batteryLevel"] = try {
                bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY).toString()
            } catch (t: Throwable) {
                "-1"
            }
            map["batteryTechnology"] = batteryExtra(BatteryManager.EXTRA_TECHNOLOGY)
            val status = batteryInt(BatteryManager.EXTRA_STATUS)
            map["isCharging"] = (
                status == BatteryManager.BATTERY_STATUS_CHARGING ||
                    status == BatteryManager.BATTERY_STATUS_FULL ||
                    batteryInt(BatteryManager.EXTRA_PLUGGED) != 0
                ).toString()
            map["batteryStatus"] = batteryStatusName(status)
            map["batteryHealth"] = batteryHealthName(batteryInt(BatteryManager.EXTRA_HEALTH))
            map["batteryVoltage"] = batteryInt(BatteryManager.EXTRA_VOLTAGE).toString()
            map["batteryTemperature"] = batteryInt(BatteryManager.EXTRA_TEMPERATURE).toString()
        } else {
            map["batteryLevel"] = "-1"
            map["batteryTechnology"] = ""
            map["isCharging"] = "false"
            map["batteryStatus"] = "unknown"
            map["batteryHealth"] = "unknown"
            map["batteryVoltage"] = ""
            map["batteryTemperature"] = ""
        }

        try {
            val metrics = resources.displayMetrics
            map["screenResolution"] = "${metrics.widthPixels}x${metrics.heightPixels}"
            map["density"] = "${metrics.density} (${metrics.densityDpi}dpi)"
        } catch (t: Throwable) {
            map["screenResolution"] = ""
            map["density"] = ""
        }

        map["locale"] = Locale.getDefault().toString()
        map["timezone"] = TimeZone.getDefault().id ?: ""

        val am = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        if (am != null) {
            val mem = ActivityManager.MemoryInfo()
            am.getMemoryInfo(mem)
            map["totalRam"] = formatBytes(mem.totalMem)
            map["availableRam"] = formatBytes(mem.availMem)
            map["lowMemory"] = mem.lowMemory.toString()
        } else {
            map["totalRam"] = ""
            map["availableRam"] = ""
            map["lowMemory"] = ""
        }

        try {
            val dir = filesDir.parentFile?.absolutePath ?: "/data/data/$packageName"
            val stat = StatFs(dir)
            map["totalStorage"] = formatBytes(stat.totalBytes)
            map["availableStorage"] = formatBytes(stat.availableBytes)
        } catch (t: Throwable) {
            map["totalStorage"] = ""
            map["availableStorage"] = ""
        }

        map["rootMethod"] = detectRootMethod()
        return map
    }

    private fun orBlank(value: String?): String = value ?: ""

    private fun readKernelVersion(): String {
        try {
            val text = File("/proc/version").readText().trim()
            if (text.isNotEmpty()) return text.lines().first()
        } catch (_: Throwable) {
        }
        return System.getProperty("os.version") ?: ""
    }

    private fun formatDuration(ms: Long): String {
        val totalSeconds = ms / 1000
        val days = totalSeconds / 86400
        val hours = (totalSeconds % 86400) / 3600
        val minutes = (totalSeconds % 3600) / 60
        val seconds = totalSeconds % 60
        return String.format(Locale.US, "%dd %02dh %02dm %02ds", days, hours, minutes, seconds)
    }

    private fun formatBytes(bytes: Long): String {
        if (bytes <= 0) return "0 B"
        val units = arrayOf("B", "KB", "MB", "GB", "TB")
        var value = bytes.toDouble()
        var idx = 0
        while (value >= 1024.0 && idx < units.size - 1) {
            value /= 1024.0
            idx++
        }
        return String.format(Locale.US, "%.2f %s", value, units[idx])
    }

    private fun batteryIntent(): Intent? = try {
        registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
    } catch (t: Throwable) {
        null
    }

    private fun batteryInt(extra: String): Int = batteryIntent()?.getIntExtra(extra, Int.MIN_VALUE)
        ?: Int.MIN_VALUE

    private fun batteryExtra(extra: String): String = batteryIntent()?.getStringExtra(extra) ?: ""

    private fun batteryStatusName(status: Int): String = when (status) {
        BatteryManager.BATTERY_STATUS_CHARGING -> "charging"
        BatteryManager.BATTERY_STATUS_DISCHARGING -> "discharging"
        BatteryManager.BATTERY_STATUS_FULL -> "full"
        BatteryManager.BATTERY_STATUS_NOT_CHARGING -> "not-charging"
        else -> "unknown"
    }

    private fun batteryHealthName(health: Int): String = when (health) {
        BatteryManager.BATTERY_HEALTH_GOOD -> "good"
        BatteryManager.BATTERY_HEALTH_OVERHEAT -> "overheat"
        BatteryManager.BATTERY_HEALTH_DEAD -> "dead"
        BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "over-voltage"
        BatteryManager.BATTERY_HEALTH_COLD -> "cold"
        BatteryManager.BATTERY_HEALTH_UNSPECIFIED_FAILURE -> "failure"
        else -> "unknown"
    }

    private fun detectRootMethod(): String {
        if (ShizukuCompat.hasPrivileged(applicationContext) &&
            ShizukuCompat.checkSelfPermission(applicationContext) &&
            ShizukuCompat.isBinderAlive()
        ) return "shizuku"
        if (isRootAvailable()) return "root"
        return "none"
    }

    // ------------------------------------------------------------------
    // Installed apps
    // ------------------------------------------------------------------

    private fun packageFlags(): Int {
        var flags = PackageManager.GET_META_DATA
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            flags = flags or PackageManager.MATCH_DISABLED_COMPONENTS
        } else {
            @Suppress("DEPRECATION")
            flags = flags or PackageManager.GET_DISABLED_COMPONENTS
        }
        return flags
    }

    private fun getInstalledApps(): List<Map<String, Any?>> {
        val pm = packageManager
        val packages = pm.getInstalledPackages(packageFlags()) ?: return emptyList()
        val running = runningProcessNames()

        val apps = ArrayList<Map<String, Any?>>(packages.size)
        for (info in packages) {
            val pkg = info.packageName ?: continue
            val app = info.applicationInfo ?: continue

            val isSystem = (app.flags and android.content.pm.ApplicationInfo.FLAG_SYSTEM) != 0
            val isUpdatedSystem =
                (app.flags and android.content.pm.ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0

            val versionCode: Long = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }

            val appName = try {
                app.loadLabel(pm)?.toString() ?: pkg
            } catch (t: Throwable) {
                pkg
            }

            val enabled = try {
                app.enabled
            } catch (t: Throwable) {
                true
            }

            apps.add(
                linkedMapOf(
                    "packageName" to pkg,
                    "appName" to appName,
                    "versionName" to (info.versionName ?: ""),
                    "versionCode" to versionCode,
                    "isSystem" to isSystem,
                    "isUser" to (!isSystem || isUpdatedSystem),
                    "installTime" to info.firstInstallTime,
                    "updateTime" to info.lastUpdateTime,
                    "apkPath" to (app.sourceDir ?: ""),
                    "isRunning" to running.contains(pkg),
                    "targetSdk" to app.targetSdkVersion,
                    "minSdk" to app.minSdkVersion,
                    "isDisabled" to !enabled
                )
            )
        }
        apps.sortBy { (it["appName"] as? String ?: "").lowercase(Locale.US) }
        return apps
    }

    /** Best-effort set of package names that currently have a live process. */
    private fun runningProcessNames(): Set<String> = try {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        am?.runningAppProcesses
            ?.mapNotNull { proc -> proc?.processName?.split(":")?.firstOrNull() }
            ?.toSet()
            ?: emptySet()
    } catch (t: Throwable) {
        emptySet()
    }

    // ------------------------------------------------------------------
    // App operations (privileged)
    // ------------------------------------------------------------------

    private fun forceStopApp(packageName: String): Boolean {
        if (packageName.isBlank() || packageName == this.packageName) return false
        return execPrivileged("am force-stop '$packageName'").exitCode == 0
    }

    private fun clearAppData(packageName: String): Boolean {
        if (packageName.isBlank() || packageName == this.packageName) return false
        return execPrivileged("pm clear '$packageName'").exitCode == 0
    }

    private fun uninstallApp(packageName: String): Boolean {
        if (packageName.isBlank() || packageName == this.packageName) return false

        // Preferred: privileged `pm uninstall` – silent and verifiable.
        if (execPrivileged("pm uninstall '$packageName'").exitCode == 0) return true

        // Fallback: hand off to the system uninstaller UI.
        return try {
            val intent = Intent(Intent.ACTION_DELETE, Uri.parse("package:$packageName"))
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivityForResult(intent, REQ_UNINSTALL)
            true
        } catch (t: Throwable) {
            Log.w(TAG, "uninstall fallback failed", t)
            false
        }
    }

    private fun installApk(path: String): Boolean {
        if (path.isBlank()) return false
        val file = File(path)
        if (!file.exists() || !file.canRead()) return false
        return try {
            val uri: Uri = FileProvider.getUriForFile(
                this, "$packageName$FILE_PROVIDER_SUFFIX", file
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            if (packageManager.queryIntentActivities(intent, 0).isEmpty()) return false
            startActivityForResult(intent, REQ_INSTALL_PACKAGE)
            true
        } catch (t: Throwable) {
            Log.w(TAG, "installApk failed", t)
            false
        }
    }

    private fun enableDisableApp(packageName: String, enable: Boolean): Boolean {
        if (packageName.isBlank()) return false
        val cmd = if (enable) "pm enable '$packageName'" else "pm disable-user --user 0 '$packageName'"
        if (execPrivileged(cmd).exitCode == 0) return true
        return if (enable) {
            execPrivileged("cmd package enable '$packageName'").exitCode == 0
        } else {
            execPrivileged("cmd package disable-user --user 0 '$packageName'").exitCode == 0
        }
    }

    // ------------------------------------------------------------------
    // Permissions
    // ------------------------------------------------------------------

    private fun getAppPermissions(packageName: String): List<String> {
        if (packageName.isBlank()) return emptyList()
        return try {
            val pm = packageManager
            val info: PackageInfo? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(
                        (PackageManager.GET_PERMISSIONS or PackageManager.GET_META_DATA).toLong()
                    )
                )
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
            }
            info?.requestedPermissions?.filterNotNull()?.distinct() ?: emptyList()
        } catch (t: Throwable) {
            Log.w(TAG, "getAppPermissions failed", t)
            emptyList()
        }
    }

    private fun grantPermission(packageName: String, permission: String): Boolean {
        if (packageName.isBlank() || permission.isBlank()) return false
        if (execPrivileged("pm grant '$packageName' '$permission'").exitCode == 0) return true
        return execPrivileged("cmd package grant '$packageName' '$permission'").exitCode == 0
    }

    private fun revokePermission(packageName: String, permission: String): Boolean {
        if (packageName.isBlank() || permission.isBlank()) return false
        if (execPrivileged("pm revoke '$packageName' '$permission'").exitCode == 0) return true
        return execPrivileged("cmd package revoke '$packageName' '$permission'").exitCode == 0
    }

    // ------------------------------------------------------------------
    // Props / files
    // ------------------------------------------------------------------

    private fun getProp(key: String): String {
        if (key.isBlank()) return ""
        // System properties are world-readable – no privilege needed.
        return try {
            val proc = Runtime.getRuntime().exec(arrayOf("getprop", key))
            val out = proc.inputStream.bufferedReader().use { it.readText().trim() }
            proc.errorStream.bufferedReader().use { it.readText() }
            waitForQuietly(proc)
            out
        } catch (t: Throwable) {
            Log.w(TAG, "getProp failed", t)
            ""
        }
    }

    private fun setProp(key: String, value: String): Boolean {
        if (key.isBlank()) return false
        return execPrivileged("setprop '$key' '$value'").exitCode == 0
    }

    private fun readFile(path: String): String {
        if (path.isBlank()) return ""
        // Fast path – world-readable files and our own data dir.
        try {
            val f = File(path)
            if (f.exists() && f.isFile && f.canRead()) return f.readText()
        } catch (_: Throwable) {
        }
        // Privileged fallback: base64 keeps binary / odd bytes intact.
        val r = execPrivileged("cat '${shellQuote(path)}' | base64")
        if (r.exitCode == 0 && r.stdout.isNotBlank()) {
            return try {
                String(Base64.decode(r.stdout.trim(), Base64.DEFAULT))
            } catch (t: Throwable) {
                r.stdout
            }
        }
        val plain = execPlain("cat '${shellQuote(path)}'")
        return if (plain.exitCode == 0) plain.stdout else ""
    }

    private fun writeFile(path: String, content: String): Boolean {
        if (path.isBlank()) return false
        // Fast path.
        try {
            val f = File(path)
            f.parentFile?.let { parent -> if (!parent.exists()) parent.mkdirs() }
            if (f.parentFile?.canWrite() == true) {
                f.writeText(content)
                return true
            }
        } catch (_: Throwable) {
        }
        // Privileged fallback: pipe base64 through `base64 -d`.
        val b64 = Base64.encodeToString(content.toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
        return execPrivileged("printf '%s' '$b64' | base64 -d > '${shellQuote(path)}'").exitCode == 0
    }

    private fun shellQuote(value: String): String = "'" + value.replace("'", "'\\''") + "'"

    private fun listFiles(path: String): List<Map<String, Any?>> {
        if (path.isBlank()) return emptyList()
        val dir = File(path)
        val entries = dir.listFiles()
        if (entries != null) {
            return entries.map { file ->
                linkedMapOf<String, Any?>(
                    "name" to file.name,
                    "path" to file.absolutePath,
                    "isDirectory" to file.isDirectory,
                    "size" to file.length(),
                    "lastModified" to file.lastModified(),
                    "permissions" to filePermissions(file)
                )
            }.sortedWith(
                compareByDescending<Map<String, Any?>> { it["isDirectory"] == true }
                    .thenBy { (it["name"] as? String ?: "").lowercase(Locale.US) }
            )
        }
        // Unreadable directory – needs root / Shizuku.
        val r = execPrivileged("ls -la --time-style=+%s ${shellQuote(path)} 2>/dev/null || ls -la ${shellQuote(path)}")
        if (r.exitCode != 0) return emptyList()
        return parseLsOutput(r.stdout, path)
    }

    private fun filePermissions(file: File): String = try {
        buildString {
            append(if (file.isDirectory) 'd' else '-')
            append(if (file.canRead()) 'r' else '-')
            append(if (file.canWrite()) 'w' else '-')
            append(if (file.canExecute()) 'x' else '-')
        }
    } catch (t: Throwable) {
        ""
    }

    private fun parseLsOutput(output: String, basePath: String): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val separator = if (basePath.endsWith("/")) "" else "/"
        for (line in output.lines()) {
            val trimmed = line.trim()
            if (trimmed.isEmpty() || trimmed.startsWith("total ")) continue
            val parts = trimmed.split(Regex("\\s+"), limit = 9)
            if (parts.size < 9) continue
            val perms = parts[0]
            val name = parts[8]
            if (name == "." || name == "..") continue
            out.add(
                linkedMapOf<String, Any?>(
                    "name" to name,
                    "path" to basePath + separator + name,
                    "isDirectory" to perms.startsWith("d"),
                    "size" to (parts[4].toLongOrNull() ?: 0L),
                    "lastModified" to (parts[5].toLongOrNull() ?: 0L) * 1000L,
                    "permissions" to perms
                )
            )
        }
        return out
    }

    private fun pathExists(path: String): Boolean {
        val r = execPrivileged("test -e ${shellQuote(path)} && echo __LUO_EXISTS__")
        return r.exitCode == 0 && r.stdout.contains("__LUO_EXISTS__")
    }

    // ------------------------------------------------------------------
    // Magisk modules
    // ------------------------------------------------------------------

    private fun listMagiskModules(): List<Map<String, Any?>> {
        val r = execPrivileged("ls -1 ${shellQuote(MAGISK_MODULES_DIR)} 2>/dev/null")
        val ids = r.stdout.lines().map { it.trim() }.filter { it.isNotEmpty() }
        if (ids.isEmpty()) return emptyList()

        val modules = ArrayList<Map<String, Any?>>(ids.size)
        for (id in ids) {
            if (id.contains('/') || id.contains("..")) continue
            val dir = "$MAGISK_MODULES_DIR/$id"
            if (!pathExists(dir)) continue
            val prop = parseProp(execPrivileged("cat ${shellQuote("$dir/module.prop")} 2>/dev/null").stdout)
            val disabled = pathExists("$dir/disable")
            val markedForDelete = pathExists("$dir/remove")
            modules.add(
                linkedMapOf<String, Any?>(
                    "id" to id,
                    "name" to (prop["name"] ?: id),
                    "version" to (prop["version"] ?: prop["versionCode"] ?: ""),
                    "author" to (prop["author"] ?: ""),
                    "description" to (prop["description"] ?: ""),
                    "enabled" to (!disabled && !markedForDelete),
                    "willBeRemovedOnReboot" to markedForDelete,
                    "path" to dir
                )
            )
        }
        modules.sortBy { (it["name"] as? String ?: "").lowercase(Locale.US) }
        return modules
    }

    private fun parseProp(raw: String): Map<String, String> {
        if (raw.isBlank()) return emptyMap()
        val map = HashMap<String, String>()
        for (line in raw.lines()) {
            val trimmed = line.trim()
            if (trimmed.isEmpty() || trimmed.startsWith("#")) continue
            val idx = trimmed.indexOf('=')
            if (idx <= 0) continue
            map[trimmed.substring(0, idx).trim()] = trimmed.substring(idx + 1).trim()
        }
        return map
    }

    private fun setMagiskModuleEnabled(id: String, enabled: Boolean): Boolean {
        if (id.isBlank() || id.contains('/') || id.contains("..")) return false
        val disableFile = "$MAGISK_MODULES_DIR/$id/disable"
        val removeFile = "$MAGISK_MODULES_DIR/$id/remove"
        return if (enabled) {
            // Clear both markers so a scheduled removal is cancelled too.
            execPrivileged("rm -f ${shellQuote(disableFile)} ${shellQuote(removeFile)}").exitCode == 0
        } else {
            execPrivileged("touch ${shellQuote(disableFile)}").exitCode == 0
        }
    }

    // ------------------------------------------------------------------
    // 工具箱：传感器 / 电池 / 手电筒 / 振动 / 屏幕
    // ------------------------------------------------------------------

    private fun getSensorList(): List<Map<String, Any?>> = try {
        val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        sm.getSensorList(Sensor.TYPE_ALL).map { s ->
            linkedMapOf<String, Any?>(
                "name" to s.name,
                "stringType" to s.stringType,
                "vendor" to s.vendor,
                "version" to s.version,
                "power" to s.power,
                "resolution" to s.resolution,
                "maxRange" to s.maximumRange,
                "minDelay" to s.minDelay,
                "streamKey" to when (s.type) {
                    Sensor.TYPE_ACCELEROMETER -> "accelerometer"
                    Sensor.TYPE_MAGNETIC_FIELD -> "magnetic"
                    Sensor.TYPE_GYROSCOPE -> "gyroscope"
                    Sensor.TYPE_LIGHT -> "light"
                    Sensor.TYPE_PRESSURE -> "pressure"
                    Sensor.TYPE_PROXIMITY -> "proximity"
                    else -> null
                }
            )
        }
    } catch (t: Throwable) {
        Log.w(TAG, "getSensorList failed", t)
        emptyList()
    }

    private fun getBatteryInfo(): Map<String, Any?> = try {
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        val voltage = intent?.getIntExtra(BatteryManager.EXTRA_VOLTAGE, -1) ?: -1
        val temp = intent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Int.MIN_VALUE) ?: Int.MIN_VALUE
        linkedMapOf<String, Any?>(
            "level" to (intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1),
            "status" to (intent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1),
            "health" to (intent?.getIntExtra(BatteryManager.EXTRA_HEALTH, -1) ?: -1),
            "plugged" to (intent?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0),
            "voltage" to if (voltage <= 0) null else voltage,
            "temperature" to if (temp == Int.MIN_VALUE) null else temp,
            "technology" to (intent?.getStringExtra(BatteryManager.EXTRA_TECHNOLOGY) ?: "未知"),
            "capacity" to bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER)
        )
    } catch (t: Throwable) {
        Log.w(TAG, "getBatteryInfo failed", t)
        emptyMap()
    }

    private fun setFlashlight(on: Boolean): Boolean = try {
        val cm = getSystemService(Context.CAMERA_SERVICE) as CameraManager
        val id = cm.cameraIdList.firstOrNull {
            cm.getCameraCharacteristics(it).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
        }
        if (id == null) {
            false
        } else {
            cm.setTorchMode(id, on)
            true
        }
    } catch (t: Throwable) {
        Log.w(TAG, "setFlashlight failed", t)
        false
    }

    private fun vibrate(ms: Long, amplitude: Int): Boolean = try {
        val vibrator: Vibrator = if (Build.VERSION.SDK_INT >= 31) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (Build.VERSION.SDK_INT >= 26) {
            vibrator.vibrate(
                VibrationEffect.createOneShot(
                    ms,
                    if (amplitude in 1..255) amplitude else VibrationEffect.DEFAULT_AMPLITUDE
                )
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(ms)
        }
        true
    } catch (t: Throwable) {
        Log.w(TAG, "vibrate failed", t)
        false
    }

    @Suppress("DEPRECATION")
    private fun getScreenInfo(): Map<String, Any?> = try {
        val dm = DisplayMetrics()
        val display: Display? = if (Build.VERSION.SDK_INT >= 30) {
            this.display
        } else {
            windowManager.defaultDisplay
        }
        display?.getRealMetrics(dm)
        linkedMapOf<String, Any?>(
            "widthPx" to dm.widthPixels,
            "heightPx" to dm.heightPixels,
            "xdpi" to dm.xdpi,
            "ydpi" to dm.ydpi,
            "densityDpi" to dm.densityDpi,
            "refreshRate" to (display?.refreshRate ?: 0f),
            "physicalWidthMm" to if (dm.xdpi > 0) dm.widthPixels * 25.4f / dm.xdpi else 0f,
            "physicalHeightMm" to if (dm.ydpi > 0) dm.heightPixels * 25.4f / dm.ydpi else 0f
        )
    } catch (t: Throwable) {
        Log.w(TAG, "getScreenInfo failed", t)
        emptyMap()
    }

    /**
     * 传感器实时数据流：listen 参数为传感器标识字符串，
     * 返回各轴数值（orientation 为 [方位角, 俯仰, 横滚] 角度制）。
     */
    private inner class SensorStreamHandler : EventChannel.StreamHandler {

        private var listener: SensorEventListener? = null

        override fun onListen(args: Any?, events: EventChannel.EventSink) {
            val key = args as? String
            val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
            when (key) {
                "accelerometer", "magnetic", "gyroscope", "light", "pressure", "proximity" -> {
                    val type = when (key) {
                        "accelerometer" -> Sensor.TYPE_ACCELEROMETER
                        "magnetic" -> Sensor.TYPE_MAGNETIC_FIELD
                        "gyroscope" -> Sensor.TYPE_GYROSCOPE
                        "light" -> Sensor.TYPE_LIGHT
                        "pressure" -> Sensor.TYPE_PRESSURE
                        else -> Sensor.TYPE_PROXIMITY
                    }
                    val sensor = sm.getDefaultSensor(type)
                    if (sensor == null) {
                        events.error("NO_SENSOR", "传感器不可用", null)
                        return
                    }
                    val l = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            events.success(event.values.toList())
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }
                    sm.registerListener(l, sensor, SensorManager.SENSOR_DELAY_GAME)
                    listener = l
                }
                "orientation" -> {
                    val accel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                    val mag = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
                    if (accel == null || mag == null) {
                        events.error("NO_SENSOR", "缺少加速度计或磁力计", null)
                        return
                    }
                    val acc = FloatArray(3)
                    val magV = FloatArray(3)
                    val rotation = FloatArray(9)
                    val orientation = FloatArray(3)
                    var hasAcc = false
                    var hasMag = false
                    val l = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            when (event.sensor.type) {
                                Sensor.TYPE_ACCELEROMETER -> {
                                    System.arraycopy(event.values, 0, acc, 0, 3)
                                    hasAcc = true
                                }

                                Sensor.TYPE_MAGNETIC_FIELD -> {
                                    System.arraycopy(event.values, 0, magV, 0, 3)
                                    hasMag = true
                                }
                            }
                            if (hasAcc && hasMag) {
                                if (SensorManager.getRotationMatrix(rotation, null, acc, magV)) {
                                    SensorManager.getOrientation(rotation, orientation)
                                    events.success(
                                        listOf(
                                            Math.toDegrees(orientation[0].toDouble()),
                                            Math.toDegrees(orientation[1].toDouble()),
                                            Math.toDegrees(orientation[2].toDouble())
                                        )
                                    )
                                }
                            }
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }
                    sm.registerListener(l, accel, SensorManager.SENSOR_DELAY_GAME)
                    sm.registerListener(l, mag, SensorManager.SENSOR_DELAY_GAME)
                    listener = l
                }
                else -> events.error("BAD_KEY", "未知传感器标识：$key", null)
            }
        }

        override fun onCancel(arguments: Any?) {
            val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
            listener?.let { sm.unregisterListener(it) }
            listener = null
        }
    }

    // ------------------------------------------------------------------
    // 工具箱：存储授权 / 文件操作 / APK 提取
    // ------------------------------------------------------------------

    private fun isAllFilesAccess(): Boolean = try {
        if (Build.VERSION.SDK_INT >= 30) {
            Environment.isExternalStorageManager()
        } else {
            @Suppress("DEPRECATION")
            checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED
        }
    } catch (t: Throwable) {
        false
    }

    private fun requestAllFilesAccess(): Boolean = try {
        if (Build.VERSION.SDK_INT >= 30) {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:$packageName")
                )
            )
            true
        } else {
            false
        }
    } catch (t: Throwable) {
        Log.w(TAG, "requestAllFilesAccess failed", t)
        false
    }

    private fun getDefaultStorageRoot(): String = try {
        // getExternalFilesDir = /storage/emulated/0/Android/data/<pkg>/files → 上溯 4 级
        var dir: File? = getExternalFilesDir(null)
        repeat(4) { dir = dir?.parentFile }
        dir?.absolutePath ?: "/storage/emulated/0"
    } catch (t: Throwable) {
        "/storage/emulated/0"
    }

    private fun mkdirAt(path: String): Boolean = try {
        val f = File(path)
        f.isDirectory || f.mkdirs()
    } catch (t: Throwable) {
        false
    }

    private fun renamePath(path: String, newPath: String): Boolean = try {
        File(path).renameTo(File(newPath))
    } catch (t: Throwable) {
        false
    }

    private fun deleteRecursive(file: File) {
        if (file.isDirectory) {
            file.listFiles()?.forEach { deleteRecursive(it) }
        }
        file.delete()
    }

    private fun deletePath(path: String): Boolean = try {
        val f = File(path)
        deleteRecursive(f)
        !f.exists()
    } catch (t: Throwable) {
        false
    }

    private fun copyDir(src: File, dst: File): Boolean = try {
        dst.mkdirs()
        src.listFiles()?.forEach { child ->
            if (child.isDirectory) {
                copyDir(child, File(dst, child.name))
            } else {
                child.copyTo(File(dst, child.name), overwrite = true)
            }
        }
        true
    } catch (t: Throwable) {
        false
    }

    private fun copyPath(src: String, dst: String): Boolean = try {
        val s = File(src)
        val d = File(dst)
        if (s.isDirectory) {
            copyDir(s, d)
        } else {
            d.parentFile?.mkdirs()
            s.copyTo(d, overwrite = true)
            true
        }
    } catch (t: Throwable) {
        false
    }

    private fun movePath(src: String, dst: String): Boolean = try {
        val s = File(src)
        val d = File(dst)
        d.parentFile?.mkdirs()
        if (s.renameTo(d)) {
            true
        } else {
            copyPath(src, dst) && deletePath(src)
        }
    } catch (t: Throwable) {
        false
    }

    private fun extractApk(pkg: String): String = try {
        val info: ApplicationInfo = packageManager.getApplicationInfo(pkg, 0)
        val version = try {
            packageManager.getPackageInfo(pkg, 0).versionName ?: "unknown"
        } catch (_: Throwable) {
            "unknown"
        }
        val src = File(info.sourceDir)
        val dir = File(getExternalFilesDir(null), "APKs").apply { mkdirs() }
        val dst = File(dir, "${pkg}_${version}.apk")
        src.copyTo(dst, overwrite = true)
        dst.absolutePath
    } catch (t: Throwable) {
        Log.w(TAG, "extractApk failed", t)
        ""
    }

    // ------------------------------------------------------------------
    // v1.2.0：应用管理增强 / 环境检测 / 模块刷入 / 屏幕滤镜
    // ------------------------------------------------------------------

    private fun isSafePackageName(packageName: String): Boolean =
        packageName.isNotBlank() && packageName.matches(Regex("[A-Za-z0-9_.]+"))

    private fun setAppHidden(packageName: String, hide: Boolean): Boolean {
        if (!isSafePackageName(packageName) || packageName == this.packageName) return false
        val verb = if (hide) "hide" else "unhide"
        if (execPrivileged("pm $verb ${shellQuote(packageName)}").exitCode == 0) return true
        return execPrivileged("cmd package $verb ${shellQuote(packageName)}").exitCode == 0
    }

    @Suppress("DEPRECATION")
    private fun isPackageInstalled(packageName: String): Boolean = try {
        packageManager.getPackageInfo(packageName, 0)
        true
    } catch (_: Throwable) {
        false
    }

    private fun getAppComponents(packageName: String): Map<String, Any?> {
        if (!isSafePackageName(packageName)) return emptyMap()
        return try {
            val flags = PackageManager.GET_ACTIVITIES or PackageManager.GET_SERVICES or
                PackageManager.GET_RECEIVERS or PackageManager.GET_PROVIDERS
            @Suppress("DEPRECATION")
            val info: PackageInfo? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(flags.toLong()))
            } else {
                packageManager.getPackageInfo(packageName, flags)
            }
            if (info == null) {
                emptyMap()
            } else {
                linkedMapOf(
                    "activities" to (info.activities?.map { it.name } ?: emptyList()),
                    "services" to (info.services?.map { it.name } ?: emptyList()),
                    "receivers" to (info.receivers?.map { it.name } ?: emptyList()),
                    "providers" to (info.providers?.map { it.name } ?: emptyList()),
                )
            }
        } catch (t: Throwable) {
            Log.w(TAG, "getAppComponents failed", t)
            emptyMap()
        }
    }

    private fun clearAppCache(packageName: String): Boolean {
        if (!isSafePackageName(packageName) || packageName == this.packageName) return false
        if (execPrivileged("pm clear --cache-only ${shellQuote(packageName)}").exitCode == 0) return true
        return execPrivileged(
            "rm -rf /data/data/$packageName/cache/* /data/user/0/$packageName/cache/*"
        ).exitCode == 0
    }

    private fun runEnvCheck(): Map<String, Any?> {
        val suPaths = listOf(
            "/system/bin/su", "/system/xbin/su", "/sbin/su", "/su/bin/su",
            "/data/adb/magisk/magisk", "/data/adb/ksu", "/data/adb/ksud", "/data/adb/ap",
        ).filter { File(it).exists() }
        val magisk = File("/data/adb/magisk").exists() ||
            File("/data/adb/modules").exists() ||
            getProp("ro.magisk.version").isNotEmpty()
        val xposedPkgs = listOf(
            "de.robv.android.xposed.installer",
            "io.github.lsposed.manager",
            "org.lsposed.manager",
            "com.saurik.substrate",
        ).filter { isPackageInstalled(it) }
        val xposedClass = try {
            Class.forName("de.robv.android.xposed.XposedBridge")
            true
        } catch (_: Throwable) {
            false
        }
        val emulator = Build.HARDWARE.contains("goldfish", ignoreCase = true) ||
            Build.HARDWARE.contains("ranchu", ignoreCase = true) ||
            getProp("ro.kernel.qemu") == "1" ||
            File("/dev/socket/qemud").exists() ||
            File("/dev/qemu_pipe").exists() ||
            Build.FINGERPRINT.startsWith("generic")
        val adbEnabled = try {
            Settings.Global.getInt(contentResolver, Settings.Global.ADB_ENABLED, 0) == 1
        } catch (_: Throwable) {
            false
        }
        val devOptions = try {
            Settings.Global.getInt(contentResolver, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) == 1
        } catch (_: Throwable) {
            false
        }
        val selinux = execPlain("getenforce").stdout.trim()
        val modules = File("/data/adb/modules").listFiles()?.count { it.isDirectory } ?: 0
        return linkedMapOf(
            "rootAvailable" to isRootAvailable(),
            "suPaths" to suPaths,
            "magisk" to magisk,
            "moduleCount" to modules,
            "xposedPackages" to xposedPkgs,
            "xposedClass" to xposedClass,
            "emulator" to emulator,
            "adbEnabled" to adbEnabled,
            "devOptions" to devOptions,
            "selinux" to selinux,
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "hardware" to Build.HARDWARE,
            "sdkInt" to Build.VERSION.SDK_INT,
            "securityPatch" to (Build.VERSION.SECURITY_PATCH ?: ""),
            "fingerprint" to (Build.FINGERPRINT ?: ""),
            "kernel" to (System.getProperty("os.version") ?: ""),
            "bootloader" to (Build.BOOTLOADER ?: ""),
        )
    }

    private fun flashMagiskModule(path: String): Boolean {
        if (path.isBlank() || !File(path).exists()) return false
        val quoted = shellQuote(path)
        for (bin in listOf("magisk", "/data/adb/magisk/magisk", "/data/adb/ksud")) {
            val r = execPrivileged("$bin --install-module $quoted")
            if (r.exitCode == 0) return true
        }
        return false
    }

    private fun startScreenFilter(color: Int, alpha: Float): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) return false
        val intent = Intent(this, ScreenFilterService::class.java).apply {
            putExtra(ScreenFilterService.EXTRA_COLOR, color)
            putExtra(ScreenFilterService.EXTRA_ALPHA, alpha)
        }
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            true
        } catch (t: Throwable) {
            Log.w(TAG, "startScreenFilter failed", t)
            false
        }
    }

    private fun stopScreenFilter(): Boolean = try {
        stopService(Intent(this, ScreenFilterService::class.java))
        true
    } catch (t: Throwable) {
        Log.w(TAG, "stopScreenFilter failed", t)
        false
    }

    // ------------------------------------------------------------------
    // v1.3.0：应用权限状态 / 通知权限 / 电池优化白名单
    // ------------------------------------------------------------------

    /**
     * 每个已请求权限的授予状态，供权限管理页展示与切换。
     */
    private fun getAppPermissionStates(packageName: String): List<Map<String, Any?>> {
        if (!isSafePackageName(packageName)) return emptyList()
        return try {
            getAppPermissions(packageName).map { perm ->
                val granted = try {
                    packageManager.checkPermission(perm, packageName) == PackageManager.PERMISSION_GRANTED
                } catch (_: Throwable) {
                    false
                }
                linkedMapOf<String, Any?>("permission" to perm, "granted" to granted)
            }
        } catch (t: Throwable) {
            Log.w(TAG, "getAppPermissionStates failed", t)
            emptyList()
        }
    }

    private fun areNotificationsEnabled(): Boolean = try {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        nm.areNotificationsEnabled()
    } catch (_: Throwable) {
        true
    }

    /**
     * 电池优化白名单（Doze allowlist）。通过 `dumpsys deviceidle whitelist` 读取，
     * 需要 shell/root 权限（Shizuku 或 su 均可）。
     */
    private fun getBatteryWhitelist(): List<String> {
        val out = LinkedHashSet<String>()
        try {
            val r = execPrivileged("dumpsys deviceidle whitelist")
            for (line in r.stdout.lines()) {
                val parts = line.trim().split(",")
                if (parts.size >= 2 && (parts[0].startsWith("system") || parts[0].startsWith("user"))) {
                    val pkg = parts[1].trim()
                    if (pkg.isNotEmpty() && pkg.matches(Regex("[A-Za-z0-9_.]+"))) out.add(pkg)
                }
            }
        } catch (t: Throwable) {
            Log.w(TAG, "getBatteryWhitelist failed", t)
        }
        return out.toList()
    }

    private fun setBatteryWhitelist(packageName: String, allow: Boolean): Boolean {
        if (!isSafePackageName(packageName)) return false
        val sign = if (allow) "+" else "-"
        return execPrivileged("cmd deviceidle whitelist $sign$packageName").exitCode == 0
    }

    // ------------------------------------------------------------------
    // v1.4.0：应用图标（PNG 字节，供应用列表显示）
    // ------------------------------------------------------------------

    private fun getAppIcon(packageName: String): ByteArray? = try {
        if (!isSafePackageName(packageName)) {
            null
        } else {
            val drawable = packageManager.getApplicationIcon(packageName)
            val size = 96
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, size, size)
            drawable.draw(canvas)
            val out = java.io.ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            bitmap.recycle()
            out.toByteArray()
        }
    } catch (t: Throwable) {
        Log.w(TAG, "getAppIcon failed", t)
        null
    }


    // ------------------------------------------------------------------
    // v1.5.0：Stellar / Dhizuku 兼容与打开应用
    // ------------------------------------------------------------------

    /** 探测 Dhizuku（设备所有者权限分享）状态。 */
    private fun dhizukuStatus(): Map<String, Any?> {
        val installed = isPackageInstalled("com.rosan.dhizuku")
        var initialized = false
        var granted = false
        var versionName = ""
        if (installed) {
            try {
                initialized = Dhizuku.init(applicationContext)
                if (initialized) {
                    granted = try { Dhizuku.isPermissionGranted() } catch (_: Throwable) { false }
                    versionName = try { Dhizuku.getVersionName() ?: "" } catch (_: Throwable) { "" }
                }
            } catch (t: Throwable) {
                Log.w(TAG, "dhizukuStatus failed", t)
            }
        }
        return linkedMapOf(
            "installed" to installed,
            "initialized" to initialized,
            "permissionGranted" to granted,
            "versionName" to versionName,
        )
    }

    /** 请求 Dhizuku 授权（在 Dhizuku 中弹窗确认）。 */
    private fun dhizukuRequestPermission(): Boolean {
        return try {
            if (!isPackageInstalled("com.rosan.dhizuku")) return false
            if (!Dhizuku.init(applicationContext)) return false
            if (Dhizuku.isPermissionGranted()) return true
            val latch = java.util.concurrent.CountDownLatch(1)
            val granted = java.util.concurrent.atomic.AtomicBoolean(false)
            val listener = object : DhizukuRequestPermissionListener() {
                override fun onRequestPermission(grantResult: Int) {
                    granted.set(grantResult == PackageManager.PERMISSION_GRANTED)
                    latch.countDown()
                }
            }
            Dhizuku.requestPermission(listener)
            latch.await(60, TimeUnit.SECONDS)
            granted.get() || Dhizuku.isPermissionGranted()
        } catch (t: Throwable) {
            Log.w(TAG, "dhizukuRequestPermission failed", t)
            false
        }
    }

    /** 通过包名启动应用主界面。 */
    private fun openApp(packageName: String): Boolean = try {
        if (!isSafePackageName(packageName)) {
            false
        } else {
            val intent = packageManager.getLaunchIntentForPackage(packageName)
            if (intent == null) {
                false
            } else {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                true
            }
        }
    } catch (t: Throwable) {
        Log.w(TAG, "openApp failed", t)
        false
    }
}
