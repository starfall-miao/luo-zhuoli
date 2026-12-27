import 'package:flutter/material.dart';

/// 主题皮肤（种子色）。选择后整个应用 Material 3 配色随之变化。
class ThemeSkin {
  const ThemeSkin(this.id, this.name, this.seed, this.description);

  final String id;
  final String name;
  final Color seed;
  final String description;
}

const themeSkins = <ThemeSkin>[
  ThemeSkin('luo', '落·紫', Color(0xFF6C63FF), '经典品牌紫'),
  ThemeSkin('ocean', '晴空蓝', Color(0xFF1E88E5), '清爽的蓝色'),
  ThemeSkin('mint', '薄荷绿', Color(0xFF00A884), '柔和的青绿'),
  ThemeSkin('sunset', '落日橙', Color(0xFFEF6C00), '温暖的橙色'),
  ThemeSkin('sakura', '樱粉', Color(0xFFE91E63), '明亮的粉色'),
  ThemeSkin('graphite', '石墨', Color(0xFF455A64), '沉稳的深灰蓝'),
  ThemeSkin('celadon', '青瓷', Color(0xFF00796B), '古典青绿'),
  ThemeSkin('lemon', '柠檬', Color(0xFFF9A825), '活泼的黄色'),
];

ThemeSkin skinById(String? id) {
  for (final s in themeSkins) {
    if (s.id == id) return s;
  }
  return themeSkins.first;
}
