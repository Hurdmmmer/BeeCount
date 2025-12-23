import 'package:flutter/material.dart';
import 'dart:ui';

/// 动画数字组件
/// 当数值变化时，会以动画形式过渡到新数值
class AnimatedNumber extends StatelessWidget {
  /// 要显示的数值
  final double value;

  /// 小数位数
  final int decimals;

  /// 动画时长
  final Duration duration;

  /// 文字样式
  final TextStyle? style;

  /// 是否显示正负号
  final bool signed;

  /// 前缀（如货币符号）
  final String? prefix;

  /// 后缀
  final String? suffix;

  /// 动画曲线
  final Curve curve;

  const AnimatedNumber({
    super.key,
    required this.value,
    this.decimals = 0,
    this.duration = const Duration(milliseconds: 800),
    this.style,
    this.signed = false,
    this.prefix,
    this.suffix,
    this.curve = Curves.easeOutQuart,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: value),
      duration: duration,
      curve: curve,
      builder: (context, animatedValue, child) {
        // 格式化数值
        String formattedValue = _formatNumber(animatedValue);

        // 添加符号
        if (signed && animatedValue > 0) {
          formattedValue = '+$formattedValue';
        } else if (signed && animatedValue < 0) {
          formattedValue = formattedValue; // 负号已包含
        }

        // 添加前后缀
        if (prefix != null) {
          formattedValue = '$prefix$formattedValue';
        }
        if (suffix != null) {
          formattedValue = '$formattedValue$suffix';
        }

        return Text(
          formattedValue,
          style: style?.copyWith(
            fontFeatures: [const FontFeature.tabularFigures()], // 等宽数字
          ),
        );
      },
    );
  }

  String _formatNumber(double value) {
    if (decimals == 0) {
      return value.round().toString();
    }
    return value.toStringAsFixed(decimals);
  }
}

/// 金额动画组件（带千分位分隔符）
class AnimatedAmount extends StatelessWidget {
  /// 金额数值
  final double amount;

  /// 小数位数
  final int decimals;

  /// 动画时长
  final Duration duration;

  /// 文字样式
  final TextStyle? style;

  /// 是否显示正负号
  final bool signed;

  /// 货币符号
  final String currencySymbol;

  /// 动画曲线
  final Curve curve;

  const AnimatedAmount({
    super.key,
    required this.amount,
    this.decimals = 2,
    this.duration = const Duration(milliseconds: 800),
    this.style,
    this.signed = false,
    required this.currencySymbol,
    this.curve = Curves.easeOutQuart,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: amount),
      duration: duration,
      curve: curve,
      builder: (context, animatedValue, child) {
        String formattedAmount = _formatAmount(animatedValue);

        // 添加符号
        if (signed && animatedValue > 0) {
          formattedAmount = '+$currencySymbol$formattedAmount';
        } else if (signed && animatedValue < 0) {
          formattedAmount = '$currencySymbol$formattedAmount';
        } else {
          formattedAmount = '$currencySymbol$formattedAmount';
        }

        return Text(
          formattedAmount,
          style: style?.copyWith(
            fontFeatures: [const FontFeature.tabularFigures()], // 等宽数字
          ),
        );
      },
    );
  }

  String _formatAmount(double value) {
    // 分离整数和小数部分
    final intValue = value.abs().floor();
    final decimalValue = value.abs() - intValue;

    // 添加千分位分隔符
    String intStr = intValue.toString();
    final buffer = StringBuffer();

    for (int i = 0; i < intStr.length; i++) {
      if (i > 0 && (intStr.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(intStr[i]);
    }

    // 添加小数部分
    if (decimals > 0) {
      final decimalStr = (decimalValue *
              (decimals == 1
                  ? 10
                  : decimals == 2
                      ? 100
                      : 1000))
          .round()
          .toString()
          .padLeft(decimals, '0');
      return '${value < 0 ? '-' : ''}${buffer.toString()}.$decimalStr';
    }

    return '${value < 0 ? '-' : ''}${buffer.toString()}';
  }
}
