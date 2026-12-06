package com.luozhuoli.luo_zhuoli

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import rikka.shizuku.Shizuku

/**
 * Shizuku 兼容 / 拦截层。
 *
 * 职责（对应用户两点核心诉求）：
 *  1. 对外统一收口所有 Shizuku 能力（安装检测 / binder / 授权 / 执行），
 *     上层（MainActivity 等）不再各自直连官方 API，全部经此拦截。
 *  2. 按 [ShizukuStrategy] 决定流量走向：
 *     - OFFICIAL：走官方 Shizuku app（rikka.shizuku）。
 *     - CUSTOM  ：走本应用自定义注册的 API（com.luozhuoli.api.*，唯一命名，见 ShizukuApiConfig）。
 *     - AUTO    ：官方可用则桥接官方，否则回落自定义（默认）。
 *
 * 所有方法保证不抛异常（crash-safe），返回安全默认值，避免上层崩溃。
 */
object ShizukuCompat {

    private const val PREFS = "shizuku_compat_prefs"
    private const val KEY_STRATEGY = "strategy"

    @Volatile
    private var strategy: ShizukuStrategy = ShizukuStrategy.AUTO

    /** 由 Application/Activity 初始化，恢复持久化的策略。 */
    @JvmStatic
    fun init(context: Context) {
        strategy = try {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            ShizukuStrategy.from(prefs.getString(KEY_STRATEGY, null))
        } catch (_: Throwable) {
            ShizukuStrategy.AUTO
        }
    }

    // ---------------- 策略 ----------------

    @JvmStatic
    fun getStrategy(): String = strategy.name.lowercase()

    @JvmStatic
    fun setStrategy(context: Context, raw: String): Boolean {
        strategy = ShizukuStrategy.from(raw)
        return try {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(KEY_STRATEGY, strategy.name.lowercase()).commit()
        } catch (_: Throwable) {
            false
        }
    }

    // ---------------- 安装 / 连接 / 授权 ----------------

    @JvmStatic
    fun isInstalled(context: Context): Boolean = when (strategy) {
        ShizukuStrategy.CUSTOM -> true // 自定义 API 内置于本应用，无需外部 app
        else -> ShizukuHelper.isInstalled(context)
    }

    @JvmStatic
    fun isBinderAlive(): Boolean = when (strategy) {
        ShizukuStrategy.CUSTOM -> true // 自定义路径不依赖外部 binder
        else -> ShizukuHelper.isBinderAlive()
    }

    @JvmStatic
    fun checkSelfPermission(context: Context): Boolean = when (strategy) {
        ShizukuStrategy.CUSTOM -> hasCustomPermission(context)
        else -> ShizukuHelper.checkSelfPermission()
    }

    /**
     * 请求授权。CUSTOM 策略下检查/授予自定义 permission；否则走官方授权对话框。
     */
    @JvmStatic
    fun requestPermission(context: Context, timeoutMs: Long = 15_000L): Boolean = when (strategy) {
        ShizukuStrategy.CUSTOM -> requestCustomPermission(context)
        else -> ShizukuHelper.requestPermission(timeoutMs)
    }

    // ---------------- 执行（核心拦截点）----------------

    @JvmStatic
    fun runCommand(context: Context, command: String): ShizukuHelper.ShellResult {
        val s = strategy
        // CUSTOM：强制走自定义 API 路径
        if (s == ShizukuStrategy.CUSTOM) {
            return runViaCustomApi(context, command)
        }
        // OFFICIAL / AUTO：官方 binder 可用则桥接官方；AUTO 下官方不可用再回落自定义
        if (ShizukuHelper.isBinderAlive() && ShizukuHelper.checkSelfPermission()) {
            val official = ShizukuHelper.runCommand(command)
            if (official.exitCode != -1 || s == ShizukuStrategy.OFFICIAL) return official
        }
        if (s == ShizukuStrategy.AUTO) {
            return runViaCustomApi(context, command)
        }
        return ShizukuHelper.ShellResult("", "Shizuku 不可用（策略=${s.name}）", -1)
    }

    /** 判断当前是否具备可用的提权通道（供"优先 Shizuku，回落 su"的调用方使用）。 */
    @JvmStatic
    fun hasPrivileged(context: Context): Boolean = when (strategy) {
        ShizukuStrategy.CUSTOM -> isRootAvailable(context)
        else -> (ShizukuHelper.isBinderAlive() && ShizukuHelper.checkSelfPermission()) || ShizukuHelper.hasWorkingSu()
    }

    @JvmStatic
    fun isRootAvailable(context: Context): Boolean = try {
        val r = runCommand(context, "id -u")
        r.exitCode == 0 && r.stdout.trim().contains("0")
    } catch (_: Throwable) {
        ShizukuHelper.hasWorkingSu()
    }

    // ---------------- 自定义 API 路径 ----------------

    /**
     * 经本应用自定义注册的 AIDL 实现（LuoApiServiceImpl）执行，
     * 体现"自定义注册 API"这一层，内部仍可再桥接官方。
     */
    private fun runViaCustomApi(context: Context, command: String): ShizukuHelper.ShellResult {
        return try {
            val svc = LuoApiServiceImpl { strategy }
            val out = svc.exec(command)
            val stdout = out.getOrElse(0) { "" }
            val stderr = out.getOrElse(1) { "" }
            val code = out.getOrElse(2) { "-1" }.toIntOrNull() ?: -1
            ShizukuHelper.ShellResult(stdout, stderr, code)
        } catch (t: Throwable) {
            ShizukuHelper.ShellResult("", "自定义 API 异常: ${t.message}", -1)
        }
    }

    private fun hasCustomPermission(context: Context): Boolean = try {
        // 自定义 API 内置于本应用，进程内调用视为已授权；
        // 对外（其它 app 经 provider 访问）由 manifest 的自定义 permission 保护。
        context.checkCallingOrSelfPermission(ShizukuApiConfig.PERMISSION) == PackageManager.PERMISSION_GRANTED ||
            android.os.Binder.getCallingUid() == android.os.Process.myUid()
    } catch (_: Throwable) {
        true
    }

    private fun requestCustomPermission(context: Context): Boolean = try {
        // 自定义 API 对本应用自身无需弹窗授权，直接可用。
        if (android.os.Binder.getCallingUid() == android.os.Process.myUid()) true
        else hasCustomPermission(context)
    } catch (_: Throwable) {
        false
    }

    /** 供 provider 使用：构造自定义 API 的 binder。 */
    @JvmStatic
    fun customApiBinder(): LuoApiServiceImpl = LuoApiServiceImpl { strategy }

    /** 供外部查询：自定义 provider 的 ComponentName。 */
    @JvmStatic
    fun customProviderComponent(context: Context): ComponentName? = try {
        ComponentName(context, ShizukuApiProvider::class.java)
    } catch (_: Throwable) {
        null
    }
}
