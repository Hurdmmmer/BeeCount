import 'package:flutter/material.dart';

/// 分类颜色管理器
///
/// 提供基于语义的分类颜色分配系统，确保：
/// 1. 相同类型的分类使用相近的颜色
/// 2. 颜色与分类类型匹配（红色=餐饮，蓝色=交通）
/// 3. 在语义匹配失败时提供fallback颜色
class CategoryColorManager {
  /// 语义化颜色映射表（现代化UI/UX配色方案）
  static const Map<String, Color> semanticColors = {
  // 🍽 餐饮（高级暖橙系）
  'dining': Color(0xFFE67E22),
  'snacks': Color(0xFFF39C12),
  'fruit': Color(0xFFF6C667),
  'beverage': Color(0xFFF1B24A),
  'cooking': Color(0xFFD68910),

  // 🚗 交通（专业冷蓝系）
  'transport': Color(0xFF2E86DE),
  'car': Color(0xFF3A9BDC),
  'taxi': Color(0xFF5DADE2),
  'subway': Color(0xFF48C9B0),
  'communication': Color(0xFF2874A6),

  // 🛒 购物 / 日常（柔和琥珀色）
  'shopping': Color(0xFFF5B041),
  'clothing': Color(0xFFF8C471),
  'daily_goods': Color(0xFFFAD7A0),

  // 🏃 运动 / 健康（真实翡翠绿）
  'sports': Color(0xFF1ABC9C),
  'medical': Color(0xFF48C9B0),
  'health_products': Color(0xFF76D7C4),

  // 🏠 居住 / 家庭（低饱和紫灰）
  'housing': Color(0xFF8E7CC3),
  'home': Color(0xFFA29BFE),
  'property': Color(0xFFB2BEC3),
  'family': Color(0xFFDCD6F7),

  // 🎮 娱乐 / 社交（克制珊瑚色）
  'entertainment': Color(0xFFEB6F92),
  'game': Color(0xFFF28482),
  'social': Color(0xFFF7A399),
  'travel': Color(0xFFE17055),

  // 💄 美容 / 育儿 / 亲密关系（高级裸粉）
  'beauty': Color(0xFFF4A7B9),
  'baby_care': Color(0xFFF6C1CC),
  'lover': Color(0xFFFADADD),

  // 📚 教育 / 学习（低饱和草绿）
  'education': Color(0xFF7FB77E),
  'learning': Color(0xFF9ED2A4),
  'book': Color(0xFFC1E1C1),

  // 💻 数码 / 科技（理性蓝紫）
  'digital': Color(0xFF5D6DDE),
  'subscription': Color(0xFF7F8CFF),

  // 🐶 宠物（温暖中性色）
  'pets': Color(0xFFB08968),

  // 🏢 工作 / 税费（沉稳灰蓝）
  'work': Color(0xFF6C8EBF),
  'tax': Color(0xFF8FAADC),
  'social_security': Color(0xFFB4C7E7),

  // ⚪ 其他（真正中性灰）
  'donation': Color(0xFF9E9E9E),
  'gift': Color(0xFFBDBDBD),
  'repair': Color(0xFFE0E0E0),

  // 💰 收入（愉悦但不炸）
  'salary': Color(0xFFF4B400),
  'investment': Color(0xFF4A90E2),
  'bonus': Color(0xFFFFC857),
  'red_packet': Color(0xFFE74C3C),
  'reimbursement': Color(0xFF1ABC9C),
  'part_time': Color(0xFF9B8FD9),
  'interest': Color(0xFF5DADE2),
  'refund': Color(0xFFF39C12),
};

  /// 获取分类颜色
  ///
  /// 优先级：
  /// 1. 精确匹配分类key（如果定义在semanticColors中）
  /// 2. 模糊匹配分类名称（如 "餐饮-早餐" -> "dining"）
  /// 3. 基于索引的fallback颜色
  static Color getCategoryColor({
    required int? categoryId,
    required String categoryName,
    String? categoryKey,
    required int index,
  }) {
    // 1. 精确匹配：如果有categoryKey且在semanticColors中
    if (categoryKey != null && semanticColors.containsKey(categoryKey)) {
      return semanticColors[categoryKey]!;
    }

    // 2. 模糊匹配：根据分类名称
    final matchedColor = _matchColorByName(categoryName);
    if (matchedColor != null) {
      return matchedColor;
    }

    // 3. Fallback：使用预定义颜色列表
    return _fallbackColors[index % _fallbackColors.length];
  }

  /// 根据分类名称匹配颜色
  static Color? _matchColorByName(String name) {
    // 餐饮类
    if (name.contains('餐') || name.contains('饮') || name.contains('食')) {
      return semanticColors['dining'];
    }
    if (name.contains('零食') || name.contains('小吃')) {
      return semanticColors['snacks'];
    }
    if (name.contains('水果')) {
      return semanticColors['fruit'];
    }
    if (name.contains('饮料') || name.contains('咖啡') || name.contains('奶茶')) {
      return semanticColors['beverage'];
    }
    if (name.contains('外卖')) {
      return semanticColors['dining'];
    }

    // 交通类
    if (name.contains('交通') || name.contains('出行')) {
      return semanticColors['transport'];
    }
    if (name.contains('汽车') || name.contains('加油')) {
      return semanticColors['car'];
    }
    if (name.contains('地铁')) {
      return semanticColors['subway'];
    }
    if (name.contains('打车') || name.contains('出租车') || name.contains('网约车')) {
      return semanticColors['taxi'];
    }
    if (name.contains('通讯') || name.contains('话费') || name.contains('流量')) {
      return semanticColors['communication'];
    }

    // 购物类
    if (name.contains('购物') || name.contains('网购')) {
      return semanticColors['shopping'];
    }
    if (name.contains('服饰') || name.contains('衣服') || name.contains('鞋')) {
      return semanticColors['clothing'];
    }
    if (name.contains('日用品') || name.contains('生活用品')) {
      return semanticColors['daily_goods'];
    }

    // 娱乐类
    if (name.contains('娱乐') || name.contains('电影') || name.contains('KTV')) {
      return semanticColors['entertainment'];
    }
    if (name.contains('游戏')) {
      return semanticColors['game'];
    }
    if (name.contains('社交')) {
      return semanticColors['social'];
    }
    if (name.contains('旅游') || name.contains('旅行')) {
      return semanticColors['travel'];
    }

    // 居住类
    if (name.contains('住房') || name.contains('房租') || name.contains('房贷')) {
      return semanticColors['housing'];
    }
    if (name.contains('居家') || name.contains('家具') || name.contains('装修')) {
      return semanticColors['home'];
    }
    if (name.contains('物业')) {
      return semanticColors['property'];
    }
    if (name.contains('家庭') || name.contains('家人')) {
      return semanticColors['family'];
    }

    // 运动健康类
    if (name.contains('运动') || name.contains('健身')) {
      return semanticColors['sports'];
    }
    if (name.contains('医疗') || name.contains('看病') || name.contains('药')) {
      return semanticColors['medical'];
    }

    // 教育类
    if (name.contains('教育') || name.contains('学费') || name.contains('培训')) {
      return semanticColors['education'];
    }
    if (name.contains('学习') || name.contains('课程')) {
      return semanticColors['learning'];
    }
    if (name.contains('书') || name.contains('书籍')) {
      return semanticColors['book'];
    }

    // 美容美发
    if (name.contains('美容') || name.contains('美发') || name.contains('化妆')) {
      return semanticColors['beauty'];
    }
    if (name.contains('育儿') || name.contains('婴儿') || name.contains('宝宝')) {
      return semanticColors['baby_care'];
    }
    if (name.contains('恋人') || name.contains('情侣')) {
      return semanticColors['lover'];
    }

    // 数码科技
    if (name.contains('数码') || name.contains('电子')) {
      return semanticColors['digital'];
    }

    // 宠物
    if (name.contains('宠物')) {
      return semanticColors['pets'];
    }

    // 工作税费
    if (name.contains('工作')) {
      return semanticColors['work'];
    }
    if (name.contains('税') || name.contains('税费')) {
      return semanticColors['tax'];
    }
    if (name.contains('社保') || name.contains('公积金')) {
      return semanticColors['social_security'];
    }

    // 其他
    if (name.contains('捐款') || name.contains('慈善')) {
      return semanticColors['donation'];
    }
    if (name.contains('礼物')) {
      return semanticColors['gift'];
    }
    if (name.contains('维修')) {
      return semanticColors['repair'];
    }

    // 收入类
    if (name.contains('工资') || name.contains('薪水')) {
      return semanticColors['salary'];
    }
    if (name.contains('投资') || name.contains('理财') || name.contains('股票')) {
      return semanticColors['investment'];
    }
    if (name.contains('奖金')) {
      return semanticColors['bonus'];
    }
    if (name.contains('红包')) {
      return semanticColors['red_packet'];
    }
    if (name.contains('报销')) {
      return semanticColors['reimbursement'];
    }
    if (name.contains('兼职')) {
      return semanticColors['part_time'];
    }
    if (name.contains('利息')) {
      return semanticColors['interest'];
    }
    if (name.contains('退款') || name.contains('退税')) {
      return semanticColors['refund'];
    }

    return null; // 未匹配，使用fallback
  }

  /// Fallback颜色列表（当语义匹配失败时使用，确保颜色差异明显）
  static const List<Color> _fallbackColors = [
    Color(0xFFEF5350), // 红色
    Color(0xFF42A5F5), // 蓝色
    Color(0xFFFFCA28), // 黄色
    Color(0xFF66BB6A), // 绿色
    Color(0xFF9C27B0), // 紫色
    Color(0xFFFF9800), // 橙色
    Color(0xFFEC407A), // 粉红色
    Color(0xFF26C6DA), // 青色
    Color(0xFF8D6E63), // 棕色
    Color(0xFF78909C), // 蓝灰色
  ];
}
