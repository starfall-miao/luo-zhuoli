package com.luozhuoli.luo_zhuoli

/**
 * 自定义 Shizuku 兼容 API 的执行实现（普通类，进程内直接调用）。
 *
 * 设计：对外以唯一命名（见 [ShizukuApiConfig]）注册为落·卓理的自定义 API，
 * 内部按 [ShizukuStrategy] 决定是桥接官方 Shizuku 服务，还是回退到本应用自身能力。
 * 底层统一复用 [ShizukuHelper.runCommand]（已正确处理远程进程流），避免直接触碰
 * 官方 IRemoteProcess 的 ParcelFileDescriptor 类型。
 *
 * 说明：早期版本走自定义 AIDL（ILuoApiService）跨进程暴露；因 AIDL 跨包生成在
 * release 构建下不稳定，现改为进程内直接调用，唯一命名与可配置性由
 * [ShizukuApiConfig] + ShizukuApiProvider（唯一 authority）+ [ShizukuCompat]（拦截层）
 * 完整保留。
 */
class LuoApiServiceImpl(
    private val strategy: () -> ShizukuStrategy,
) {

    val apiVersion: Int get() = ShizukuApiConfig.API_VERSION

    fun getUid(): Int = try {
        android.os.Process.myUid()
    } catch (_: Throwable) {
        -1
    }

    fun isRoot(): Boolean = ShizukuHelper.hasWorkingSu()

    fun exec(command: String): Array<String> {
        // 拦截点：所有经自定义 API 的请求都经过这里，便于统一策略与日志。
        return when (strategy()) {
            ShizukuStrategy.OFFICIAL, ShizukuStrategy.AUTO -> {
                // 桥接官方 Shizuku（ShizukuHelper 内部已处理类型与异常）。
                val r = ShizukuHelper.runCommand(command)
                arrayOf(r.stdout, r.stderr, r.exitCode.toString())
            }
            ShizukuStrategy.CUSTOM -> execViaLocal(command)
        }
    }

    /** 自定义路径：直接用本应用自身能力执行（无 root 时退化为普通 shell）。 */
    private fun execViaLocal(command: String): Array<String> {
        return try {
            val cmd = if (ShizukuHelper.hasWorkingSu()) arrayOf("su", "-c", command)
                      else arrayOf("sh", "-c", command)
            val p = Runtime.getRuntime().exec(cmd)
            val stdout = p.inputStream.bufferedReader().use { it.readText() }
            val stderr = p.errorStream.bufferedReader().use { it.readText() }
            val code = try {
                p.waitFor()
            } catch (_: Throwable) {
                -1
            }
            arrayOf(stdout, stderr, code.toString())
        } catch (t: Throwable) {
            arrayOf("", "自定义API(本地)异常: ${t.message}", "-1")
        }
    }
}
