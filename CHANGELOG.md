# 更新日志

本文件记录「落·卓理」的版本变更。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)（`主.次.修订+构建号`）。

## [1.5.0+8] - 2027-01-02

### 界面与交互重构（针对反馈：工具难找 / 横屏图标过大 / 权限管理占首位）
- **工具优先的底部导航**：工具（默认首页）/ 应用 / 终端 / 设备 / 更多；权限与提权入口收拢进「更多」，不再占首屏
- **工具页重构**：分类胶囊改为自动换行（全部可见，无需横向滑动）；工具网格改为自适应列数（单元最大约 92px），横屏/平板不再出现巨大图标；图标统一 18px
- **全局工具搜索**：顶栏 🔍 打开「搜索全部工具」页，默认按分类列出全部工具 + 即时过滤
- 内容区最大宽度 860、Dock 最大宽度 520 并居中，横屏排版更稳
- 移除旧「概览」首页（大卡片+权限优先），收藏与最近使用保留在工具页
- 新增「更多」页：权限与提权（状态总览 / 权限管理 / Shizuku·Stellar 策略 / 设备管理员）、应用与系统工具入口、设置、关于

### 权限与兼容性
- **Stellar 兼容**：Shizuku 检测支持 Stellar（roro.stellar.manager）与官方 Shizuku 双包名（moe.shizuku.privileged.api / rikka.shizuku），状态显示管理器名称并可一键打开
- **Dhizuku 兼容**：接入 Dhizuku-API 2.5.3（Java 8 字节码，兼容 Java 17 构建），支持安装/连接/授权检测、发起授权请求、打开 Dhizuku
- 权限状态总览重写：Root / Shizuku·Stellar / Dhizuku / 设备管理员 / 无障碍 / 悬浮窗 / 所有文件访问 / 通知，逐项带操作

### 新增功能（补齐修复缺失项）
- **应用守护**：Doze 白名单 + 待机分组 active + 后台 AppOps，按应用开关（root/Shizuku）
- **开机动画制作**：选帧图片、设分辨率/fps/循环，生成 bootanimation.zip；可打包为 Magisk 模块刷入
- **WebDAV 云备份**：应用设置快照导出、上传、云端列表、恢复（Basic 认证）
- **定时备份**：6/12/24/72 小时间隔，应用启动时补执行到期备份，可同时上传 WebDAV
- **无障碍与悬浮窗管理**：启停本应用无障碍服务、打开无障碍设置；按应用设置 SYSTEM_ALERT_WINDOW（appops）
- **安卓 ID**：查看 / 随机生成 / 写入 Settings.Secure.ANDROID_ID（root）
- **音量键切歌**：无障碍服务拦截长按音量键 → 上一首/下一首（开关持久化）
- 工具注册表扩展为 14 分类 / 69 工具（新增「备份与同步」分类）

### 原生层
- MainActivity：新增 `shizukuManager`、`dhizukuStatus`、`dhizukuRequestPermission`、`openApp`
- ShizukuHelper：多包名检测 + `managerLabel`（Shizuku / Stellar）
- LuoAccessibilityService：`FLAG_REQUEST_FILTER_KEY_EVENTS` + `onKeyEvent` 音量键长按切歌
- Manifest：INTERNET 权限、usesCleartextTraffic（局域网 WebDAV）、Dhizuku / Stellar 包查询
- 依赖：`io.github.iamr0s:Dhizuku-API:2.5.3`、`archive: ^4.0.0`

### 版本号
- `1.4.1+7` → `1.5.0+8`

## [1.4.1+7] - 2027-01-02

### 变更
- **按 ABI 拆分构建**：CI 构建与 Release 均改用 `flutter build apk --release --split-per-abi`，产出并按 ABI 发布多个 APK：
  - `luo-zhuoli-v1.4.1+7-arm64-v8a.apk`（现代 ARM64 设备，推荐）
  - `luo-zhuoli-v1.4.1+7-armeabi-v7a.apk`（旧 32 位 ARM 设备）
  - `luo-zhuoli-v1.4.1+7-x86_64.apk`（模拟器 / x86 设备）
- Release 额外附带 `SHA256SUMS.txt` 校验文件
- 单包体积显著小于通用包（只包含对应 ABI 的原生库）

### 版本号
- `1.4.0+6` → `1.4.1+7`

## [1.4.0+6] - 2027-01-02

参照 FlClash（chen08209/FlClash）的 UI 设计语言全面重做界面，并补齐体验优化与新功能。

### 变更
- **全新主题系统**（`app_theme.dart`）：
  - 分层 Surface（page / card / raised）+ 超椭圆圆角（`RoundedSuperellipseBorder`）
  - 统一语义色（成功 / 警告 / 危险）与更精细的排版（大标题加粗、字距收紧）
  - 胶囊按钮、圆角输入框、分段控件、对话框与底部弹层统一样式
- **悬浮胶囊底部导航**（`AppDock`）：FlClash 风格的浮起导航停靠栏，取代系统 NavigationBar
- **主外壳**：页面改为懒加载 + IndexedStack 保留状态（切换 Tab 不再丢失输入/滚动位置）；抽屉全新样式
- **首页仪表盘**：
  - 主状态卡（当前通道 + 大圆形刷新按钮 + 权限可用数徽标 + 5 项权限可用指示）
  - 系统脉搏卡：实时读取内存占用与系统负载（3 秒轮询，迷你折线图 sparkline）
  - 权限状态卡、快捷操作、常用工具（收纳盒）、设备概览卡片
- **应用管理页**：应用图标显示（新增原生 getAppIcon）、用户/系统/全部/运行中筛选、搜索、圆润应用卡片、底部操作面板（应用信息 / 复制包名 / 强制停止 / 清除数据 / 停用启用 / 卸载）
- **终端页**：命令历史（上/下箭头回溯 50 条）、复制全部输出、新样式终端视图、胶囊通道切换
- **设备信息页**：设备主卡 + 电量/内存/存储/屏幕磁贴 + 分组详情卡片（系统/硬件/内核/电池/内存存储/其他）
- **工具箱页**：胶囊分类导航、卡片网格、收纳盒 + 新增「最近使用」记录（最多 8 个）
- **设置页**：新增「自定义主色」（12 色可选、可恢复皮肤色）与「字体缩放」（85%–120%，全局生效并持久化）
- **Shizuku 策略页**：新样式，并修复抽屉入口缺少 Scaffold 的问题
- 权限状态卡片、终端视图等组件统一新外观

### 新增
- 原生方法 `getAppIcon`（返回 96px PNG 图标字节，带内存缓存）
- 全局外观状态 `gCustomSeed` / `gTextScale`，持久化到 SharedPreferences
- **多用户管理**工具：查看系统用户列表、新建 / 切换 / 删除用户（`pm list users` / `am switch-user` / `pm create-user` / `pm remove-user`），可作应用分身的替代方案
- 测试：新增切 Tab 冒烟测试，并在结束时销毁组件树以正确释放计时器

### 版本号
- `1.3.0+5` → `1.4.0+6`

## [1.3.0+5] - 2026-12-27

本版本补齐权限管理与系统状态总览类模块：应用权限管理、权限状态总览、电池优化白名单、Magisk 模块批量管理。
工具箱扩展为 13 大分类 / 61 个工具。

### 新增
- **权限管理**（应用管理分类）：选择一个应用 → 查看其所有已请求权限的授予状态（已授予/未授予筛选），逐项「授予 / 撤销」（pm grant / pm revoke，需 root 或 Shizuku）
- **权限状态总览**（系统高级分类）：集中查看 Root / Shizuku（安装、binder、授权）/ 设备管理员 / 无障碍 / 悬浮窗 / 所有文件访问 / 通知状态；每条带快捷操作（申请 root、请求 Shizuku 授权、激活/移除设备管理员、跳转系统设置），从系统设置返回自动刷新
- **电池优化白名单**（设备硬件分类）：读取 `dumpsys deviceidle whitelist`（需 root/Shizuku），支持移出白名单、搜索应用并加入白名单（`cmd deviceidle whitelist +/-pkg`）
- **Magisk 模块批量管理**（系统高级分类）：多选模块，全选/清除选择，批量启用 / 禁用 / 移除（删除 /data/adb/modules/<id>）
- **原生层**：新增 `getAppPermissionStates`、`areNotificationsEnabled`、`getBatteryWhitelist`、`setBatteryWhitelist` 4 个方法

### 变更
- 版本号 `1.2.0+4` → `1.3.0+5`

## [1.2.0+4] - 2026-12-27

本版本继续对齐玩机工具箱的核心模块：应用管理增强、模块刷入与扫描、环境检测、情景模式、
屏幕滤镜、虚拟内存、主题皮肤与「收纳盒」。工具箱扩展为 13 大分类 / 57 个工具。

### 新增
- **应用管理增强**（新分类）：
  - 冻结与停用：pm disable-user 冻结/解冻应用，已冻结列表与全量列表切换
  - 隐藏应用：pm hide/unhide，读取 dumpsys 隐藏状态并一键切换
  - 组件查看：Activity / Service / BroadcastReceiver / ContentProvider 清单
  - 缓存清理：pm clear --cache-only 仅清缓存不动数据
  - 应用备份与恢复：root tar 备份 /data/data/<包名> 到 Download/luo_backups，支持选择备份恢复并修复属主与 SELinux 上下文
- **Magisk 模块刷入与风险扫描**：选择模块 zip → 解析 module.prop 与脚本 → 危险命令规则扫描（rm -rf 系统目录、dd、mkfs、fastboot、重挂载、下载执行、base64 等）→ 调用 magisk/ksud `--install-module` 刷入
- **环境检测**：root/su 路径、Magisk 与模块数、Xposed/LSPosed（包名 + XposedBridge 类）、模拟器特征、ADB 调试、开发者选项、SELinux、设备指纹综合评分
- **情景模式**：标准/省电/游戏/睡眠 4 个预置 + 自定义情景（本地 JSON 持久化），一键以 root 依次执行指令
- **屏幕滤镜**：原生前台服务 + TYPE_APPLICATION_OVERLAY 悬浮层（不拦截触摸），预设颜色/透明度可调，需悬浮窗权限，通知栏可查看
- **虚拟内存**：查看 /proc/swaps、Swap 使用、zram 大小与 swappiness，滑块调整 swappiness（root）
- **主题皮肤**：8 套种子色皮肤（落·紫/晴空蓝/薄荷绿/落日橙/樱粉/石墨/青瓷/柠檬），选后立即生效并持久化
- **设置页**：主题模式（跟随系统/浅/深）、主题皮肤、权限通道（Root/Shizuku/Shell）、关于与版本号
- **收纳盒**：工具箱长按工具收藏，独立「收纳盒」分类，收藏持久化
- **设备管理员页**：激活/移除设备管理员、立即锁屏、清除数据（二次确认）
- **侧栏与顶栏入口落地**：原占位页（文件管理器、系统优化、Magisk、logcat）全部替换为真实页面，顶栏日志/设置直达
- **原生层**：新增 `setAppHidden`、`getAppComponents`、`clearAppCache`、`getEnvCheck`、`flashMagiskModule`、`startScreenFilter`、`stopScreenFilter`、`isScreenFilterActive` 8 个方法 + `ScreenFilterService` 前台服务

### 变更
- 版本号 `1.1.0+3` → `1.2.0+4`
- `AppTheme.light/dark` 改为按种子色生成（`seed` 参数），`main.dart` 监听全局主题/皮肤状态重建
- 全局外观状态：`gThemeMode` / `gSkinId`（ValueNotifier，由设置页写入）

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
