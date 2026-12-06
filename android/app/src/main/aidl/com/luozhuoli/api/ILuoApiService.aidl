// 落·卓理 自定义 Shizuku 兼容 API —— AIDL 接口定义
//
// 关键设计：本接口的描述符刻意不复用官方 moe.shizuku.server.IShizukuService，
// 以免与官方 Shizuku 或其它魔改版冲突。接口名、描述符、authority、permission
// 全部集中在 ShizukuApiConfig，可一处修改全局生效。
// 底层执行仍可桥接官方 Shizuku 服务（见 LuoApiServiceImpl + ShizukuCompat）。
//
// 仅使用 String/int/boolean 等基础类型，避免对官方 parcelable 的编译期依赖。

package com.luozhuoli.api;

interface ILuoApiService {

    /** 自定义 API 版本，用于握手（当前 1）。 */
    int getApiVersion();

    /** 当前服务运行 uid（root=0 / shell=2000）。 */
    int getUid();

    /** 服务是否具备 root 权限。 */
    boolean isRoot();

    /**
     * 执行 shell 命令。
     * @return 长度固定为 3 的数组：[0]=stdout, [1]=stderr, [2]=exitCode(字符串)
     */
    String[] exec(String command);
}
