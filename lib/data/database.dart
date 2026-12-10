import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// ローカル保存（SQLite）。カテゴリ・レシート・明細を永続化する。
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = p.join(dir, 'reshipon.db');
    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        color INTEGER NOT NULL,
        sort_order INTEGER NOT NULL,
        is_fixed INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE receipts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_id INTEGER NOT NULL,
        category_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        amount INTEGER NOT NULL,
        FOREIGN KEY(receipt_id) REFERENCES receipts(id) ON DELETE CASCADE
      )
    ''');

    // 既定カテゴリ（食費 / 日用品 / その他[固定]）を初回だけ投入する。
    const defaults = [
      {'name': '食費', 'color': 0xFFFF8A3D, 'sort_order': 0, 'is_fixed': 0},
      {'name': '日用品', 'color': 0xFF4D9DE0, 'sort_order': 1, 'is_fixed': 0},
      {'name': 'その他', 'color': 0xFF9E9E9E, 'sort_order': 2, 'is_fixed': 1},
    ];
    for (final d in defaults) {
      await db.insert('categories', d);
    }
  }

  // ---- カテゴリ ----

  Future<List<Category>> getCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'sort_order ASC');
    return rows.map(Category.fromMap).toList();
  }

  Future<int> insertCategory(String name, int color, int sortOrder) async {
    final db = await database;
    return db.insert('categories', {
      'name': name,
      'color': color,
      'sort_order': sortOrder,
      'is_fixed': 0,
    });
  }

  Future<void> updateCategory(Category c) async {
    final db = await database;
    await db.update('categories', c.toMap(), where: 'id=?', whereArgs: [c.id]);
  }

  /// カテゴリ削除。削除対象に紐づく明細は [reassignToId]（「その他」）へ付け替える。
  /// 固定カテゴリは削除しない。
  Future<void> deleteCategory(int id, int reassignToId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update('items', {'category_id': reassignToId},
          where: 'category_id=?', whereArgs: [id]);
      await txn.delete('categories',
          where: 'id=? AND is_fixed=0', whereArgs: [id]);
    });
  }

  Future<void> reorderCategories(List<Category> ordered) async {
    final db = await database;
    final batch = db.batch();
    for (var i = 0; i < ordered.length; i++) {
      batch.update('categories', {'sort_order': i},
          where: 'id=?', whereArgs: [ordered[i].id]);
    }
    await batch.commit(noResult: true);
  }

  // ---- レシート・明細 ----

  /// レシートと、カテゴリが決まっている明細だけをまとめて保存する。
  Future<int> saveReceipt(DateTime date, List<DraftItem> items) async {
    final db = await database;
    return db.transaction<int>((txn) async {
      final receiptId =
          await txn.insert('receipts', {'date': date.millisecondsSinceEpoch});
      for (final it in items) {
        final cid = it.categoryId;
        if (cid == null) continue;
        await txn.insert('items', {
          'receipt_id': receiptId,
          'category_id': cid,
          'name': it.name,
          'amount': it.amount,
        });
      }
      return receiptId;
    });
  }

  Future<List<Receipt>> getReceipts() async {
    final db = await database;
    final rows = await db.query('receipts', orderBy: 'date DESC');
    return rows
        .map((e) => Receipt(
              id: e['id'] as int,
              date: DateTime.fromMillisecondsSinceEpoch(e['date'] as int),
            ))
        .toList();
  }

  Future<List<LineItem>> getAllItems() async {
    final db = await database;
    final rows = await db.query('items');
    return rows.map(LineItem.fromMap).toList();
  }

  Future<void> deleteReceipt(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('items', where: 'receipt_id=?', whereArgs: [id]);
      await txn.delete('receipts', where: 'id=?', whereArgs: [id]);
    });
  }
}
