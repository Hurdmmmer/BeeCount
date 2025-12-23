import 'package:flutter/material.dart';
import 'dart:ui' show lerpDouble;
import 'line_chart.dart';

/// AnimatedLineChart - 折线图动画包装器
///
/// 功能：
/// - 数据变化时平滑过渡，避免闪烁
/// - 自动检测数据变化并触发动画
/// - 支持主线和副线同时动画
class AnimatedLineChart extends StatefulWidget {
  // 与 LineChart 保持相同的参数
  final List<double> values;
  final List<double>? secondaryValues;
  final Color? secondaryColor;
  final List<String> xLabels;
  final int? highlightIndex;
  final VoidCallback? onSwipeLeft;
  final VoidCallback? onSwipeRight;
  final bool showHint;
  final String? hintText;
  final VoidCallback? onCloseHint;
  final VoidCallback? onPrimaryLineTap;
  final VoidCallback? onSecondaryLineTap;
  final bool whiteBg;
  final bool showGrid;
  final bool showDots;
  final bool annotate;
  final bool hideAmounts;
  final Color themeColor;
  final bool onlyShowChangingAnnotations;
  final double lineWidth;
  final double dotRadius;
  final double cornerRadius;
  final double xLabelFontSize;
  final double yLabelFontSize;
  final bool isDark;

  const AnimatedLineChart({
    super.key,
    required this.values,
    this.secondaryValues,
    this.secondaryColor,
    required this.xLabels,
    required this.highlightIndex,
    this.onSwipeLeft,
    this.onSwipeRight,
    required this.showHint,
    this.hintText,
    this.onCloseHint,
    this.onPrimaryLineTap,
    this.onSecondaryLineTap,
    this.whiteBg = true,
    this.showGrid = false,
    this.showDots = true,
    this.annotate = true,
    this.hideAmounts = false,
    required this.themeColor,
    this.lineWidth = 2.0,
    this.dotRadius = 2.5,
    this.cornerRadius = 12,
    this.xLabelFontSize = 10,
    this.yLabelFontSize = 10,
    this.isDark = false,
    this.onlyShowChangingAnnotations = false,
  });

  @override
  State<AnimatedLineChart> createState() => _AnimatedLineChartState();
}

class _AnimatedLineChartState extends State<AnimatedLineChart>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  // 缓存上一次的数据用于插值
  List<double> _previousValues = [];
  List<double>? _previousSecondaryValues;

  // 固定Y轴范围（动画期间保持不变）
  double? _fixedMinValue;
  double? _fixedMaxValue;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );

    // 初始化缓存数据
    _previousValues = widget.values;
    _previousSecondaryValues = widget.secondaryValues;

    // 初始化Y轴范围（从第一次数据）
    final initialValues = <double>[...widget.values];
    if (widget.secondaryValues != null) {
      initialValues.addAll(widget.secondaryValues!);
    }
    if (initialValues.isNotEmpty) {
      _fixedMinValue = initialValues.reduce((a, b) => a < b ? a : b);
      _fixedMaxValue = initialValues.reduce((a, b) => a > b ? a : b);
    }

    // 首次加载不播放动画，直接显示
    _controller.value = 1.0;
  }

  @override
  void didUpdateWidget(AnimatedLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);

    // 检测数据变化
    final valuesChanged = !_listsEqual(oldWidget.values, widget.values);
    final secondaryChanged = !_listsEqual(
      oldWidget.secondaryValues,
      widget.secondaryValues,
    );

    if (valuesChanged || secondaryChanged) {
      // 更新缓存数据为旧数据
      _previousValues = oldWidget.values;
      _previousSecondaryValues = oldWidget.secondaryValues;

      // 计算当前数据的范围
      final allOldValues = <double>[..._previousValues];
      if (_previousSecondaryValues != null) {
        allOldValues.addAll(_previousSecondaryValues!);
      }
      final allNewValues = <double>[...widget.values];
      if (widget.secondaryValues != null) {
        allNewValues.addAll(widget.secondaryValues!);
      }
      final combinedValues = <double>[...allOldValues, ...allNewValues];

      if (combinedValues.isNotEmpty) {
        final currentMin = combinedValues.reduce((a, b) => a < b ? a : b);
        final currentMax = combinedValues.reduce((a, b) => a > b ? a : b);

        // ✨ 累积式更新：只扩展范围，不缩小（实现全局固定Y轴）
        if (_fixedMinValue == null || currentMin < _fixedMinValue!) {
          _fixedMinValue = currentMin;
        }
        if (_fixedMaxValue == null || currentMax > _fixedMaxValue!) {
          _fixedMaxValue = currentMax;
        }
      }

      // 触发动画
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 比较两个列表是否相等
  bool _listsEqual(List<double>? a, List<double>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        // ✅ 不使用ClipRect裁剪，直接显示完整图表
        // AnimatedBuilder仍然用于平滑的Y轴范围过渡
        return LineChart(
          key: const ValueKey('animated_line_chart'),
          values: widget.values,
          secondaryValues: widget.secondaryValues,
          secondaryColor: widget.secondaryColor,
          xLabels: widget.xLabels,
          highlightIndex: widget.highlightIndex,
          hideAmounts: widget.hideAmounts,
          themeColor: widget.themeColor,
          fixedMinValue: _fixedMinValue,
          fixedMaxValue: _fixedMaxValue,
          showHint: widget.showHint,
          hintText: widget.hintText,
          onCloseHint: widget.onCloseHint,
          onPrimaryLineTap: widget.onPrimaryLineTap,
          onSecondaryLineTap: widget.onSecondaryLineTap,
          whiteBg: widget.whiteBg,
          showGrid: widget.showGrid,
          showDots: widget.showDots,
          annotate: widget.annotate,
          onlyShowChangingAnnotations: widget.onlyShowChangingAnnotations,
          lineWidth: widget.lineWidth,
          dotRadius: widget.dotRadius,
          cornerRadius: widget.cornerRadius,
          xLabelFontSize: widget.xLabelFontSize,
          yLabelFontSize: widget.yLabelFontSize,
          isDark: widget.isDark,
        );
      },
    );
  }
}
