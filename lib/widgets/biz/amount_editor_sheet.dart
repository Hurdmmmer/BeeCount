import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:beecount/widgets/ui/wheel_date_picker.dart';
import '../../styles/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../services/data/note_history_service.dart';
import '../../providers.dart';
import '../../pages/tag/tag_edit_page.dart';
import 'note_picker_dialog.dart';
import 'account_selector.dart';
import 'tag_chip.dart';

typedef AmountEditorResult = ({
  double amount,
  String? note,
  DateTime date,
  int? accountId,
  List<int> tagIds,
});

class AmountEditorSheet extends ConsumerStatefulWidget {
  final String categoryName; // 仅用于上层提交，不在UI展示
  final DateTime initialDate;
  final double? initialAmount;
  final String? initialNote;
  final int? initialAccountId;
  final List<int>? initialTagIds; // 初始标签ID列表
  final bool showAccountPicker; // 是否显示账户选择
  final String? transactionType; // 新增：'expense' 或 'income'
  final ValueChanged<AmountEditorResult> onSubmit;
  final int ledgerId;

  const AmountEditorSheet({
    super.key,
    required this.categoryName,
    required this.initialDate,
    this.initialAmount,
    this.initialNote,
    this.initialAccountId,
    this.initialTagIds,
    this.showAccountPicker = false,
    this.transactionType, // 新增可选参数
    required this.onSubmit,
    required this.ledgerId,
  });

  @override
  ConsumerState<AmountEditorSheet> createState() => _AmountEditorSheetState();
}

class _AmountEditorSheetState extends ConsumerState<AmountEditorSheet> {
  late String _amountStr;
  late DateTime _date;
  int? _selectedAccountId;
  final bool _negative = false; // 显示用途，仅影响UI，不改变保存逻辑
  final TextEditingController _noteCtrl = TextEditingController();

  // 高频备注列表（包含使用次数）
  List<({String note, int count})> _frequentNotes = [];

  // 备注框焦点节点
  final FocusNode _noteFocusNode = FocusNode();
  bool _noteFieldHasFocus = false;

  // 防重复提交标志
  bool _isSubmitting = false;

  // 已选标签ID列表
  late List<int> _selectedTagIds;

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate;
    _selectedAccountId = widget.initialAccountId;
    _selectedTagIds = List.from(widget.initialTagIds ?? []);
    // 保留原始小数（最多两位），避免编辑已有记录时小数被截断为整数
    final init = widget.initialAmount ?? 0;
    final s = init.toStringAsFixed(2);
    // 去除多余 0 和结尾的小数点
    final trimmed = s.contains('.')
        ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
        : s;
    _amountStr = trimmed.isEmpty ? '0' : trimmed;
    _noteCtrl.text = widget.initialNote ?? '';

    // 监听焦点变化
    _noteFocusNode.addListener(() {
      setState(() {
        _noteFieldHasFocus = _noteFocusNode.hasFocus;
      });
    });

    // 加载最近使用的备注
    _loadRecentNotes();
  }

  @override
  void dispose() {
    _noteFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadRecentNotes() async {
    final repo = ref.read(repositoryProvider);
    final notes = await NoteHistoryService.getFrequentNotes(
      repo,
      widget.ledgerId,
      limit: 20,
    );
    setState(() {
      _frequentNotes = notes;
    });
  }

  void _append(String s) {
    setState(() {
      String next = _amountStr;
      if (s == '.') {
        if (next.contains('.')) return;
        next += '.';
      } else {
        // 限制两位小数
        if (next.contains('.')) {
          final dot = next.indexOf('.');
          final decimals = next.length - dot - 1;
          if (s != '.' && decimals >= 2) return;
        }
        // 去除前导 0
        if (next == '0') {
          next = s;
        } else if (next == '-0') {
          next = '-$s';
        } else {
          next += s;
        }
      }

      // 验证最大值：99,999,999.99
      final val = double.tryParse(next);
      if (val != null && val.abs() > 99999999.99) return;

      _amountStr = next;
    });
    SystemSound.play(SystemSoundType.click);
  }

  void _backspace() {
    setState(() {
      if (_amountStr.isEmpty) return;
      _amountStr = _amountStr.substring(0, _amountStr.length - 1);
      if (_amountStr.isEmpty) _amountStr = '0';
    });
    SystemSound.play(SystemSoundType.click);
  }

  /// 格式化显示金额（千分位）
  String _formatAmount(String s) {
    if (s.isEmpty) return '0';

    // 处理符号
    String prefix = '';
    String content = s;
    if (s.startsWith('-')) {
      prefix = '-';
      content = s.substring(1);
    }

    final parts = content.split('.');
    String integerPart = parts[0];

    // 千分位正则
    final RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    String formattedInt =
        integerPart.replaceAllMapped(reg, (Match m) => '${m[1]},');

    if (parts.length > 1) {
      return '$prefix$formattedInt.${parts[1]}';
    } else if (s.endsWith('.')) {
      return '$prefix$formattedInt.';
    }
    return '$prefix$formattedInt';
  }

  void _pickDate() async {
    // 关闭键盘，避免选择日期后键盘重新弹出
    FocusManager.instance.primaryFocus?.unfocus();

    // 等待键盘完全关闭
    await Future.delayed(const Duration(milliseconds: 100));

    if (!mounted) return;

    final showTime = ref.read(showTransactionTimeProvider);

    if (showTime) {
      // 显示时间功能开启时，使用两步选择器（先日期后时间）
      final res = await showWheelDateTimePicker(
        context,
        initial: _date,
        maxDate: DateTime.now(),
      );
      if (res != null) setState(() => _date = res);
    } else {
      // 普通模式，只选择日期
      final res = await showWheelDatePicker(
        context,
        initial: _date,
        mode: WheelDatePickerMode.ymd,
        maxDate: DateTime.now(),
      );
      if (res != null) setState(() => _date = res);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final text = Theme.of(context).textTheme;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    // 如果备注框有焦点且键盘弹出，固定增加100的padding
    final extraPadding =
        (_noteFieldHasFocus && keyboardHeight > 0) ? 100.0 : 0.0;

    double parsed() => double.tryParse(_amountStr) ?? 0.0;

    Widget keyBtn(String label,
        {Color? bg,
        Color? fg,
        VoidCallback? onTap,
        VoidCallback? onLongPress, // 修复：添加 onLongPress 参数
        double height = 60,
        Widget? icon}) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: Material(
          color: bg ?? BeeTokens.surfaceKey(context),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            onLongPress: onLongPress, // 修复：传递 onLongPress
            child: Container(
              height: height,
              alignment: Alignment.center,
              child: icon ??
                  Text(
                    label,
                    style: text.titleMedium?.copyWith(
                      color: fg ?? BeeTokens.textPrimary(context),
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            ),
          ),
        ),
      );
    }

    String fmtDate(DateTime d) => '${d.year}/${d.month}/${d.day}';
    String fmtTime(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';
    final showTime = ref.watch(showTransactionTimeProvider);

    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 100),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + extraPadding,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 金额显示区域优化（删除顶部标签）
            // 金额标签和数字同行布局
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  AppLocalizations.of(context).amount,
                  style: TextStyle(
                    fontSize: 40, // 增大到40px，稍小于数字48px
                    color: BeeTokens.textSecondary(context),
                    fontWeight: FontWeight.w700, // 加粗
                  ),
                ),
                Flexible(
                  child: Text(
                    (_negative ? '-' : '') + _formatAmount(_amountStr),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: primary,
                      fontSize: 48, // 从36增加到48
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32), // 增加间距到32px，更多呼吸空间
            // 2. 备注输入区域
            TextField(
              focusNode: _noteFocusNode,
              controller: _noteCtrl,
              style: TextStyle(color: BeeTokens.textPrimary(context)),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).noteOptional, // 明确标注可选
                hintStyle: TextStyle(
                  color: BeeTokens.textTertiary(context),
                  fontSize: 14,
                ),
                isDense: true,
                border: UnderlineInputBorder(
                  // 改为下划线
                  borderSide: BorderSide(
                    color: BeeTokens.border(context).withValues(alpha: 0.2),
                    width: 0.5,
                  ),
                ),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(
                    color: BeeTokens.border(context).withValues(alpha: 0.2),
                    width: 0.5,
                  ),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(
                    color: BeeTokens.border(context),
                    width: 1.0,
                  ),
                ),
                filled: false,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 8), // 减少垂直padding
                prefixIcon: _frequentNotes.isNotEmpty
                    ? GestureDetector(
                        onTap: () async {
                          await showDialog(
                            context: context,
                            builder: (context) => NotePickerDialog(
                              ledgerId: widget.ledgerId,
                              categoryId: null,
                              onNotePicked: (note) {
                                setState(() {
                                  _noteCtrl.text = note;
                                  _noteCtrl.selection =
                                      TextSelection.fromPosition(
                                    TextPosition(offset: note.length),
                                  );
                                });
                              },
                            ),
                          );
                        },
                        child: Icon(
                          Icons.history,
                          color: BeeTokens.iconSecondary(context),
                          size: 20,
                        ),
                      )
                    : null,
                prefixIconConstraints: _frequentNotes.isNotEmpty
                    ? const BoxConstraints(minWidth: 40, minHeight: 20)
                    : null,
              ),
            ),

            // 3. 账户选择区域
            if (widget.showAccountPicker) ...[
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).account,
                style: TextStyle(
                  fontSize: 12,
                  color: BeeTokens.textSecondary(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Consumer(
                builder: (context, ref, child) {
                  final accountFeatureAsync =
                      ref.watch(accountFeatureEnabledProvider);
                  return accountFeatureAsync.when(
                    data: (enabled) {
                      if (!enabled) return const SizedBox.shrink();
                      return AccountSelector(
                        selectedAccountId: _selectedAccountId,
                        ledgerId: widget.ledgerId,
                        transactionType: widget.transactionType, // 传递交易类型
                        onAccountSelected: (accountId) {
                          setState(() {
                            _selectedAccountId = accountId;
                          });
                        },
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  );
                },
              ),
            ],
            // 4. 标签选择区域
            const SizedBox(height: 12),
            _buildTagSelector(),
            const SizedBox(height: 12),
            // 5. 键盘区域 (新布局)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 左侧数字键盘
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: keyBtn('7', onTap: () => _append('7'))),
                          Expanded(
                              child: keyBtn('8', onTap: () => _append('8'))),
                          Expanded(
                              child: keyBtn('9', onTap: () => _append('9'))),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                              child: keyBtn('4', onTap: () => _append('4'))),
                          Expanded(
                              child: keyBtn('5', onTap: () => _append('5'))),
                          Expanded(
                              child: keyBtn('6', onTap: () => _append('6'))),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                              child: keyBtn('1', onTap: () => _append('1'))),
                          Expanded(
                              child: keyBtn('2', onTap: () => _append('2'))),
                          Expanded(
                              child: keyBtn('3', onTap: () => _append('3'))),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                              child: keyBtn('.', onTap: () => _append('.'))),
                          Expanded(
                              child: keyBtn('0', onTap: () => _append('0'))),
                          // 空占位，保持排版对齐
                          const Expanded(child: SizedBox(height: 72)),
                        ],
                      ),
                    ],
                  ),
                ),
                // 右侧功能键
                Expanded(
                  flex: 1,
                  child: Column(
                    children: [
                      // 日期按钮
                      keyBtn(
                        '',
                        bg: BeeTokens.surfaceKeySecondary(context),
                        onTap: () {
                          SystemSound.play(SystemSoundType.click);
                          _pickDate();
                        },
                        icon: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(fmtDate(_date),
                                style: text.labelSmall?.copyWith(
                                    color: BeeTokens.textPrimary(context),
                                    fontWeight: FontWeight.w600)),
                            if (showTime) ...[
                              const SizedBox(height: 2),
                              Text(fmtTime(_date),
                                  style: text.labelSmall?.copyWith(
                                      color: BeeTokens.textSecondary(context),
                                      fontWeight: FontWeight.w500)),
                            ],
                          ],
                        ),
                      ),
                      // 退格按钮
                      keyBtn(
                        '',
                        onTap: _backspace,
                        onLongPress: () {
                          setState(() {
                            _amountStr = '0';
                          });
                          HapticFeedback.mediumImpact();
                        },
                        icon: Icon(Icons.backspace_outlined,
                            color: BeeTokens.textPrimary(context)),
                      ),
                      // 完成按钮 (高度为其他按钮的2倍稍多一点，覆盖两行)
                      Builder(builder: (context) {
                        final cur = parsed();
                        final isEnabled = cur > 0 && !_isSubmitting && (
                          !widget.showAccountPicker ||  // ✅ 如果不显示账户选择器（转账场景），不检查账户
                          _selectedAccountId != null     // ✅ 如果显示账户选择器（支出/收入），必须选账户
                        );
                        return keyBtn(
                          '',
                          height: 132, // 60*2 + 12
                          bg: isEnabled
                              ? primary
                              : BeeTokens.surfaceDisabled(context),
                          onTap: isEnabled
                              ? () async {
                                  if (_isSubmitting) return;
                                  setState(() => _isSubmitting = true);
                                  HapticFeedback.lightImpact();
                                  SystemSound.play(SystemSoundType.click);

                                  try {
                                    widget.onSubmit((
                                      amount: cur,
                                      note: _noteCtrl.text.isEmpty
                                          ? null
                                          : _noteCtrl.text,
                                      date: _date,
                                      accountId: _selectedAccountId,
                                      tagIds: _selectedTagIds,
                                    ));
                                  } finally {
                                    if (mounted) {
                                      setState(() => _isSubmitting = false);
                                    }
                                  }
                                }
                              : null,
                          icon: _isSubmitting
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white),
                                  ),
                                )
                              : Text(
                                  AppLocalizations.of(context).commonFinish,
                                  style: TextStyle(
                                      color: isEnabled
                                          ? Colors.white
                                          : BeeTokens.textTertiary(context),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700),
                                ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 构建标签选择区域
  Widget _buildTagSelector() {
    final allTagsAsync = ref.watch(allTagsProvider);

    return allTagsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (allTags) {
        // 构建列表项：所有标签 + 1个末尾的“新建”按钮
        // 如果没有标签，也至少显示“新建”按钮
        final itemCount = allTags.length + 1;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                AppLocalizations.of(context).tagName,
                style: TextStyle(
                  fontSize: 12,
                  color: BeeTokens.textSecondary(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(
              height: 32, // 设置适合 TagChipSize.medium 的高度
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: itemCount,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  // 末尾显示“新建”按钮
                  if (index == allTags.length) {
                    final primary = Theme.of(context).colorScheme.primary;

                    return GestureDetector(
                      onTap: () async {
                        // 跳转到新建标签页面
                        // 使用 Navigator 推入页面
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (context) => const TagEditPage(),
                              ),
                            )
                            .then((_) {});
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16), // 增加padding
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.1), // 主题色淡化背景
                          borderRadius: BorderRadius.circular(20), // 胶囊形状
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                             Icon(
                                 Icons.add,
                                size: 14,
                                color: primary.withValues(alpha: 0.8),
                              ),
                            Text(
                              AppLocalizations.of(context).tagCreate,
                              style: TextStyle(
                                fontSize: 12,
                                color: primary.withValues(alpha: 0.8),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final tag = allTags[index];
                  final isSelected = _selectedTagIds.contains(tag.id);

                  return TagChip(
                    name: tag.name,
                    color: tag.color,
                    size: TagChipSize.medium, // 使用中号尺寸易于点击
                    isSelected: isSelected, // 利用组件自带的选中样式
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selectedTagIds.remove(tag.id);
                        } else {
                          _selectedTagIds.add(tag.id);
                        }
                      });
                      HapticFeedback.selectionClick();
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
