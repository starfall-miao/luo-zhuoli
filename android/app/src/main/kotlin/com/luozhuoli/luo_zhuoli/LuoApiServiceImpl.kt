package com.luozhuoli.luo_zhuoli

import com.luozhuoli.api.ILuoApiService

/**
 * 自定义 AIDL 接口 [ILuoApiService] 的实现。
 *
 * 设计：对外暴露唯一的自定义接口（描述符见 [ShizukuApiConfig.BINDER_INTERFACE_DESCRIPTOR]），
 * 内部按 [ShizukuStrategy] 决定是桥接官方 Shizuku 服务，还是回退到本应用自身的执行能力。
 * 底层统一复用 [ShizukuHelper.runCommand]（已正确处理远程进程流），避免直接触碰
 * 官方 IRemoteProcess 的 ParcelFileDescriptor 类型。
 */
class LuoApiServiceImpl(
    private val strategy: () -> ShizukuStrategy,
) : ILuoApiService.Stub() {

    override fun getApiVersion(): Int = ShizukuApiConfig.API_VERSION

    override fun getUid(): Int = try {
        android.os.Process.myUid()
    } catch (_: Throwable) {
        -1
    }

    override fun isRoot(): Boolean = ShizukuHelper.hasWorkingSu()

    override fun exec(command: String): Array<String> {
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
