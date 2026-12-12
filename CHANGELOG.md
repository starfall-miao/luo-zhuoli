# 更新日志

本文件记录「落·卓理」的版本变更。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)（`主.次.修订+构建号`）。

## [1.1.0+3] - 2026-12-06

本版本对齐主流玩机工具箱的功能版图，将「工具箱」从占位页重构为完整的分类工具集（11 大分类 / 43 个工具），
全部离线可用，需要权限的工具均走既有的 root / Shizuku / shell 权限引擎。

### 新增
- **工具箱架构重构**：分类浏览 + 全局搜索（按名称/描述/分类检索），四宫格紧凑入口
- **常用工具**：手电筒（CameraManager 闪光灯）、屏幕检测（7 纯色坏点/漏光测试）、振动测试（时长/强度可调）、网速测试（Cloudflare 下载测速）
- **测量校准**：直尺（按屏幕物理 DPI 刻度 + 校准系数持久化）、水平仪（气泡式俯仰/横滚）、指南针（16 向朝向 + 方位角）
- **编码转换**：Base64 / URL / Hex / Unicode / 摩斯密码 / ROT13 / HTML 实体 七种双向编解码，哈希计算（MD5/SHA-1/SHA-224/256/384/512），进制转换（BIN/OCT/DEC/HEX/32/36）
- **文本处理**：JSON 格式化与压缩校验、文本对比（LCS 行级 diff 高亮）、正则测试（分组/标志/匹配高亮）、字数统计（汉字/字节/行/段落）、文本批处理（大小写/排序/去重/替换等 9 种变换）
- **换算转换**：时间戳（秒/毫秒/微秒自动识别 + 反向选日期）、单位换算（7 类 50+ 单位）、人民币大写
- **生成随机**：密码生成器（熵值评估）、UUID v4、随机数（不重复模式）、掷骰子（点数自绘）、随机抽签（动画）
- **图像颜色**：二维码生成（容错率/颜色可调、可导出 PNG）、HSV 取色器、图片取色（量化主色提取）
- **网络工具**：Ping（实时输出/可终止）、端口扫描（常用端口表/自定义）、局域网扫描（网段设备发现）、IP 信息（接口枚举 + 公网 IP）
- **设备硬件**：传感器列表与实时数据曲线（EventChannel 流式）、电池信息（电量/电压/温度/健康/容量）
- **文件管理**：文件管理器（浏览/重命名/删除/复制/移动/新建目录，Android 11+ 所有文件访问授权引导）、APK 提取（导出已装应用安装包）
- **系统高级（原占位页落地）**：Magisk 模块管理（开关/移除）、hosts 编辑器、build.prop 查看/修改、SELinux 状态/切换、logcat 查看/过滤/清空、重启菜单（普通/恢复/引导/软重启/关机）、内存清理（drop_caches / am kill-all）
- **原生层**：新增 15 个 MethodChannel 方法 + `luo_zhuoli/sensors` EventChannel（加速度/磁力/陀螺仪/方向等 6 类传感器流式数据）
- **依赖**：crypto / qr_flutter / image / file_picker

### 变更
- 版本号 `1.0.1+2` → `1.1.0+3`
- AndroidManifest 新增 `MANAGE_EXTERNAL_STORAGE` 等存储权限（文件管理器所需）

## [1.0.1+2] - 2026-12-06

### 新增
- **应用图标**：由 `assets/icon/icon.png`（1024×1024 真 PNG）生成全套图标
  - 传统图标 5 个密度：48 / 72 / 96 / 144 / 192 px
  - 自适应图标（Android 8+）：前景 108–432 px，16% inset 防圆形遮罩裁边，白色背景
- **Shizuku 策略设置页**：可在 official / custom / auto 三种模式间切换，对应自定义 API + 拦截层

### 变更
- 版本号 `1.0.0+1` → `1.0.1+2`

### 修复
- 清理全部 info 级 lint（21 项 → 0）：
  - `withOpacity` → `withValues(alpha:)`（弃用 API，13 处）
  - `surfaceVariant` → `surfaceContainerHighest`（弃用 API）
  - `main.dart` 公开 API 不再暴露私有 State 类型
  - `models.dart` 悬空文档注释改为普通注释
  - `home_page.dart` 异步后 `BuildContext` 用法改为 `_toast` 辅助方法（先捕获 messenger 再判 mounted）

## [1.0.0+1] - 2026-12-06

### 新增
- 首个版本「落·卓理」
- **多权限通道统一引擎**：Root（su）/ Shizuku / Shell 三通道，可切换、自动降级
- **自定义魔改 Shizuku API**：唯一命名（`com.luozhuoli.api.*`）+ AIDL（`ILuoApiService`）
  + `ShizukuApiConfig` 集中可配置 + Provider 注册
- **兼容拦截层 `ShizukuCompat`**：official / custom / auto 三策略，捕获并路由 Shizuku 请求
- **权限支持**：root / Shizuku / shell / 设备管理员 / 无障碍 / 悬浮窗
- **Material 3 UI**：概览、应用管理、终端、设备信息、工具箱，全中文、深色模式、动态取色
- **工程化**：GitHub Actions CI（analyze / test / build APK）、GPL-3.0 LICENSE、README、widget 测试
