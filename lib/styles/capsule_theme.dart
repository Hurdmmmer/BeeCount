import 'package:flutter/material.dart';
import 'tokens.dart';
import '../widgets/ui/capsule_switcher.dart';

/// 胶囊切换器统一主题配置
class CapsuleTheme {
  /// 默认样式（用于普通背景上的胶囊）
  static CapsuleStyle defaultStyle(BuildContext context) {
    final isDark = BeeTokens.isDark(context);

    return CapsuleStyle(
      // 选中背景：主题色
      selectedBg: Theme.of(context).colorScheme.primary,
      // 选中文字：白色
      selectedFg: Colors.white,
      // 未选中文字：60-70%透明度的黑/白
      unselectedFg: isDark
          ? Colors.white.withValues(alpha: 0.7)
          : Colors.black.withValues(alpha: 0.6),
      // 容器背景：使用 Token 定义的胶囊背景色
      containerBg: BeeTokens.surfaceCapsule(context),
    );
  }

  /// Header 专用样式（用于主题色背景上的胶囊）
  static CapsuleStyle headerStyle(BuildContext context) {
    final isDark = BeeTokens.isDark(context);

    return CapsuleStyle(
      // ✅ 修改：Header 也用主题色，保持一致
      selectedBg: Theme.of(context).colorScheme.primary,
      // 选中文字：白色
      selectedFg: Colors.white,
      // 未选中文字：半透明
      unselectedFg: isDark
          ? Colors.white.withValues(alpha: 0.7)
          : Colors.black.withValues(alpha: 0.6),
      // ✅ 容器背景：和内容区完全一致
      containerBg: BeeTokens.surfaceCapsule(context),
    );
  }

  /// 构建周期切换胶囊（月/年/全部）
  /// @param selectedValue 选中值
  /// @param onChanged 切换时的回调
  /// @param getLocalizations 获取本地化字符串的函数
  static Widget buildScopeSwitcher(
    BuildContext context, {
    required String selectedValue,
    required ValueChanged<String> onChanged,
    required Function(BuildContext) getLocalizations,
  }) {
    final style = headerStyle(context);
    final l10n = getLocalizations(context);

    return CapsuleSwitcher<String>(
      selectedValue: selectedValue,
      options: [
        CapsuleOption(
          value: 'year',
          label: l10n.analyticsYear,
        ),
        CapsuleOption(
          value: 'month',
          label: l10n.analyticsMonth,
        ),
        CapsuleOption(
          value: 'day',
          label: l10n.analyticsDay,
        ),
      ],
      onChanged: onChanged,
      backgroundColor: style.containerBg,
      selectedBackgroundColor: style.selectedBg,
      selectedTextColor: style.selectedFg,
      unselectedTextColor: style.unselectedFg,
      sliderOffset: -0.05, // ✅ 年月日专用偏移
    );
  }

  /// 构建类型切换胶囊（支出/收入/结余/全部）
  /// @param selectedValue 选中值
  /// @param onChanged 切换时的回调
  /// @param getLocalizations 获取本地化字符串的函数
  static Widget buildTypeSwitcher(
    BuildContext context, {
    required String selectedValue,
    required ValueChanged<String> onChanged,
    required Function(BuildContext) getLocalizations,
  }) {
    final style = defaultStyle(context);
    final l10n = getLocalizations(context);

    return CapsuleSwitcher<String>(
      selectedValue: selectedValue,
      options: [
        CapsuleOption(
          value: 'expense',
          label: l10n.homeExpense,
        ),
        CapsuleOption(
          value: 'income',
          label: l10n.homeIncome,
        ),
        CapsuleOption(
          value: 'balance',
          label: l10n.homeBalance,
        ),
        CapsuleOption(
          value: 'allanalytics',
          label: l10n.analyticsAll,
        ),
      ],
      onChanged: onChanged,
      backgroundColor: style.containerBg,
      selectedBackgroundColor: style.selectedBg,
      selectedTextColor: style.selectedFg,
      unselectedTextColor: style.unselectedFg,
      sliderOffset: -0.03, // ✅ 分类切换器不需要偏移
    );
  }
}

/// 胶囊样式数据类
class CapsuleStyle {
  final Color selectedBg;
  final Color selectedFg;
  final Color unselectedFg;
  final Color containerBg;

  const CapsuleStyle({
    required this.selectedBg,
    required this.selectedFg,
    required this.unselectedFg,
    required this.containerBg,
  });
}
