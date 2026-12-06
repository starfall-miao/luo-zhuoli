package com.luozhuoli.luo_zhuoli

/**
 * 自定义 Shizuku 兼容 API 的集中配置。
 *
 * 用户诉求：注册的 API 不与官方/其它魔改版重复，且可自定义。
 * 因此这里把所有"对外唯一标识"集中成一处常量，改名只改这里即可，
 * 避免散落在 provider / AIDL / permission 各处导致撞名。
 *
 * 如需彻底避开其它魔改版，只需修改以下字符串（保持全局唯一）。
 */
object ShizukuApiConfig {

    /** 自定义 API 包名标识（不要与官方 rikka.shizuku / moe.shizuku 相同）。 */
    const val API_PACKAGE_NAME = "com.luozhuoli.api"

    /** 自定义 Provider authority。默认跟随本应用 applicationId，天然唯一。 */
    const val PROVIDER_AUTHORITY_SUFFIX = ".api.provider"

    /** 自定义 AIDL 接口描述符（不要用官方 moe.shizuku.server.IShizukuService）。 */
    const val BINDER_INTERFACE_DESCRIPTOR = "com.luozhuoli.api.ILuoApiService"

    /** 自定义权限名。 */
    const val PERMISSION = "com.luozhuoli.api.permission.API"

    /** 自定义 API 版本。 */
    const val API_VERSION = 1

    /** provider 的执行入口 method 名（自带本应用命名空间，不与官方撞车）。 */
    const val METHOD_EXEC = "com.luozhuoli.api.EXEC"

    /** call() 入参命令 key。 */
    const val EXTRA_COMMAND = "com.luozhuoli.api.extra.COMMAND"

    /** call() 返回 stdout key。 */
    const val EXTRA_STDOUT = "com.luozhuoli.api.extra.STDOUT"

    /** call() 返回 stderr key。 */
    const val EXTRA_STDERR = "com.luozhuoli.api.extra.STDERR"

    /** call() 返回 exitCode key。 */
    const val EXTRA_EXIT_CODE = "com.luozhuoli.api.extra.EXIT_CODE"

    /** 由 applicationId 拼出最终 authority。 */
    @JvmStatic
    fun providerAuthority(applicationId: String): String = applicationId + PROVIDER_AUTHORITY_SUFFIX
}

/** Shizuku 使用策略：官方 / 自定义 / 自动桥接。 */
enum class ShizukuStrategy {
    /** 仅使用官方 Shizuku app。 */
    OFFICIAL,

    /** 仅使用本应用自定义 API。 */
    CUSTOM,

    /** 官方存在则桥接官方，否则走自定义（默认）。 */
    AUTO;

    companion object {
        fun from(raw: String?): ShizukuStrategy = when (raw?.lowercase()) {
            "official" -> OFFICIAL
            "custom" -> CUSTOM
            else -> AUTO
        }
    }
}
