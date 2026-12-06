import '../models/models.dart';
import 'native_bridge.dart';

/// 高级权限统一引擎：检测各类权限状态、并按选定通道执行命令。
class PrivilegeEngine {
  PrivilegeEngine(this._bridge);

  final NativeBridge _bridge;

  PermissionStatus _status = PermissionStatus.empty();
  PermissionStatus get status => _status;

  /// 当前默认使用的执行通道（用户可在设置里切换）。
  PrivilegeMode preferredMode = PrivilegeMode.root;

  /// 刷新全部权限状态。
  Future<PermissionStatus> refresh() async {
    final rootAvail = await _bridge.isRootAvailable();
    final shizukuInstalled = await _bridge.shizukuInstalled();
    final shizukuAlive = shizukuInstalled ? await _bridge.shizukuBinderAlive() : false;
    final shizukuGranted = shizukuAlive ? await _bridge.shizukuCheckPermission() : false;
    final admin = await _bridge.isAdminActive();
    final overlay = await _bridge.checkOverlayPermission();
    final a11y = await _bridge.isAccessibilityEnabled();

    _status = _status.copyWith(
      rootAvailable: rootAvail,
      rootGranted: rootAvail,
      shizukuInstalled: shizukuInstalled,
      shizukuBinderAlive: shizukuAlive,
      shizukuGranted: shizukuGranted,
      adminActive: admin,
      overlayGranted: overlay,
      accessibilityEnabled: a11y,
    );
    return _status;
  }

  /// 触发 root 授权。
  Future<bool> requestRoot() async {
    final ok = await _bridge.grantRoot();
    await refresh();
    return ok || _status.rootGranted;
  }

  /// 请求 Shizuku 授权。
  Future<bool> requestShizuku() async {
    final ok = await _bridge.shizukuRequestPermission();
    await refresh();
    return ok || _status.shizukuGranted;
  }

  /// 请求设备管理员。
  Future<bool> requestAdmin() async {
    final ok = await _bridge.requestDeviceAdmin();
    await refresh();
    return ok || _status.adminActive;
  }

  /// 请求悬浮窗权限。
  Future<void> requestOverlayPermission() => _bridge.requestOverlayPermission();

  /// 打开无障碍设置页。
  Future<void> openAccessibilitySettings() => _bridge.openAccessibilitySettings();

  bool get hasRoot => _status.rootAvailable;
  bool get hasShizuku => _status.shizukuGranted;
  bool get hasAdmin => _status.adminActive;

  /// 判断某个通道当前是否可用。
  bool isModeAvailable(PrivilegeMode mode) {
    switch (mode) {
      case PrivilegeMode.shell:
        return true;
      case PrivilegeMode.root:
        return hasRoot;
      case PrivilegeMode.shizuku:
        return hasShizuku;
    }
  }

  /// 按指定通道执行命令，通道不可用时自动降级。
  Future<CommandResult> exec(
    String command, {
    PrivilegeMode? mode,
    bool fallback = true,
  }) async {
    final m = mode ?? preferredMode;
    final res = await _runOn(m, command);
    if (!res.isSuccess && fallback && m != PrivilegeMode.shell) {
      // 降级到普通 shell，避免完全无输出。
      final fallbackRes = await _runOn(PrivilegeMode.shell, command);
      return fallbackRes;
    }
    return res;
  }

  Future<CommandResult> _runOn(PrivilegeMode mode, String command) async {
    final map = await _bridge.runShell(
      command,
      useRoot: mode == PrivilegeMode.root,
      useShizuku: mode == PrivilegeMode.shizuku,
    );
    return CommandResult(
      stdout: map['stdout'] ?? '',
      stderr: map['stderr'] ?? '',
      exitCode: int.tryParse(map['exitCode'] ?? '') ?? -1,
    );
  }

  /// 便捷：执行多条命令（依次）。
  Future<List<CommandResult>> execAll(List<String> commands, {PrivilegeMode? mode}) async {
    final results = <CommandResult>[];
    for (final c in commands) {
      results.add(await exec(c, mode: mode));
    }
    return results;
  }
}
