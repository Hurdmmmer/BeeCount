import 'package:drift/drift.dart' as d;

import '../../db.dart';
import '../statistics_repository.dart';

/// 本地统计Repository实现
/// 基于 Drift 数据库实现
class LocalStatisticsRepository implements StatisticsRepository {
  final BeeDatabase db;

  LocalStatisticsRepository(this.db);

  @override
  Future<List<({int? id, String name, String? icon, double total})>>
      totalsByCategory({
    required int ledgerId,
    required String type,
    required DateTime start,
    required DateTime end,
  }) async {
    // ✅ 支出类型需要包含转账到借贷/信用卡账户
    d.JoinedSelectStatement q;
    if (type == 'expense') {
      // 重要：先在WHERE中过滤type（expense或transfer），避免查询所有类型
      q = (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledgerId) &
                t.happenedAt.isBetweenValues(start, end) &
                (t.type.equals('expense') |
                    t.type.equals('transfer')))) // ← 关键修复！
          .join([
        d.leftOuterJoin(db.categories,
            db.categories.id.equalsExp(db.transactions.categoryId)),
        d.leftOuterJoin(
            db.accounts, db.accounts.id.equalsExp(db.transactions.toAccountId)),
      ]);
    } else {
      q = (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledgerId) &
                t.type.equals(type) &
                t.happenedAt.isBetweenValues(start, end)))
          .join([
        d.leftOuterJoin(db.categories,
            db.categories.id.equalsExp(db.transactions.categoryId)),
      ]);
    }

    final rows = await q.get();
    final map = <int?, double>{};
    final names = <int?, String>{};
    final icons = <int?, String?>{};

    for (final r in rows) {
      final t = r.readTable(db.transactions);

      // ✅ 支出模式下过滤转账
      if (type == 'expense') {
        final toAcc = r.readTableOrNull(db.accounts);
        final isExpense = t.type == 'expense' ||
            (t.type == 'transfer' &&
                (toAcc?.type == 'loan' || toAcc?.type == 'credit_card'));

        if (!isExpense) continue;
      }

      final c = r.readTableOrNull(db.categories);
      final id = c?.id;
      final name = c?.name ?? '未分类';
      final icon = c?.icon;
      names[id] = name;
      icons[id] = icon;
      map.update(id, (v) => v + t.amount, ifAbsent: () => t.amount);
    }

    final list = map.entries
        .map((e) => (
              id: e.key,
              name: names[e.key] ?? '未分类',
              icon: icons[e.key],
              total: e.value
            ))
        .toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    return list;
  }

  @override
  Future<
      List<
          ({
            int? id,
            String name,
            String? icon,
            int? parentId,
            int level,
            double total
          })>> totalsByCategoryWithHierarchy({
    required int ledgerId,
    required String type,
    required DateTime start,
    required DateTime end,
  }) async {
    // ✅ 支出类型需要包含转账到借贷/信用卡账户
    d.JoinedSelectStatement q;
    if (type == 'expense') {
      q = (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledgerId) &
                t.happenedAt.isBetweenValues(start, end) &
                (t.type.equals('expense') |
                    t.type.equals('transfer')))) // ← 关键修复！
          .join([
        d.leftOuterJoin(db.categories,
            db.categories.id.equalsExp(db.transactions.categoryId)),
        d.leftOuterJoin(
            db.accounts, db.accounts.id.equalsExp(db.transactions.toAccountId)),
      ]);
    } else {
      q = (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledgerId) &
                t.type.equals(type) &
                t.happenedAt.isBetweenValues(start, end)))
          .join([
        d.leftOuterJoin(db.categories,
            db.categories.id.equalsExp(db.transactions.categoryId)),
      ]);
    }

    final rows = await q.get();
    final map = <int?, double>{};
    final categoryInfo =
        <int?, ({String name, String? icon, int? parentId, int level})>{};

    for (final r in rows) {
      final t = r.readTable(db.transactions);

      // ✅ 支出模式下过滤转账
      if (type == 'expense') {
        final toAcc = r.readTableOrNull(db.accounts);
        final isExpense = t.type == 'expense' ||
            (t.type == 'transfer' &&
                (toAcc?.type == 'loan' || toAcc?.type == 'credit_card'));
        if (!isExpense) continue;
      }

      final c = r.readTableOrNull(db.categories);
      final id = c?.id;

      if (c != null) {
        categoryInfo[id] = (
          name: c.name,
          icon: c.icon,
          parentId: c.parentId,
          level: c.level,
        );
      } else {
        categoryInfo[id] = (
          name: '未分类',
          icon: null,
          parentId: null,
          level: 1,
        );
      }

      map.update(id, (v) => v + t.amount, ifAbsent: () => t.amount);
    }

    final list = map.entries.map((e) {
      final info = categoryInfo[e.key]!;
      return (
        id: e.key,
        name: info.name,
        icon: info.icon,
        parentId: info.parentId,
        level: info.level,
        total: e.value,
      );
    }).toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    return list;
  }

  @override
  Future<List<({DateTime day, double total})>> totalsByDay({
    required int ledgerId,
    required String type,
    required DateTime start,
    required DateTime end,
  }) async {
    // ✅ 支出类型需要包含转账到借贷/信用卡账户
    List<Transaction> rows;
    if (type == 'expense') {
      // 查询支出交易 + 转账到借贷/信用卡的交易
      final query = (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledgerId) &
                t.happenedAt.isBetweenValues(start, end)))
          .join([
        d.leftOuterJoin(
            db.accounts, db.accounts.id.equalsExp(db.transactions.toAccountId)),
      ]);

      final joinRows = await query.get();
      rows = joinRows
          .where((r) {
            final t = r.readTable(db.transactions);
            final toAcc = r.readTableOrNull(db.accounts);
            // 包含：1. 类型为expense 2. 转账到借贷/信用卡
            return t.type == 'expense' ||
                (t.type == 'transfer' &&
                    (toAcc?.type == 'loan' || toAcc?.type == 'credit_card'));
          })
          .map((r) => r.readTable(db.transactions))
          .toList();
    } else {
      // 收入等其他类型正常查询
      rows = await (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledgerId) &
                t.type.equals(type) &
                t.happenedAt.isBetweenValues(start, end)))
          .get();
    }

    final map = <DateTime, double>{};
    for (final t in rows) {
      final dt = t.happenedAt.toLocal();
      final day = DateTime(dt.year, dt.month, dt.day);
      map.update(day, (v) => v + t.amount, ifAbsent: () => t.amount);
    }
    // ensure full range continuity
    final result = <({DateTime day, double total})>[];
    for (DateTime d = DateTime(start.year, start.month, start.day);
        d.isBefore(end);
        d = d.add(const Duration(days: 1))) {
      result.add((day: d, total: map[d] ?? 0));
    }
    return result;
  }

  @override
  Future<List<({DateTime month, double total})>> totalsByMonth({
    required int ledgerId,
    required String type,
    required int year,
  }) async {
    final start = DateTime(year, 1, 1);
    final end = DateTime(year + 1, 1, 1);

    // ✅ 支出类型需要包含转账到借贷/信用卡账户
    List<Transaction> rows;
    if (type == 'expense') {
      final query = (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledgerId) &
                t.happenedAt.isBetweenValues(start, end)))
          .join([
        d.leftOuterJoin(
            db.accounts, db.accounts.id.equalsExp(db.transactions.toAccountId)),
      ]);

      final joinRows = await query.get();
      rows = joinRows
          .where((r) {
            final t = r.readTable(db.transactions);
            final toAcc = r.readTableOrNull(db.accounts);
            return t.type == 'expense' ||
                (t.type == 'transfer' &&
                    (toAcc?.type == 'loan' || toAcc?.type == 'credit_card'));
          })
          .map((r) => r.readTable(db.transactions))
          .toList();
    } else {
      rows = await (db.select(db.transactions)
            ..where((t) =>
                t.ledgerId.equals(ledgerId) &
                t.type.equals(type) &
                t.happenedAt.isBetweenValues(start, end)))
          .get();
    }

    final map = <int, double>{};
    for (final t in rows) {
      final dt = t.happenedAt.toLocal();
      map.update(dt.month, (v) => v + t.amount, ifAbsent: () => t.amount);
    }
    final result = <({DateTime month, double total})>[];
    for (int m = 1; m <= 12; m++) {
      result.add((month: DateTime(year, m, 1), total: map[m] ?? 0));
    }
    return result;
  }

  @override
  Future<List<({int year, double total})>> totalsByYearSeries({
    required int ledgerId,
    required String type,
  }) async {
    // ✅ 支出类型需要包含转账到借贷/信用卡账户
    List<Transaction> rows;
    if (type == 'expense') {
      final query = (db.select(db.transactions)
            ..where((t) => t.ledgerId.equals(ledgerId)))
          .join([
        d.leftOuterJoin(
            db.accounts, db.accounts.id.equalsExp(db.transactions.toAccountId)),
      ]);

      final joinRows = await query.get();
      rows = joinRows
          .where((r) {
            final t = r.readTable(db.transactions);
            final toAcc = r.readTableOrNull(db.accounts);
            return t.type == 'expense' ||
                (t.type == 'transfer' &&
                    (toAcc?.type == 'loan' || toAcc?.type == 'credit_card'));
          })
          .map((r) => r.readTable(db.transactions))
          .toList();
    } else {
      rows = await (db.select(db.transactions)
            ..where((t) => t.ledgerId.equals(ledgerId) & t.type.equals(type)))
          .get();
    }

    if (rows.isEmpty) return const [];
    final map = <int, double>{};
    int minYear = 9999, maxYear = 0;
    for (final t in rows) {
      final y = t.happenedAt.toLocal().year;
      if (y < minYear) minYear = y;
      if (y > maxYear) maxYear = y;
      map.update(y, (v) => v + t.amount, ifAbsent: () => t.amount);
    }
    final out = <({int year, double total})>[];
    for (int y = minYear; y <= maxYear; y++) {
      out.add((year: y, total: map[y] ?? 0));
    }
    return out;
  }

  /// 计算指定时间范围内的收支统计
  ///
  /// ⚠️ 重要：使用 _calculateIncomeExpense 方法避免重复统计
  @override
  Future<(double income, double expense)> totalsInRange({
    required int ledgerId,
    required DateTime start,
    required DateTime end,
  }) async {
    final list = await (db.select(db.transactions)
          ..where((t) =>
              t.ledgerId.equals(ledgerId) &
              t.happenedAt.isBetweenValues(start, end)))
        .get();

    // ✅ 使用统一的计算方法，避免信用卡消费重复统计
    return await _calculateIncomeExpense(list);
  }

  /// 计算指定月份的收支统计
  ///
  /// 会自动处理：
  /// - income 类型计入收入
  /// - expense 类型计入支出
  /// - transfer 类型根据目标账户判断是否计入支出（还贷、转给其他人等）
  @override
  Future<(double income, double expense)> monthlyTotals({
    required int ledgerId,
    required DateTime month,
  }) async {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);

    final list = await (db.select(db.transactions)
          ..where((t) =>
              t.ledgerId.equals(ledgerId) &
              t.happenedAt.isBetweenValues(start, end)))
        .get();

    return await _calculateIncomeExpense(list);
  }

  /// 计算交易列表的收支统计（用于结余计算）
  ///
  /// ⚠️ 重要：这里计算的是"现金流"，而非"消费"
  ///
  /// 账户类型说明：
  /// - 普通账户（储蓄卡、现金等）：expense立即算支出
  /// - 信用卡/借贷账户：expense不算支出（因为钱还没真的出去），只有还款时才算
  ///
  /// 处理规则：
  /// 1. income类型 → 计入收入
  /// 2. expense类型：
  ///    - 来源是普通账户 → 计入支出（现金消费）
  ///    - 来源是loan/credit_card → 不计入（欠债，不是现金流出）
  /// 3. transfer类型：
  ///    - 目标是loan/credit_card → 计入支出（还债，现金流出）
  ///    - 其他 → 不计入（账户间转账）
  ///
  /// 示例场景：
  /// ```
  /// 第1个月：
  ///   - 刷信用卡100元（expense + 信用卡账户）→ 不算支出 ✓
  ///   - 现金买菜50元（expense + 现金账户）→ 算支出 ✓
  ///   - 还房贷200元（transfer → 借贷账户）→ 算支出 ✓
  ///   本月支出 = 50 + 200 = 250
  ///
  /// 第2个月：
  ///   - 还信用卡100元（transfer → 信用卡）→ 算支出 ✓
  ///   本月支出 = 100
  ///
  /// 总支出 = 250 + 100 = 350（正确，无重复）
  /// ```
  Future<(double income, double expense)> _calculateIncomeExpense(
    List<Transaction> transactions,
  ) async {
    // 构建账户类型映射表（包含来源和目标账户）
    final accounts = await db.select(db.accounts).get();
    final Map<int, String> accountTypeMap = {};
    for (final account in accounts) {
      accountTypeMap[account.id] = account.type;
    }

    // 统计收支
    double income = 0, expense = 0;
    for (final t in transactions) {
      if (t.type == 'income') {
        // 收入：全部计入
        income += t.amount;
      } else if (t.type == 'expense') {
        // ✅ 关键修改：排除信用卡/借贷账户的消费
        //
        // 原因：刷信用卡消费时，钱并没有真的从你手里出去
        // 只有还款时才是真正的现金流出
        //
        // 场景示例：
        // - 刷信用卡买东西（expense + 信用卡）→ 不算支出（欠债）
        // - 用现金买东西（expense + 现金）→ 算支出（真花了）
        final fromAccountType =
            t.accountId != null ? accountTypeMap[t.accountId] : null;

        // 只有非信用卡/借贷账户的消费才计入支出
        if (fromAccountType != 'loan' && fromAccountType != 'credit_card') {
          expense += t.amount;
        }
        // 否则：来源是loan/credit_card的expense，不计入（这是欠债，不是支出）
      } else if (t.type == 'transfer') {
        // 处理转账：还贷/还信用卡算支出
        //
        // 场景示例：
        // - 转账还信用卡（储蓄卡 → 信用卡）→ 算支出（钱真的出去了）
        // - 转账给朋友（储蓄卡 → null）→ 算支出（钱出去了）
        // - 账户间转账（储蓄卡A → 储蓄卡B）→ 不算支出（只是挪位置）
        if (t.toAccountId != null) {
          final toAccountType = accountTypeMap[t.toAccountId];
          if (toAccountType == 'loan' || toAccountType == 'credit_card') {
            // 还债算支出（现金流出）
            expense += t.amount;
          }
          // 否则：转到其他普通账户，不算支出（只是账户间转移）
        } else {
          // toAccountId为null：转给其他人/外部消费，算支出
          expense += t.amount;
        }
      }
    }

    return (income, expense);
  }

  /// 计算指定年份的收支统计
  ///
  /// ⚠️ 重要：使用 _calculateIncomeExpense 方法避免重复统计
  @override
  Future<(double income, double expense)> yearlyTotals({
    required int ledgerId,
    required int year,
  }) async {
    final start = DateTime(year, 1, 1);
    final end = DateTime(year + 1, 1, 1);
    final list = await (db.select(db.transactions)
          ..where((t) =>
              t.ledgerId.equals(ledgerId) &
              t.happenedAt.isBetweenValues(start, end)))
        .get();

    // ✅ 使用统一的计算方法，避免信用卡消费重复统计
    return await _calculateIncomeExpense(list);
  }

  /// ========== 负债数据查询方法 ==========

  @override
  Future<List<({DateTime day, double total})>> debtTotalsByDay({
    required int ledgerId,
    required DateTime start,
    required DateTime end,
  }) async {
    // 查询该账本下的所有负债账户（信用卡 + 负债账户）
    final debtAccounts = await (db.select(db.accounts)
          ..where((a) =>
              a.ledgerId.equals(ledgerId) &
              (a.type.equals('credit_card') | a.type.equals('loan'))))
        .get();

    if (debtAccounts.isEmpty) {
      // 没有负债账户，返回全0数据
      return _generateEmptyDailySeries(start, end);
    }

    // 按天统计每个账户的负债余额
    final result = <({DateTime day, double total})>[];
    for (DateTime d = DateTime(start.year, start.month, start.day);
        d.isBefore(end);
        d = d.add(const Duration(days: 1))) {
      double dayDebt = 0;

      // 累加所有负债账户在当天的余额（绝对值）
      for (final account in debtAccounts) {
        final balance = await _getAccountBalanceAtDate(account.id, ledgerId, d);
        dayDebt += balance.abs(); // 取绝对值，负债显示为正数
      }

      result.add((day: d, total: dayDebt));
    }

    return result;
  }

  @override
  Future<List<({DateTime month, double total})>> debtTotalsByMonth({
    required int ledgerId,
    required int year,
  }) async {
    // 查询该账本下的所有负债账户
    final debtAccounts = await (db.select(db.accounts)
          ..where((a) =>
              a.ledgerId.equals(ledgerId) &
              (a.type.equals('credit_card') | a.type.equals('loan'))))
        .get();

    if (debtAccounts.isEmpty) {
      // 没有负债账户，返回全0数据
      return List.generate(
        12,
        (i) => (month: DateTime(year, i + 1, 1), total: 0.0),
      );
    }

    // 按月统计（取每月最后一天的负债总额）
    final result = <({DateTime month, double total})>[];
    for (int m = 1; m <= 12; m++) {
      final monthDate = DateTime(year, m, 1);
      // 计算该月最后一天
      final lastDayOfMonth =
          DateTime(year, m + 1, 1).subtract(const Duration(days: 1));

      double monthDebt = 0;
      for (final account in debtAccounts) {
        final balance = await _getAccountBalanceAtDate(
            account.id, ledgerId, lastDayOfMonth);
        monthDebt += balance.abs();
      }

      result.add((month: monthDate, total: monthDebt));
    }

    return result;
  }

  @override
  Future<List<({int year, double total})>> debtTotalsByYearSeries({
    required int ledgerId,
  }) async {
    // 查询该账本下的所有负债账户
    final debtAccounts = await (db.select(db.accounts)
          ..where((a) =>
              a.ledgerId.equals(ledgerId) &
              (a.type.equals('credit_card') | a.type.equals('loan'))))
        .get();

    if (debtAccounts.isEmpty) {
      return const [];
    }

    // 获取所有交易的年份范围
    final transactions = await (db.select(db.transactions)
          ..where((t) => t.ledgerId.equals(ledgerId)))
        .get();

    if (transactions.isEmpty) {
      return const [];
    }

    int minYear = 9999, maxYear = 0;
    for (final t in transactions) {
      final y = t.happenedAt.toLocal().year;
      if (y < minYear) minYear = y;
      if (y > maxYear) maxYear = y;
    }

    // 按年统计（取每年最后一天的负债总额）
    final result = <({int year, double total})>[];
    for (int y = minYear; y <= maxYear; y++) {
      final lastDayOfYear = DateTime(y, 12, 31);

      double yearDebt = 0;
      for (final account in debtAccounts) {
        final balance =
            await _getAccountBalanceAtDate(account.id, ledgerId, lastDayOfYear);
        yearDebt += balance.abs();
      }

      result.add((year: y, total: yearDebt));
    }

    return result;
  }

  /// 辅助方法：获取账户在指定日期的余额
  ///
  /// @param accountId 账户ID
  /// @param ledgerId 账本ID
  /// @param date 指定日期
  /// @return 账户余额（负数表示负债）
  Future<double> _getAccountBalanceAtDate(
    int accountId,
    int ledgerId,
    DateTime date,
  ) async {
    // 查询该日期之前的所有交易
    final endDate = date.add(const Duration(days: 1)); // 包含当天的所有交易

    // 查询该账户的初始余额
    final account = await (db.select(db.accounts)
          ..where((a) => a.id.equals(accountId)))
        .getSingleOrNull();

    if (account == null) return 0;

    double balance = account.initialBalance;

    // 查询该账户相关的所有交易（截止到指定日期）
    final transactions = await (db.select(db.transactions)
          ..where((t) =>
              t.ledgerId.equals(ledgerId) &
              t.happenedAt.isSmallerThanValue(endDate) &
              ((t.accountId.equals(accountId)) |
                  (t.toAccountId.equals(accountId)))))
        .get();

    // 计算余额变化
    for (final t in transactions) {
      if (t.type == 'income') {
        // 收入：增加余额
        if (t.accountId == accountId) {
          balance += t.amount;
        }
      } else if (t.type == 'expense') {
        // 支出：减少余额
        if (t.accountId == accountId) {
          balance -= t.amount;
        }
      } else if (t.type == 'transfer') {
        // 转账：根据方向增减
        if (t.accountId == accountId) {
          // 转出：减少余额
          balance -= t.amount;
        }
        if (t.toAccountId == accountId) {
          // 转入：增加余额
          balance += t.amount;
        }
      }
    }

    return balance;
  }

  /// 辅助方法：生成空的每日数据序列
  List<({DateTime day, double total})> _generateEmptyDailySeries(
    DateTime start,
    DateTime end,
  ) {
    final result = <({DateTime day, double total})>[];
    for (DateTime d = DateTime(start.year, start.month, start.day);
        d.isBefore(end);
        d = d.add(const Duration(days: 1))) {
      result.add((day: d, total: 0.0));
    }
    return result;
  }
}
