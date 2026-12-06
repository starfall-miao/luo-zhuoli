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
}
