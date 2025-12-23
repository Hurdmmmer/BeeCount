import 'package:flutter/material.dart';

/// 蜜蜂记账颜色调色板
/// 提供统一的颜色管理，包括Material Design色彩和语义化色彩
class BeeColorPalette {
  BeeColorPalette._();

  // ============================================================================
  // Material Design 20色调色板（用于标签）
  // ============================================================================

  static const List<Color> materialColors = [
    Color(0xFFE57373), // Red 300
    Color(0xFFF06292), // Pink 300
    Color(0xFFBA68C8), // Purple 300
    Color(0xFF9575CD), // Deep Purple 300
    Color(0xFF7986CB), // Indigo 300
    Color(0xFF64B5F6), // Blue 300
    Color(0xFF4FC3F7), // Light Blue 300
    Color(0xFF4DD0E1), // Cyan 300
    Color(0xFF4DB6AC), // Teal 300
    Color(0xFF81C784), // Green 300
    Color(0xFFAED581), // Light Green 300
    Color(0xFFDCE775), // Lime 300
    Color(0xFFFFF176), // Yellow 300
    Color(0xFFFFD54F), // Amber 300
    Color(0xFFFFB74D), // Orange 300
    Color(0xFFFF8A65), // Deep Orange 300
    Color(0xFFA1887F), // Brown 300
    Color(0xFFE0E0E0), // Grey 300
    Color(0xFF90A4AE), // Blue Grey 300
    Color(0xFFBCAAA4), // Brown 200
  ];

  // ============================================================================
  // 语义化16色调色板（用于分类）
  // ============================================================================

  static const Map<String, Color> semanticColors = {
    // 餐饮类 - 暖色调
    'food': Color(0xFFFF6B6B), // 鲜红色
    'drink': Color(0xFFFFB84D), // 橙色

    // 交通类 - 蓝色调
    'transport': Color(0xFF4D96FF), // 天蓝色
    'vehicle': Color(0xFF6C5CE7), // 紫色

    // 购物类 - 粉色调
    'shopping': Color(0xFFFF6F91), // 粉红色
    'clothing': Color(0xFFFA8BFF), // 亮粉色

    // 生活类 - 绿色调
    'life': Color(0xFF26DE81), // 翠绿色
    'home': Color(0xFF45B7D1), // 青色

    // 娱乐类 - 紫色调
    'entertainment': Color(0xFFA29BFE), // 淡紫色
    'sport': Color(0xFFFC5C65), // 活力红

    // 医疗类 - 暖调
    'medical': Color(0xFFFF9FF3), // 淡粉色
    'health': Color(0xFFFF7979), // 珊瑚红

    // 教育类 - 蓝绿调
    'education': Color(0xFF54A0FF), // 蓝色
    'book': Color(0xFF48DBFB), // 亮蓝色

    // 社交类 - 黄橙调
    'social': Color(0xFFFECA57), // 黄色
    'gift': Color(0xFFFFBE76), // 浅橙色
  };

  /// 根据索引获取Material Design颜色
  static Color getMaterialColor(int index) {
    return materialColors[index % materialColors.length];
  }

  /// 根据语义key获取颜色
  static Color? getSemanticColor(String key) {
    return semanticColors[key];
  }

  /// 将颜色转换为hex字符串（不带#前缀）
  static String colorToHex(Color color) {
    return color.value.toRadixString(16).padLeft(8, '0').substring(2);
  }

  /// 将hex字符串转换为颜色
  static Color hexToColor(String hex) {
    final hexCode = hex.replaceAll('#', '');
    return Color(int.parse('0xFF$hexCode'));
  }

  /// 根据背景颜色计算合适的前景色（黑色或白色）
  static Color getForegroundColor(Color backgroundColor) {
    final luminance = backgroundColor.computeLuminance();
    return luminance > 0.5 ? Colors.black : Colors.white;
  }

  /// 获取颜色的淡化版本
  static Color getLightColor(Color color, [double opacity = 0.2]) {
    return color.withOpacity(opacity);
  }
}
