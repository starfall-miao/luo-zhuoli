import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// 持久化应用设置：主题模式、默认权限通道、偏好开关。
class SettingsService {
  SettingsService(this._prefs);

  final SharedPreferences _prefs;

  static const _kThemeMode = 'theme_mode';
  static const _kPreferredMode = 'preferred_mode';
  static const _kShowWarning = 'show_root_warning';
  static const _kDynamicColor = 'dynamic_color';
  static const _kSkinId = 'theme_skin';
  static const _kCustomSeed = 'custom_seed';
  static const _kTextScale = 'text_scale';

  ThemeMode get themeMode {
    final v = _prefs.getString(_kThemeMode);
    switch (v) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(_kThemeMode, mode.name);

  PrivilegeMode get preferredMode {
    final v = _prefs.getString(_kPreferredMode);
    switch (v) {
      case 'shell':
        return PrivilegeMode.shell;
      case 'shizuku':
        return PrivilegeMode.shizuku;
      default:
        return PrivilegeMode.root;
    }
  }

  Future<void> setPreferredMode(PrivilegeMode mode) =>
      _prefs.setString(_kPreferredMode, mode.name);

  bool get showRootWarning => _prefs.getBool(_kShowWarning) ?? true;

  Future<void> setShowRootWarning(bool v) => _prefs.setBool(_kShowWarning, v);

  bool get dynamicColor => _prefs.getBool(_kDynamicColor) ?? false;

  Future<void> setDynamicColor(bool v) => _prefs.setBool(_kDynamicColor, v);

  /// 主题皮肤 ID（见 theme_skins.dart）。
  String get skinId => _prefs.getString(_kSkinId) ?? 'luo';

  Future<void> setSkinId(String id) => _prefs.setString(_kSkinId, id);

  /// 自定义主色（ARGB int，null = 跟随皮肤）。
  int? get customSeed => _prefs.getInt(_kCustomSeed);

  Future<void> setCustomSeed(int? value) async {
    if (value == null) {
      await _prefs.remove(_kCustomSeed);
    } else {
      await _prefs.setInt(_kCustomSeed, value);
    }
  }

  /// 全局字体缩放（0.85 ~ 1.2）。
  double get textScale => (_prefs.getDouble(_kTextScale) ?? 1.0).clamp(0.85, 1.2);

  Future<void> setTextScale(double value) => _prefs.setDouble(_kTextScale, value);
}
