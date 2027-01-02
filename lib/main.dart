import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'service_locator.dart';
import 'services/backup_service.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_skins.dart';
import 'ui/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrapSettings();
  // 定时备份：到期则在启动时补执行（不阻塞 UI）
  BackupService.maybeRunScheduledBackup();
  runApp(const LuoZhuoliApp());
}

/// 读取本地设置到全局外观状态 / 权限通道。
/// 测试环境无法访问 SharedPreferences 时会静默回退到默认值。
Future<void> bootstrapSettings() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final s = SettingsService(prefs);
    gThemeMode.value = s.themeMode;
    gSkinId.value = s.skinId;
    gCustomSeed.value = s.customSeed;
    gTextScale.value = s.textScale;
    privilegeEngine.preferredMode = s.preferredMode;
  } catch (_) {
    // 无法读取设置时使用默认值
  }
}

class LuoZhuoliApp extends StatelessWidget {
  const LuoZhuoliApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([gThemeMode, gSkinId, gCustomSeed, gTextScale]),
      builder: (context, _) {
        final custom = gCustomSeed.value;
        final seed = custom != null ? Color(custom) : skinById(gSkinId.value).seed;
        return MaterialApp(
          title: '落·卓理',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(seed: seed),
          darkTheme: AppTheme.dark(seed: seed),
          themeMode: gThemeMode.value,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(gTextScale.value),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
          home: const AppShell(),
        );
      },
    );
  }
}
