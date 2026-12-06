package com.luozhuoli.luo_zhuoli

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.Bundle

/**
 * 自定义 Shizuku 兼容 API 的注册入口（ContentProvider）。
 *
 * 作用：
 *  1. 以本应用唯一的 authority（见 [ShizukuApiConfig.providerAuthority]）对外注册一套
 *     自定义 AIDL 接口（[ShizukuApiConfig.BINDER_INTERFACE_DESCRIPTOR]），不复用官方
 *     rikka.shizuku / moe.shizuku 命名，从而避免与官方或其它魔改版冲突。
 *  2. 作为「捕获 Shizuku 请求」的入口：调用方经 [call] 取得自定义 API binder，
 *     所有请求随后在 [LuoApiServiceImpl] 内统一按策略拦截/路由。
 *
 * binder 交换走 [call]（与官方 ShizukuProvider 同一套做法），因为
 * ContentProvider 没有可覆盖的 bind() 入口。访问由 manifest 的
 * `android:permission`（[ShizukuApiConfig.PERMISSION]，signature 级）在框架层把关。
 *
 * crash-safe：任何异常均返回默认值，绝不抛出导致宿主进程崩溃。
 */
class ShizukuApiProvider : ContentProvider() {

    override fun onCreate(): Boolean = try {
        // provider 创建时确保拦截层已按持久化策略初始化。
        context?.let { ShizukuCompat.init(it) }
        true
    } catch (_: Throwable) {
        true
    }

    /**
     * 自定义 API 执行入口：调用方以 [ShizukuApiConfig.METHOD_EXEC] 调用 call()，
     * extras 携带待执行命令（key 见 [ShizukuApiConfig.EXTRA_COMMAND]），
     * 返回携带 stdout/stderr/exitCode 的 Bundle。所有请求在此进入 [LuoApiServiceImpl]
     * 统一按策略拦截/路由（binder 版已废弃，改进程内直接调用以规避 AIDL 跨包生成问题）。
     */
    override fun call(method: String, arg: String?, extras: Bundle?): Bundle? = try {
        if (method == ShizukuApiConfig.METHOD_EXEC) {
            val command = arg ?: extras?.getString(ShizukuApiConfig.EXTRA_COMMAND) ?: ""
            val out = ShizukuCompat.customApiBinder().exec(command)
            Bundle().apply {
                putString(ShizukuApiConfig.EXTRA_STDOUT, out.getOrElse(0) { "" })
                putString(ShizukuApiConfig.EXTRA_STDERR, out.getOrElse(1) { "" })
                putString(ShizukuApiConfig.EXTRA_EXIT_CODE, out.getOrElse(2) { "-1" })
            }
        } else {
            null
        }
    } catch (_: Throwable) {
        null
    }

    /**
     * 可发现的握手查询：调用方通过 query 获取自定义 API 的版本信息，
     * 便于探测「这是落·卓理的自定义 Shizuku API」。
     */
    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?
    ): Cursor? = try {
        MatrixCursor(arrayOf("api_package", "api_version", "descriptor")).apply {
            addRow(
                arrayOf(
                    ShizukuApiConfig.API_PACKAGE_NAME,
                    ShizukuApiConfig.API_VERSION.toString(),
                    ShizukuApiConfig.BINDER_INTERFACE_DESCRIPTOR,
                )
            )
        }
    } catch (_: Throwable) {
        null
    }

    override fun getType(uri: Uri): String? = try {
        "vnd.android.cursor/vnd.${ShizukuApiConfig.API_PACKAGE_NAME}.info"
    } catch (_: Throwable) {
        null
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0
    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?
    ): Int = 0
}
