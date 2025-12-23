import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../styles/tokens.dart';
import '../../providers.dart';
import '../../utils/analytics_calculator.dart';
import '../../widgets/ui/ui.dart';
import '../../l10n/app_localizations.dart';
import '../../services/export/share_poster_service.dart';
import '../../styles/capsule_theme.dart';
import '../../widgets/analytics/analytics_page_content.dart';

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

  // AnimatedSwitcher 状态
  int _currentIndex = 0;
  int _lastIndex = 0;
  final List<String> _typeOptions = [
    'expense',
    'income',
    'balance',
    'allanalytics'
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = _typeOptions.indexOf(_type);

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
    super.dispose();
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
                  // 日期选择器（响应式宽度）
                  SizedBox(
                    width:
                        MediaQuery.of(context).size.width * 0.30, // ✅ 30%屏幕宽度
                    child: InkWell(
                      onTap: _scope != 'year' ? _showPeriodPicker : null,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              _currentPeriodLabel(_scope, selMonth, context),
                              style: BeeTextTokens.title(context),
                              overflow: TextOverflow.ellipsis,
                            ),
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
                  ),

                  const Spacer(), // Spacer 移到这里，把右侧内容推到右边

                  // 右侧：周期胶囊 + 分享（响应式）
                  SizedBox(
                    width:
                        MediaQuery.of(context).size.width * 0.42, // ✅ 42%屏幕宽度
                    child: CapsuleTheme.buildScopeSwitcher(
                      context,
                      selectedValue: _scope,
                      onChanged: (value) => setState(() => _scope = value),
                      getLocalizations: (ctx) => AppLocalizations.of(ctx),
                    ),
                  ),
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

                _lastIndex = _currentIndex;
                _currentIndex = _typeOptions.indexOf(value);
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
              final isLoading =
                  false; // analyticsState.isLoading && cachedData == null;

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

              // 使用 AnimatedSwitcher + SlideTransition 实现页面切换
              // ✅ 解决中间页面闪现问题
              return GestureDetector(
                onHorizontalDragEnd: (details) {
                  // 手势滑动支持
                  if (details.primaryVelocity! > 300) {
                    // 向右滑 - 上一页
                    if (_currentIndex > 0) {
                      _lastIndex = _currentIndex;
                      _currentIndex--;
                      setState(() => _type = _typeOptions[_currentIndex]);
                    }
                  } else if (details.primaryVelocity! < -300) {
                    // 向左滑 - 下一页
                    if (_currentIndex < _typeOptions.length - 1) {
                      _lastIndex = _currentIndex;
                      _currentIndex++;
                      setState(() => _type = _typeOptions[_currentIndex]);
                    }
                  }
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) {
                    // 判断是新页面还是旧页面
                    final childKey = child.key as ValueKey<int>;
                    final isNewChild = childKey.value == _currentIndex;
                    final isForward = _currentIndex > _lastIndex;

                    if (isNewChild) {
                      // 新页面：从屏幕外滑入到中心
                      // animation: 0.0 → 1.0
                      return SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(isForward ? 1.0 : -1.0, 0), // 从右/左
                          end: Offset.zero, // 到中心
                        ).animate(CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        )),
                        child: child,
                      );
                    } else {
                      // 旧页面：从中心被推到屏幕外
                      // animation: 1.0 → 0.0，用ReverseAnimation变成 0.0 → 1.0
                      return SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset.zero, // 从中心
                          end: Offset(isForward ? -1.0 : 1.0, 0), // 到左/右
                        ).animate(CurvedAnimation(
                          parent: ReverseAnimation(animation),
                          curve: Curves.easeOutCubic,
                        )),
                        child: child,
                      );
                    }
                  },
                  layoutBuilder: (currentChild, previousChildren) {
                    // 使用Stack同时显示新旧页面，实现同向滑动
                    return Stack(
                      children: <Widget>[
                        ...previousChildren,
                        if (currentChild != null) currentChild,
                      ],
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(_currentIndex),
                    child: _buildPageByIndex(
                      _currentIndex,
                      context,
                      ref,
                      _scope,
                      _localHeaderDismissed,
                      effectiveData,
                      start,
                      end,
                      selMonth,
                      isLoading,
                    ),
                  ),
                ),
              );
            }),
          )
        ],
      ),
    );
  }

  // 顶部类型下拉已移除

// 自定义选择器：月份（年+月）
// 旧的自定义年月选择器已移除，统一使用 showWheelDatePicker。

  /// 根据索引构建对应的页面
  Widget _buildPageByIndex(
    int index,
    BuildContext context,
    WidgetRef ref,
    String scope,
    bool headerDismissed,
    Map<String, List<dynamic>> effectiveData,
    DateTime start,
    DateTime end,
    DateTime selMonth,
    bool isLoading,
  ) {
    switch (index) {
      case 0:
        return _buildExpensePage(
          context,
          ref,
          scope,
          headerDismissed,
          effectiveData['expense']!,
          start,
          end,
          selMonth,
          isLoading,
        );
      case 1:
        return _buildIncomePage(
          context,
          ref,
          scope,
          headerDismissed,
          effectiveData['income']!,
          start,
          end,
          selMonth,
          isLoading,
        );
      case 2:
        return _buildBalancePage(
          context,
          ref,
          scope,
          headerDismissed,
          effectiveData['balance']!,
          start,
          end,
          selMonth,
          isLoading,
        );
      case 3:
        return _buildAllAnalyticsPage(
          context,
          ref,
          scope,
          headerDismissed,
          effectiveData['allanalytics']!,
          start,
          end,
          selMonth,
          isLoading,
        );
      default:
        return _buildExpensePage(
          context,
          ref,
          scope,
          headerDismissed,
          effectiveData['expense']!,
          start,
          end,
          selMonth,
          isLoading,
        );
    }
  }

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
      child: AnalyticsPageContent(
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
        isLoading: isLoading,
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
      child: AnalyticsPageContent(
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
        isLoading: isLoading,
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
    final seriesRaw =
        AnalyticsCalculator.calculateBalanceSeries(incomeData, expenseData);
    final txCount = expenseCount + incomeCount;
    final incomeSum = AnalyticsCalculator.getSumFromSeries(incomeData);
    final expenseSum = AnalyticsCalculator.getSumFromSeries(expenseData);
    final sum = incomeSum - expenseSum;

    // 构建页面内容，使用稳定的key避免重建
    return KeyedSubtree(
      key: const ValueKey('balance_page'),
      child: AnalyticsPageContent(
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
        isLoading: isLoading,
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
    final incomeSum = AnalyticsCalculator.getSumFromSeries(incomeSeriesData);
    final expenseSum = AnalyticsCalculator.getSumFromSeries(expenseSeriesData);

    // ✨ 负债数据：取最新一天的负债余额（不是累计总和）
    final debtSum = () {
      if (debtSeriesData == null) return 0.0;
      if (debtSeriesData is List<({DateTime day, double total})>) {
        return debtSeriesData.isEmpty ? 0.0 : debtSeriesData.last.total;
      }
      if (debtSeriesData is List<({DateTime month, double total})>) {
        return debtSeriesData.isEmpty ? 0.0 : debtSeriesData.last.total;
      }
      if (debtSeriesData is List<({int year, double total})>) {
        return debtSeriesData.isEmpty ? 0.0 : debtSeriesData.last.total;
      }
      return 0.0;
    }();
    final sum = incomeSum + expenseSum; // 用于空数据判断

    // 构建页面内容，使用稳定的key避免重建
    return KeyedSubtree(
      key: const ValueKey('allanalytics_page'),
      child: AnalyticsPageContent(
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
        debtSeriesData: debtSeriesData,
        debtSum: debtSum,
        isLoading: isLoading,
      ),
    );
  }
}
