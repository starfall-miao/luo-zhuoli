# 落·卓理 · LuoZhuoli

> 专业安卓高级权限管理器 —— Root / Shizuku / Shell / 设备管理员 / 无障碍 / 悬浮窗，一站式覆盖玩机路上的高级功能。

![Flutter](https://img.shields.io/badge/Flutter-3.47%2B-02569B?logo=flutter)
![Android](https://img.shields.io/badge/Android-7.0%2B%20(API%2024%2B)-3DDC84?logo=android)
![License](https://img.shields.io/badge/License-GPL--3.0-blue)

---

## ✨ 特性

- **多权限通道统一引擎**：Root（su）、Shizuku、普通 Shell 三通道，可随时切换，命令执行自动降级。
- **自定义魔改 Shizuku API**：不依赖官方固定 `rikka.shizuku` 包名/AIDL，使用唯一命名（`com.luozhuoli.api`）+ 兼容拦截层，支持「优先官方 / 优先自定义 / 仅自定义」策略切换，避免与其他魔改版冲突。
- **Material 3 设计**：动态取色、深色模式、圆角卡片、现代导航。
- **全中文界面**：为中文玩机用户打造。

## 🧩 功能清单

| 模块 | 功能 |
| --- | --- |
| 概览 | 权限状态一目了然，快捷操作（重启/软重启/锁屏/截图/Selinux/内存） |
| 应用管理 | 用户/系统应用筛选、搜索、强制停止、清除数据、启用停用、卸载 |
| 终端 | 三通道切换、命令历史、彩色输出、实时回显 |
| 设备信息 | 品牌/型号/系统/内核/电池/内存/存储/屏幕全量信息 |
| 工具箱 | 系统优化、文件管理器、build.prop 编辑、Magisk 模块、logcat、权限管理、SELinux、重启菜单 |
| 权限中心 | Root / Shizuku / 设备管理员 / 悬浮窗 / 无障碍 一键授权 |

## 🚀 快速开始

### 环境要求

- Flutter **3.47+**（Dart 3.13+）
- Android SDK（platform **android-35/36**，build-tools 36）
- JDK **17**
- 一台已 root 或装有 Shizuku 的安卓设备

### 构建运行

```bash
# 1. 确认 Flutter 在 PATH 中（按你的实际路径调整）
export PATH="$HOME/flutter_sdk/bin:$PATH"
flutter doctor

# 2. 拉取依赖
flutter pub get

# 3. 连接设备并运行
flutter run

# 4. 构建 release APK
flutter build apk --release
# 拆分 ABI（体积更小）
flutter build apk --release --split-per-abi
```

产物位于 `build/app/outputs/flutter-apk/`。

## 🎨 应用图标

图标已生成（`assets/icon/icon.png`，1024×1024 真 PNG）。如需更换：

1. 用你的新图标（建议 **1024×1024** PNG）覆盖 `assets/icon/icon.png`。
2. 重新生成各尺寸：

```bash
dart run flutter_launcher_icons
```

配置见 `pubspec.yaml` 的 `flutter_launcher_icons` 段：传统图标 5 个密度（48/72/96/144/192 px）+ 自适应图标（Android 8+，前景 16% inset 防圆形遮罩裁边，白色背景）。

## 🔧 魔改自定义 Shizuku API

本应用使用**自定义唯一命名**的 Shizuku 兼容层，集中配置于原生 `ShizukuApiConfig`：

| 配置项 | 默认值 | 说明 |
| --- | --- | --- |
| `API_PACKAGE_NAME` | `com.luozhuoli.api` | 自定义 API 包名 |
| `PROVIDER_AUTHORITY` | `com.luozhuoli.luo_zhuoli.api.provider` | 自定义 Provider Authority |
| `BINDLER_INTERFACE_DESCRIPTOR` | `com.luozhuoli.api.ILuoApiService` | 自定义 AIDL 描述符 |
| `PERMISSION` | `com.luozhuoli.api.permission.API` | 自定义权限名 |

如需避免与其他魔改版冲突，修改以上常量即可，无需改动其他代码。兼容拦截层支持三种策略：`official`（优先官方 Shizuku）/ `custom`（仅自定义）/ `auto`（自动桥接），可在应用内切换。

## 📁 项目结构

```
lib/
├── main.dart                  # 应用入口、主题与路由
├── service_locator.dart       # 全局服务定位（权限引擎、原生桥）
├── models/                    # 数据模型（应用、文件、模块、权限状态）
├── services/
│   ├── native_bridge.dart     # MethodChannel 原生桥接
│   ├── privilege_engine.dart  # 多权限通道统一执行引擎
│   └── settings_service.dart  # 持久化设置
├── theme/                     # Material 3 主题
└── ui/
    ├── app_shell.dart         # 主外壳（导航 + 抽屉）
    └── pages/                 # 各功能页面
android/
└── app/src/main/kotlin/com/luozhuoli/luo_zhuoli/
    ├── MainActivity.kt        # MethodChannel 入口
    ├── ShizukuHelper.kt       # 自定义 Shizuku API + 兼容拦截层
    ├── DeviceAdmin.kt         # 设备管理员
    └── LuoAccessibilityService.kt
```

## ⚠️ 免责声明

本应用涉及系统级权限操作（root、修改系统属性、设备管理员等）。**不当操作可能导致设备变砖、数据丢失或失去保修**。请充分了解每个操作的含义后再使用，风险自担。开发者不对任何因使用本应用造成的损失负责。

## 📄 许可证

[GPL-3.0](LICENSE)
