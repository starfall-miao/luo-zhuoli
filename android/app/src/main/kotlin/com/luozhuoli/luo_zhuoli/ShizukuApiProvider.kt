package com.luozhuoli.luo_zhuoli

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.net.Uri
import android.os.IBinder

/**
 * 自定义 Shizuku 兼容 API 的注册入口（ContentProvider）。
 *
 * 作用：
 *  1. 以本应用唯一的 authority（见 [ShizukuApiConfig.providerAuthority]）对外注册一套
 *     自定义 AIDL 接口（[ShizukuApiConfig.BINDER_INTERFACE_DESCRIPTOR]），不复用官方
 *     rikka.shizuku / moe.shizuku 命名，从而避免与官方或其它魔改版冲突。
 *  2. 作为"捕获 Shizuku 请求"的入口：外部或本应用经此 provider 取得自定义 API binder，
 *     所有请求随后在 [LuoApiServiceImpl] 内统一按策略拦截/路由。
 *
 * crash-safe：任何异常均返回默认值，绝不抛出导致宿主进程崩溃。
 */
class ShizukuApiProvider : ContentProvider() {

    private val apiBinder: IBinder by lazy {
        // 自定义 API binder；其 descriptor 由 AIDL 生成的 DESCRIPTOR 决定，
        // 即 ShizukuApiConfig.BINDER_INTERFACE_DESCRIPTOR。
        ShizukuCompat.customApiBinder().asBinder()
    }

    override fun onCreate(): Boolean = try {
        // provider 创建时确保拦截层已按持久化策略初始化。
        context?.let { ShizukuCompat.init(it) }
        true
    } catch (_: Throwable) {
        true
    }

    override fun bind(): IBinder? = try {
        apiBinder
    } catch (_: Throwable) {
        null
    }

    /**
     * 提供一个可发现的握手查询：调用方通过 query 获取自定义 API 的版本信息，
     * 便于探测"这是落·卓理的自定义 Shizuku API"。
     */
    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?
    ): Cursor? = try {
        android.database.MatrixCursor(arrayOf("api_package", "api_version", "descriptor")).apply {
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
