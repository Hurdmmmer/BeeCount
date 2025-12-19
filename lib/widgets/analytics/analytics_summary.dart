import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../styles/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../biz/amount_text.dart';

/// ✨ 汇总信息卡片 - 大数据卡片风格
/// 固定高度140px，居中显示，金额突出
class AnalyticsSummary extends ConsumerWidget {
  final String scope; // month/year/all
  final bool isExpense;
  final double total;
  final double avg;
  final bool isSummary; // 汇总视角
  final double? expenseTotal; // 汇总视角的支出总额
  final double? incomeTotal; // 汇总视角的收入总额
  final double? expenseAvg; // 汇总视角的支出平均值
  final double? incomeAvg; // 汇总视角的收入平均值
  final bool showExpense; // 是否显示支出信息
  final bool showIncome; // 是否显示收入信息
  final Color? expenseColor; // 支出颜色
  final Color? incomeColor; // 收入颜色
  final bool isBalance; // 是否是结余视角
  final int? txCount; // 交易笔数（单一视图使用）
  final int? expenseTxCount; // 支出交易笔数（汇总视图使用）
  final int? incomeTxCount; // 收入交易笔数（汇总视图使用）

  const AnalyticsSummary({
    super.key,
    required this.scope,
    required this.isExpense,
    required this.total,
    required this.avg,
    this.isSummary = false,
    this.expenseTotal,
    this.incomeTotal,
    this.expenseAvg,
    this.incomeAvg,
    this.showExpense = true,
    this.showIncome = true,
    this.expenseColor,
    this.incomeColor,
    this.isBalance = false,
    this.txCount,
    this.expenseTxCount,
    this.incomeTxCount,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    String avgLabel;
    switch (scope) {
      case 'month':
        avgLabel = l10n.analyticsMonthlyAvg;
        break;
      case 'year':
        avgLabel = l10n.analyticsYearlyAvg;
        break;
      case 'day':
      default:
        avgLabel = l10n.analyticsDailyAvg;
    }

    // ✨ 紧凑布局容器：从140px降至70px
    return SizedBox(
      height: 70,
      child: isSummary
          ? _buildSummaryView(context, l10n, avgLabel)
          : _buildSingleView(context, l10n, avgLabel),
    );
  }

  /// 单一视图（收入/支出/结余）
  /// 结余页面：2列布局（总额+平均）
  /// 其他页面：3列布局（总额+平均+笔数）
  Widget _buildSingleView(
      BuildContext context, AppLocalizations l10n, String avgLabel) {
    final titleWord = isBalance
        ? l10n.analyticsBalance
        : (isExpense ? l10n.analyticsExpense : l10n.analyticsIncome);
    final color = isBalance
        ? (total >= 0 ? Colors.green.shade600 : Colors.red.shade600)
        : (isExpense
            ? (expenseColor ?? Colors.orange.shade700)
            : (incomeColor ?? Colors.green.shade600));

    // ✨ 结余页面：2列布局
    if (isBalance) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 列1：主要数据（总额）
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  l10n.analyticsTotal(titleWord),
                  style: TextStyle(
                    fontSize: 11,
                    color: BeeTokens.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 4),
                AmountText(
                  value: total,
                  signed: false,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // 分割线
          Container(
            width: 1,
            height: 40,
            color: BeeTokens.textTertiary(context).withValues(alpha: 0.2),
          ),

          const SizedBox(width: 8),

          // 列2：日均数据
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  l10n.analyticsAverage(avgLabel),
                  style: TextStyle(
                    fontSize: 11,
                    color: BeeTokens.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 4),
                AmountText(
                  value: avg,
                  signed: false,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: BeeTokens.textSecondary(context),
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // ✨ 支出/收入页面：3列布局
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 列1：主要数据（总额）
        Expanded(
          flex: 2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                l10n.analyticsTotal(titleWord),
                style: TextStyle(
                  fontSize: 11,
                  color: BeeTokens.textSecondary(context),
                ),
              ),
              const SizedBox(height: 4),
              AmountText(
                value: total,
                signed: false,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: color,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        // 分割线1
        Container(
          width: 1,
          height: 40,
          color: BeeTokens.textTertiary(context).withValues(alpha: 0.2),
        ),

        const SizedBox(width: 8),

        // 列2：日均数据
        Expanded(
          flex: 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                l10n.analyticsAverage(avgLabel),
                style: TextStyle(
                  fontSize: 11,
                  color: BeeTokens.textSecondary(context),
                ),
              ),
              const SizedBox(height: 4),
              AmountText(
                value: avg,
                signed: false,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: BeeTokens.textSecondary(context),
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        // 分割线2
        Container(
          width: 1,
          height: 40,
          color: BeeTokens.textTertiary(context).withValues(alpha: 0.2),
        ),

        const SizedBox(width: 8),

        // 列3：辅助信息（交易笔数）
        Expanded(
          flex: 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                l10n.analyticsTransactionCount,
                style: TextStyle(
                  fontSize: 11,
                  color: BeeTokens.textSecondary(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${txCount ?? 0}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: BeeTokens.textSecondary(context),
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 汇总视图（全部模式）- 3列紧凑布局
  Widget _buildSummaryView(
      BuildContext context, AppLocalizations l10n, String avgLabel) {
    final expense = expenseTotal ?? 0.0;
    final income = incomeTotal ?? 0.0;
    final balance = income - expense;
    final expenseAvgValue = expenseAvg ?? 0.0;
    final incomeAvgValue = incomeAvg ?? 0.0;

    final incomeColorValue = incomeColor ?? Colors.green.shade600;
    final expenseColorValue = expenseColor ?? Colors.orange.shade700;
    final balanceColor =
        balance >= 0 ? Colors.green.shade600 : Colors.red.shade600;

    // ✨ 方案A：单行3列布局 - 居中对齐
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 列1：支出 + 日均
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                l10n.analyticsTotalExpense,
                style: TextStyle(
                  fontSize: 10,
                  color: BeeTokens.textSecondary(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              AmountText(
                value: expense,
                signed: false,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: expenseColorValue,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.analyticsAvgExpense(avgLabel),
                style: TextStyle(
                  fontSize: 9,
                  color: BeeTokens.textTertiary(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              AmountText(
                value: expenseAvgValue,
                signed: false,
                style: TextStyle(
                  fontSize: 9,
                  color: BeeTokens.textTertiary(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        // 分割线1
        Container(
          width: 1,
          height: 40,
          color: BeeTokens.textTertiary(context).withValues(alpha: 0.2),
        ),

        const SizedBox(width: 8),

        // 列2：收入 + 日均
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                l10n.analyticsTotalIncome,
                style: TextStyle(
                  fontSize: 10,
                  color: BeeTokens.textSecondary(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              AmountText(
                value: income,
                signed: false,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: incomeColorValue,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.analyticsAvgIncome(avgLabel),
                style: TextStyle(
                  fontSize: 9,
                  color: BeeTokens.textTertiary(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              AmountText(
                value: incomeAvgValue,
                signed: false,
                style: TextStyle(
                  fontSize: 9,
                  color: BeeTokens.textTertiary(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        // 分割线2
        Container(
          width: 1,
          height: 40,
          color: BeeTokens.textTertiary(context).withValues(alpha: 0.2),
        ),

        const SizedBox(width: 8),

        // 列3：结余（无日均）
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                l10n.analyticsBalance,
                style: TextStyle(
                  fontSize: 10,
                  color: BeeTokens.textSecondary(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              AmountText(
                value: balance,
                signed: false,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: balanceColor,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
