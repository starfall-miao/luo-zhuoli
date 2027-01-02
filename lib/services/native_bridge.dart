import 'package:flutter/services.dart';

/// 与 Android 原生层（MainActivity / ShizukuHelper / DeviceAdmin）通信的桥。
///
/// 方法名与参数结构与 Kotlin 端 `luo_zhuoli/native` channel 契约完全一致。
class NativeBridge {
  static const MethodChannel _ch = MethodChannel('luo_zhuoli/native');

  static Future<T?> _invoke<T>(String method, [Map<String, Object?> args = const {}]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on PlatformException {
      rethrow;
    } on MissingPluginException {
      rethrow;
    }
  }

  // ---- Root ----
  Future<bool> isRootAvailable() async {
    try {
      return await _invoke<bool>('isRootAvailable') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> grantRoot() async {
    try {
      return await _invoke<bool>('grantRoot') ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- Shizuku ----
  Future<bool> shizukuInstalled() async {
    try {
      return await _invoke<bool>('shizukuInstalled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shizukuBinderAlive() async {
    try {
      return await _invoke<bool>('shizukuBinderAlive') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shizukuCheckPermission() async {
    try {
      return await _invoke<bool>('shizukuCheckPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shizukuRequestPermission() async {
    try {
      return await _invoke<bool>('shizukuRequestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- Shizuku 策略（自定义 API / 兼容拦截层）----
  /// 获取当前策略："official" | "custom" | "auto"。
  Future<String> shizukuGetStrategy() async {
    try {
      return await _invoke<String>('shizukuGetStrategy') ?? 'auto';
    } catch (_) {
      return 'auto';
    }
  }

  /// 设置策略："official"（优先官方 Shizuku）| "custom"（仅自定义 API）| "auto"（自动桥接）。
  Future<bool> shizukuSetStrategy(String strategy) async {
    try {
      return await _invoke<bool>('shizukuSetStrategy', {'strategy': strategy}) ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- Overlay / Accessibility ----
  Future<bool> checkOverlayPermission() async {
    try {
      return await _invoke<bool>('checkOverlayPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestOverlayPermission() async {
    try {
      await _invoke<void>('requestOverlayPermission');
    } catch (_) {}
  }

  Future<bool> isAccessibilityEnabled() async {
    try {
      return await _invoke<bool>('isAccessibilityEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await _invoke<void>('openAccessibilitySettings');
    } catch (_) {}
  }

  // ---- Device Admin ----
  Future<bool> isAdminActive() async {
    try {
      return await _invoke<bool>('isAdminActive') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestDeviceAdmin() async {
    try {
      return await _invoke<bool>('requestDeviceAdmin') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> removeDeviceAdmin() async {
    try {
      return await _invoke<bool>('removeDeviceAdmin') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> lockScreen() async {
    try {
      return await _invoke<bool>('lockScreen') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> wipeDevice() async {
    try {
      return await _invoke<bool>('wipeDevice') ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- Shell ----
  Future<Map<String, String>> runShell(String command, {bool useRoot = false, bool useShizuku = false}) async {
    try {
      final res = await _invoke<Map<Object?, Object?>>('runShell', {
        'command': command,
        'useRoot': useRoot,
        'useShizuku': useShizuku,
      });
      return {
        'stdout': (res?['stdout'] ?? '') as String,
        'stderr': (res?['stderr'] ?? '') as String,
        'exitCode': '${res?['exitCode'] ?? '-1'}',
      };
    } catch (e) {
      return {'stdout': '', 'stderr': e.toString(), 'exitCode': '-1'};
    }
  }

  // ---- Device info ----
  Future<Map<String, String>> getDeviceInfo() async {
    try {
      final res = await _invoke<Map<Object?, Object?>>('getDeviceInfo');
      return res?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? {};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // ---- Apps ----
  Future<List<Map<Object?, Object?>>> getInstalledApps() async {
    try {
      final res = await _invoke<List<Object?>>('getInstalledApps');
      return res?.whereType<Map<Object?, Object?>>().toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  Future<bool> forceStopApp(String pkg) async {
    try {
      return await _invoke<bool>('forceStopApp', {'packageName': pkg}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> clearAppData(String pkg) async {
    try {
      return await _invoke<bool>('clearAppData', {'packageName': pkg}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> uninstallApp(String pkg) async {
    try {
      return await _invoke<bool>('uninstallApp', {'packageName': pkg}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> installApk(String path) async {
    try {
      return await _invoke<bool>('installApk', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> enableDisableApp(String pkg, bool enable) async {
    try {
      return await _invoke<bool>('enableDisableApp', {'packageName': pkg, 'enable': enable}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<String>> getAppPermissions(String pkg) async {
    try {
      final res = await _invoke<List<Object?>>('getAppPermissions', {'packageName': pkg});
      return res?.map((e) => e.toString()).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  Future<bool> grantPermission(String pkg, String perm) async {
    try {
      return await _invoke<bool>('grantPermission', {'packageName': pkg, 'permission': perm}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> revokePermission(String pkg, String perm) async {
    try {
      return await _invoke<bool>('revokePermission', {'packageName': pkg, 'permission': perm}) ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- Props / Files ----
  Future<String> getProp(String key) async {
    try {
      return await _invoke<String>('getProp', {'key': key}) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<bool> setProp(String key, String value) async {
    try {
      return await _invoke<bool>('setProp', {'key': key, 'value': value}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String> readFile(String path) async {
    try {
      return await _invoke<String>('readFile', {'path': path}) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<bool> writeFile(String path, String content) async {
    try {
      return await _invoke<bool>('writeFile', {'path': path, 'content': content}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<Object?, Object?>>> listFiles(String path) async {
    try {
      final res = await _invoke<List<Object?>>('listFiles', {'path': path});
      return res?.whereType<Map<Object?, Object?>>().toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  // ---- Magisk ----
  Future<List<Map<Object?, Object?>>> listMagiskModules() async {
    try {
      final res = await _invoke<List<Object?>>('listMagiskModules');
      return res?.whereType<Map<Object?, Object?>>().toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  Future<bool> setMagiskModuleEnabled(String id, bool enabled) async {
    try {
      return await _invoke<bool>('setMagiskModuleEnabled', {'id': id, 'enabled': enabled}) ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- 工具箱：传感器 / 电池 / 手电筒 / 振动 / 屏幕 ----

  /// 传感器实时数据流。[key] 见原生层支持的传感器标识。
  static const EventChannel _sensorChannel = EventChannel('luo_zhuoli/sensors');

  Stream<List<double>> sensorStream(String key) {
    return _sensorChannel
        .receiveBroadcastStream(key)
        .map((e) => (e as List<Object?>).map((v) => (v as num).toDouble()).toList());
  }

  Future<List<Map<String, Object?>>> getSensorList() async {
    try {
      final res = await _invoke<List<Object?>>('getSensorList');
      return res?.whereType<Map<Object?, Object?>>().map((e) => Map<String, Object?>.from(e)).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, Object?>> getBatteryInfo() async {
    try {
      final res = await _invoke<Map<Object?, Object?>>('getBatteryInfo');
      return res?.map((k, v) => MapEntry(k.toString(), v)) ?? {};
    } catch (_) {
      return {};
    }
  }

  Future<bool> setFlashlight(bool on) async {
    try {
      return await _invoke<bool>('setFlashlight', {'on': on}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> vibrate(int ms, {int amplitude = -1}) async {
    try {
      return await _invoke<bool>('vibrate', {'ms': ms, 'amplitude': amplitude}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, Object?>> getScreenInfo() async {
    try {
      final res = await _invoke<Map<Object?, Object?>>('getScreenInfo');
      return res?.map((k, v) => MapEntry(k.toString(), v)) ?? {};
    } catch (_) {
      return {};
    }
  }

  // ---- 工具箱：存储授权 / 文件操作 / APK 提取 ----

  Future<bool> isAllFilesAccess() async {
    try {
      return await _invoke<bool>('isAllFilesAccess') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestAllFilesAccess() async {
    try {
      await _invoke<void>('requestAllFilesAccess');
    } catch (_) {}
  }

  Future<String> getDefaultStorageRoot() async {
    try {
      return await _invoke<String>('getDefaultStorageRoot') ?? '/storage/emulated/0';
    } catch (_) {
      return '/storage/emulated/0';
    }
  }

  Future<bool> mkdirAt(String path) async {
    try {
      return await _invoke<bool>('mkdirAt', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> renamePath(String path, String newPath) async {
    try {
      return await _invoke<bool>('renamePath', {'path': path, 'newPath': newPath}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deletePath(String path) async {
    try {
      return await _invoke<bool>('deletePath', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> copyPath(String src, String dst) async {
    try {
      return await _invoke<bool>('copyPath', {'src': src, 'dst': dst}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> movePath(String src, String dst) async {
    try {
      return await _invoke<bool>('movePath', {'src': src, 'dst': dst}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 提取应用 APK 到应用外部目录，返回目标文件路径。
  Future<String> extractApk(String pkg) async {
    try {
      return await _invoke<String>('extractApk', {'packageName': pkg}) ?? '';
    } catch (_) {
      return '';
    }
  }

  // ---- v1.2.0：应用管理增强 / 环境检测 / 模块刷入 / 屏幕滤镜 ----

  /// 隐藏或取消隐藏应用（`pm hide` / `pm unhide`，需要 root 或 Shizuku）。
  Future<bool> setAppHidden(String pkg, bool hide) async {
    try {
      return await _invoke<bool>('setAppHidden', {'packageName': pkg, 'hide': hide}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 读取应用的四大组件清单（Activity / Service / Receiver / Provider）。
  Future<Map<String, List<String>>> getAppComponents(String pkg) async {
    try {
      final res = await _invoke<Map<Object?, Object?>>('getAppComponents', {'packageName': pkg});
      List<String> read(Object? v) =>
          v is List ? v.map((e) => e.toString()).toList() : <String>[];
      return {
        'activities': read(res?['activities']),
        'services': read(res?['services']),
        'receivers': read(res?['receivers']),
        'providers': read(res?['providers']),
      };
    } catch (_) {
      return const {'activities': <String>[], 'services': <String>[], 'receivers': <String>[], 'providers': <String>[]};
    }
  }

  /// 仅清理应用缓存（`pm clear --cache-only`），不触及数据。
  Future<bool> clearAppCache(String pkg) async {
    try {
      return await _invoke<bool>('clearAppCache', {'packageName': pkg}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 一次性环境体检：root / Magisk / Xposed / 模拟器 / ADB / SELinux 等。
  Future<Map<String, Object?>> getEnvCheck() async {
    try {
      final res = await _invoke<Map<Object?, Object?>>('getEnvCheck');
      return {
        if (res != null)
          for (final e in res.entries) e.key.toString(): e.value,
      };
    } catch (_) {
      return {};
    }
  }

  /// 通过 Magisk/KernelSU 命令行刷入模块 zip。
  Future<bool> flashMagiskModule(String path) async {
    try {
      return await _invoke<bool>('flashMagiskModule', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 开启屏幕滤镜叠加层（需要悬浮窗权限）。
  Future<bool> startScreenFilter(int color, double alpha) async {
    try {
      return await _invoke<bool>('startScreenFilter', {'color': color, 'alpha': alpha}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> stopScreenFilter() async {
    try {
      return await _invoke<bool>('stopScreenFilter') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isScreenFilterActive() async {
    try {
      return await _invoke<bool>('isScreenFilterActive') ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- v1.3.0：权限状态 / 通知权限 / 电池优化白名单 ----

  /// 应用每个已请求权限的授予状态：[{permission, granted}]。
  Future<List<Map<String, Object?>>> getAppPermissionStates(String pkg) async {
    try {
      final res = await _invoke<List<Object?>>('getAppPermissionStates', {'packageName': pkg});
      return res
              ?.whereType<Map<Object?, Object?>>()
              .map((m) => {
                    'permission': '${m['permission'] ?? ''}',
                    'granted': m['granted'] == true,
                  })
              .toList() ??
          [];
    } catch (_) {
      return [];
    }
  }

  /// 应用通知权限是否开启。
  Future<bool> areNotificationsEnabled() async {
    try {
      return await _invoke<bool>('areNotificationsEnabled') ?? true;
    } catch (_) {
      return true;
    }
  }

  /// 电池优化白名单（Doze allowlist）中的包名列表。
  Future<List<String>> getBatteryWhitelist() async {
    try {
      final res = await _invoke<List<Object?>>('getBatteryWhitelist');
      return res?.map((e) => e.toString()).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  /// 加入 / 移出电池优化白名单。
  Future<bool> setBatteryWhitelist(String pkg, bool allow) async {
    try {
      return await _invoke<bool>('setBatteryWhitelist', {'packageName': pkg, 'allow': allow}) ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- v1.4.0：应用图标 ----

  static final Map<String, Uint8List> _iconCache = {};

  /// 读取应用图标（PNG 字节，带内存缓存）；失败返回 null。
  Future<Uint8List?> getAppIcon(String pkg) async {
    final cached = _iconCache[pkg];
    if (cached != null) return cached;
    try {
      final res = await _invoke<Uint8List>('getAppIcon', {'packageName': pkg});
      if (res != null && res.isNotEmpty) {
        _iconCache[pkg] = res;
        return res;
      }
    } catch (_) {
      // 忽略图标读取失败
    }
    return null;
  }


  // ---- v1.5.0：Stellar / Dhizuku 兼容 ----

  /// 检测到的 Shizuku 兼容管理器名称："Shizuku" / "Stellar" / 空字符串。
  Future<String> shizukuManager() async {
    try {
      return await _invoke<String>('shizukuManager') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Dhizuku（设备所有者权限分享）状态。
  Future<Map<String, Object?>> dhizukuStatus() async {
    try {
      final res = await _invoke<Map<Object?, Object?>>('dhizukuStatus');
      return {
        if (res != null)
          for (final e in res.entries) e.key.toString(): e.value,
      };
    } catch (_) {
      return {};
    }
  }

  /// 请求 Dhizuku 授权（弹窗确认，最长等待 60s）。
  Future<bool> dhizukuRequestPermission() async {
    try {
      return await _invoke<bool>('dhizukuRequestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 通过包名启动其它应用。
  Future<bool> openApp(String pkg) async {
    try {
      return await _invoke<bool>('openApp', {'packageName': pkg}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
