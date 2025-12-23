/// Analytics数据计算工具类
///
/// 提供分析页面所需的数据计算功能
class AnalyticsCalculator {
  AnalyticsCalculator._();

  /// 计算平均值
  ///
  /// 根据scope（日/月/年）智能计算对应的平均值
  /// 使用实际时间跨度计算，而不是只用有数据的天数
  ///
  /// 参数:
  /// - [seriesRaw]: 时间序列原始数据
  /// - [scope]: 时间范围 'day'/'month'/'year'
  ///
  /// 返回: 平均值
  static double computeAverage(dynamic seriesRaw, String scope) {
    final now = DateTime.now();

    // 日数据：按从第一天到今天的实际天数计算
    if (seriesRaw is List<({DateTime day, double total})>) {
      if (seriesRaw.isEmpty) return 0;

      final sum = seriesRaw.fold<double>(0, (a, b) => a + b.total);
      final firstDay = seriesRaw.first.day;
      final lastDay = seriesRaw.last.day;

      // 如果最后一天超过今天，用今天作为结束日期
      final endDay = lastDay.isAfter(now) ? now : lastDay;
      final dayCount = endDay.difference(firstDay).inDays + 1;

      return dayCount > 0 ? sum / dayCount : 0;
    }

    // 月数据：按从第一个月到今天的实际月数计算
    if (seriesRaw is List<({DateTime month, double total})>) {
      if (seriesRaw.isEmpty) return 0;

      final sum = seriesRaw.fold<double>(0, (a, b) => a + b.total);
      final firstMonth = seriesRaw.first.month;
      final lastMonth = seriesRaw.last.month;

      final endMonth = DateTime(lastMonth.year, lastMonth.month);
      final nowMonth = DateTime(now.year, now.month);
      final actualEndMonth = endMonth.isAfter(nowMonth) ? nowMonth : endMonth;

      final monthCount = (actualEndMonth.year - firstMonth.year) * 12 +
          (actualEndMonth.month - firstMonth.month) +
          1;

      return monthCount > 0 ? sum / monthCount : 0;
    }

    // 年数据：按实际年数计算
    if (seriesRaw is List<({int year, double total})>) {
      if (seriesRaw.isEmpty) return 0;

      final sum = seriesRaw.fold<double>(0, (a, b) => a + b.total);
      final firstYear = seriesRaw.first.year;
      final lastYear = seriesRaw.last.year;

      final actualEndYear = lastYear > now.year ? now.year : lastYear;
      final yearCount = actualEndYear - firstYear + 1;

      return yearCount > 0 ? sum / yearCount : 0;
    }

    return 0;
  }

  /// 计算结余序列（收入 - 支出）
  ///
  /// 将收入和支出序列合并计算，得到每个时间点的结余
  ///
  /// 参数:
  /// - [incomeData]: 收入序列数据
  /// - [expenseData]: 支出序列数据
  ///
  /// 返回: 同类型的结余序列
  static dynamic calculateBalanceSeries(
    dynamic incomeData,
    dynamic expenseData,
  ) {
    // 日数据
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

    // 月数据
    if (incomeData is List<({DateTime month, double total})> &&
        expenseData is List<({DateTime month, double total})>) {
      final Map<DateTime, double> incomeMap = {
        for (var e in incomeData) e.month: e.total
      };
      final Map<DateTime, double> expenseMap = {
        for (var e in expenseData) e.month: e.total
      };
      final allMonths = {...incomeMap.keys, ...expenseMap.keys}.toList()
        ..sort();
      return allMonths
          .map((month) => (
                month: month,
                total: (incomeMap[month] ?? 0) - (expenseMap[month] ?? 0)
              ))
          .toList();
    }

    // 年数据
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
  ///
  /// 支持日/月/年三种类型的序列数据
  ///
  /// 参数:
  /// - [seriesData]: 序列数据
  ///
  /// 返回: 总和
  static double getSumFromSeries(dynamic seriesData) {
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
}
