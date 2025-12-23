import 'package:beecount/widgets/biz/section_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../styles/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../charts/category_pie_chart.dart';
import '../category_icon.dart';
import '../../utils/category_color_manager.dart';
import '../../utils/ui_scale_extensions.dart'; // ✅ 响应式支持
import '../../pages/transaction/category_detail_page.dart';
import '../../utils/category_utils.dart';

/// 分类排行卡片 - 现代化设计
///
/// 布局：
/// - 上半部分：饼图(左) + 图例(右)
/// - 下半部分：分类列表(图标、名称、进度条、金额)
class CategoryRankingCard extends ConsumerStatefulWidget {
  final List<({int? id, String name, String? icon, double total})> catData;
  final double sum;
  final DateTime start;
  final DateTime end;
  final String scope;
  final DateTime selMonth;
  final String currencySymbol;

  const CategoryRankingCard({
    super.key,
    required this.catData,
    required this.sum,
    required this.start,
    required this.end,
    required this.scope,
    required this.selMonth,
    required this.currencySymbol,
  });

  @override
  ConsumerState<CategoryRankingCard> createState() =>
      CategoryRankingCardState();
}

/// 分类排行卡片状态
class CategoryRankingCardState extends ConsumerState<CategoryRankingCard> {
  int? _selectedIndex;
  late String currencySymbol;

  @override
  void initState() {
    super.initState();
    currencySymbol = widget.currencySymbol;
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = List.generate(
      widget.catData.length,
      (i) => CategoryColorManager.getCategoryColor(
        categoryId: widget.catData[i].id,
        categoryName: widget.catData[i].name,
        index: i,
      ),
    );

    final allLabel = AppLocalizations.of(context).analyticsAll; // 使用i18n

    return SectionCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16), // 使用统一的padding
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(
              AppLocalizations.of(context).analyticsCategoryRanking,
              style: BeeTextTokens.title(context),
            ),
          ),

          SizedBox(height: 16.0.scaled(context, ref)), // ✅ 响应式间距

          // 饼图 + 图例（饼图居左，图例居右）
          if (widget.catData.isNotEmpty && widget.sum > 0)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 20.0.scaled(context, ref)), // ✅ 响应式间距
                // 饼图（响应式尺寸）
                LayoutBuilder(
                  builder: (context, constraints) {
                    // ✅ 使用屏幕宽度的35%，最小100，最大180
                    final size = (MediaQuery.of(context).size.width * 0.35)
                        .clamp(100.0, 180.0);
                    return SizedBox(
                      width: size,
                      height: size,
                      child: CategoryPieChart(
                        data: widget.catData,
                        colors: colors,
                        totalSum: widget.sum,
                        selectedIndex: _selectedIndex,
                        currencySymbol: currencySymbol, // 动态货币符号
                        allLabel: allLabel, // 国际化标签
                        onTap: (index) {
                          setState(() {
                            // 点击已选中的扇区或传入-1时取消选中
                            if (_selectedIndex == index || index < 0) {
                              _selectedIndex = null;
                            } else {
                              _selectedIndex = index;
                            }
                          });
                        },
                        size: size,
                      ),
                    );
                  },
                ),

                SizedBox(width: 60.0.scaled(context, ref)), // ✅ 响应式间距

                // 图例居右
                Expanded(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        widget.catData.take(4).length,
                        (i) {
                          final item = widget.catData[i];
                          final percent = widget.sum == 0
                              ? 0.0
                              : (item.total / widget.sum * 100);
                          return _buildLegendItem(
                            CategoryUtils.getDisplayName(item.name, context),
                            percent,
                            colors[i],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ), // Close Row

          SizedBox(height: 16.0.scaled(context, ref)), // ✅ 响应式间距

          // 详细列表
          SizedBox(
            height: 250,
            child: widget.catData.isEmpty
                ? Center(
                    child: Text(
                      AppLocalizations.of(context).analyticsNoData,
                      style: BeeTextTokens.label(context).copyWith(
                        color: BeeTokens.textSecondary(context),
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: widget.catData.length,
                    padding: EdgeInsets.zero,
                    itemBuilder: (context, i) {
                      final item = widget.catData[i];
                      final color = colors[i];
                      final percent =
                          widget.sum == 0 ? 0.0 : (item.total / widget.sum);

                      return _buildCategoryRow(
                        context,
                        item,
                        color,
                        percent,
                        i,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// 构建图例项
  Widget _buildLegendItem(String name, double percent, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min, // ✅ 最小尺寸
        children: [
          // 色块
          Container(
            width: 8.0.scaled(context, ref), // ✅ 响应式色块
            height: 8.0.scaled(context, ref),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SizedBox(width: 4.0.scaled(context, ref)), // ✅ 响应式间距
          // 名称（Flexible防止溢出）
          Flexible(
            child: Text(
              name,
              style: TextStyle(
                fontSize: 12.0.scaled(context, ref), // ✅ 响应式字体
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          SizedBox(width: 4.0.scaled(context, ref)), // ✅ 响应式间距
          // 百分比
          Text(
            '${percent.toStringAsFixed(1)}%',
            style: TextStyle(
              fontSize: 12.0.scaled(context, ref), // ✅ 响应式字体
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// 构建分类行（新设计：垂直布局）
  Widget _buildCategoryRow(
    BuildContext context,
    ({int? id, String name, String? icon, double total}) item,
    Color color,
    double percent,
    int index,
  ) {
    return GestureDetector(
      onTap: () => _navigateToCategoryDetail(context, index),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 分类图标
            Container(
              width: 36.0.scaled(context, ref), // ✅ 减小图标
              height: 36.0.scaled(context, ref),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Icon(
                  getCategoryIconData(categoryName: item.name),
                  size: 24,
                  color: color,
                ),
              ),
            ),

            SizedBox(width: 12.0.scaled(context, ref)), // ✅ 响应式间距

            // 名称 + 进度条 + 金额
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 分类名称 + 金额
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          CategoryUtils.getDisplayName(item.name, context),
                          style: TextStyle(
                            fontSize: (13.0.scaled(context, ref))
                                .clamp(11.0, 15.0), // ✅ 限制最大缩放
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      SizedBox(width: 8.0.scaled(context, ref)), // ✅ 响应式间距
                      Text(
                        '¥${item.total.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: (14.0.scaled(context, ref))
                              .clamp(12.0, 16.0), // ✅ 限制最大缩放
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 4.0.scaled(context, ref)), // ✅ 响应式间距

                  // 进度条 + 百分比
                  Row(
                    children: [
                      // 进度条
                      Expanded(
                        child: Container(
                          height: 10, // 增加进度条高度
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: percent,
                            child: Container(
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 6.0.scaled(context, ref)), // ✅ 响应式间距
                      SizedBox(
                        width: 50, // ✅ 固定宽度防止换行
                        child: Text(
                          '${(percent * 100).toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: (13.0.scaled(context, ref))
                                .clamp(11.0, 15.0), // ✅ 限制最大缩放
                            fontWeight: FontWeight.w600,
                            color: BeeTokens.textSecondary(context),
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 跳转到分类详情页
  void _navigateToCategoryDetail(BuildContext context, int index) {
    final item = widget.catData[index];

    if (item.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).categoryDetailNoCategoryId,
          ),
        ),
      );
      return;
    }
    // 跳转到分类详情页
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryDetailPage(
          categoryId: item.id!,
          categoryName: item.name,
          startDate: widget.start,
          endDate: widget.end,
          periodLabel: _buildPeriodLabel(context),
        ),
      ),
    );
  }

  /// 构建周期标签（支持国际化）
  String _buildPeriodLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (widget.scope) {
      case 'day':
        return DateFormat.yMMMd(l10n.localeName).format(widget.selMonth);
      case 'month':
        return DateFormat.yMMM(l10n.localeName).format(widget.selMonth);
      case 'year':
        return DateFormat.y(l10n.localeName).format(widget.selMonth);
      default:
        return '';
    }
  }
}
