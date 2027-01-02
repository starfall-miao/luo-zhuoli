package com.luozhuoli.luo_zhuoli

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.IBinder
import android.os.ParcelFileDescriptor
import android.os.RemoteException
import rikka.shizuku.Shizuku
import rikka.shizuku.ShizukuBinderWrapper
import java.io.InputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Thin, crash-safe wrapper around the Shizuku API (13.1.5).
 *
 * Every public function is guaranteed to return a "safe" default instead of
 * throwing, so the Flutter layer never has to guard against Java exceptions.
 */
object ShizukuHelper {

    /** Called from [MainActivity.onCreate]; never throws. */
    @JvmStatic
    fun init(context: Context) {
        try {
            Shizuku.addBinderReceivedListenerSticky {
                // binder became available – nothing else to do, all lookups are lazy
            }
            Shizuku.addBinderDeadListener { }
        } catch (t: Throwable) {
            android.util.Log.w("ShizukuHelper", "init failed: ${t.message}")
        }
    }

    /** 兼容的权限管理器包名：官方 Shizuku（新旧包名）与 Stellar（Shizuku 深度定制分支）。 */
    private val MANAGER_PACKAGES = listOf(
        "moe.shizuku.privileged.api",
        "rikka.shizuku",
        "roro.stellar.manager",
    )

    /** Is a Shizuku-compatible manager app (Shizuku / Stellar) present on the device? */
    @JvmStatic
    fun isInstalled(context: Context): Boolean = try {
        val pm = context.packageManager
        MANAGER_PACKAGES.any { pkg ->
            try {
                pm.getPackageInfo(pkg, 0)
                true
            } catch (_: Throwable) {
                false
            }
        }
    } catch (t: Throwable) {
        false
    }

    /** 返回检测到的权限管理器名称：Stellar / Shizuku / 空串。 */
    @JvmStatic
    fun managerLabel(context: Context): String = try {
        val pm = context.packageManager
        fun has(pkg: String) = try {
            pm.getPackageInfo(pkg, 0)
            true
        } catch (_: Throwable) {
            false
        }
        when {
            has("roro.stellar.manager") -> "Stellar"
            has("moe.shizuku.privileged.api") -> "Shizuku"
            has("rikka.shizuku") -> "Shizuku"
            else -> ""
        }
    } catch (t: Throwable) {
        ""
    }

    /** Is a live Shizuku binder available right now? */
    @JvmStatic
    fun isBinderAlive(): Boolean = try {
        Shizuku.pingBinder()
    } catch (t: Throwable) {
        false
    }

    /** Has the user granted this app permission to use Shizuku? */
    @JvmStatic
    fun checkSelfPermission(): Boolean = try {
        if (!isBinderAlive()) false else Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
    } catch (t: Throwable) {
        false
    }

    /**
     * Asks Shizuku for permission. Blocks for up to [timeoutMs] while the
     * Shizuku manager dialog is on screen; returns the outcome.
     */
    @JvmStatic
    fun requestPermission(timeoutMs: Long = 15_000L): Boolean {
        if (!isBinderAlive()) return false
        if (checkSelfPermission()) return true

        val latch = CountDownLatch(1)
        val listener = object : Shizuku.OnRequestPermissionResultListener {
            override fun onRequestPermissionResult(requestCode: Int, grantResult: Int) {
                latch.countDown()
            }
        }
        return try {
            Shizuku.addRequestPermissionResultListener(listener)
            Shizuku.requestPermission(0)
            latch.await(timeoutMs, TimeUnit.MILLISECONDS)
            checkSelfPermission()
        } catch (t: Throwable) {
            android.util.Log.w("ShizukuHelper", "requestPermission failed: ${t.message}")
            false
        } finally {
            try {
                Shizuku.removeRequestPermissionResultListener(listener)
            } catch (_: Throwable) {
            }
        }
    }

    /** Runs [command] through Shizuku's privileged shell (server uid). */
    @JvmStatic
    fun runCommand(command: String): ShellResult {
        if (!isBinderAlive()) return ShellResult("", "Shizuku binder is not available", -1)
        return try {
            val binder: IBinder = Shizuku.getBinder()
                ?: return ShellResult("", "Shizuku binder is null", -1)
            val service = moe.shizuku.server.IShizukuService.Stub.asInterface(
                ShizukuBinderWrapper(binder)
            )
            val proc = service.newProcess(arrayOf("sh", "-c", command), emptyArray(), null)
            readRemoteProcess(proc)
        } catch (e: RemoteException) {
            ShellResult("", "Shizuku remote error: ${e.message}", -1)
        } catch (t: Throwable) {
            ShellResult("", "Shizuku error: ${t.message}", -1)
        }
    }

    private fun readRemoteProcess(proc: moe.shizuku.server.IRemoteProcess): ShellResult {
        // IRemoteProcess 的流是 ParcelFileDescriptor，需包装成 InputStream 再读取。
        val stdout = drain(ParcelFileDescriptor.AutoCloseInputStream(proc.inputStream))
        val stderr = drain(ParcelFileDescriptor.AutoCloseInputStream(proc.errorStream))
        val code = try {
            proc.waitFor()
        } catch (t: Throwable) {
            -1
        }
        return ShellResult(stdout, stderr, code)
    }

    private fun drain(stream: InputStream?): String {
        if (stream == null) return ""
        return try {
            stream.bufferedReader().use { it.readText() }
        } catch (t: Throwable) {
            ""
        }
    }

    /** Quick probe used by [com.luozhuoli.luo_zhuoli.MainActivity.isRootAvailable]. */
    @JvmStatic
    fun hasWorkingSu(): Boolean = try {
        val proc = Runtime.getRuntime().exec(arrayOf("su", "-c", "id -u"))
        val out = drain(proc.inputStream).trim()
        drain(proc.errorStream)
        val code = try {
            proc.waitFor()
        } catch (t: Throwable) {
            -1
        }
        code == 0 && (out == "0" || out.endsWith("\n0") || out.contains("0"))
    } catch (t: Throwable) {
        false
    }

    data class ShellResult(val stdout: String, val stderr: String, val exitCode: Int)
}
