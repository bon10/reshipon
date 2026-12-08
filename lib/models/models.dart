import 'package:flutter/foundation.dart';

/// 仕分け先のカテゴリ。
/// [isFixed] が true のもの（「その他」）は削除できない。
@immutable
class Category {
  final int id;
  final String name;
  final int color; // ARGB 値
  final int sortOrder;
  final bool isFixed;

  const Category({
    required this.id,
    required this.name,
    required this.color,
    required this.sortOrder,
    this.isFixed = false,
  });

  Category copyWith({
    int? id,
    String? name,
    int? color,
    int? sortOrder,
    bool? isFixed,
  }) =>
      Category(
        id: id ?? this.id,
        name: name ?? this.name,
        color: color ?? this.color,
        sortOrder: sortOrder ?? this.sortOrder,
        isFixed: isFixed ?? this.isFixed,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'color': color,
        'sort_order': sortOrder,
        'is_fixed': isFixed ? 1 : 0,
      };

  factory Category.fromMap(Map<String, Object?> m) => Category(
        id: m['id'] as int,
        name: m['name'] as String,
        color: m['color'] as int,
        sortOrder: m['sort_order'] as int,
        isFixed: (m['is_fixed'] as int) == 1,
      );
}

/// 保存済みレシート（1枚の買い物）。画像は保持しない。
/// [date] は撮影日を既定にしつつユーザーが変更できる購入日。
class Receipt {
  final int id;
  final DateTime date;
  const Receipt({required this.id, required this.date});
}

/// 保存済みの明細1行（名前＋税込金額＋カテゴリ）。個数は持たない。
class LineItem {
  final int id;
  final int receiptId;
  final int categoryId;
  final String name;
  final int amount;

  const LineItem({
    required this.id,
    required this.receiptId,
    required this.categoryId,
    required this.name,
    required this.amount,
  });

  factory LineItem.fromMap(Map<String, Object?> m) => LineItem(
        id: m['id'] as int,
        receiptId: m['receipt_id'] as int,
        categoryId: m['category_id'] as int,
        name: m['name'] as String,
        amount: m['amount'] as int,
      );
}

/// 仕分け中の下書き明細（DB 未保存）。
/// [categoryId] が null の間は未仕分け。ゴミ箱に捨てた行は保存対象から外す。
class DraftItem {
  String name;
  int amount;
  int? categoryId;

  DraftItem({required this.name, required this.amount, this.categoryId});
}
