import 'package:drift/drift.dart';
import '../../l10n/app_localizations.dart';
import '../../data/db.dart';
import '../system/logger_service.dart';
import '../../utils/tag_color_manager.dart';

/// 预设标签服务
/// 用于生成系统默认标签
class TagSeedService {
  // 移除了硬编码的_defaultColors，现在使用TagColorManager

  /// 获取预设标签定义
  /// 返回标签列表，包含名称和颜色
  static List<({String name, String? color})> getDefaultTags(
      AppLocalizations l10n) {
    return [
      // 常用商家类
      (name: l10n.tagDefaultMeituan, color: '#FF5722'),
      (name: l10n.tagDefaultEleme, color: '#2196F3'),
      (name: l10n.tagDefaultTaobao, color: '#FF9800'),
      (name: l10n.tagDefaultJD, color: '#F44336'),
      (name: l10n.tagDefaultPDD, color: '#E91E63'),
      (name: l10n.tagDefaultStarbucks, color: '#009688'),
      (name: l10n.tagDefaultLuckin, color: '#795548'),
      (name: l10n.tagDefaultMcDonalds, color: '#FFC107'),
      (name: l10n.tagDefaultKFC, color: '#D32F2F'),
      (name: l10n.tagDefaultHema, color: '#00BCD4'),
      (name: l10n.tagDefaultSams, color: '#3F51B5'),
      (name: l10n.tagDefaultCostco, color: '#673AB7'),

      // 场景类
      (name: l10n.tagDefaultBusinessTrip, color: '#607D8B'),
      (name: l10n.tagDefaultTravel, color: '#00E676'),
      (name: l10n.tagDefaultDining, color: '#FF4081'),
      (name: l10n.tagDefaultOnlineShopping, color: '#536DFE'),
      (name: l10n.tagDefaultDaily, color: '#8BC34A'),

      // 其他
      (name: l10n.tagDefaultReimbursement, color: '#9C27B0'),
      (name: l10n.tagDefaultRefundable, color: '#CDDC39'),
      (name: l10n.tagDefaultRefunded, color: '#4CAF50'),
    ];
  }

  /// 生成默认标签
  /// 如果标签已存在（同名），则跳过
  /// 返回新创建的标签数量
  static Future<int> seedDefaultTags(
    BeeDatabase db,
    AppLocalizations l10n,
  ) async {
    logger.info('TagSeedService', '开始生成默认标签');

    final defaultTags = getDefaultTags(l10n);
    int createdCount = 0;

    for (int i = 0; i < defaultTags.length; i++) {
      final tagDef = defaultTags[i];

      // 检查是否已存在同名标签
      final existing = await (db.select(db.tags)
            ..where((t) => t.name.equals(tagDef.name)))
          .getSingleOrNull();

      if (existing != null) {
        logger.debug('TagSeedService', '标签已存在，跳过: ${tagDef.name}');
        continue;
      }

      // 创建标签
      await db.into(db.tags).insert(
            TagsCompanion.insert(
              name: tagDef.name,
              color: tagDef.color != null
                  ? Value(tagDef.color)
                  : const Value.absent(),
              sortOrder: Value(i),
            ),
          );

      createdCount++;
      logger.debug('TagSeedService', '创建标签: ${tagDef.name}');
    }

    logger.info('TagSeedService', '默认标签生成完成，新建 $createdCount 个标签');
    return createdCount;
  }

  /// 获取随机颜色
  /// 用于用户手动创建标签时的默认颜色
  static String getRandomColor() {
    return TagColorManager.getRandomColor();
  }

  /// 获取颜色列表
  /// 用于颜色选择器
  static List<String> getColorPalette() {
    return TagColorManager.getColorPalette();
  }
}
