import 'package:flutter/material.dart';
import 'bee_color_palette.dart';

/// 标签颜色管理器
/// 负责管理标签的颜色选择和转换
class TagColorManager {
  TagColorManager._();

  /// 获取标签颜色列表（hex字符串格式，供选择器使用）
  static List<String> getColorPalette() {
    return BeeColorPalette.materialColors
        .map((color) => BeeColorPalette.colorToHex(color))
        .toList();
  }

  /// 获取随机标签颜色（hex字符串）
  static String getRandomColor() {
    final random = DateTime.now().millisecondsSinceEpoch %
        BeeColorPalette.materialColors.length;
    return BeeColorPalette.colorToHex(BeeColorPalette.getMaterialColor(random));
  }

  /// 将hex字符串转换为Color对象（用于显示）
  static Color parseColor(String hexColor) {
    return BeeColorPalette.hexToColor(hexColor);
  }

  /// 将Color对象转换为hex字符串（用于存储）
  static String colorToHex(Color color) {
    return BeeColorPalette.colorToHex(color);
  }
}
