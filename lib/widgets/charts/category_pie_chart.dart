import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../styles/tokens.dart';

/// 精致的环形分类饼图 - 基于 fl_chart
///
/// 功能特性：
/// - 使用 fl_chart 库实现，完美抗锯齿
/// - 交互式选中效果（点击扇区高亮）
/// - 流畅的入场动画
/// - 中心显示总金额或选中分类
/// - 支持国际化和动态货币符号
class CategoryPieChart extends StatefulWidget {
  /// 分类数据
  final List<({int? id, String name, String? icon, double total})> data;

  /// 分类颜色
  final List<Color> colors;

  /// 总金额
  final double totalSum;

  /// 点击回调
  final Function(int index) onTap;

  /// 当前选中的索引
  final int? selectedIndex;

  /// 饼图尺寸
  final double size;

  /// 货币符号（从账本获取）
  final String currencySymbol;

  /// "全部"标签文本（国际化）
  final String allLabel;

  const CategoryPieChart({
    super.key,
    required this.data,
    required this.colors,
    required this.totalSum,
    required this.onTap,
    required this.currencySymbol,
    required this.allLabel,
    this.selectedIndex,
    this.size = 180,
  });

  @override
  State<CategoryPieChart> createState() => _CategoryPieChartState();
}

class _CategoryPieChartState extends State<CategoryPieChart>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
      value: 1.0, // 直接设置为完成状态，避免数据变化时的闪烁动画
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    // 不再调用 forward()，保持在完成状态
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.data.isEmpty || widget.totalSum == 0) {
      return _buildEmptyState(context);
    }

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            // fl_chart PieChart
            PieChart(
              PieChartData(
                pieTouchData: PieTouchData(
                  enabled: true,
                  touchCallback: (FlTouchEvent event, pieTouchResponse) {
                    // 只在tap up时触发回调，避免闪烁
                    if (event is FlTapUpEvent &&
                        pieTouchResponse != null &&
                        pieTouchResponse.touchedSection != null) {
                      final index =
                          pieTouchResponse.touchedSection!.touchedSectionIndex;
                      widget.onTap(index);
                    }
                  },
                ),
                borderData: FlBorderData(show: false),
                sectionsSpace: widget.data.length > 1 ? 2 : 0,
                centerSpaceRadius: widget.size * 0.48 / 2, // 减小中心留白
                sections: _buildSections(),
                startDegreeOffset: -90,
              ),
              // 禁用swap动画，避免闪烁
              swapAnimationDuration: Duration.zero,
            ),

            // 中心文本
            _buildCenterText(context),
          ],
        );
      },
    );
  }

  /// 构建饼图扇区
  List<PieChartSectionData> _buildSections() {
    return List.generate(widget.data.length, (i) {
      final isSelected = i == widget.selectedIndex;
      // 增大选中效果的差异
      final double radius = isSelected
          ? widget.size * 0.26 // 选中时更大
          : widget.size * 0.22; // 未选中稍小

      return PieChartSectionData(
        color: widget.colors[i],
        value: widget.data[i].total * _animation.value,
        title: '', // 不显示扇区标题
        radius: radius,
        titleStyle: const TextStyle(
          fontSize: 0,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
        badgeWidget: null,
        gradient: LinearGradient(
          colors: [
            widget.colors[i].withOpacity(0.9),
            widget.colors[i],
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      );
    });
  }

  /// 构建中心文本
  Widget _buildCenterText(BuildContext context) {
    String categoryName = '';
    double amount = widget.totalSum;

    // 如果有选中的分类，显示该分类的金额
    if (widget.selectedIndex != null &&
        widget.selectedIndex! >= 0 && // 防止 -1 索引
        widget.selectedIndex! < widget.data.length) {
      categoryName = widget.data[widget.selectedIndex!].name;
      amount = widget.data[widget.selectedIndex!].total;
    } else {
      categoryName = widget.allLabel; // 使用国际化的"全部"
    }

    final formattedAmount = _formatAmount(amount);

    return GestureDetector(
      onTap: () {
        // 点击中心可以取消选中
        if (widget.selectedIndex != null) {
          widget.onTap(-1); // 传递 -1 表示取消选中
        }
      },
      child: Container(
        width: widget.size * 0.48,
        height: widget.size * 0.48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: BeeTokens.surface(context),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 分类名称或"全部"
            Text(
              categoryName,
              style: TextStyle(
                color: BeeTokens.textPrimary(context),
                fontWeight: FontWeight.w500,
                fontSize:
                    13 * MediaQuery.of(context).textScaleFactor, // ✅ 响应式字体
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            // 金额
            Text(
              formattedAmount,
              style: TextStyle(
                color: BeeTokens.textPrimary(context),
                fontWeight: FontWeight.w500,
                fontSize:
                    18 * MediaQuery.of(context).textScaleFactor, // ✅ 响应式字体
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  /// 格式化金额
  String _formatAmount(double amount) {
    if (amount.abs() >= 10000) {
      return '${widget.currencySymbol}${(amount / 10000).toStringAsFixed(1)}万';
    } else if (amount.abs() >= 1000) {
      return '${widget.currencySymbol}${(amount / 1000).toStringAsFixed(1)}k';
    } else {
      return '${widget.currencySymbol}${amount.toStringAsFixed(0)}';
    }
  }

  /// 构建空状态
  Widget _buildEmptyState(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 灰色圆环
          CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _EmptyStatePainter(
              color: BeeTokens.surfaceChip(context),
            ),
          ),
          // "暂无数据"文本
          Text(
            '暂无数据',
            style: TextStyle(
              color: BeeTokens.textSecondary(context),
              fontSize: 14 * MediaQuery.of(context).textScaleFactor, // ✅ 响应式字体
            ),
          ),
        ],
      ),
    );
  }
}

/// 空状态绘制器
class _EmptyStatePainter extends CustomPainter {
  final Color color;

  _EmptyStatePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2 - 10;
    final innerRadius = outerRadius * 0.55;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerRadius - innerRadius
      ..isAntiAlias = true;

    canvas.drawCircle(
      center,
      (outerRadius + innerRadius) / 2,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
