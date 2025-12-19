import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'database_providers.dart';
import 'statistics_providers.dart';

// Analytics 数据参数
typedef AnalyticsParams = ({
  int ledgerId,
  String scope, // 'day' | 'month' | 'year'
  DateTime selectedMonth,
});

// 缓存最近一次成功的 Analytics 数据（避免切换日期时闪烁）
final lastAnalyticsDataProvider =
    StateProvider.family<Map<String, List<dynamic>>?, AnalyticsParams>(
        (ref, params) => null);

// Analytics 数据 Provider
// 使用 family 模式，根据 ledgerId、scope、selectedMonth 三个参数区分不同的数据请求
final analyticsDataProvider = FutureProvider.family
    .autoDispose<Map<String, List<dynamic>>, AnalyticsParams>(
        (ref, params) async {
  final repo = ref.watch(repositoryProvider);

  // 依赖统计刷新 tick
  ref.watch(statsRefreshProvider);

  // keepAlive 保持数据缓存
  final link = ref.keepAlive();
  ref.onDispose(() => link.close());

  // 计算时间范围
  late DateTime start;
  late DateTime end;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final selMonth = params.selectedMonth;

  if (params.scope == 'day') {
    start = DateTime(selMonth.year, selMonth.month, 1);
    final monthEnd = DateTime(selMonth.year, selMonth.month + 1, 1);
    final isCurrentMonth =
        selMonth.year == now.year && selMonth.month == now.month;
    end = isCurrentMonth ? today.add(const Duration(days: 1)) : monthEnd;
  } else if (params.scope == 'month') {
    start = DateTime(selMonth.year, 1, 1);
    final yearEnd = DateTime(selMonth.year + 1, 1, 1);
    final isCurrentYear = selMonth.year == now.year;
    end = isCurrentYear ? today.add(const Duration(days: 1)) : yearEnd;
  } else {
    start = DateTime(1970, 1, 1);
    end = today.add(const Duration(days: 1));
  }

  // ✅ 添加最小loading时间，确保用户能看到loading状态
  final startTime = DateTime.now();

  // 加载所有数据（复用原有的 _loadAllAnalyticsData 逻辑）
  final data = await _loadAllAnalyticsData(
    repo,
    params.ledgerId,
    start,
    end,
    params.scope,
    selMonth,
  );

  // ✅ 确保至少显示400ms的loading动画
  final elapsed = DateTime.now().difference(startTime).inMilliseconds;
  if (elapsed < 100) {
    await Future.delayed(Duration(milliseconds: 100 - elapsed));
  }

  // 写入最近一次成功值，供 UI 在刷新期间显示旧值
  ref.read(lastAnalyticsDataProvider(params).notifier).state = data;

  return data;
});

// 从 analytics_page.dart 迁移的数据加载逻辑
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
  Future<dynamic> debtSeriesFuture;

  if (scope == 'day') {
    expenseSeriesFuture = repo.totalsByDay(
        ledgerId: ledgerId, type: 'expense', start: start, end: end);
    incomeSeriesFuture = repo.totalsByDay(
        ledgerId: ledgerId, type: 'income', start: start, end: end);
    debtSeriesFuture =
        repo.debtTotalsByDay(ledgerId: ledgerId, start: start, end: end);
  } else if (scope == 'month') {
    expenseSeriesFuture = repo.totalsByMonth(
        ledgerId: ledgerId, type: 'expense', year: selMonth.year);
    incomeSeriesFuture = repo.totalsByMonth(
        ledgerId: ledgerId, type: 'income', year: selMonth.year);
    debtSeriesFuture =
        repo.debtTotalsByMonth(ledgerId: ledgerId, year: selMonth.year);
  } else {
    expenseSeriesFuture =
        repo.totalsByYearSeries(ledgerId: ledgerId, type: 'expense');
    incomeSeriesFuture =
        repo.totalsByYearSeries(ledgerId: ledgerId, type: 'income');
    debtSeriesFuture = repo.debtTotalsByYearSeries(ledgerId: ledgerId);
  }

  // 并行加载所有数据
  final results = await Future.wait([
    _loadCategoryData(
        repo, ledgerId, 'expense', start, end, expenseSeriesFuture),
    _loadCategoryData(repo, ledgerId, 'income', start, end, incomeSeriesFuture),
    _loadBalanceData(
        repo,
        ledgerId,
        start,
        end,
        Future.value([]), // 结余曲线是前端通过 (收入-支出) 计算得出的，不需要查数据库，此处传空 Future 占位
        incomeSeriesFuture,
        expenseSeriesFuture),
    debtSeriesFuture,
  ]);

  return {
    'expense': results[0],
    'income': results[1],
    'balance': results[2],
    'allanalytics': [
      ...results[2], // 结余数据
      results[3], // 负债数据
    ],
  };
}

// Helper 方法（从 analytics_page.dart 迁移）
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
  final topLevelInfo = <int, ({String name, String? icon})>{};
  for (final item in hierarchyData) {
    if (item.level == 1 && item.id != null) {
      topLevelInfo[item.id!] = (name: item.name, icon: item.icon);
    }
  }

  final parentIdsToQuery = <int>{};
  for (final item in hierarchyData) {
    if (item.level == 2 &&
        item.parentId != null &&
        !topLevelInfo.containsKey(item.parentId!)) {
      parentIdsToQuery.add(item.parentId!);
    }
  }

  for (final parentId in parentIdsToQuery) {
    final category = await repo.getCategoryById(parentId);
    if (category != null) {
      topLevelInfo[parentId] = (name: category.name, icon: category.icon);
    }
  }

  final topLevelMap = <int?, double>{};

  for (final item in hierarchyData) {
    if (item.level == 1) {
      topLevelMap.update(item.id, (v) => v + item.total,
          ifAbsent: () => item.total);
    } else if (item.level == 2 && item.parentId != null) {
      topLevelMap.update(item.parentId, (v) => v + item.total,
          ifAbsent: () => item.total);
    }
  }

  final result = topLevelMap.entries.map((e) {
    final id = e.key;
    final total = e.value;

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
