import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../../styles/tokens.dart';
import '../../l10n/app_localizations.dart';

class LineChart extends StatelessWidget {
  final List<double> values;
  final List<double>? secondaryValues; // 第二条线的数据（可选）
  final Color? secondaryColor; // 第二条线的颜色（可选）
  final List<String> xLabels;
  final int? highlightIndex;
  final VoidCallback? onSwipeLeft; // 下一周期（可选）
  final VoidCallback? onSwipeRight; // 上一周期（可选）
  final bool showHint;
  final String? hintText;
  final VoidCallback? onCloseHint;
  final VoidCallback? onPrimaryLineTap; // 主线点击回调
  final VoidCallback? onSecondaryLineTap; // 副线点击回调
  final bool whiteBg;
  final bool showGrid;
  final bool showDots;
  final bool annotate;
  final bool hideAmounts; // 是否隐藏金额
  final Color themeColor;
  final bool onlyShowChangingAnnotations; // 是否只在值变化时显示标注（结余页面优化）
  // Y轴范围固定参数（用于动画时保持Y轴稳定）
  final double? fixedMinValue;
  final double? fixedMaxValue;
  // 令牌化参数
  final double lineWidth;
  final double dotRadius;
  final double cornerRadius;
  final double xLabelFontSize;
  final double yLabelFontSize;
  final bool isDark; // 是否暗黑模式

  const LineChart({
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
    this.showGrid = true,
    this.showDots = true,
    this.annotate = true,
    this.hideAmounts = false,
    required this.themeColor,
    this.fixedMinValue,
    this.fixedMaxValue,
    this.lineWidth = 2.0,
    this.dotRadius = 2.5,
    this.cornerRadius = 12,
    this.xLabelFontSize = 10,
    this.yLabelFontSize = 10,
    this.isDark = false,
    this.onlyShowChangingAnnotations = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) {
        // 如果有点击回调，处理点击事件
        if (onPrimaryLineTap != null || onSecondaryLineTap != null) {
          _handleTap(details.localPosition, context);
        }
      },
      onHorizontalDragEnd: (onSwipeLeft != null || onSwipeRight != null)
          ? (details) {
              final v = details.primaryVelocity ?? 0;
              if (v < 0) {
                onSwipeLeft?.call();
              } else if (v > 0) {
                onSwipeRight?.call();
              }
            }
          : null, // ✅ 没有回调时不处理手势，让其穿透到父组件（如PageView）
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _LinePainter(
              values: values,
              secondaryValues: secondaryValues,
              secondaryColor: secondaryColor,
              xLabels: xLabels,
              highlightIndex: highlightIndex,
              whiteBg: whiteBg,
              showGrid: showGrid,
              showDots: showDots,
              annotate: annotate,
              hideAmounts: hideAmounts,
              themeColor: themeColor,
              fixedMinValue: fixedMinValue,
              fixedMaxValue: fixedMaxValue,
              lineWidth: lineWidth,
              dotRadius: dotRadius,
              cornerRadius: cornerRadius,
              xLabelFontSize: xLabelFontSize,
              yLabelFontSize: yLabelFontSize,
              isDark: isDark,
              onlyShowChangingAnnotations: onlyShowChangingAnnotations,
            ),
          ),
          if (showHint)
            Positioned(
              right: 8,
              top: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: BeeTokens.dividerStatic,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      Icon(Icons.swipe,
                          size: 14, color: BeeTokens.textSecondary(context)),
                      const SizedBox(width: 4),
                      Text(
                        hintText ??
                            AppLocalizations.of(context)!.analyticsSwipeHint,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: BeeTokens.textSecondary(context)),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: onCloseHint,
                        child: Icon(Icons.close,
                            size: 14, color: BeeTokens.textTertiary(context)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _handleTap(Offset localPosition, BuildContext context) {
    final size = context.size;
    if (size == null) return;

    // 计算主线所有点
    List<Offset> primaryPoints = [];
    if (values.isNotEmpty) {
      final dx = (size.width - 24) / (values.length - 1).clamp(1, 999);
      final allValues = <double>[...values];
      final allMax = allValues.reduce(math.max);
      final allMin = allValues.reduce(math.min);
      final span = (allMax - allMin).abs();
      final bottomPadding = 20.0;
      final topPadding = 12.0;
      double yFor(double v) {
        if (span == 0) return size.height / 2;
        final t = (v - allMin) / span;
        return topPadding +
            (1 - t) * (size.height - topPadding - bottomPadding);
      }

      for (int i = 0; i < values.length; i++) {
        primaryPoints.add(Offset(12 + i * dx, yFor(values[i])));
      }
    }

    // 计算副线所有点
    List<Offset> secondaryPoints = [];
    if (secondaryValues != null && secondaryValues!.isNotEmpty) {
      final dx =
          (size.width - 24) / (secondaryValues!.length - 1).clamp(1, 999);
      final allValues = <double>[...secondaryValues!];
      final allMax = allValues.reduce(math.max);
      final allMin = allValues.reduce(math.min);
      final span = (allMax - allMin).abs();
      final bottomPadding = 20.0;
      final topPadding = 12.0;
      double yFor(double v) {
        if (span == 0) return size.height / 2;
        final t = (v - allMin) / span;
        return topPadding +
            (1 - t) * (size.height - topPadding - bottomPadding);
      }

      for (int i = 0; i < secondaryValues!.length; i++) {
        secondaryPoints.add(Offset(12 + i * dx, yFor(secondaryValues![i])));
      }
    }

    // 计算点击点到主线/副线所有点的最小距离
    double minPrimaryDist = double.infinity;
    for (final p in primaryPoints) {
      final d = (p - localPosition).distance;
      if (d < minPrimaryDist) minPrimaryDist = d;
    }
    double minSecondaryDist = double.infinity;
    for (final p in secondaryPoints) {
      final d = (p - localPosition).distance;
      if (d < minSecondaryDist) minSecondaryDist = d;
    }

    // 判断最近的线
    if (secondaryPoints.isEmpty || minPrimaryDist <= minSecondaryDist) {
      onPrimaryLineTap?.call();
    } else {
      onSecondaryLineTap?.call();
    }
  }
}

class _LinePainter extends CustomPainter {
  final List<double> values;
  final List<double>? secondaryValues;
  final Color? secondaryColor;
  final List<String> xLabels;
  final int? highlightIndex;
  final bool whiteBg;
  final bool showGrid;
  final bool showDots;
  final bool annotate;
  final bool hideAmounts;
  final Color themeColor;
  final double? fixedMinValue;
  final double? fixedMaxValue;
  final double lineWidth;
  final double dotRadius;
  final double cornerRadius;
  final double xLabelFontSize;
  final double yLabelFontSize;
  final bool isDark;
  final bool onlyShowChangingAnnotations;

  _LinePainter({
    required this.values,
    this.secondaryValues,
    this.secondaryColor,
    required this.xLabels,
    required this.highlightIndex,
    required this.whiteBg,
    required this.showGrid,
    required this.showDots,
    required this.annotate,
    required this.hideAmounts,
    required this.themeColor,
    this.fixedMinValue,
    this.fixedMaxValue,
    this.lineWidth = 2.0,
    this.dotRadius = 2.5,
    this.cornerRadius = 12,
    this.xLabelFontSize = 10,
    this.yLabelFontSize = 10,
    this.isDark = false,
    this.onlyShowChangingAnnotations = false,
  });

  // 获取主文字颜色（暗黑模式感知）
  Color get primaryTextColor =>
      isDark ? Colors.white : BeeTokens.primaryTextStatic;

  // 获取次要文字颜色（暗黑模式感知）
  Color get secondaryTextColor =>
      isDark ? Colors.white70 : BeeTokens.secondaryTextStatic;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgPaint = Paint()
      ..color = whiteBg ? Colors.white : BeeTokens.dividerStatic;
    // 背景
    canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cornerRadius)), bgPaint);

    // 网格（可选）
    if (showGrid) {
      final gridPaint = Paint()
        ..color = BeeTokens.dividerStatic
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      const rows = 4;
      for (int i = 1; i <= rows; i++) {
        final y = size.height * i / (rows + 1);
        canvas.drawLine(Offset(8, y), Offset(size.width - 8, y), gridPaint);
      }
    }

    if (values.isEmpty) return;

    // 数据归一化 - 包含所有值（包括0）用于正确的Y轴缩放
    final allValues = <double>[...values];
    if (secondaryValues != null && secondaryValues!.isNotEmpty) {
      allValues.addAll(secondaryValues!);
    }

    final maxV =
        fixedMaxValue ?? (allValues.isEmpty ? 0.0 : allValues.reduce(math.max));
    final minV =
        fixedMinValue ?? (allValues.isEmpty ? 0.0 : allValues.reduce(math.min));

    // 计算主线非零值的平均值，用于平均线绘制
    final nonZeroVals = values.where((v) => v != 0).toList();
    final avgV = nonZeroVals.isEmpty
        ? 0.0
        : nonZeroVals.reduce((a, b) => a + b) / nonZeroVals.length;

    // 计算副线非零值的平均值和索引
    final secondaryNonZeroVals = secondaryValues == null
        ? <double>[]
        : secondaryValues!.where((v) => v != 0).toList();
    final avgSecondaryV = secondaryNonZeroVals.isEmpty
        ? 0.0
        : secondaryNonZeroVals.reduce((a, b) => a + b) /
            secondaryNonZeroVals.length;

    final span = (maxV - minV).abs();
    final bottomPadding = 20.0;
    final topPadding = 12.0;
    double yFor(double v) {
      if (span == 0) return size.height / 2;
      final t = (v - minV) / span; // 0..1
      return topPadding + (1 - t) * (size.height - topPadding - bottomPadding);
    }

    final dx = (size.width - 24) / (values.length - 1).clamp(1, 999);
    Offset pointFor(int i) => Offset(12 + i * dx, yFor(values[i]));

    // 为所有点生成坐标，包括零值点，确保线条连续
    final allPoints = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      allPoints.add(pointFor(i));
    }

    // 收集非零点的索引，用于绘制圆点和标注
    final nzIndices = <int>[];
    for (int i = 0; i < values.length; i++) {
      if (values[i] != 0) nzIndices.add(i);
    }

    final line = Paint()
      ..color = themeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = lineWidth
      ..isAntiAlias = true;

    // ✨ 绘制平滑曲线（贝塞尔曲线）+ 渐变填充
    // 只连接非零数据点，跳过0值
    if (nzIndices.isNotEmpty) {
      final nonZeroPoints = nzIndices.map((i) => pointFor(i)).toList();

      if (nonZeroPoints.length >= 2) {
        final path = Path()
          ..moveTo(nonZeroPoints.first.dx, nonZeroPoints.first.dy);

        // 使用 Catmull-Rom 样条曲线的简化版本（贝塞尔曲线）
        for (int i = 0; i < nonZeroPoints.length - 1; i++) {
          final p0 = nonZeroPoints[i];
          final p1 = nonZeroPoints[i + 1];

          // 计算控制点，使曲线更加平滑
          final controlPoint1 = Offset(
            p0.dx + (p1.dx - p0.dx) / 3,
            p0.dy,
          );
          final controlPoint2 = Offset(
            p0.dx + (p1.dx - p0.dx) * 2 / 3,
            p1.dy,
          );

          path.cubicTo(
            controlPoint1.dx,
            controlPoint1.dy,
            controlPoint2.dx,
            controlPoint2.dy,
            p1.dx,
            p1.dy,
          );
        }

        // 绘制曲线本身
        canvas.drawPath(path, line);

        // ✨ 添加渐变填充（曲线下方区域）
        final fillPath = Path.from(path);
        fillPath.lineTo(
            nonZeroPoints.last.dx, size.height - bottomPadding); // 右下角
        fillPath.lineTo(
            nonZeroPoints.first.dx, size.height - bottomPadding); // 左下角
        fillPath.close();

        final gradient = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            themeColor.withOpacity(0.2),
            themeColor.withOpacity(0.05),
          ],
        );

        final fillPaint = Paint()
          ..shader = gradient.createShader(rect)
          ..style = PaintingStyle.fill;

        canvas.drawPath(fillPath, fillPaint);
      } else if (nonZeroPoints.length == 1) {
        // 只有一个非零点，直接绘制圆点
        canvas.drawCircle(nonZeroPoints.first, dotRadius, line);
      }
    }

    // 绘制第二条线（如果有）
    if (secondaryValues != null &&
        secondaryValues!.isNotEmpty &&
        secondaryColor != null) {
      final secondaryAllPoints = <Offset>[];
      for (int i = 0; i < secondaryValues!.length; i++) {
        secondaryAllPoints.add(Offset(12 + i * dx, yFor(secondaryValues![i])));
      }

      final secondaryNzIndices = <int>[];
      for (int i = 0; i < secondaryValues!.length; i++) {
        if (secondaryValues![i] != 0) secondaryNzIndices.add(i);
      }

      final secondaryLine = Paint()
        ..color = secondaryColor!
        ..style = PaintingStyle.stroke
        ..strokeWidth = lineWidth
        ..isAntiAlias = true;

      // ✨ 第二条线也使用平滑曲线 + 渐变填充
      // 只连接非零数据点
      if (secondaryNzIndices.isNotEmpty) {
        final secondaryNonZeroPoints = secondaryNzIndices
            .map((i) => Offset(12 + i * dx, yFor(secondaryValues![i])))
            .toList();

        if (secondaryNonZeroPoints.length >= 2) {
          final secondaryPath = Path()
            ..moveTo(secondaryNonZeroPoints.first.dx,
                secondaryNonZeroPoints.first.dy);

          // 贝塞尔曲线
          for (int i = 0; i < secondaryNonZeroPoints.length - 1; i++) {
            final p0 = secondaryNonZeroPoints[i];
            final p1 = secondaryNonZeroPoints[i + 1];

            final controlPoint1 = Offset(
              p0.dx + (p1.dx - p0.dx) / 3,
              p0.dy,
            );
            final controlPoint2 = Offset(
              p0.dx + (p1.dx - p0.dx) * 2 / 3,
              p1.dy,
            );

            secondaryPath.cubicTo(
              controlPoint1.dx,
              controlPoint1.dy,
              controlPoint2.dx,
              controlPoint2.dy,
              p1.dx,
              p1.dy,
            );
          }

          // 绘制第二条曲线
          canvas.drawPath(secondaryPath, secondaryLine);

          // 渐变填充
          final secondaryFillPath = Path.from(secondaryPath);
          secondaryFillPath.lineTo(
              secondaryNonZeroPoints.last.dx, size.height - bottomPadding);
          secondaryFillPath.lineTo(
              secondaryNonZeroPoints.first.dx, size.height - bottomPadding);
          secondaryFillPath.close();

          final secondaryGradient = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              secondaryColor!.withOpacity(0.15),
              secondaryColor!.withOpacity(0.03),
            ],
          );

          final secondaryFillPaint = Paint()
            ..shader = secondaryGradient.createShader(
              Rect.fromLTWH(0, topPadding, size.width,
                  size.height - topPadding - bottomPadding),
            )
            ..style = PaintingStyle.fill;

          canvas.drawPath(secondaryFillPath, secondaryFillPaint);
        } else if (secondaryNonZeroPoints.length == 1) {
          // 只有一个非零点
          canvas.drawCircle(
              secondaryNonZeroPoints.first, dotRadius, secondaryLine);
        }
      }

      if (showDots) {
        final secondaryDot = Paint()..color = secondaryColor!;
        // 只在非零值点绘制圆点
        for (final i in secondaryNzIndices) {
          canvas.drawCircle(secondaryAllPoints[i], dotRadius, secondaryDot);
        }
      }
    }

    if (showDots) {
      final dot = Paint()..color = themeColor;

      // ✨ 结余页面优化：只在值变化时绘制圆点
      if (onlyShowChangingAnnotations) {
        for (int idx = 0; idx < nzIndices.length; idx++) {
          final i = nzIndices[idx];

          // 判断是否应该显示此圆点（与标注逻辑一致）
          bool shouldShow = false;

          if (idx == 0) {
            shouldShow = true; // 第一个点
          } else if (idx == nzIndices.length - 1) {
            shouldShow = true; // 最后一个点
          } else {
            // 中间的点：只在值变化时显示
            final prevIndex = nzIndices[idx - 1];
            final nextIndex = nzIndices[idx + 1];
            if (values[i] != values[prevIndex] ||
                values[i] != values[nextIndex]) {
              shouldShow = true;
            }
          }

          if (shouldShow) {
            canvas.drawCircle(allPoints[i], dotRadius, dot);
          }
        }
      } else {
        // 普通模式：在所有非零值点绘制圆点
        for (final i in nzIndices) {
          canvas.drawCircle(allPoints[i], dotRadius, dot);
        }
      }
    }

    // 左侧Y轴线
    final axisPaint = Paint()
      ..color = BeeTokens.dividerStatic
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(8, topPadding),
        Offset(8, size.height - bottomPadding), axisPaint);

    // 主线平均线（虚线）
    final avgY = yFor(avgV);
    final avgLinePaint = Paint()
      ..color = BeeTokens.secondaryTextStatic.withValues(alpha: 0.55)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    _drawDashedLine(
        canvas, Offset(8, avgY), Offset(size.width - 8, avgY), avgLinePaint,
        dashWidth: 6, gapWidth: 4);

    // 副线平均线（虚线，副线色）
    if (secondaryValues != null &&
        secondaryValues!.isNotEmpty &&
        secondaryColor != null) {
      final spanSec = (maxV - minV).abs();
      double yForSec(double v) {
        if (spanSec == 0) return size.height / 2;
        final t = (v - minV) / spanSec;
        return topPadding +
            (1 - t) * (size.height - topPadding - bottomPadding);
      }

      final avgSecY = yForSec(avgSecondaryV);
      final avgSecLinePaint = Paint()
        ..color = secondaryColor!.withValues(alpha: 0.55)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;
      _drawDashedLine(canvas, Offset(8, avgSecY),
          Offset(size.width - 8, avgSecY), avgSecLinePaint,
          dashWidth: 6, gapWidth: 4);
    }

    // 所有非零点数值标注
    if (annotate) {
      // 主线标注 - 使用线条颜色
      final textStyle =
          TextStyle(fontSize: yLabelFontSize - 1, color: themeColor);

      // ✨ 结余页面优化：只在值变化时显示标注
      if (onlyShowChangingAnnotations) {
        for (int idx = 0; idx < nzIndices.length; idx++) {
          final i = nzIndices[idx];

          // 判断是否应该显示此标注
          bool shouldShow = false;

          if (idx == 0) {
            // 第一个点：始终显示
            shouldShow = true;
          } else if (idx == nzIndices.length - 1) {
            // 最后一个点：始终显示
            shouldShow = true;
          } else {
            // 中间的点：只在值变化时显示
            final prevIndex = nzIndices[idx - 1];
            final nextIndex = nzIndices[idx + 1];
            // 如果与前一个或后一个值不同，说明是变化点
            if (values[i] != values[prevIndex] ||
                values[i] != values[nextIndex]) {
              shouldShow = true;
            }
          }

          if (shouldShow) {
            final displayText = hideAmounts ? '**' : _fmt(values[i]);
            final tp = TextPainter(
              text: TextSpan(text: displayText, style: textStyle),
              textDirection: TextDirection.ltr,
            )..layout(maxWidth: 60);
            final pos = allPoints[i] + const Offset(0, -10);
            tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height));
          }
        }
      } else {
        // 普通模式：显示所有非零点的标注
        for (final i in nzIndices) {
          final displayText = hideAmounts ? '**' : _fmt(values[i]);
          final tp = TextPainter(
            text: TextSpan(text: displayText, style: textStyle),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: 60);
          final pos = allPoints[i] + const Offset(0, -10);
          tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height));
        }
      }

      // 副线标注
      if (secondaryValues != null &&
          secondaryValues!.isNotEmpty &&
          secondaryColor != null) {
        final dx =
            (size.width - 24) / (secondaryValues!.length - 1).clamp(1, 999);
        final spanSec = (maxV - minV).abs();
        double yForSec(double v) {
          if (spanSec == 0) return size.height / 2;
          final t = (v - minV) / spanSec;
          return topPadding +
              (1 - t) * (size.height - topPadding - bottomPadding);
        }

        for (int i = 0; i < secondaryValues!.length; i++) {
          final v = secondaryValues![i];
          if (v == 0) continue;
          final displayText = hideAmounts ? '**' : _fmt(v);
          final pos = Offset(12 + i * dx, yForSec(v)) + const Offset(0, -10);
          final tp = TextPainter(
            text: TextSpan(
                text: displayText,
                style: TextStyle(
                    fontSize: yLabelFontSize - 1, color: secondaryColor)),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: 60);
          tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height));
        }
      }
    }

    // X 轴标签（保持原始标签与索引）
    if (xLabels.isNotEmpty) {
      final baseStyle =
          TextStyle(fontSize: xLabelFontSize, color: secondaryTextColor);
      final hiStyle = TextStyle(
          fontSize: xLabelFontSize,
          color: primaryTextColor,
          fontWeight: FontWeight.w600);
      final n = xLabels.length;
      int step = (n / 8).ceil();
      if (step < 1) step = 1;

      // ✅ 修复：确保最后一个标签（如12月）总是显示
      final lastIndex = n - 1;
      for (int i = 0; i < n; i += step) {
        final lbl = xLabels[i];
        final tp = TextPainter(
          text: TextSpan(
              text: lbl,
              style: (highlightIndex != null && i == highlightIndex)
                  ? hiStyle
                  : baseStyle),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 60);
        final dxi = (i / (n - 1).clamp(1, 999)) * (size.width - 24) + 12;
        tp.paint(
            canvas, Offset(dxi - tp.width / 2, size.height - tp.height - 2));
      }

      // ✅ 如果最后一个索引没有被step覆盖，单独绘制它
      if (lastIndex % step != 0) {
        final lbl = xLabels[lastIndex];
        final tp = TextPainter(
          text: TextSpan(
              text: lbl,
              style: (highlightIndex != null && lastIndex == highlightIndex)
                  ? hiStyle
                  : baseStyle),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 60);
        final dxi =
            (lastIndex / (n - 1).clamp(1, 999)) * (size.width - 24) + 12;
        tp.paint(
            canvas, Offset(dxi - tp.width / 2, size.height - tp.height - 2));
      }
    }
  }

  String _fmt(double v) {
    if (v >= 10000) return '${(v / 10000).toStringAsFixed(1)}w';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return v.toInt().toString();
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.xLabels != xLabels ||
        oldDelegate.highlightIndex != highlightIndex ||
        oldDelegate.whiteBg != whiteBg ||
        oldDelegate.showGrid != showGrid ||
        oldDelegate.showDots != showDots ||
        oldDelegate.annotate != annotate ||
        oldDelegate.isDark != isDark;
  }
}

void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint,
    {double dashWidth = 5, double gapWidth = 3}) {
  final total = (p2 - p1).distance;
  final dir = (p2 - p1) / total;
  double drawn = 0;
  while (drawn < total) {
    final start = p1 + dir * drawn;
    final end = p1 + dir * (drawn + dashWidth).clamp(0, total);
    canvas.drawLine(start, end, paint);
    drawn += dashWidth + gapWidth;
  }
}

// ============================================================================
// 负债图表专用组件：DebtLineChart
// ============================================================================
//
// 用途：专门用于负债趋势图表，支持隐藏边缘的虚拟参考点
//
// 特性：
// - 基于LineChart实现，复用相同的绘制逻辑
// - 支持hideEdgePoints参数，隐藏首尾各2个数据点（虚拟参考点）
// - 保持原有LineChart不受影响
//
// 使用场景：
// - 负债图表需要添加虚拟最大值点来固定Y轴范围
// - 但不希望显示这些虚拟点的圆点标记
// ============================================================================

/// 负债图表专用的折线图组件
///
/// 在标准LineChart基础上增加了隐藏边缘点的功能
class DebtLineChart extends StatelessWidget {
  final List<double> values;
  final List<String> xLabels;
  final int? highlightIndex;
  final bool hideAmounts;
  final Color themeColor;
  final double lineWidth;
  final double dotRadius;
  final double cornerRadius;
  final double xLabelFontSize;
  final double yLabelFontSize;
  final bool isDark;
  final bool onlyShowChangingAnnotations;
  final bool whiteBg;
  final bool showGrid;
  final bool showDots;
  final bool annotate;
  final int edgePointsToHide; // 首尾各隐藏几个点（默认2个）
  final double? fixedMaxY; // 可选：固定Y轴最大值

  const DebtLineChart({
    super.key,
    required this.values,
    required this.xLabels,
    required this.highlightIndex,
    required this.hideAmounts,
    required this.themeColor,
    this.lineWidth = 2.0,
    this.dotRadius = 2.5,
    this.cornerRadius = 12,
    this.xLabelFontSize = 10,
    this.yLabelFontSize = 10,
    this.isDark = false,
    this.onlyShowChangingAnnotations = false,
    this.whiteBg = true,
    this.showGrid = false,
    this.showDots = true,
    this.annotate = true,
    this.edgePointsToHide = 2, // 默认隐藏首尾各2个点
    this.fixedMaxY, // 固定Y轴最大值
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _DebtLinePainter(
        values: values,
        xLabels: xLabels,
        highlightIndex: highlightIndex,
        hideAmounts: hideAmounts,
        themeColor: themeColor,
        lineWidth: lineWidth,
        dotRadius: dotRadius,
        cornerRadius: cornerRadius,
        xLabelFontSize: xLabelFontSize,
        yLabelFontSize: yLabelFontSize,
        isDark: isDark,
        onlyShowChangingAnnotations: onlyShowChangingAnnotations,
        whiteBg: whiteBg,
        showGrid: showGrid,
        showDots: showDots,
        annotate: annotate,
        edgePointsToHide: edgePointsToHide,
        fixedMaxY: fixedMaxY, // 传递fixedMaxY
      ),
    );
  }
}

/// 负债折线图的绘制器
///
/// 基于_LinePainter的逻辑，增加边缘点隐藏功能
class _DebtLinePainter extends CustomPainter {
  final List<double> values;
  final List<String> xLabels;
  final int? highlightIndex;
  final bool hideAmounts;
  final Color themeColor;
  final double lineWidth;
  final double dotRadius;
  final double cornerRadius;
  final double xLabelFontSize;
  final double yLabelFontSize;
  final bool isDark;
  final bool onlyShowChangingAnnotations;
  final bool whiteBg;
  final bool showGrid;
  final bool showDots;
  final bool annotate;
  final int edgePointsToHide;
  final double? fixedMaxY; // 固定Y轴最大值

  _DebtLinePainter({
    required this.values,
    required this.xLabels,
    required this.highlightIndex,
    required this.hideAmounts,
    required this.themeColor,
    required this.lineWidth,
    required this.dotRadius,
    required this.cornerRadius,
    required this.xLabelFontSize,
    required this.yLabelFontSize,
    required this.isDark,
    required this.onlyShowChangingAnnotations,
    required this.whiteBg,
    required this.showGrid,
    required this.showDots,
    required this.annotate,
    required this.edgePointsToHide,
    this.fixedMaxY, // 可选参数
  });

  Color get primaryTextColor =>
      isDark ? Colors.white : BeeTokens.primaryTextStatic;
  Color get secondaryTextColor =>
      isDark ? Colors.white70 : BeeTokens.secondaryTextStatic;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgPaint = Paint()
      ..color = whiteBg ? Colors.white : BeeTokens.dividerStatic;
    canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cornerRadius)), bgPaint);

    if (showGrid) {
      final gridPaint = Paint()
        ..color = BeeTokens.dividerStatic
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      const rows = 4;
      for (int i = 1; i <= rows; i++) {
        final y = size.height * i / (rows + 1);
        canvas.drawLine(Offset(8, y), Offset(size.width - 8, y), gridPaint);
      }
    }

    if (values.isEmpty) return;

    final allValues = <double>[...values];
    // ✨ 使用fixedMaxY（如果提供）代替自动计算的最大值
    final maxV = fixedMaxY ?? allValues.reduce(math.max);
    final minV = 0.0; // 负债图表Y轴始终从0开始
    final nonZeroVals = values.where((v) => v != 0).toList();
    final avgV = nonZeroVals.isEmpty
        ? 0.0
        : nonZeroVals.reduce((a, b) => a + b) / nonZeroVals.length;

    final span = (maxV - minV).abs();
    final bottomPadding = 20.0;
    final topPadding = 12.0;
    double yFor(double v) {
      if (span == 0) return size.height / 2;
      final t = (v - minV) / span;
      return topPadding + (1 - t) * (size.height - topPadding - bottomPadding);
    }

    final dx = (size.width - 24) / (values.length - 1).clamp(1, 999);
    Offset pointFor(int i) => Offset(12 + i * dx, yFor(values[i]));

    final allPoints = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      allPoints.add(pointFor(i));
    }

    // ✨ 收集非零且非边缘虚拟点的索引
    final nzIndices = <int>[];
    for (int i = 0; i < values.length; i++) {
      if (values[i] != 0) {
        // 检查是否是边缘虚拟点（首尾各edgePointsToHide个）
        final isEdgePoint =
            i < edgePointsToHide || i >= values.length - edgePointsToHide;
        if (!isEdgePoint) {
          nzIndices.add(i);
        }
      }
    }

    final line = Paint()
      ..color = themeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = lineWidth
      ..isAntiAlias = true;

    // ✨ 绘制平滑曲线：只连接非边缘虚拟点
    // 边缘虚拟点仅用于Y轴范围计算，不参与折线绘制
    if (nzIndices.isNotEmpty) {
      final nonZeroPoints = nzIndices.map((i) => pointFor(i)).toList();

      if (nonZeroPoints.length >= 2) {
        final path = Path()
          ..moveTo(nonZeroPoints.first.dx, nonZeroPoints.first.dy);

        for (int i = 0; i < nonZeroPoints.length - 1; i++) {
          final p0 = nonZeroPoints[i];
          final p1 = nonZeroPoints[i + 1];
          final controlPoint1 = Offset(p0.dx + (p1.dx - p0.dx) / 3, p0.dy);
          final controlPoint2 = Offset(p0.dx + (p1.dx - p0.dx) * 2 / 3, p1.dy);
          path.cubicTo(controlPoint1.dx, controlPoint1.dy, controlPoint2.dx,
              controlPoint2.dy, p1.dx, p1.dy);
        }

        canvas.drawPath(path, line);

        // ✨ 渐变填充：也只填充非边缘点的区域
        final fillPath = Path.from(path);
        fillPath.lineTo(nonZeroPoints.last.dx, size.height - bottomPadding);
        fillPath.lineTo(nonZeroPoints.first.dx, size.height - bottomPadding);
        fillPath.close();

        final gradient = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            themeColor.withOpacity(0.2),
            themeColor.withOpacity(0.05),
          ],
        );

        final fillPaint = Paint()
          ..shader = gradient.createShader(rect)
          ..style = PaintingStyle.fill;

        canvas.drawPath(fillPath, fillPaint);
      } else if (nonZeroPoints.length == 1) {
        // 只有一个非边缘点
        canvas.drawCircle(nonZeroPoints.first, dotRadius, line);
      }
    }

    // ✨ 绘制圆点：只在值变化时显示（首尾和变化点）
    if (showDots) {
      final dot = Paint()..color = themeColor;

      // 与标注逻辑一致：只在值变化时显示圆点
      for (int idx = 0; idx < nzIndices.length; idx++) {
        final i = nzIndices[idx];
        bool shouldShow = false;

        if (idx == 0) {
          shouldShow = true; // 第一个点
        } else if (idx == nzIndices.length - 1) {
          shouldShow = true; // 最后一个点
        } else {
          // 中间的点：只在值变化时显示
          final prevIndex = nzIndices[idx - 1];
          final nextIndex = nzIndices[idx + 1];
          if (values[i] != values[prevIndex] ||
              values[i] != values[nextIndex]) {
            shouldShow = true;
          }
        }

        if (shouldShow) {
          canvas.drawCircle(allPoints[i], dotRadius, dot);
        }
      }
    }

    // Y轴线
    final axisPaint = Paint()
      ..color = BeeTokens.dividerStatic
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(8, topPadding),
        Offset(8, size.height - bottomPadding), axisPaint);

    // 平均线
    final avgY = yFor(avgV);
    final avgLinePaint = Paint()
      ..color = BeeTokens.secondaryTextStatic.withValues(alpha: 0.55)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    _drawDashedLine(
        canvas, Offset(8, avgY), Offset(size.width - 8, avgY), avgLinePaint,
        dashWidth: 6, gapWidth: 4);

    // ✨ 数值标注：只标注非边缘虚拟点
    if (annotate) {
      final textStyle =
          TextStyle(fontSize: yLabelFontSize - 1, color: themeColor);

      if (onlyShowChangingAnnotations) {
        for (int idx = 0; idx < nzIndices.length; idx++) {
          final i = nzIndices[idx];
          bool shouldShow = false;

          if (idx == 0) {
            shouldShow = true;
          } else if (idx == nzIndices.length - 1) {
            shouldShow = true;
          } else {
            final prevIndex = nzIndices[idx - 1];
            final nextIndex = nzIndices[idx + 1];
            if (values[i] != values[prevIndex] ||
                values[i] != values[nextIndex]) {
              shouldShow = true;
            }
          }

          if (shouldShow) {
            final displayText = hideAmounts ? '**' : _fmt(values[i]);
            final tp = TextPainter(
              text: TextSpan(text: displayText, style: textStyle),
              textDirection: TextDirection.ltr,
            )..layout(maxWidth: 60);
            final pos = allPoints[i] + const Offset(0, -10);
            tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height));
          }
        }
      } else {
        for (final i in nzIndices) {
          final displayText = hideAmounts ? '**' : _fmt(values[i]);
          final tp = TextPainter(
            text: TextSpan(text: displayText, style: textStyle),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: 60);
          final pos = allPoints[i] + const Offset(0, -10);
          tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height));
        }
      }
    }

    // ✨ X轴标签：跳过边缘空标签，只绘制实际数据对应的标签
    if (xLabels.isNotEmpty) {
      final baseStyle =
          TextStyle(fontSize: xLabelFontSize, color: secondaryTextColor);
      final hiStyle = TextStyle(
          fontSize: xLabelFontSize,
          color: primaryTextColor,
          fontWeight: FontWeight.w600);

      // 跳过首尾各edgePointsToHide个空标签
      final actualLabels = xLabels
          .skip(edgePointsToHide)
          .take(xLabels.length - edgePointsToHide * 2)
          .toList();
      final n = actualLabels.length;

      if (n > 0) {
        int step = (n / 8).ceil();
        if (step < 1) step = 1;

        for (int i = 0; i < n; i += step) {
          final lbl = actualLabels[i];
          if (lbl.isEmpty) continue; // 跳过空标签

          final tp = TextPainter(
            text: TextSpan(
                text: lbl,
                style: (highlightIndex != null &&
                        i + edgePointsToHide == highlightIndex)
                    ? hiStyle
                    : baseStyle),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: 60);

          // 计算X位置时要考虑实际数据在整体中的偏移
          final actualDataIndex = i + edgePointsToHide;
          final totalPoints = xLabels.length;
          final dxi = (actualDataIndex / (totalPoints - 1).clamp(1, 999)) *
                  (size.width - 24) +
              12;
          tp.paint(
              canvas, Offset(dxi - tp.width / 2, size.height - tp.height - 2));
        }
      }
    }
  }

  String _fmt(double v) {
    if (v >= 10000) return '${(v / 10000).toStringAsFixed(1)}w';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return v.toInt().toString();
  }

  @override
  bool shouldRepaint(covariant _DebtLinePainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.xLabels != xLabels ||
        oldDelegate.highlightIndex != highlightIndex;
  }
}
