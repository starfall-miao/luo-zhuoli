import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/models.dart';
import 'service_locator.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';
import 'ui/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LuoZhuoliApp());
}

class LuoZhuoliApp extends StatefulWidget {
  const LuoZhuoliApp({super.key});

  static State<LuoZhuoliApp> of(BuildContext context) =>
      context.findAncestorStateOfType<State<LuoZhuoliApp>>()!;

  @override
  State<LuoZhuoliApp> createState() => _LuoZhuoliAppState();
}

class _LuoZhuoliAppState extends State<LuoZhuoliApp> {
  ThemeMode _themeMode = ThemeMode.system;
  SettingsService? _settings;

  ThemeMode get themeMode => _themeMode;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final s = SettingsService(prefs);
    if (!mounted) return;
    setState(() {
      _settings = s;
      _themeMode = s.themeMode;
      privilegeEngine.preferredMode = s.preferredMode;
    });
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await _settings?.setThemeMode(mode);
  }

  Future<void> setPreferredMode(PrivilegeMode mode) async {
    privilegeEngine.preferredMode = mode;
    await _settings?.setPreferredMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '落·卓理',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(null),
      darkTheme: AppTheme.dark(null),
      themeMode: _themeMode,
      home: const AppShell(),
    );
  }
}
