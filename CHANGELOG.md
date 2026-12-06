# 更新日志

本文件记录「落·卓理」的版本变更。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)（`主.次.修订+构建号`）。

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
