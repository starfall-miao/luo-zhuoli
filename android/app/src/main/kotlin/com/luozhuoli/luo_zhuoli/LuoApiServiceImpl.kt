package com.luozhuoli.luo_zhuoli

import com.luozhuoli.api.ILuoApiService
import rikka.shizuku.Shizuku
import rikka.shizuku.ShizukuBinderWrapper
import java.io.InputStream

/**
 * 自定义 AIDL 接口 [ILuoApiService] 的实现。
 *
 * 设计：对外暴露唯一的自定义接口（描述符见 [ShizukuApiConfig.BINDER_INTERFACE_DESCRIPTOR]），
 * 内部按 [ShizukuStrategy] 决定是桥接官方 Shizuku 服务，还是回退到本应用自身的执行能力。
 * 这样既满足"注册的 API 不重复、可自定义"，又能兼容已装官方 Shizuku 的设备。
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
        val s = strategy()
        return when (s) {
            ShizukuStrategy.OFFICIAL, ShizukuStrategy.AUTO -> execViaOfficialShizuku(command)
            ShizukuStrategy.CUSTOM -> execViaLocal(command)
        }
    }

    /** 桥接官方 Shizuku 服务执行。 */
    private fun execViaOfficialShizuku(command: String): Array<String> {
        return try {
            if (!Shizuku.pingBinder()) return fail("Shizuku binder 不可用")
            val binder = Shizuku.getBinder() ?: return fail("Shizuku binder 为空")
            val service = moe.shizuku.server.IShizukuService.Stub.asInterface(
                ShizukuBinderWrapper(binder)
            )
            val proc = service.newProcess(arrayOf("sh", "-c", command), emptyArray(), null)
            val stdout = drain(proc.inputStream)
            val stderr = drain(proc.errorStream)
            val code = try {
                proc.waitFor()
            } catch (_: Throwable) {
                -1
            }
            arrayOf(stdout, stderr, code.toString())
        } catch (t: Throwable) {
            fail("自定义API(官方桥接)异常: ${t.message}")
        }
    }

    /** 自定义路径：直接用本应用自身能力执行（无 root/shizuku 时退化为普通 shell）。 */
    private fun execViaLocal(command: String): Array<String> {
        return try {
            if (ShizukuHelper.hasWorkingSu()) {
                val p = Runtime.getRuntime().exec(arrayOf("su", "-c", command))
                val stdout = drain(p.inputStream)
                val stderr = drain(p.errorStream)
                val code = p.waitFor()
                arrayOf(stdout, stderr, code.toString())
            } else {
                val p = Runtime.getRuntime().exec(arrayOf("sh", "-c", command))
                val stdout = drain(p.inputStream)
                val stderr = drain(p.errorStream)
                val code = p.waitFor()
                arrayOf(stdout, stderr, code.toString())
            }
        } catch (t: Throwable) {
            fail("自定义API(本地)异常: ${t.message}")
        }
    }

    private fun fail(msg: String): Array<String> = arrayOf("", msg, "-1")

    private fun drain(stream: InputStream?): String {
        if (stream == null) return ""
        return try {
            stream.bufferedReader().use { it.readText() }
        } catch (_: Throwable) {
            ""
        }
    }
}
