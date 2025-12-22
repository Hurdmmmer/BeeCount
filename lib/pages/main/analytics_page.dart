import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// wheel_date_picker exported via ui barrel
import '../../widgets/biz/biz.dart';
import '../../styles/tokens.dart';
import '../../providers.dart';
import '../../widgets/ui/ui.dart';
import '../../widgets/charts/line_chart.dart';
import '../../widgets/analytics/analytics_summary.dart';
import '../../widgets/analytics/category_rank_row.dart';
import '../../l10n/app_localizations.dart';
import '../../services/export/share_poster_service.dart';
import '../../styles/capsule_theme.dart';

/// 分析页面
class AnalyticsPage extends ConsumerStatefulWidget {
  const AnalyticsPage({super.key});

  @override
  ConsumerState<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends ConsumerState<AnalyticsPage> {
  String _scope = 'day'; // day | month | year
  String _type = 'expense'; // expense | income | balance | allanalytics
  final bool _localHeaderDismissed = false; // 本地快速隐藏，实际持久化在 provider 中

  PageController? _pageController;
  final List<String> _typeOptions = [
    'expense',
    'income',
    'balance',
    'allanalytics'
  ];

  @override
  void initState() {
    super.initState();
    final initialIndex = _typeOptions.indexOf(_type);
    _pageController = PageController(initialPage: initialIndex);

    // ✅ 预加载所有3个scope的数据，确保切换时不需要重新加载
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ledgerId = ref.read(currentLedgerIdProvider);
      final selMonth = ref.read(selectedMonthProvider);

      // 预加载日/月/年三个视图的数据
      ref.read(analyticsDataProvider((
        ledgerId: ledgerId,
        scope: 'day',
        selectedMonth: selMonth,
      )));
      ref.read(analyticsDataProvider((
        ledgerId: ledgerId,
        scope: 'month',
        selectedMonth: selMonth,
      )));
      ref.read(analyticsDataProvider((
        ledgerId: ledgerId,
        scope: 'year',
        selectedMonth: selMonth,
      )));
    });
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  // 自定义动画方法（用户推荐方案）
  // 不使用 reverse，而是通过计算像素位移来模拟拖动效果
  void _animateTo(int targetIndex) {
    if (_pageController == null || !_pageController!.hasClients) return;

    final currentPage =
        _pageController!.page?.round() ?? _pageController!.initialPage;

    final diff = targetIndex - currentPage;
    if (diff == 0) return;

    final width = MediaQuery.of(context).size.width;
    _pageController!.animateTo(
      _pageController!.position.pixels + diff * width,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  // 显示周期选择器
  void _showPeriodPicker() async {
    final selMonth = ref.read(selectedMonthProvider);
    if (_scope == 'day') {
      final res = await showWheelDatePicker(
        context,
        initial: selMonth,
        mode: WheelDatePickerMode.ym,
        maxDate: DateTime.now(),
      );
      final picked = res == null ? null : DateTime(res.year, res.month, 1);
      if (picked != null) {
        ref.read(selectedMonthProvider.notifier).state = picked;
      }
    } else if (_scope == 'month') {
      final res = await showWheelDatePicker(
        context,
        initial: selMonth,
        mode: WheelDatePickerMode.y,
        maxDate: DateTime.now(),
      );
      if (res != null) {
        ref.read(selectedMonthProvider.notifier).state =
            DateTime(res.year, 1, 1);
      }
    }
    // year视角不显示选择器
  }

  @override
  Widget build(BuildContext context) {
    final ledgerId = ref.watch(currentLedgerIdProvider);
    final selMonth = ref.watch(selectedMonthProvider);
    // 统计刷新 tick：当有新增/编辑/删除时我们会 +1，这里监听以触发重建和重新拉取
    ref.watch(statsRefreshProvider);

    // start/end 时间范围计算已移至 analyticsDataProvider 中

    return Scaffold(
      backgroundColor: BeeTokens.scaffoldBackground(context),
      body: Column(
        children: [
          // 顶部标题栏
          PrimaryHeader(
            title: _currentPeriodLabel(_scope, selMonth, context),
            leadingIcon: Icons.bar_chart_outlined,
            leadingPlain: true,
            compact: true,
            showTitleSection: false,
            content: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  // 左侧：图标 + 日期
                  Icon(Icons.date_range_rounded,
                      color: BeeTokens.textPrimary(context)),
                  const SizedBox(width: 8),
                  // 日期选择器
                  InkWell(
                    onTap: _scope != 'year' ? _showPeriodPicker : null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _currentPeriodLabel(_scope, selMonth, context),
                          style: BeeTextTokens.title(context),
                        ),
                        if (_scope != 'year')
                          Icon(
                            Icons.arrow_drop_down,
                            size: 20,
                            color: BeeTokens.textPrimary(context),
                          ),
                      ],
                    ),
                  ),

                  const Spacer(), // Spacer 移到这里，把右侧内容推到右边

                  // 右侧：周期胶囊 + 分享（紧凑排列）
                  SizedBox(
                    width: 240, // ✅ 增加宽度防止变形
                    child: CapsuleTheme.buildScopeSwitcher(
                      context,
                      selectedValue: _scope,
                      onChanged: (value) => setState(() => _scope = value),
                      getLocalizations: (ctx) => AppLocalizations.of(ctx),
                    ),
                  ),
                  const SizedBox(width: 8), // 胶囊和分享按钮之间的间距
                  // 分享按钮
                  IconButton(
                    icon: Icon(Icons.share,
                        color: BeeTokens.textPrimary(context)),
                    onPressed: () async {
                      final ledgerId = ref.read(currentLedgerIdProvider);
                      if (ledgerId == 0) {
                        showToast(context,
                            AppLocalizations.of(context).sharePosterNoLedger);
                        return;
                      }
                      // 显示加载对话框（与轮播海报预览样式统一）
                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        barrierColor: Colors.black.withValues(alpha: 0.3),
                        builder: (ctx) => PopScope(
                          canPop: false,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  width: 50,
                                  height: 50,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    valueColor:
                                        AlwaysStoppedAnimation(Colors.white),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  AppLocalizations.of(context)
                                      .mineShareGenerating,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                      try {
                        if (context.mounted) {
                          Navigator.of(context).pop(); // 关闭加载对话框
                          // 使用动态预览对话框（支持隐藏收入）
                          if (_scope == 'month') {
                            await SharePosterService.showDynamicPosterPreview(
                              context,
                              ref,
                              type: 'month',
                              ledgerId: ledgerId,
                              year: selMonth.year,
                              month: selMonth.month,
                            );
                          } else if (_scope == 'year') {
                            await SharePosterService.showDynamicPosterPreview(
                              context,
                              ref,
                              type: 'year',
                              ledgerId: ledgerId,
                              year: selMonth.year,
                            );
                          } else {
                            await SharePosterService.showDynamicPosterPreview(
                              context,
                              ref,
                              type: 'ledger',
                              ledgerId: ledgerId,
                            );
                          }
                        }
                      } catch (e) {
                        if (context.mounted) {
                          Navigator.of(context).pop(); // 关闭加载对话框
                          showToast(context,
                              '${AppLocalizations.of(context).commonError}: $e');
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
            padding: EdgeInsets.zero,
          ),

          // ✨ 类型切换器（固定在顶部，所有页面共享）
          // 功能：切换支出/收入/结余/对比视图
          // 双向绑定：点击切换器 → PageView滑动，PageView滑动 → 切换器自动更新
          Padding(
            padding:
                const EdgeInsets.only(left: 12, right: 12, top: 8, bottom: 2),
            child: CapsuleTheme.buildTypeSwitcher(
              context,
              selectedValue: _type, // 当前选中的类型（与PageView同步）
              onChanged: (value) {
                if (value == _type) return;

                final index = _typeOptions.indexOf(value);
                _animateTo(index); // ✅ 使用自定义动画方法
                setState(() => _type = value);
              },
              getLocalizations: (ctx) => AppLocalizations.of(ctx),
            ),
          ),

          Expanded(
            child: Builder(builder: (context) {
              // 构建 provider 参数
              final params = (
                ledgerId: ledgerId,
                scope: _scope,
                selectedMonth: selMonth,
              );

              // 获取数据（自动触发加载和缓存）
              final analyticsState = ref.watch(analyticsDataProvider(params));

              // 获取缓存数据（用于 loading 时显示）
              final cachedData = ref.watch(lastAnalyticsDataProvider(params));

              // 处理 loading 状态：优先使用缓存，无缓存时显示 loading
              final allData = analyticsState.when(
                data: (data) => data,
                loading: () => cachedData, // loading 时使用缓存
                error: (e, s) => cachedData, // 错误时也使用缓存
              );

              // ✅ 改动1：不再返回loading widget，保持结构稳定
              // ✅ 改动2：给稳定的空数据占位
              final effectiveData = allData ??
                  {
                    'expense': [
                      <({int? id, String name, String? icon, double total})>[],
                      null,
                      0
                    ],
                    'income': [
                      <({int? id, String name, String? icon, double total})>[],
                      null,
                      0
                    ],
                    'balance': [
                      <({int? id, String name, String? icon, double total})>[],
                      null,
                      0,
                      null,
                      null,
                      0
                    ],
                    'allanalytics': [
                      <({int? id, String name, String? icon, double total})>[],
                      null,
                      0,
                      null,
                      null,
                      0,
                      null
                    ],
                  };

              // 判断是否正在加载（首次加载且无缓存）
              final isLoading = analyticsState.isLoading && cachedData == null;

              // 时间范围计算（用于传递给构建方法）
              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);
              late DateTime start;
              late DateTime end;
              if (_scope == 'day') {
                start = DateTime(selMonth.year, selMonth.month, 1);
                final monthEnd = DateTime(selMonth.year, selMonth.month + 1, 1);
                final isCurrentMonth =
                    selMonth.year == now.year && selMonth.month == now.month;
                end = isCurrentMonth
                    ? today.add(const Duration(days: 1))
                    : monthEnd;
              } else if (_scope == 'month') {
                start = DateTime(selMonth.year, 1, 1);
                final yearEnd = DateTime(selMonth.year + 1, 1, 1);
                final isCurrentYear = selMonth.year == now.year;
                end = isCurrentYear
                    ? today.add(const Duration(days: 1))
                    : yearEnd;
              } else {
                start = DateTime(1970, 1, 1);
                end = today.add(const Duration(days: 1));
              }

              // 构建 PageView，每个页面使用对应的数据
              return PageView(
                key: const PageStorageKey<String>('analytics_page_view'),
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _type = _typeOptions[index];
                  });
                },
                children: [
                  // ✅ 改动3：传递isLoading状态到页面构建方法
                  _buildExpensePage(
                    context,
                    ref,
                    _scope,
                    _localHeaderDismissed,
                    effectiveData['expense']!,
                    start,
                    end,
                    selMonth,
                    isLoading,
                  ),
                  _buildIncomePage(
                    context,
                    ref,
                    _scope,
                    _localHeaderDismissed,
                    effectiveData['income']!,
                    start,
                    end,
                    selMonth,
                    isLoading,
                  ),
                  _buildBalancePage(
                    context,
                    ref,
                    _scope,
                    _localHeaderDismissed,
                    effectiveData['balance']!,
                    start,
                    end,
                    selMonth,
                    isLoading,
                  ),
                  _buildAllAnalyticsPage(
                    context,
                    ref,
                    _scope,
                    _localHeaderDismissed,
                    effectiveData['allanalytics']!,
                    start,
                    end,
                    selMonth,
                    isLoading,
                  ),
                ],
              );
            }),
          )
        ],
      ),
    );
  }
}

// 顶部类型下拉已移除

// 自定义选择器：月份（年+月）
// 旧的自定义年月选择器已移除，统一使用 showWheelDatePicker。

String _currentPeriodLabel(
    String scope, DateTime selMonth, BuildContext context) {
  switch (scope) {
    case 'year':
      return AppLocalizations.of(context).analyticsAllYears;
    case 'month':
      return '${selMonth.year}年';
    case 'day':
    default:
      return '${selMonth.year}-${selMonth.month.toString().padLeft(2, '0')}';
  }
}

double _computeAverage(dynamic seriesRaw, String scope) {
  if (seriesRaw is List<({DateTime day, double total})>) {
    if (seriesRaw.isEmpty) return 0;

    // 过滤出有数据的天数(金额>0)
    final nonZeroDays = seriesRaw.where((e) => e.total > 0).toList();
    if (nonZeroDays.isEmpty) return 0;

    final sum = seriesRaw.fold<double>(0, (a, b) => a + b.total);
    // 月度视角：按实际有记账的天数计算平均值
    return sum / nonZeroDays.length;
  }

  if (seriesRaw is List<({DateTime month, double total})>) {
    if (seriesRaw.isEmpty) return 0;

    // 过滤出有数据的月份(金额>0)
    final nonZeroMonths = seriesRaw.where((e) => e.total > 0).toList();
    if (nonZeroMonths.isEmpty) return 0;

    final sum = seriesRaw.fold<double>(0, (a, b) => a + b.total);
    // 年度视角：按实际有记账的月份计算平均值
    return sum / nonZeroMonths.length;
  }

  if (seriesRaw is List<({int year, double total})>) {
    if (seriesRaw.isEmpty) return 0;

    // 过滤出有数据的年份(金额>0)
    final nonZeroYears = seriesRaw.where((e) => e.total > 0).toList();
    if (nonZeroYears.isEmpty) return 0;

    final sum = seriesRaw.fold<double>(0, (a, b) => a + b.total);
    // 全部视角：按实际有记账的年份计算平均值
    return sum / nonZeroYears.length;
  }

  return 0;
}

/// 加载分类数据并聚合
/// @param repo 数据库仓库
/// @param ledgerId 会计账本ID
/// @param type 统计类型
/// @param start 开始时间
/// @param end 结束时间
/// @param seriesFuture 数据序列Future
Future<List<dynamic>> _loadCategoryData(
  dynamic repo,
  int ledgerId,
  String type,
  DateTime start,
  DateTime end,
  Future<dynamic> seriesFuture,
) async {
  final results = await Future.wait<dynamic>([
    repo.totalsByCategoryWithHierarchy(
        ledgerId: ledgerId, type: type, start: start, end: end),
    seriesFuture,
    repo.countByTypeInRange(
        ledgerId: ledgerId, type: type, start: start, end: end),
  ]);

  final hierarchyData = results[0] as List<
      ({
        int? id,
        String name,
        String? icon,
        int? parentId,
        int level,
        double total
      })>;
  final aggregated = await _aggregateTopLevelCategories(hierarchyData, repo);

  return [aggregated, results[1], results[2]];
}

/// 加载结余数据并聚合
/// @param repo 数据库仓库
/// @param ledgerId 会计账本ID
/// @param start 开始时间
/// @param end 结束时间
/// @param seriesFuture 数据序列Future
Future<List<dynamic>> _loadBalanceData(
  dynamic repo,
  int ledgerId,
  DateTime start,
  DateTime end,
  Future<dynamic> seriesFuture,
  Future<dynamic> incomeSeriesFuture,
  Future<dynamic> expenseSeriesFuture,
) async {
  final results = await Future.wait<dynamic>([
    repo.totalsByCategoryWithHierarchy(
        ledgerId: ledgerId, type: 'expense', start: start, end: end),
    seriesFuture,
    repo.countByTypeInRange(
        ledgerId: ledgerId, type: 'expense', start: start, end: end),
    incomeSeriesFuture,
    expenseSeriesFuture,
    repo.countByTypeInRange(
        ledgerId: ledgerId, type: 'income', start: start, end: end),
  ]);

  final hierarchyData = results[0] as List<
      ({
        int? id,
        String name,
        String? icon,
        int? parentId,
        int level,
        double total
      })>;
  final aggregated = await _aggregateTopLevelCategories(hierarchyData, repo);

  return [
    aggregated,
    results[1],
    results[2],
    results[3],
    results[4],
    results[5]
  ];
}

// 聚合一级分类数据（将二级分类金额聚合到一级分类）
Future<List<({int? id, String name, String? icon, double total})>>
    _aggregateTopLevelCategories(
        List<
                ({
                  int? id,
                  String name,
                  String? icon,
                  int? parentId,
                  int level,
                  double total
                })>
            hierarchyData,
        dynamic repo) async {
  // 1. 先收集所有一级分类的基本信息
  final topLevelInfo = <int, ({String name, String? icon})>{};
  for (final item in hierarchyData) {
    if (item.level == 1 && item.id != null) {
      topLevelInfo[item.id!] = (name: item.name, icon: item.icon);
    }
  }

  // 2. 收集所有需要查询的父分类ID（二级分类的父分类，但在topLevelInfo中不存在的）
  final parentIdsToQuery = <int>{};
  for (final item in hierarchyData) {
    if (item.level == 2 &&
        item.parentId != null &&
        !topLevelInfo.containsKey(item.parentId!)) {
      parentIdsToQuery.add(item.parentId!);
    }
  }

  // 3. 查询缺失的父分类信息
  for (final parentId in parentIdsToQuery) {
    final category = await repo.getCategoryById(parentId);
    if (category != null) {
      topLevelInfo[parentId] = (name: category.name, icon: category.icon);
    }
  }

  // 4. 聚合金额
  final topLevelMap = <int?, double>{};

  for (final item in hierarchyData) {
    if (item.level == 1) {
      // 一级分类：累加金额
      topLevelMap.update(item.id, (v) => v + item.total,
          ifAbsent: () => item.total);
    } else if (item.level == 2 && item.parentId != null) {
      // 二级分类：累加到父分类
      topLevelMap.update(item.parentId, (v) => v + item.total,
          ifAbsent: () => item.total);
    }
  }

  // 5. 转换为列表并排序
  final result = topLevelMap.entries.map((e) {
    final id = e.key;
    final total = e.value;

    // 获取一级分类信息
    if (id != null && topLevelInfo.containsKey(id)) {
      final info = topLevelInfo[id]!;
      return (id: id, name: info.name, icon: info.icon, total: total);
    } else {
      return (id: id, name: '未分类', icon: null, total: total);
    }
  }).toList()
    ..sort((a, b) => b.total.compareTo(a.total));

  return result;
}

/// ========== 独立页面构建方法 ==========
/// 每个方法负责构建一个分类的页面，使用传入的数据进行渲染

/// 构建支出页面
/// @param data 支出数据列表 [分类数据, 时间序列, 交易数量]
/// @param start 开始时间
/// @param end 结束时间
/// @param selMonth 选中的月份
Widget _buildExpensePage(
  BuildContext context,
  WidgetRef ref,
  String scope,
  bool localHeaderDismissed,
  List<dynamic> data,
  DateTime start,
  DateTime end,
  DateTime selMonth,
  bool isLoading, // ✅ 添加loading参数
) {
  // 解析数据
  final catData =
      data[0] as List<({int? id, String name, String? icon, double total})>;
  final seriesRaw = data[1];
  final txCount = data[2] as int;
  final sum = catData.fold<double>(0, (a, b) => a + b.total);

  // 构建页面内容，使用稳定的key避免重建
  return KeyedSubtree(
    key: const ValueKey('expense_page'),
    child: _buildPageContent(
      context,
      ref,
      pageType: 'expense',
      scope: scope,
      localHeaderDismissed: localHeaderDismissed,
      seriesRaw: seriesRaw,
      catData: catData,
      txCount: txCount,
      sum: sum,
      start: start,
      end: end,
      selMonth: selMonth,
      isLoading: isLoading, // ✅ 传递loading状态
    ),
  );
}

/// 构建收入页面
/// @param data 收入数据列表 [分类数据, 时间序列, 交易数量]
Widget _buildIncomePage(
  BuildContext context,
  WidgetRef ref,
  String scope,
  bool localHeaderDismissed,
  List<dynamic> data,
  DateTime start,
  DateTime end,
  DateTime selMonth,
  bool isLoading, // ✅ 添加loading参数
) {
  // 解析数据
  final catData =
      data[0] as List<({int? id, String name, String? icon, double total})>;
  final seriesRaw = data[1];
  final txCount = data[2] as int;
  final sum = catData.fold<double>(0, (a, b) => a + b.total);

  // 构建页面内容，使用稳定的key避免重建
  return KeyedSubtree(
    key: const ValueKey('income_page'),
    child: _buildPageContent(
      context,
      ref,
      pageType: 'income',
      scope: scope,
      localHeaderDismissed: localHeaderDismissed,
      seriesRaw: seriesRaw,
      catData: catData,
      txCount: txCount,
      sum: sum,
      start: start,
      end: end,
      selMonth: selMonth,
      isLoading: isLoading, // ✅ 传递loading状态
    ),
  );
}

/// 构建结余页面
/// @param data 结余数据列表 [分类数据, 占位, 支出数量, 收入序列, 支出序列, 收入数量]
Widget _buildBalancePage(
  BuildContext context,
  WidgetRef ref,
  String scope,
  bool localHeaderDismissed,
  List<dynamic> data,
  DateTime start,
  DateTime end,
  DateTime selMonth,
  bool isLoading, // ✅ 添加loading参数
) {
  // 解析结余数据
  final catData =
      data[0] as List<({int? id, String name, String? icon, double total})>;
  final incomeData = data[3];
  final expenseData = data[4];
  final expenseCount = data[2] as int;
  final incomeCount = data[5] as int;

  // 计算结余序列
  final seriesRaw = _calculateBalanceSeries(incomeData, expenseData);
  final txCount = expenseCount + incomeCount;
  final incomeSum = _getSumFromSeries(incomeData);
  final expenseSum = _getSumFromSeries(expenseData);
  final sum = incomeSum - expenseSum;

  // 构建页面内容，使用稳定的key避免重建
  return KeyedSubtree(
    key: const ValueKey('balance_page'),
    child: _buildPageContent(
      context,
      ref,
      pageType: 'balance',
      scope: scope,
      localHeaderDismissed: localHeaderDismissed,
      seriesRaw: seriesRaw,
      catData: catData,
      txCount: txCount,
      sum: sum,
      start: start,
      end: end,
      selMonth: selMonth,
      incomeSeriesData: incomeData,
      expenseSeriesData: expenseData,
      incomeSum: incomeSum,
      expenseSum: expenseSum,
      isLoading: isLoading, // ✅ 传递loading状态
    ),
  );
}

/// 构建对比页面（全部）
/// @param data 对比数据列表 [分类数据, 占位, 支出数量, 收入序列, 支出序列, 收入数量, 负债序列]
Widget _buildAllAnalyticsPage(
  BuildContext context,
  WidgetRef ref,
  String scope,
  bool localHeaderDismissed,
  List<dynamic> data,
  DateTime start,
  DateTime end,
  DateTime selMonth,
  bool isLoading, // ✅ 添加loading参数
) {
  // 解析对比数据
  final incomeSeriesData = data[3];
  final expenseSeriesData = data[4];
  final expenseCount = data[2] as int;
  final incomeCount = data[5] as int;
  final debtSeriesData = data[6]; // ✨ 提取负债数据

  // 对比模式使用支出序列作为主线
  final seriesRaw = expenseSeriesData;
  final catData =
      <({int? id, String name, String? icon, double total})>[]; // 对比模式不显示分类排行
  final txCount = expenseCount + incomeCount;
  final incomeSum = _getSumFromSeries(incomeSeriesData);
  final expenseSum = _getSumFromSeries(expenseSeriesData);

  // ✨ 负债数据：取最新一天的负债余额（不是累计总和）
  final debtSum = () {
    if (debtSeriesData == null) return 0.0;
    if (debtSeriesData is List<({DateTime day, double total})>) {
      final list = debtSeriesData as List<({DateTime day, double total})>;
      return list.isEmpty ? 0.0 : list.last.total;
    }
    if (debtSeriesData is List<({DateTime month, double total})>) {
      final list = debtSeriesData as List<({DateTime month, double total})>;
      return list.isEmpty ? 0.0 : list.last.total;
    }
    if (debtSeriesData is List<({int year, double total})>) {
      final list = debtSeriesData as List<({int year, double total})>;
      return list.isEmpty ? 0.0 : list.last.total;
    }
    return 0.0;
  }();
  final sum = incomeSum + expenseSum; // 用于空数据判断

  // 构建页面内容，使用稳定的key避免重建
  return KeyedSubtree(
    key: const ValueKey('allanalytics_page'),
    child: _buildPageContent(
      context,
      ref,
      pageType: 'allanalytics',
      scope: scope,
      localHeaderDismissed: localHeaderDismissed,
      seriesRaw: seriesRaw,
      catData: catData,
      txCount: txCount,
      sum: sum,
      start: start,
      end: end,
      selMonth: selMonth,
      incomeSeriesData: incomeSeriesData,
      expenseSeriesData: expenseSeriesData,
      incomeSum: incomeSum,
      expenseSum: expenseSum,
      debtSeriesData: debtSeriesData, // ✨ 传递负债数据
      debtSum: debtSum, // ✨ 传递负债总额
      isLoading: isLoading, // ✅ 传递loading状态
    ),
  );
}

/// 构建页面通用内容（汇总卡片、图表、分类排行）
///
/// 所有4个分类页面共享此方法来渲染UI
/// @param pageType 页面类型 (expense/income/balance/allanalytics)
/// @param seriesRaw 时间序列原始数据
/// @param catData 分类数据列表
/// @param txCount 交易数量
/// @param sum 总金额
/// @param start 开始时间
/// @param end 结束时间
/// @param selMonth 选中的月份
/// @param incomeSeriesData 收入序列数据（对比/结余页面使用）
/// @param expenseSeriesData 支出序列数据（对比/结余页面使用）
/// @param incomeSum 收入总额（对比/结余页面使用）
/// @param expenseSum 支出总额（对比/结余页面使用）
/// @param debtSeriesData 负债序列数据（全部页面使用）✨
/// @param debtSum 负债总额（全部页面使用）✨
Widget _buildPageContent(
  BuildContext context,
  WidgetRef ref, {
  required String pageType,
  required String scope,
  required bool localHeaderDismissed,
  required dynamic seriesRaw,
  required List<({int? id, String name, String? icon, double total})> catData,
  required int txCount,
  required double sum,
  required DateTime start,
  required DateTime end,
  required DateTime selMonth,
  dynamic incomeSeriesData,
  dynamic expenseSeriesData,
  double? incomeSum,
  double? expenseSum,
  dynamic debtSeriesData, // ✨ 负债序列数据
  double? debtSum, // ✨ 负债总额
  bool isLoading = false, // ✅ 添加loading参数，默认为false
}) {
  final now = DateTime.now();

  // 统一取数列的数值数组（用于空数据判断）
  List<double> valuesOnly() {
    if (seriesRaw is List<({DateTime day, double total})>) {
      return seriesRaw.map((e) => e.total).toList();
    }
    if (seriesRaw is List<({DateTime month, double total})>) {
      return seriesRaw.map((e) => e.total).toList();
    }
    if (seriesRaw is List<({int year, double total})>) {
      return seriesRaw.map((e) => e.total).toList();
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
      return seriesRaw;
    }
    if (seriesRaw is List<({DateTime month, double total})>) {
      // ✅ 月视图：显示全年12个月，包括当前月份12月
      // 不进行过滤，数据库返回什么就显示什么
      return seriesRaw;
    }
    if (seriesRaw is List<({int year, double total})>) {
      return seriesRaw.where((e) => e.year <= now.year).toList();
    }
    return seriesRaw;
  }();

  // 转换为折线值数组
  final values = () {
    List<double> dailyValues;
    if (filteredSeriesRaw is List<({DateTime day, double total})>) {
      dailyValues = filteredSeriesRaw.map((e) => e.total).toList();
    } else if (filteredSeriesRaw is List<({DateTime month, double total})>) {
      dailyValues = filteredSeriesRaw.map((e) => e.total).toList();
    } else if (filteredSeriesRaw is List<({int year, double total})>) {
      dailyValues = filteredSeriesRaw.map((e) => e.total).toList();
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
  final secondaryValues = pageType == 'allanalytics' && incomeSeriesData != null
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
                : incomeSeriesData;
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
              if (lastExpenseIndex >= 0 && cumulative[lastExpenseIndex] == 0) {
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
      return filteredSeriesRaw
          .map((e) => e.day.day.toString())
          .toList(growable: false);
    }
    if (filteredSeriesRaw is List<({DateTime month, double total})>) {
      return filteredSeriesRaw
          .map((e) => AppLocalizations.of(context)
              .homeMonth(e.month.month.toString().padLeft(2, '0')))
          .toList(growable: false);
    }
    if (filteredSeriesRaw is List<({int year, double total})>) {
      return filteredSeriesRaw
          .map((e) => e.year.toString())
          .toList(growable: false);
    }
    return const <String>[];
  }();

  // 高亮今天
  int? highlightIndex;
  if (scope == 'day' &&
      filteredSeriesRaw is List<({DateTime day, double total})>) {
    final today = DateTime.now();
    if (today.year == selMonth.year && today.month == selMonth.month) {
      highlightIndex = today.day - 1;
      // 保留日期数字，不替换为 "今天" 文本
      // if (highlightIndex >= 0 && highlightIndex < xLabels.length) {
      //   xLabels[highlightIndex] = AppLocalizations.of(context).analyticsToday;
      // }
    }
  }

  // 提示状态
  final headerDismissed =
      (ref.watch(analyticsHeaderHintDismissedProvider).asData?.value ??
              false) ||
          localHeaderDismissed;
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
          child: AnalyticsSummary(
            scope: scope,
            isExpense: pageType == 'expense',
            isBalance: pageType == 'balance',
            isSummary: pageType == 'allanalytics',
            total: sum,
            avg: _computeAverage(filteredSeriesRaw, scope),
            txCount:
                pageType == 'expense' || pageType == 'income' ? txCount : null,
            expenseTotal: pageType == 'allanalytics' ? (expenseSum ?? 0) : null,
            incomeTotal: pageType == 'allanalytics' ? (incomeSum ?? 0) : null,
            expenseAvg: pageType == 'allanalytics'
                ? _computeAverage(expenseSeriesData, scope)
                : null,
            incomeAvg: pageType == 'allanalytics'
                ? _computeAverage(incomeSeriesData, scope)
                : null,
            expenseColor: Colors.red.shade600,
            incomeColor: Colors.green,
          ),
        ),
        const SizedBox(height: 10),

        // 图表卡片
        SectionCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 240,
            child: LineChart(
              values: values,
              secondaryValues: secondaryValues,
              secondaryColor: pageType == 'allanalytics' ? Colors.green : null,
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
          // 标题
          Row(
            children: [
              Text(
                '负债',
                style: BeeTextTokens.title(context),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 负债图表
          SectionCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              height: 240,
              child: () {
                // 转换负债数据为图表数值数组
                final debtValues = () {
                  if (debtSeriesData is List<({DateTime day, double total})>) {
                    // 过滤当前时间之前的数据
                    return (debtSeriesData
                            as List<({DateTime day, double total})>)
                        .map((e) => e.total)
                        .toList();
                  } else if (debtSeriesData
                      is List<({DateTime month, double total})>) {
                    final isCurrentYear = selMonth.year == now.year;
                    final filtered = isCurrentYear
                        ? (debtSeriesData
                                as List<({DateTime month, double total})>)
                            .where((e) => e.month.month <= now.month)
                            .toList()
                        : debtSeriesData;
                    return filtered.map((e) => e.total).toList();
                  } else if (debtSeriesData
                      is List<({int year, double total})>) {
                    final filtered =
                        (debtSeriesData as List<({int year, double total})>)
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
          const SizedBox(height: 10),
        ],

        // 分类排行标题和内容
        if (pageType != 'balance' && pageType != 'allanalytics')
          Row(
            children: [
              Text(
                AppLocalizations.of(context).analyticsCategoryRanking,
                style: BeeTextTokens.title(context),
              ),
              const Spacer(),
              if (!headerDismissed)
                InkWell(
                  onTap: () async {
                    final setter = ref.read(analyticsHintsSetterProvider);
                    await setter.dismissHeader();
                    // 刷新provider以触发UI重建
                    ref.invalidate(analyticsHeaderHintDismissedProvider);
                  },
                  child: Row(
                    children: [
                      Icon(Icons.swipe,
                          size: 14, color: BeeTokens.textSecondary(context)),
                      const SizedBox(width: 4),
                      Text(AppLocalizations.of(context).analyticsSwipeToSwitch,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                  color: BeeTokens.textSecondary(context))),
                      const SizedBox(width: 4),
                      Icon(Icons.close,
                          size: 14, color: BeeTokens.textTertiary(context)),
                    ],
                  ),
                ),
            ],
          ),
        if (pageType != 'balance' && pageType != 'allanalytics')
          const SizedBox(height: 8),
        if (pageType != 'balance' && pageType != 'allanalytics')
          for (final item in catData)
            CategoryRankRow(
              categoryId: item.id,
              name: item.name,
              iconName: item.icon,
              value: item.total,
              percent: sum == 0 ? 0 : item.total / sum,
              color: themeColor,
              start: start,
              end: end,
              scope: scope,
              selMonth: selMonth,
            ),
      ], // ✅ 结束else分支
    ],
  );
}

/// 一次性加载所有分析数据（支出、收入、结余、对比）
///
/// 通过并行加载避免重复查询，提升性能和用户体验
/// @param repo 数据仓库
/// @param ledgerId 账本ID
/// @param start 开始时间
/// @param end 结束时间
/// @param scope 时间范围（month/year/all）
/// @param selMonth 选中的月份
/// @return Map 包含4个分类的数据，key为分类类型
Future<Map<String, List<dynamic>>> _loadAllAnalyticsData(
  dynamic repo,
  int ledgerId,
  DateTime start,
  DateTime end,
  String scope,
  DateTime selMonth,
) async {
  // 准备所有数据加载的 Future
  Future<dynamic> expenseSeriesFuture;
  Future<dynamic> incomeSeriesFuture;
  Future<dynamic> debtSeriesFuture; // ✨ 新增负债数据

  if (scope == 'day') {
    expenseSeriesFuture = repo.totalsByDay(
        ledgerId: ledgerId, type: 'expense', start: start, end: end);
    incomeSeriesFuture = repo.totalsByDay(
        ledgerId: ledgerId, type: 'income', start: start, end: end);
    // ✨ 加载负债数据（按日）
    debtSeriesFuture =
        repo.debtTotalsByDay(ledgerId: ledgerId, start: start, end: end);
  } else if (scope == 'month') {
    expenseSeriesFuture = repo.totalsByMonth(
        ledgerId: ledgerId, type: 'expense', year: selMonth.year);
    incomeSeriesFuture = repo.totalsByMonth(
        ledgerId: ledgerId, type: 'income', year: selMonth.year);
    // ✨ 加载负债数据（按月）
    debtSeriesFuture =
        repo.debtTotalsByMonth(ledgerId: ledgerId, year: selMonth.year);
  } else {
    expenseSeriesFuture =
        repo.totalsByYearSeries(ledgerId: ledgerId, type: 'expense');
    incomeSeriesFuture =
        repo.totalsByYearSeries(ledgerId: ledgerId, type: 'income');
    // ✨ 加载负债数据（按年）
    debtSeriesFuture = repo.debtTotalsByYearSeries(ledgerId: ledgerId);
  }

  // 并行加载所有数据
  final results = await Future.wait([
    _loadCategoryData(
        repo, ledgerId, 'expense', start, end, expenseSeriesFuture),
    _loadCategoryData(repo, ledgerId, 'income', start, end, incomeSeriesFuture),
    _loadBalanceData(repo, ledgerId, start, end, Future.value([]),
        incomeSeriesFuture, expenseSeriesFuture),
    debtSeriesFuture, // ✨ 等待负债数据加载完成
  ]);

  return {
    'expense': results[0],
    'income': results[1],
    'balance': results[2],
    'allanalytics': [
      ...results[2], // 结余数据
      results[3], // ✨ 负债数据
    ],
  };
}

/// 计算结余序列（收入 - 支出）
dynamic _calculateBalanceSeries(dynamic incomeData, dynamic expenseData) {
  if (incomeData is List<({DateTime day, double total})> &&
      expenseData is List<({DateTime day, double total})>) {
    final Map<DateTime, double> incomeMap = {
      for (var e in incomeData) e.day: e.total
    };
    final Map<DateTime, double> expenseMap = {
      for (var e in expenseData) e.day: e.total
    };
    final allDays = {...incomeMap.keys, ...expenseMap.keys}.toList()..sort();
    return allDays
        .map((day) =>
            (day: day, total: (incomeMap[day] ?? 0) - (expenseMap[day] ?? 0)))
        .toList();
  }
  if (incomeData is List<({DateTime month, double total})> &&
      expenseData is List<({DateTime month, double total})>) {
    final Map<DateTime, double> incomeMap = {
      for (var e in incomeData) e.month: e.total
    };
    final Map<DateTime, double> expenseMap = {
      for (var e in expenseData) e.month: e.total
    };
    final allMonths = {...incomeMap.keys, ...expenseMap.keys}.toList()..sort();
    return allMonths
        .map((month) => (
              month: month,
              total: (incomeMap[month] ?? 0) - (expenseMap[month] ?? 0)
            ))
        .toList();
  }
  if (incomeData is List<({int year, double total})> &&
      expenseData is List<({int year, double total})>) {
    final Map<int, double> incomeMap = {
      for (var e in incomeData) e.year: e.total
    };
    final Map<int, double> expenseMap = {
      for (var e in expenseData) e.year: e.total
    };
    final allYears = {...incomeMap.keys, ...expenseMap.keys}.toList()..sort();
    return allYears
        .map((year) => (
              year: year,
              total: (incomeMap[year] ?? 0) - (expenseMap[year] ?? 0)
            ))
        .toList();
  }
  return [];
}

/// 从序列数据中计算总和
double _getSumFromSeries(dynamic seriesData) {
  if (seriesData is List<({DateTime day, double total})>) {
    return seriesData.fold<double>(0, (sum, e) => sum + e.total);
  }
  if (seriesData is List<({DateTime month, double total})>) {
    return seriesData.fold<double>(0, (sum, e) => sum + e.total);
  }
  if (seriesData is List<({int year, double total})>) {
    return seriesData.fold<double>(0, (sum, e) => sum + e.total);
  }
  return 0;
}
