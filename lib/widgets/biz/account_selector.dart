import 'package:beecount/styles/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:collection/collection.dart';
import '../../data/db.dart';
import '../../utils/lru_cache.dart';
import '../../providers.dart';
import '../../services/system/logger_service.dart';
import '../../utils/account_utils.dart';
import '../../pages/account/account_edit_page.dart';
import '../../l10n/app_localizations.dart';

/// 账户选择器组件
/// 横滑标签形式，支持 LRU 排序
class AccountSelector extends ConsumerStatefulWidget {
  final int? selectedAccountId;
  final ValueChanged<int?> onAccountSelected;
  final int ledgerId;
  final String? transactionType; // 'expense', 'income', null(不过滤)

  const AccountSelector({
    super.key,
    required this.selectedAccountId,
    required this.onAccountSelected,
    required this.ledgerId,
    this.transactionType, // 可选参数
  });

  @override
  ConsumerState<AccountSelector> createState() => _AccountSelectorState();
}

class _AccountSelectorState extends ConsumerState<AccountSelector> {
  List<Account> _accounts = [];
  List<int> _lruOrder = [];
  late LRUCache _lruCache;
  bool _isLoading = true;

  // 记录初始选中的账户ID，用于排序（不随点击变化）
  int? _initialSelectedAccountId;

  @override
  void initState() {
    super.initState();
    _initialSelectedAccountId = widget.selectedAccountId;
    _lruCache = LRUCache(key: 'account_lru_${widget.ledgerId}', maxSize: 20);
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    try {
      final repo = ref.read(repositoryProvider);

      // 使用 provider 查询账本信息
      final ledger = await ref.read(ledgerByIdProvider(widget.ledgerId).future);
      if (ledger == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
        return;
      }

      // 获取所有账户，然后过滤与当前账本币种相同的账户
      final allAccounts = await repo.getAllAccounts();
      final accounts =
          allAccounts.where((a) => a.currency == ledger.currency).toList();

      // 获取 LRU 排序
      final lruOrder = await _lruCache.getOrderedIds();

      logger.debug('AccountSelector',
          '加载账户完成，初始选中: $_initialSelectedAccountId, LRU顺序: $lruOrder');

      if (mounted) {
        setState(() {
          _accounts = accounts;
          _lruOrder = lruOrder;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 根据交易类型过滤账户
  List<Account> _filterAccountsByType(List<Account> accounts) {
    if (widget.transactionType == null) {
      return accounts; // 不过滤
    }

    return accounts.where((account) {
      // 如果是当前选中的账户，始终保留（允许编辑现有交易）
      if (widget.selectedAccountId != null &&
          account.id == widget.selectedAccountId) {
        return true;
      }

      if (widget.transactionType == 'expense') {
        // 支出：排除 loan
        return account.type != 'loan';
      } else if (widget.transactionType == 'income') {
        // 收入：排除 credit_card 和 loan
        return account.type != 'credit_card' && account.type != 'loan';
      }
      return true; // 其他情况不过滤
    }).toList();
  }

  /// 根据 LRU 排序账户
  /// 使用初始选中的账户ID进行排序，避免点击时立即重排
  List<Account> _getSortedAccounts() {
    if (_accounts.isEmpty) return [];

    final List<Account> sorted = [];

    // 将初始选中的账户放在第一个（如果存在）
    if (_initialSelectedAccountId != null) {
      final selected =
          _accounts.where((a) => a.id == _initialSelectedAccountId).firstOrNull;
      if (selected != null) {
        sorted.add(selected);
      }
    }

    // 按 LRU 顺序添加其他账户
    for (final id in _lruOrder) {
      final account = _accounts
          .where((a) => a.id == id && a.id != _initialSelectedAccountId)
          .firstOrNull;
      if (account != null && !sorted.contains(account)) {
        sorted.add(account);
      }
    }

    // 添加未在 LRU 中的账户（按创建顺序）
    for (final account in _accounts) {
      if (!sorted.contains(account)) {
        sorted.add(account);
      }
    }

    return sorted;
  }

  void _onAccountTap(int? accountId) async {
    // 如果点击的是"新建账户"（accountId为null）
    if (accountId == null) {
      logger.debug('AccountSelector', '点击新建账户，跳转到创建页面');
      // 跳转到创建账户页面
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (context) => AccountEditPage(
          ledgerId: widget.ledgerId,
        ),
      ));
      // 返回后刷新账户列表
      logger.debug('AccountSelector', '从创建页面返回，刷新账户列表');
      _loadAccounts();
      return;
    }

    // 正常账户选择逻辑
    logger.debug('AccountSelector', '点击账户: $accountId, 当前LRU顺序: $_lruOrder');
    widget.onAccountSelected(accountId);

    // 只记录使用，不立即更新排序（下次加载时才生效）
    _lruCache.recordUsage(accountId);
    logger.debug('AccountSelector', '已记录使用，但不更新当前排序');
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 80, // ◄ 高度改为 80
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    final sortedAccounts = _getSortedAccounts();
    final filteredAccounts = _filterAccountsByType(sortedAccounts);

    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: filteredAccounts.length + 1, // 总是在末尾加上新建账户
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          // 如果账户的最后一个，则添加"新建账户"卡片
          if (index == filteredAccounts.length) {
            return _buildAccountCard(
              account: null, // null 代表新建账户
              isSelected: false,
              onTap: () => _onAccountTap(null),
            );
          }

          final account = filteredAccounts[index];
          final isSelected = widget.selectedAccountId == account.id;
          return _buildAccountCard(
            account: account,
            isSelected: isSelected,
            onTap: () => _onAccountTap(account.id),
          );
        },
      ),
    );
  }

  // 新增/修改：构建方形账户卡片
  Widget _buildAccountCard({
    required Account? account, // 传入 null 表示“无账户”
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final primaryColor = ref.watch(primaryColorProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 特殊处理：新建账户始终使用主题色
    final isCreateNew = account == null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width:80, // 加大尺寸，更精致
          height: 100,
          decoration: BoxDecoration(
            color: isSelected
                ? primaryColor.withValues(alpha: 0.1) // 选中时浅色
                : (isDark ? const Color(0xFF2C2C2E) : Colors.white), // 未选用白色
            border: Border.all(
              color: isSelected
                  ? primaryColor // 只有选中时才用主题色
                  : BeeTokens.borderStrong(context), 
              width: isSelected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(12), // 更大圆角
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 新建账户
              if (isCreateNew)
                Icon(
                  Icons.add,
                  size: 32,
                  color: primaryColor, // 主题色图标
                )
              else
                Icon(
                  AccountUtils.getIconForType(account.type),
                  size: 32,
                  color: isSelected
                      ? primaryColor
                      :BeeTokens.iconSecondary(context),
                ),
              const SizedBox(height: 8),
              // 名称
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  account == null
                      ? AppLocalizations.of(context)!.newAccount
                      : account.name,
                  style: TextStyle(
                    fontSize: 12,
                    color: isCreateNew
                        ? primaryColor
                        : (isSelected
                            ? primaryColor
                            : (isDark ? Colors.white70 : Colors.grey[800])),
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
