import 'package:beecount/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// 账户工具类
class AccountUtils {
  /// 根据账户类型获取对应的图标
  /// 
  /// 支持的类型：
  /// - cash: 现金
  /// - bank_card: 银行卡
  /// - credit_card: 信用卡
  /// - alipay: 支付宝
  /// - wechat: 微信
  /// - loan: 借贷
  /// - other: 其他
  static IconData getIconForType(String type) {
    switch (type) {
      case 'cash':
        return Icons.payments_outlined;
      case 'bank_card':
        return Icons.account_balance;
      case 'credit_card':
        return Icons.credit_card;
      case 'alipay':
        return Icons.currency_yuan; // 使用￥符号代表支付宝
      case 'wechat':
        return Icons.chat; // 使用聊天图标代表微信
      case 'loan':
        return Icons.credit_score; // 借贷
      case 'other':
        return Icons.account_balance_outlined;
      default:
        return Icons.account_balance_wallet_outlined;
    }
  }
  /// 根据账户类型获取本地化的类型名称
  /// 
  /// 需要传入 BuildContext 以获取多语言翻译
  static String getTypeLabel(BuildContext context, String type) {
   final l10n = AppLocalizations.of(context);
    switch (type) {
      case 'cash':
        return l10n.accountTypeCash;
      case 'bank_card':
        return l10n.accountTypeBankCard;
      case 'credit_card':
        return l10n.accountTypeCreditCard;
      case 'alipay':
        return l10n.accountTypeAlipay;
      case 'wechat':
        return l10n.accountTypeWechat;
      case 'loan':
        return l10n.accountTypeLoan;
      case 'other':
        return l10n.accountTypeOther;
      default:
        return type;
    }
  }
 /// 根据账户类型获取对应的颜色
  /// 
  /// 参数:
  /// - type: 账户类型
  /// - primaryColor: 主题色，作为默认颜色使用
  /// 
  /// 各类型的颜色定义：
  /// - alipay: 支付宝蓝 #1677FF
  /// - wechat: 微信绿 #07C160
  /// - cash: 橙色
  /// - bank_card: 银行卡蓝 #1890FF
  /// - credit_card: 紫色
  /// - loan: 借贷红 #D32F2F
  /// - 其他: 使用主题色
  static Color getColorForType(String type, Color primaryColor) {
    switch (type) {
      case 'alipay':
        return const Color(0xFF1677FF); // 支付宝蓝
      case 'wechat':
        return const Color(0xFF07C160); // 微信绿
      case 'cash':
        return Colors.orange;
      case 'bank_card':
        return const Color(0xFF1890FF); // 银行卡蓝
      case 'credit_card':
        return Colors.purple;
      case 'loan':
        return const Color(0xFFD32F2F); // 借贷
      default:
        return primaryColor;
    }
  }

}