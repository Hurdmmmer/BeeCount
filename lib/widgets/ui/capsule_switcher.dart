import 'package:flutter/material.dart';
import '../../styles/tokens.dart';

/// 胶囊选项配置
class CapsuleOption<T> {
  final T value;
  final String label;
  final VoidCallback? onTap;
  final bool showArrow;

  const CapsuleOption({
    required this.value,
    required this.label,
    this.onTap,
    this.showArrow = false,
  });
}

/// 通用胶囊切换器组件（✅ 完美对齐 + 流畅滑动）
class CapsuleSwitcher<T> extends StatelessWidget {
  final T selectedValue;
  final List<CapsuleOption<T>> options;
  final ValueChanged<T> onChanged;
  final Color? backgroundColor;
  final Color? selectedBackgroundColor;
  final Color? selectedTextColor;
  final Color? unselectedTextColor;
  final double height;
  final BorderRadius? borderRadius;
  final double sliderOffset; // ✅ 新增：滑块偏移量（相对于itemWidth的比例）

  const CapsuleSwitcher({
    super.key,
    required this.selectedValue,
    required this.options,
    required this.onChanged,
    this.backgroundColor,
    this.selectedBackgroundColor,
    this.selectedTextColor,
    this.unselectedTextColor,
    this.height = 40,
    this.borderRadius,
    this.sliderOffset = 0.0, // 默认不偏移
  });

  @override
  Widget build(BuildContext context) {
    final isDark = BeeTokens.isDark(context);
    final bg = backgroundColor ?? BeeTokens.surfaceCapsule(context);
    final selectedBg = selectedBackgroundColor ??
        (isDark ? BeeTokens.primary(context) : Colors.black);
    final selectedFg = selectedTextColor ?? Colors.white;
    final unselectedFg = unselectedTextColor ?? BeeTokens.textPrimary(context);

    final radius = borderRadius ?? BorderRadius.circular(20);

    final selectedIndex = options.indexWhere((o) => o.value == selectedValue);
    if (selectedIndex == -1) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        const padding = 3.0;

        // ✅ 关键：完全匹配 Row + Expanded 的布局逻辑（无间距）
        final availableWidth = constraints.maxWidth - padding * 2;
        final itemWidth = availableWidth / options.length;

        // ✅ 滑块位置：使用可配置的偏移量（支持独立微调）
        final sliderLeft =
            padding + selectedIndex * itemWidth + itemWidth * sliderOffset;

        return Container(
          height: height,
          padding: const EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: radius,
          ),
          child: Stack(
            children: [
              // ✅ 滑块层：使用 AnimatedPositioned 实现跨按钮滑动
              AnimatedPositioned(
                left: sliderLeft,
                top: 0,
                bottom: 0,
                width: itemWidth,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                child: Container(
                  decoration: BoxDecoration(
                    color: selectedBg,
                    borderRadius: BorderRadius.circular((height - 6) / 2),
                  ),
                ),
              ),

              // ✅ 文字层：保持原来的 Row + Expanded（无间距）
              Row(
                children: options.map((option) {
                  final selected = selectedValue == option.value;

                  return Expanded(
                    child: GestureDetector(
                      onTap: () => onChanged(option.value),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        color: Colors.transparent,
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              option.label,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: selected ? selectedFg : unselectedFg,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            if (option.showArrow && option.onTap != null) ...[
                              const SizedBox(width: 4),
                              InkWell(
                                onTap: option.onTap,
                                borderRadius: BorderRadius.circular(12),
                                child: Icon(
                                  Icons.arrow_drop_down,
                                  size: 18,
                                  color: selected ? selectedFg : unselectedFg,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(), // ✅ 关键：不插入 SizedBox 间距
              ),
            ],
          ),
        );
      },
    );
  }
}
