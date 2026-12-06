// 落·卓理 — 核心数据模型与通用类型定义。

/// 命令执行时使用的权限通道。
enum PrivilegeMode {
  /// 普通 shell（当前应用 UID）。
  shell,

  /// root（su）。
  root,

  /// Shizuku（ADB 级别权限）。
  shizuku,
}

/// 一条命令的执行结果。
class CommandResult {
  const CommandResult({
    required this.stdout,
    required this.stderr,
    required this.exitCode,
  });

  final String stdout;
  final String stderr;
  final int exitCode;

  bool get isSuccess => exitCode == 0;
  String get output => stdout;

  @override
  String toString() => 'CommandResult(exit=$exitCode, stdout=${stdout.length}b, stderr=${stderr.length}b)';
}

/// 三种高级权限的整体状态。
class PermissionStatus {
  const PermissionStatus({
    required this.rootAvailable,
    required this.rootGranted,
    required this.shizukuInstalled,
    required this.shizukuBinderAlive,
    required this.shizukuGranted,
    required this.adminActive,
    required this.overlayGranted,
    required this.accessibilityEnabled,
  });

  final bool rootAvailable;
  final bool rootGranted;
  final bool shizukuInstalled;
  final bool shizukuBinderAlive;
  final bool shizukuGranted;
  final bool adminActive;
  final bool overlayGranted;
  final bool accessibilityEnabled;

  factory PermissionStatus.empty() => const PermissionStatus(
        rootAvailable: false,
        rootGranted: false,
        shizukuInstalled: false,
        shizukuBinderAlive: false,
        shizukuGranted: false,
        adminActive: false,
        overlayGranted: false,
        accessibilityEnabled: false,
      );

  PermissionStatus copyWith({
    bool? rootAvailable,
    bool? rootGranted,
    bool? shizukuInstalled,
    bool? shizukuBinderAlive,
    bool? shizukuGranted,
    bool? adminActive,
    bool? overlayGranted,
    bool? accessibilityEnabled,
  }) {
    return PermissionStatus(
      rootAvailable: rootAvailable ?? this.rootAvailable,
      rootGranted: rootGranted ?? this.rootGranted,
      shizukuInstalled: shizukuInstalled ?? this.shizukuInstalled,
      shizukuBinderAlive: shizukuBinderAlive ?? this.shizukuBinderAlive,
      shizukuGranted: shizukuGranted ?? this.shizukuGranted,
      adminActive: adminActive ?? this.adminActive,
      overlayGranted: overlayGranted ?? this.overlayGranted,
      accessibilityEnabled: accessibilityEnabled ?? this.accessibilityEnabled,
    );
  }
}

/// 一个应用条目。
class AppEntry {
  const AppEntry({
    required this.packageName,
    required this.appName,
    required this.versionName,
    required this.versionCode,
    required this.isSystem,
    required this.isUser,
    required this.installTime,
    required this.updateTime,
    required this.apkPath,
    required this.isRunning,
    required this.targetSdk,
    required this.minSdk,
    required this.isDisabled,
  });

  final String packageName;
  final String appName;
  final String versionName;
  final int versionCode;
  final bool isSystem;
  final bool isUser;
  final int installTime;
  final int updateTime;
  final String apkPath;
  final bool isRunning;
  final int targetSdk;
  final int minSdk;
  final bool isDisabled;

  factory AppEntry.fromMap(Map<Object?, Object?> m) => AppEntry(
        packageName: (m['packageName'] ?? '') as String,
        appName: (m['appName'] ?? '') as String,
        versionName: (m['versionName'] ?? '') as String,
        versionCode: (m['versionCode'] ?? 0) as int,
        isSystem: (m['isSystem'] ?? false) as bool,
        isUser: (m['isUser'] ?? false) as bool,
        installTime: (m['installTime'] ?? 0) as int,
        updateTime: (m['updateTime'] ?? 0) as int,
        apkPath: (m['apkPath'] ?? '') as String,
        isRunning: (m['isRunning'] ?? false) as bool,
        targetSdk: (m['targetSdk'] ?? 0) as int,
        minSdk: (m['minSdk'] ?? 0) as int,
        isDisabled: (m['isDisabled'] ?? false) as bool,
      );
}

/// 一个文件系统条目。
class FileEntry {
  const FileEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.size,
    required this.lastModified,
    required this.permissions,
  });

  final String name;
  final String path;
  final bool isDirectory;
  final int size;
  final int lastModified;
  final String permissions;

  factory FileEntry.fromMap(Map<Object?, Object?> m) => FileEntry(
        name: (m['name'] ?? '') as String,
        path: (m['path'] ?? '') as String,
        isDirectory: (m['isDirectory'] ?? false) as bool,
        size: (m['size'] ?? 0) as int,
        lastModified: (m['lastModified'] ?? 0) as int,
        permissions: (m['permissions'] ?? '') as String,
      );
}

/// 一个 Magisk 模块条目。
class MagiskModule {
  const MagiskModule({
    required this.id,
    required this.name,
    required this.version,
    required this.author,
    required this.description,
    required this.enabled,
  });

  final String id;
  final String name;
  final String version;
  final String author;
  final String description;
  final bool enabled;

  factory MagiskModule.fromMap(Map<Object?, Object?> m) => MagiskModule(
        id: (m['id'] ?? '') as String,
        name: (m['name'] ?? '') as String,
        version: (m['version'] ?? '') as String,
        author: (m['author'] ?? '') as String,
        description: (m['description'] ?? '') as String,
        enabled: (m['enabled'] ?? false) as bool,
      );
}
