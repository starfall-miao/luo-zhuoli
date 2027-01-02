import 'package:flutter/material.dart';

/// 落·卓理 Material 3 主题 —— 参照 FlClash 的设计语言重做：
/// 分层 Surface、圆润超椭圆卡片、通透的悬浮控件与醒目的主操作按钮。

/// 语义色（成功 / 警告 / 危险），适配深浅色。
class AppColors {
  static Color ok(ColorScheme cs) =>
      cs.brightness == Brightness.dark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);

  static Color warn(ColorScheme cs) =>
      cs.brightness == Brightness.dark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);

  static Color bad(ColorScheme cs) => cs.error;

  static Color soft(ColorScheme cs, double alpha) => cs.primary.withValues(alpha: alpha);
}

/// 分层表面色：page（页面底）< card（卡片）< raised（浮起/停靠栏）。
class AppSurface {
  static bool _dark(ColorScheme cs) => cs.brightness == Brightness.dark;

  static Color page(ColorScheme cs) => Color.alphaBlend(
        cs.primary.withValues(alpha: _dark(cs) ? 0.05 : 0.035),
        _dark(cs) ? const Color(0xFF0B0D12) : const Color(0xFFF1F2F7),
      );

  static Color card(ColorScheme cs) => Color.alphaBlend(
        cs.primary.withValues(alpha: _dark(cs) ? 0.05 : 0.012),
        _dark(cs) ? const Color(0xFF15181F) : Colors.white,
      );

  static Color raised(ColorScheme cs) => Color.alphaBlend(
        cs.primary.withValues(alpha: _dark(cs) ? 0.10 : 0.035),
        _dark(cs) ? const Color(0xFF1C212B) : const Color(0xFFFAFAFE),
      );

  static Color border(ColorScheme cs) =>
      cs.outlineVariant.withValues(alpha: _dark(cs) ? 0.26 : 0.5);
}

/// 统一的圆角形状（超椭圆），接近 FlClash 的 squircle 观感。
class AppShape {
  static RoundedSuperellipseBorder all(double radius, {BorderSide side = BorderSide.none}) =>
      RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(radius),
        side: side,
      );

  static ShapeDecoration card(
    ColorScheme cs, {
    double radius = 22,
    Color? color,
    Gradient? gradient,
    BorderSide? side,
  }) =>
      ShapeDecoration(
        shape: all(radius, side: side ?? BorderSide(color: AppSurface.border(cs))),
        color: color ?? (gradient == null ? AppSurface.card(cs) : null),
        gradient: gradient,
      );
}

class AppTheme {
  // 品牌种子色。
  static const Color seedColor = Color(0xFF6C63FF);
  static const Color accentCyan = Color(0xFF00C2CB);
  static const Color accentPink = Color(0xFFFF5C8A);

  static ThemeData light({Color seed = seedColor, ColorScheme? dynamicScheme}) {
    final scheme = dynamicScheme ??
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        );
    return _base(scheme);
  }

  static ThemeData dark({Color seed = seedColor, ColorScheme? dynamicScheme}) {
    final scheme = dynamicScheme ??
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        );
    return _base(scheme);
  }

  static ThemeData _base(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppSurface.page(scheme),
      splashFactory: InkSparkle.splashFactory,
    );
    final tt = base.textTheme;
    return base.copyWith(
      textTheme: tt.copyWith(
        headlineSmall: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
        titleLarge: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
        titleMedium: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.1),
        titleSmall: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        bodySmall: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppSurface.page(scheme),
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppSurface.card(scheme),
        surfaceTintColor: Colors.transparent,
        shape: AppShape.all(22, side: BorderSide(color: AppSurface.border(scheme))),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      listTileTheme: ListTileThemeData(
        shape: AppShape.all(16),
        iconColor: scheme.onSurfaceVariant,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppSurface.card(scheme),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.7)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppSurface.border(scheme)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppSurface.border(scheme)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          side: BorderSide(color: AppSurface.border(scheme)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: AppSurface.border(scheme)),
        backgroundColor: AppSurface.card(scheme),
        selectedColor: scheme.primary.withValues(alpha: 0.16),
        labelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600, fontSize: 12.5),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(14))),
          textStyle: WidgetStatePropertyAll(const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF262B36) : const Color(0xFF2B2F38),
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        shape: AppShape.all(16),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      dividerTheme: DividerThemeData(color: AppSurface.border(scheme), thickness: 1),
      drawerTheme: DrawerThemeData(
        backgroundColor: AppSurface.page(scheme),
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppSurface.card(scheme),
        surfaceTintColor: Colors.transparent,
        shape: AppShape.all(24),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppSurface.page(scheme),
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        shape: const StadiumBorder(),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
    );
  }
}
