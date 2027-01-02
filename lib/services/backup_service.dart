import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../service_locator.dart';

/// 应用设置快照的导出 / 恢复 / WebDAV / 定时备份辅助。
class BackupService {
  BackupService._();

  static const _kWebdavUrl = 'webdav_url';
  static const _kWebdavUser = 'webdav_user';
  static const _kWebdavPass = 'webdav_pass';
  static const _kSchedEnabled = 'sched_backup_enabled';
  static const _kSchedHours = 'sched_backup_hours';
  static const _kSchedLast = 'sched_backup_last';
  static const _kSchedCloud = 'sched_backup_cloud';

  static const _excludedKeys = <String>{
    _kWebdavUrl,
    _kWebdavUser,
    _kWebdavPass,
    _kSchedEnabled,
    _kSchedHours,
    _kSchedLast,
    _kSchedCloud,
  };

  /// 导出全部设置项为 JSON。
  static Future<String> exportJson() async {
    final prefs = await SharedPreferences.getInstance();
    final out = <String, Object?>{};
    for (final key in prefs.getKeys()) {
      if (_excludedKeys.contains(key)) continue;
      final v = prefs.get(key);
      if (v is List) {
        out[key] = v.map((e) => e.toString()).toList();
      } else if (v is bool || v is int || v is double || v is String) {
        out[key] = v;
      }
    }
    return const JsonEncoder.withIndent('  ').convert({
      'app': '落·卓理',
      'schema': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': out,
    });
  }

  /// 从 JSON 快照恢复设置，返回恢复的条目数。
  static Future<int> importJson(String raw) async {
    final obj = jsonDecode(raw);
    if (obj is! Map) return 0;
    final settings = obj['settings'];
    if (settings is! Map) return 0;
    final prefs = await SharedPreferences.getInstance();
    var count = 0;
    for (final e in settings.entries) {
      final k = e.key.toString();
      final v = e.value;
      try {
        if (v is bool) {
          await prefs.setBool(k, v);
          count++;
        } else if (v is int) {
          await prefs.setInt(k, v);
          count++;
        } else if (v is double) {
          await prefs.setDouble(k, v);
          count++;
        } else if (v is String) {
          await prefs.setString(k, v);
          count++;
        } else if (v is List) {
          await prefs.setStringList(k, v.map((x) => x.toString()).toList());
          count++;
        }
      } catch (_) {
        // 单条失败不影响其余
      }
    }
    return count;
  }

  /// 本地备份目录：应用外部专属目录（无需额外存储权限）。
  static Future<Directory> backupDir() async {
    var root = '/storage/emulated/0';
    try {
      final r = await nativeBridge.getDefaultStorageRoot();
      if (r.isNotEmpty) root = r;
    } catch (_) {}
    final dir = Directory('$root/Android/data/com.luozhuoli.luo_zhuoli/files/backups');
    try {
      if (!dir.existsSync()) dir.createSync(recursive: true);
    } catch (_) {}
    return dir;
  }

  /// 写一份本地备份并返回文件。
  static Future<File> writeLocalBackup() async {
    final dir = await backupDir();
    final stamp = DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    final f = File('${dir.path}/luo_backup_$stamp.json');
    f.writeAsStringSync(await exportJson());
    return f;
  }

  static Future<List<File>> listLocalBackups() async {
    try {
      final dir = await backupDir();
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('luo_backup_') && f.path.endsWith('.json'))
          .toList();
      files.sort((a, b) => b.path.compareTo(a.path));
      return files;
    } catch (_) {
      return [];
    }
  }

  // ---------------- WebDAV ----------------

  static Future<Map<String, String>> webdavConfig() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'url': prefs.getString(_kWebdavUrl) ?? '',
      'user': prefs.getString(_kWebdavUser) ?? '',
      'pass': prefs.getString(_kWebdavPass) ?? '',
    };
  }

  static Future<void> saveWebdavConfig(String url, String user, String pass) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kWebdavUrl, url);
    await prefs.setString(_kWebdavUser, user);
    await prefs.setString(_kWebdavPass, pass);
  }

  static String _auth(String user, String pass) => 'Basic ${base64Encode(utf8.encode('$user:$pass'))}';

  static String _join(String baseUrl, String name) => baseUrl.endsWith('/') ? '$baseUrl$name' : '$baseUrl/$name';

  /// WebDAV PUT 上传文本文件。
  static Future<bool> davPut(String url, String user, String pass, String body) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.openUrl('PUT', Uri.parse(url));
      req.headers.set('Authorization', _auth(user, pass));
      req.headers.set('Content-Type', 'application/json; charset=utf-8');
      final bytes = utf8.encode(body);
      req.contentLength = bytes.length;
      req.add(bytes);
      final res = await req.close();
      final ok = res.statusCode >= 200 && res.statusCode < 300;
      await res.drain<void>();
      return ok;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }

  /// WebDAV PROPFIND 列出目录下的 .json 文件名。
  static Future<List<String>> davList(String baseUrl, String user, String pass) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final uri = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/');
      final req = await client.openUrl('PROPFIND', uri);
      req.headers.set('Authorization', _auth(user, pass));
      req.headers.set('Depth', '1');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 207 && res.statusCode != 200) return [];
      final hrefs = RegExp(r'<[^>]*href[^>]*>([^<]+)</[^>]*>', caseSensitive: false)
          .allMatches(body)
          .map((m) => m.group(1)!.trim())
          .toList();
      final out = <String>{};
      for (final h in hrefs) {
        var name = h.split('/').where((s) => s.isNotEmpty).last;
        try {
          name = Uri.decodeComponent(name);
        } catch (_) {}
        if (name.endsWith('.json')) out.add(name);
      }
      final list = out.toList()..sort((a, b) => b.compareTo(a));
      return list;
    } catch (_) {
      return [];
    } finally {
      client.close();
    }
  }

  static Future<String?> davGet(String url, String user, String pass) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('Authorization', _auth(user, pass));
      final res = await req.close();
      if (res.statusCode != 200) return null;
      return await res.transform(utf8.decoder).join();
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// 生成云端备份文件名并上传，返回最终 URL（失败返回 null）。
  static Future<String?> uploadBackupToWebdav() async {
    final cfg = await webdavConfig();
    final url = cfg['url'] ?? '';
    if (url.isEmpty) return null;
    final stamp = DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    final name = 'luo_backup_$stamp.json';
    final target = _join(url, name);
    final ok = await davPut(target, cfg['user'] ?? '', cfg['pass'] ?? '', await exportJson());
    return ok ? target : null;
  }

  // ---------------- 定时备份 ----------------

  static Future<bool> schedEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kSchedEnabled) ?? false;
  }

  static Future<int> schedHours() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kSchedHours) ?? 24;
  }

  static Future<int> schedLast() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kSchedLast) ?? 0;
  }

  static Future<bool> schedCloud() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kSchedCloud) ?? false;
  }

  static Future<void> setSchedEnabled(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSchedEnabled, v);
  }

  static Future<void> setSchedHours(int v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kSchedHours, v);
  }

  static Future<void> setSchedCloud(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSchedCloud, v);
  }

  static Future<void> markSchedRun() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kSchedLast, DateTime.now().millisecondsSinceEpoch);
  }

  /// 若已开启定时备份且到期，则执行一次本地（可选云端）备份。
  /// 因 Android 后台限制，通过 app 每次启动时检查补执行。
  static Future<bool> maybeRunScheduledBackup() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(_kSchedEnabled) ?? false)) return false;
      final hours = prefs.getInt(_kSchedHours) ?? 24;
      final last = prefs.getInt(_kSchedLast) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (last > 0 && now - last < hours * 3600 * 1000) return false;
      await writeLocalBackup();
      if (prefs.getBool(_kSchedCloud) ?? false) {
        await uploadBackupToWebdav();
      }
      await prefs.setInt(_kSchedLast, now);
      return true;
    } catch (_) {
      return false;
    }
  }
}
