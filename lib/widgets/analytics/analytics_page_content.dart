import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers.dart';
import '../../styles/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/analytics_calculator.dart';
import '../../widgets/biz/app_empty.dart';
import '../../widgets/biz/section_card.dart';
import '../../widgets/charts/line_chart.dart';
import '../../widgets/charts/animated_line_chart.dart';
import './analytics_summary.dart';
import './category_ranking_card.dart';
import '../../utils/currencies.dart';

/// Analytics页面通用内容组件
///
/// 用于渲染所有4个分类页面的共享UI：汇总卡片、图表、分类排行
class AnalyticsPageContent extends ConsumerWidget {
  final String pageType;
  final String scope;
  final bool localHeaderDismissed;
  final dynamic seriesRaw;
  final List<({int? id, String name, String? icon, double total})> catData;
  final int txCount;
  final double sum;
  final DateTime start;
  final DateTime end;
  final DateTime selMonth;
  final dynamic incomeSeriesData;
  final dynamic expenseSeriesData;
  final double? incomeSum;
  final double? expenseSum;
  final dynamic debtSeriesData;
  final double? debtSum;
  final bool isLoading;

  const AnalyticsPageContent({
    super.key,
    required this.pageType,
    required this.scope,
    required this.localHeaderDismissed,
    required this.seriesRaw,
    required this.catData,
    required this.txCount,
    required this.sum,
    required this.start,
    required this.end,
    required this.selMonth,
    this.incomeSeriesData,
    this.expenseSeriesData,
    this.incomeSum,
    this.expenseSum,
    this.debtSeriesData,
    this.debtSum,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    // 获取当前账本信息
    final ledgerAsync = ref.watch(currentLedgerProvider);
    final currencyCode = ledgerAsync.when(
      data: (ledger) => ledger?.currency ?? 'CNY',
      loading: () => 'CNY',
      error: (_, __) => 'CNY',
    );
    final currencySymbol = getCurrencySymbol(currencyCode);

    // 统一取数列的数值数组（用于空数据判断）
    List<double> valuesOnly() {
      if (seriesRaw is List<({DateTime day, double total})>) {
        return (seriesRaw as List<({DateTime day, double total})>)
            .map((e) => e.total)
            .toList();
      }
      if (seriesRaw is List<({DateTime month, double total})>) {
        return (seriesRaw as List<({DateTime month, double total})>)
            .map((e) => e.total)
            .toList();
      }
      if (seriesRaw is List<({int year, double total})>) {
        return (seriesRaw as List<({int year, double total})>)
            .map((e) => e.total)
            .toList();
      }
      return const <double>[];
    }

    final vals = valuesOnly();
    final allZero = vals.isEmpty || vals.every((v) => v == 0);

    // ✅ 优先处理loading状态，避免显示空数据提示闪烁
    if (isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(),
        ),
      );
    }

    // 空数据状态判断
    // ✨ allanalytics页面：如果有负债数据，即使收支为0也要显示
    final hasDebtData = pageType == 'allanalytics' && (debtSum ?? 0) > 0;
    if (!hasDebtData && (txCount == 0 || (sum == 0 && allZero))) {
      final headerDismissed =
          (ref.watch(analyticsHeaderHintDismissedProvider).asData?.value ??
                  false) ||
              localHeaderDismissed;
      return ListView(padding: const EdgeInsets.all(16), children: [
        AppEmpty(
          text: AppLocalizations.of(context).commonEmpty,
          subtext: AppLocalizations.of(context).analyticsNoDataSubtext,
        ),
        const SizedBox(height: 16),
        if (!headerDismissed)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.info_outline,
                  size: 14, color: BeeTokens.textSecondary(context)),
              const SizedBox(width: 6),
              Text(AppLocalizations.of(context).analyticsTipHeader,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: BeeTokens.textSecondary(context))),
            ],
          ),
      ]);
    }

    // 过滤数据：只显示到当前时间的数据
    final filteredSeriesRaw = () {
      if (seriesRaw is List<({DateTime day, double total})>) {
        return seriesRaw as List<({DateTime day, double total})>;
      }
      if (seriesRaw is List<({DateTime month, double total})>) {
        // ✅ 月视图：显示全年12个月，包括当前月份12月
        // 不进行过滤，数据库返回什么就显示什么
        return seriesRaw as List<({DateTime month, double total})>;
      }
      if (seriesRaw is List<({int year, double total})>) {
        // 年视图：确保当前年份在最右边
        final allYears = (seriesRaw as List<({int year, double total})>)
            .where((e) => e.year <= now.year)
            .toList();

        // 始终显示10年，当前年份在最右边
        final targetYearCount = 10;
        if (allYears.length < targetYearCount) {
          // 需要在前面填充空数据
          final startYear = now.year - targetYearCount + 1;
          final paddedYears = <({int year, double total})>[];

          for (int year = startYear; year <= now.year; year++) {
            final existing =
                allYears.cast<({int year, double total})?>().firstWhere(
                      (e) => e?.year == year,
                      orElse: () => null,
                    );
            paddedYears.add(existing ?? (year: year, total: 0.0));
          }
          return paddedYears;
        } else if (allYears.length > targetYearCount) {
          // 只保留最近10年
          return allYears.sublist(allYears.length - targetYearCount);
        }
        return allYears;
      }
      return seriesRaw as List<({DateTime day, double total})>;
    }();

    // 转换为折线值数组
    final values = () {
      List<double> dailyValues;
      if (filteredSeriesRaw is List<({DateTime day, double total})>) {
        dailyValues = (filteredSeriesRaw).map((e) => e.total).toList();
      } else if (filteredSeriesRaw is List<({DateTime month, double total})>) {
        dailyValues = (filteredSeriesRaw).map((e) => e.total).toList();
      } else if (filteredSeriesRaw is List<({int year, double total})>) {
        dailyValues = (filteredSeriesRaw).map((e) => e.total).toList();
      } else {
        return const <double>[];
      }

      // 结余/对比页面特殊处理：转换为累计
      if ((pageType == 'balance' || pageType == 'allanalytics') &&
          dailyValues.isNotEmpty) {
        final cumulative = <double>[];
        double runningSum = 0;
        for (var value in dailyValues) {
          if (pageType == 'balance') {
            // 结余：连续累计
            if (value != 0) runningSum += value;
            cumulative.add(runningSum);
          } else {
            // 对比：仅在有数据点时显示累计值
            if (value > 0) runningSum += value;
            cumulative.add(value > 0 ? runningSum : 0);
          }
        }
        return cumulative;
      }

      return dailyValues;
    }();

    // 副线数据处理：仅对比模式使用（显示累计收入）
    final secondaryValues = pageType == 'allanalytics' &&
            incomeSeriesData != null
        ? (() {
            List<double> dailyIncomeValues;

            if (incomeSeriesData is List<({DateTime day, double total})>) {
              dailyIncomeValues =
                  (incomeSeriesData as List<({DateTime day, double total})>)
                      .map((e) => e.total)
                      .toList();
            } else if (incomeSeriesData
                is List<({DateTime month, double total})>) {
              final isCurrentYear = selMonth.year == now.year;
              final filtered = isCurrentYear
                  ? (incomeSeriesData as List<({DateTime month, double total})>)
                      .where((e) => e.month.month <= now.month)
                      .toList()
                  : incomeSeriesData as List<({DateTime month, double total})>;
              dailyIncomeValues = filtered.map((e) => e.total).toList();
            } else if (incomeSeriesData is List<({int year, double total})>) {
              final filtered =
                  (incomeSeriesData as List<({int year, double total})>)
                      .where((e) => e.year <= now.year)
                      .toList();
              dailyIncomeValues = filtered.map((e) => e.total).toList();
            } else {
              return <double>[];
            }

            // 补齐数据长度
            final expenseLength = values.length;
            while (dailyIncomeValues.length < expenseLength) {
              dailyIncomeValues.insert(0, 0);
            }

            // 转换为累计收入
            if (dailyIncomeValues.isNotEmpty) {
              final cumulative = <double>[];
              double runningSum = 0;
              for (var value in dailyIncomeValues) {
                if (value > 0) runningSum += value;
                cumulative.add(value > 0 ? runningSum : 0);
              }

              // 在最后一次支出的日期添加收入终点
              if (runningSum > 0 && cumulative.length == values.length) {
                int lastExpenseIndex = -1;
                for (int i = values.length - 1; i >= 0; i--) {
                  if (values[i] != 0) {
                    lastExpenseIndex = i;
                    break;
                  }
                }
                if (lastExpenseIndex >= 0 &&
                    cumulative[lastExpenseIndex] == 0) {
                  cumulative[lastExpenseIndex] = runningSum;
                }
              }

              return cumulative;
            }

            return dailyIncomeValues;
          })()
        : null;

    // X轴标签
    final xLabels = () {
      if (filteredSeriesRaw is List<({DateTime day, double total})>) {
        return (filteredSeriesRaw)
            .map((e) => e.day.day.toString())
            .toList(growable: false);
      }
      if (filteredSeriesRaw is List<({DateTime month, double total})>) {
        return (filteredSeriesRaw)
            .map((e) => AppLocalizations.of(context)
                .homeMonth(e.month.month.toString().padLeft(2, '0')))
            .toList(growable: false);
      }
      if (filteredSeriesRaw is List<({int year, double total})>) {
        return (filteredSeriesRaw)
            .map((e) => e.year.toString())
            .toList(growable: false);
      }
      return const <String>[];
    }();

    // 高亮当前时间点
    int? highlightIndex;
    if (scope == 'day' &&
        filteredSeriesRaw is List<({DateTime day, double total})>) {
      final today = DateTime.now();
      if (today.year == selMonth.year && today.month == selMonth.month) {
        highlightIndex = today.day - 1;
      }
    } else if (scope == 'month' &&
        filteredSeriesRaw is List<({DateTime month, double total})>) {
      // 月视图：高亮当前月份
      final today = DateTime.now();
      if (today.year == selMonth.year) {
        highlightIndex = today.month - 1;
      }
    } else if (scope == 'year' &&
        filteredSeriesRaw is List<({int year, double total})>) {
      // 年视图：高亮当前年份
      final today = DateTime.now();
      final currentYear = today.year;
      highlightIndex =
          filteredSeriesRaw.indexWhere((e) => e.year == currentYear);
      if (highlightIndex == -1) highlightIndex = null;
    }

    final hide = ref.watch(hideAmountsProvider);

    // 颜色
    bool isIncome = pageType == 'income';
    bool isExpense = pageType == 'expense' || pageType == 'allanalytics';
    final themeColor = isIncome
        ? Colors.green
        : isExpense
            ? Colors.red
            : (pageType == 'balance'
                ? (sum > 0 ? Colors.green.shade600 : Colors.red.shade600)
                : Theme.of(context).colorScheme.primary);

    // 构建UI
    return ListView(
      key: PageStorageKey<String>('analytics_content_$pageType'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        // ✅ 在ListView内部显示loading状态，避免替换整个widget
        if (isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        // 只有非loading时才显示数据
        else ...[
          // 汇总信息卡片
          SectionCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: () {
              final key = ValueKey('$pageType-$scope');
              return AnalyticsSummary(
                key: key,
                scope: scope,
                currencySymbol: currencySymbol,
                isExpense: pageType == 'expense',
                isBalance: pageType == 'balance',
                isSummary: pageType == 'allanalytics',
                total: sum,
                avg: AnalyticsCalculator.computeAverage(
                    filteredSeriesRaw, scope),
                txCount: pageType == 'expense' || pageType == 'income'
                    ? txCount
                    : null,
                expenseTotal:
                    pageType == 'allanalytics' ? (expenseSum ?? 0) : null,
                incomeTotal:
                    pageType == 'allanalytics' ? (incomeSum ?? 0) : null,
                expenseAvg: pageType == 'allanalytics'
                    ? AnalyticsCalculator.computeAverage(
                        expenseSeriesData, scope)
                    : null,
                incomeAvg: pageType == 'allanalytics'
                    ? AnalyticsCalculator.computeAverage(
                        incomeSeriesData, scope)
                    : null,
                expenseColor: Colors.red.shade600,
                incomeColor: Colors.green,
              );
            }(),
          ),
          const SizedBox(height: 10),

          // 图表卡片
          SectionCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              height: 240,
              child: AnimatedLineChart(
                // ✨ 关键：使用稳定的key保持State，这样Y轴范围才能累积
                key: PageStorageKey<String>('chart_$pageType'),
                values: values,
                secondaryValues: secondaryValues,
                secondaryColor:
                    pageType == 'allanalytics' ? Colors.green : null,
                xLabels: xLabels,
                highlightIndex: highlightIndex,
                hideAmounts: hide,
                themeColor: themeColor,
                lineWidth: BeeChartTokens.lineWidth,
                dotRadius: BeeChartTokens.dotRadius,
                cornerRadius: BeeChartTokens.cornerRadius,
                xLabelFontSize: BeeChartTokens.xLabelFontSize,
                yLabelFontSize: BeeChartTokens.yLabelFontSize,
                onlyShowChangingAnnotations: pageType == 'balance',
                showHint: false,
                whiteBg: !BeeTokens.isDark(context),
                isDark: BeeTokens.isDark(context),
                showGrid: false,
                showDots: true,
                annotate: true,
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ✨ 负债图表（仅在全部页面显示）
          if (pageType == 'allanalytics' &&
              debtSeriesData != null &&
              (debtSum ?? 0) > 0) ...[
            // 负债图表卡片
            SectionCard(
              margin: EdgeInsets.zero,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Text(
                      AppLocalizations.of(context).debt,
                      style: BeeTextTokens.title(context),
                    ),
                  ),

                  // 图表
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: SizedBox(
                      height: 240,
                      child: () {
                        // 转换负债数据为图表数值数组
                        final debtValues = () {
                          if (debtSeriesData
                              is List<({DateTime day, double total})>) {
                            // 过滤当前时间之前的数据
                            return (debtSeriesData
                                    as List<({DateTime day, double total})>)
                                .map((e) => e.total)
                                .toList();
                          } else if (debtSeriesData
                              is List<({DateTime month, double total})>) {
                            final isCurrentYear = selMonth.year == now.year;
                            final filtered = isCurrentYear
                                ? (debtSeriesData as List<
                                        ({DateTime month, double total})>)
                                    .where((e) => e.month.month <= now.month)
                                    .toList()
                                : debtSeriesData
                                    as List<({DateTime month, double total})>;
                            return filtered.map((e) => e.total).toList();
                          } else if (debtSeriesData
                              is List<({int year, double total})>) {
                            final filtered = (debtSeriesData
                                    as List<({int year, double total})>)
                                .where((e) => e.year <= now.year)
                                .toList();
                            return filtered.map((e) => e.total).toList();
                          }
                          return <double>[];
                        }();

                        // X轴标签（与收支图表相同）
                        final debtXLabels = xLabels;

                        // ✨ 计算固定Y轴最大值（负债的1.4倍），使负债线显示在约71%高度
                        final maxDebt = debtValues.isEmpty
                            ? 0.0
                            : debtValues.reduce((a, b) => a > b ? a : b);
                        final fixedMaxY = maxDebt * 1.4;

                        // ✨ 使用DebtLineChart，传递fixedMaxY参数固定Y轴范围
                        // 不添加虚拟数据点，避免左右留白问题
                        return DebtLineChart(
                          values: debtValues, // 直接使用原始数据
                          xLabels: debtXLabels, // 直接使用原始标签
                          highlightIndex: highlightIndex,
                          hideAmounts: hide,
                          themeColor: Theme.of(context).colorScheme.primary,
                          lineWidth: BeeChartTokens.lineWidth,
                          dotRadius: BeeChartTokens.dotRadius,
                          cornerRadius: BeeChartTokens.cornerRadius,
                          xLabelFontSize: BeeChartTokens.xLabelFontSize,
                          yLabelFontSize: BeeChartTokens.yLabelFontSize,
                          whiteBg: !BeeTokens.isDark(context),
                          isDark: BeeTokens.isDark(context),
                          showGrid: false,
                          showDots: true,
                          annotate: true,
                          onlyShowChangingAnnotations: true,
                          edgePointsToHide: 0, // 不需要隐藏边缘点
                          fixedMaxY: fixedMaxY, // 固定Y轴最大值
                        );
                      }(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          // ✨ 添加分类排名卡片（仅在收入/支出页面显示）
          if (pageType != 'balance' && pageType != 'allanalytics')
            CategoryRankingCard(
              catData: catData,
              currencySymbol: currencySymbol,
              sum: sum,
              start: start,
              end: end,
              scope: scope,
              selMonth: selMonth,
            ),
        ], // ✅ 结束else分支
      ],
    ); // 闭合 GestureDetector
  }
}
