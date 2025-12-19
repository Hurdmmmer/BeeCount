import 'package:beecount/utils/account_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../utils/category_utils.dart';
import '../category_icon.dart';
import '../../pages/category/category_manage_page.dart';

import '../../data/db.dart';
import '../../providers.dart';
import '../../l10n/app_localizations.dart';
import '../../styles/tokens.dart';
import '../../utils/sync_helpers.dart';
import '../biz/amount_editor_sheet.dart';
import '../ui/ui.dart';

/// 转账表单组件
/// 用于创建或编辑转账记录
class TransferForm extends ConsumerStatefulWidget {
  /// 转账完成回调
  final VoidCallback onTransferComplete;

  /// 初始转出账户ID（可选）
  final int? initialFromAccountId;

  /// 初始转入账户ID（可选）
  final int? initialToAccountId;

  /// 正在编辑的交易ID（编辑模式）
  final int? editingTransactionId;

  /// 初始金额（可选）
  final double? initialAmount;

  /// 初始备注（可选）
  final String? initialNote;

  /// 初始日期（可选）
  final DateTime? initialDate;

  /// 初始标签ID列表（可选）
  final List<int>? initialTagIds;

  final int? initialCategoryId;

  const TransferForm({
    super.key,
    required this.onTransferComplete,
    this.initialFromAccountId,
    this.initialToAccountId,
    this.editingTransactionId,
    this.initialAmount,
    this.initialNote,
    this.initialDate,
    this.initialTagIds,
    this.initialCategoryId,
  });

  @override
  ConsumerState<TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends ConsumerState<TransferForm> {
  int? _fromAccountId;
  int? _toAccountId;
  bool _autoOpened = false;
  // 初始分类ID
  int? _categoryId;
  int _selectedTargetTab = 0; // 新增：0=转入账户，1=其他人/消费
  int? _savedToAccountId; // 用于保存toAccountId

  @override
  void initState() {
    super.initState();
    // 初始化账户ID（用于编辑模式）
    _fromAccountId = widget.initialFromAccountId;
    _toAccountId = widget.initialToAccountId;
    _categoryId = widget.initialCategoryId;

    // 如果是编辑模式且两个账户都已选择，自动打开金额编辑弹窗
    if (widget.editingTransactionId != null && _fromAccountId != null) {
      // 如果toAccountId为null，需要设置tab为1（其他/消费）
      if (_toAccountId == null) {
        _selectedTargetTab = 1;
      }

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted && !_autoOpened) {
          _autoOpened = true;
          await _openAmountSheet();
        }
      });
    }
  }

  // 检查两个账户是否是相同币种
  Future<bool> _checkSameCurrency() async {
    // 转出账户必须存在
    if (_fromAccountId == null) return false;

    // 如果没有转入账户（转给其他人/消费），跳过币种检查
    if (_toAccountId == null) return true;

    final repo = ref.read(repositoryProvider);
    final fromAccount = await repo.getAccount(_fromAccountId!);
    final toAccount = await repo.getAccount(_toAccountId!);

    return fromAccount?.currency == toAccount?.currency;
  }

  /// 当两个账户都选择后，自动弹出金额输入弹窗
  Future<void> _openAmountSheet() async {
    final l10n = AppLocalizations.of(context);

    // 检查币种是否一致
    final sameCurrency = await _checkSameCurrency();
    if (!sameCurrency) {
      if (mounted) {
        showToast(context, l10n.transferDifferentCurrencyError);
        // 重置转入账户
        setState(() => _toAccountId = null);
      }
      return;
    }

    final repo = ref.read(repositoryProvider);
    final ledgerId = ref.read(currentLedgerIdProvider);

    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeTokens.surfaceSheet(context),
      builder: (context) => AmountEditorSheet(
        categoryName: l10n.transferTitle,
        initialDate: widget.initialDate ?? DateTime.now(),
        initialAmount: widget.initialAmount,
        initialNote: widget.initialNote,
        initialTagIds: widget.initialTagIds,
        showAccountPicker: false,
        ledgerId: ledgerId,
        onSubmit: (result) async {
          try {
            if (widget.editingTransactionId != null) {
              // 编辑模式：更新现有转账记录
              await repo.updateTransaction(
                id: widget.editingTransactionId!,
                type: 'transfer',
                amount: result.amount,
                categoryId: _categoryId, // 转账清空分类
                note: result.note,
                happenedAt: result.date,
                accountId: _fromAccountId,
              );
              // 更新 toAccountId（使用专用方法）
              await repo.updateTransactionFields(
                id: widget.editingTransactionId!,
                toAccountId: _toAccountId,
              );
              // 更新标签
              if (result.tagIds.isNotEmpty) {
                await repo.updateTransactionTags(
                  transactionId: widget.editingTransactionId!,
                  tagIds: result.tagIds,
                );
                // 刷新标签列表缓存
                ref.read(tagListRefreshProvider.notifier).state++;
              } else {
                // 编辑模式：如果没有选择标签，清除原有标签
                await repo
                    .removeAllTagsFromTransaction(widget.editingTransactionId!);
                ref.read(tagListRefreshProvider.notifier).state++;
              }

              // 统一处理：自动/手动同步与状态刷新
              await handleLocalChange(ref,
                  ledgerId: ledgerId, background: true);
              // 刷新统计
              ref.invalidate(countsForLedgerProvider(ledgerId));
              ref.read(statsRefreshProvider.notifier).state++;

              if (!context.mounted) return;
              Navigator.of(context).pop(); // 关闭金额输入弹窗
              showToast(context, l10n.transferUpdateSuccess);
              widget.onTransferComplete();
            } else {
              // 创建模式：新建转账记录
              final txId = await repo.addTransaction(
                ledgerId: ledgerId,
                type: 'transfer',
                amount: result.amount,
                accountId: _fromAccountId,
                toAccountId: _toAccountId,
                note: result.note,
                happenedAt: result.date,
                categoryId: _categoryId,
              );

              // 关联标签
              if (result.tagIds.isNotEmpty) {
                await repo.updateTransactionTags(
                  transactionId: txId,
                  tagIds: result.tagIds,
                );
                // 刷新标签列表缓存
                ref.read(tagListRefreshProvider.notifier).state++;
              }

              // 统一处理：自动/手动同步与状态刷新
              await handleLocalChange(ref, ledgerId: ledgerId, background: true);
              // 刷新统计
              ref.invalidate(countsForLedgerProvider(ledgerId));
              ref.read(statsRefreshProvider.notifier).state++;

              if (!context.mounted) return;
              Navigator.of(context).pop(); // 关闭金额输入弹窗
              showToast(context, l10n.transferCreateSuccess);

              // 重置状态
              setState(() {
                _fromAccountId = null;
                _toAccountId = null;
                _selectedTargetTab = 0;
                _categoryId = null;
              });

              widget.onTransferComplete();
            }
          } catch (e) {
            if (context.mounted) {
              Navigator.of(context).pop();
              showToast(context, '${l10n.commonError}: $e');
            }
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = ref.watch(primaryColorProvider);
    final allAccountsAsync = ref.watch(allAccountsStreamProvider);
    final currentLedgerAsync = ref.watch(currentLedgerProvider);
    final currentCurrency = currentLedgerAsync.asData?.value?.currency ?? 'CNY';

    return allAccountsAsync.when(
      data: (allAccounts) {
        // 只显示与当前账本同币种的账户
        final accounts = allAccounts
            .where((account) => account.currency == currentCurrency)
            .toList();

        if (accounts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                l10n.transferSelectAccount,
                style: TextStyle(color: Colors.grey[600]),
              ),
            ),
          );
        }

        // 根据转出账户过滤转入账户列表
        final toAccounts = _fromAccountId != null
            ? accounts.where((a) => a.id != _fromAccountId).toList()
            : accounts;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. 转出账户标题（居中）
              Center(
                child: Text(
                  l10n.transferFromAccount,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: BeeTokens.textPrimary(context),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. 转出账户网格（2行4列）
              _buildAccountGrid(accounts, true, primary),

              const SizedBox(height: 20),

              // 3. 分类选择
              Text(
                l10n.transferCategoryType,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 12),
              _buildCategorySelector(primary),

              const SizedBox(height: 16),

              // 4. 分隔线 + 箭头
              Row(
                children: [
                  Expanded(
                      child: Divider(color: Colors.grey[300], thickness: 1)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(Icons.arrow_downward, color: primary, size: 20),
                  ),
                  Expanded(
                      child: Divider(color: Colors.grey[300], thickness: 1)),
                ],
              ),

              const SizedBox(height: 16),

              // 5. Tab 切换
              _buildTargetTab(primary),

              const SizedBox(height: 16),

              // 6. 根据 Tab 显示内容
              if (_selectedTargetTab == 0)
                _buildAccountGrid(toAccounts, false, primary)
              else
                _buildOthersHint(),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(
        child: Text(
          '${l10n.commonError}: $err',
          style: const TextStyle(color: Colors.red),
        ),
      ),
    );
  }

  /// 构建账户网格：每页固定8个(4列*2行)，左右滑动分页
  Widget _buildAccountGrid(List<Account> accounts, bool isFrom, Color primary) {
    const pageSize = 8;
    const crossAxisCount = 4;
    const crossAxisSpacing = 12.0;
    const mainAxisSpacing = 12.0;
    const childAspectRatio = 0.85; // 你原来的
    const pageHorizontalPadding = 6.0; // ✅ 页与页边界的“缝”

    final total = accounts.length;
    final pageCount = (total / pageSize).ceil().clamp(1, 1 << 30);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Page 内部可用宽度（减去左右 padding）
        final pageWidth = constraints.maxWidth - pageHorizontalPadding * 2;

        // 单个格子宽度
        final itemWidth =
            (pageWidth - (crossAxisCount - 1) * crossAxisSpacing) /
                crossAxisCount;

        // 单个格子高度（由宽度和 childAspectRatio 推导）
        final itemHeight = itemWidth / childAspectRatio;

        // 两行固定网格总高度
        final gridHeight = itemHeight * 2 + mainAxisSpacing;

        return SizedBox(
          height: gridHeight, // ✅ 不写死像素：跟屏幕宽度联动自适应
          child: PageView.builder(
            physics: const PageScrollPhysics(),
            itemCount: pageCount,
            itemBuilder: (context, pageIndex) {
              final start = pageIndex * pageSize;
              final end = (start + pageSize).clamp(0, total);
              final pageAccounts = accounts.sublist(start, end);

              final displayList = List<Account?>.generate(pageSize, (i) {
                if (i < pageAccounts.length) return pageAccounts[i];
                return null;
              });

              return Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: pageHorizontalPadding),
                child: GridView.builder(
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    childAspectRatio: childAspectRatio,
                    crossAxisSpacing: crossAxisSpacing,
                    mainAxisSpacing: mainAxisSpacing,
                  ),
                  itemCount: pageSize,
                  itemBuilder: (context, index) {
                    final account = displayList[index];
                    if (account != null) {
                      final isSelected = isFrom
                          ? _fromAccountId == account.id
                          : _toAccountId == account.id;
                      return _buildAccountCard(
                          account, isSelected, isFrom, primary);
                    }
                    return _buildPlaceholderCard();
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }

// 占位符卡片
  Widget _buildPlaceholderCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!, width: 1),
      ),
    );
  }

// 分类选择器（5列网格布局）
  Widget _buildCategorySelector(Color primary) {
    final repo = ref.watch(repositoryProvider);

    return FutureBuilder<List<Category>>(
      future: repo.getTopLevelCategories('transfer'),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }

        final categories = snapshot.data!;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int i = 0; i < categories.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 32),
                  child: _buildCategoryCircle(
                      categories[i], _categoryId == categories[i].id, primary),
                ),
              _buildMoreButton(primary),
            ],
          ),
        );
      },
    );
  }

// 圆形分类按钮（匹配 category_selector 样式）
  Widget _buildCategoryCircle(
      Category category, bool isSelected, Color primary) {
    return InkWell(
      onTap: () {
        setState(() {
          if (_categoryId == category.id) {
            _categoryId = null;
          } else {
            _categoryId = category.id;
          }
        });
      },
      borderRadius: BorderRadius.circular(48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isSelected
                  ? primary.withValues(alpha: 0.25)
                  : BeeTokens.surfaceCategoryIcon(context),
              shape: BoxShape.circle,
            ),
            child: Icon(
              getCategoryIconData(category: category),
              size: 24,
              color: isSelected ? primary : BeeTokens.iconCategory(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            CategoryUtils.getDisplayName(category.name, context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: BeeTokens.textPrimary(context),
                ),
          ),
        ],
      ),
    );
  }

// "更多"按钮（匹配 category_selector 样式）
  Widget _buildMoreButton(Color primary) {
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CategoryManagePage(initialTabIndex: 2),
          ),
        );
      },
      borderRadius: BorderRadius.circular(48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: BeeTokens.surfaceCategoryIcon(context),
            ),
            child: Icon(
              Icons.settings_outlined,
              size: 24,
              color: primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).commonMore,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: BeeTokens.textPrimary(context),
                ),
          ),
        ],
      ),
    );
  }

// Tab 切换
  Widget _buildTargetTab(Color primary) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _selectedTargetTab = 0;
                if (_savedToAccountId != null) {
                  _toAccountId = _savedToAccountId;
                }
              }),
              child: Container(
                decoration: BoxDecoration(
                  color: _selectedTargetTab == 0 ? primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  AppLocalizations.of(context).transferToAccount,
                  style: TextStyle(
                    color: _selectedTargetTab == 0
                        ? Colors.white
                        : Colors.grey[700],
                    fontWeight: _selectedTargetTab == 0
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () async {
                setState(() {
                  if (_toAccountId != null) {
                    _savedToAccountId = _toAccountId;
                  }
                  _selectedTargetTab = 1;
                  _toAccountId = null; // 切换到"其他人"时清空
                });

                // 如果已选择转出账户，自动弹出金额弹窗
                if (_fromAccountId != null) {
                  await _openAmountSheet();
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  color: _selectedTargetTab == 1 ? primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  AppLocalizations.of(context).transferTargetOthers,
                  style: TextStyle(
                    color: _selectedTargetTab == 1
                        ? Colors.white
                        : Colors.grey[700],
                    fontWeight: _selectedTargetTab == 1
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

// "其他人/消费"提示
  Widget _buildOthersHint() {
    return Container(
      height: 100,
      alignment: Alignment.center,
      child: Text(
        AppLocalizations.of(context).transferTargetOthersHint,
        style: TextStyle(
          color: Colors.grey[600],
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _buildAccountCard(
    Account account,
    bool isSelected,
    bool isFrom,
    Color primary,
  ) {
    return InkWell(
      onTap: () async {
        setState(() {
          if (isFrom) {
            _fromAccountId = account.id;
            // 如果转入账户已选择且与转出账户相同，则清空转入账户
            if (_toAccountId == account.id) {
              _toAccountId = null;
            }
          } else {
            _toAccountId = account.id;
          }
        });

        // 如果两个账户都已选择，自动弹出金额输入弹窗
        if (_fromAccountId != null && _toAccountId != null) {
          await _openAmountSheet();
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? primary.withValues(alpha: 0.1) : Colors.white,
          border: Border.all(
            color: isSelected ? primary : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              AccountUtils.getIconForType(account.type),
              size: 32,
              color: isSelected ? primary : Colors.grey[600],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                account.name,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected ? primary : Colors.grey[800],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
