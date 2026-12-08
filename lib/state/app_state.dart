import 'package:flutter/widgets.dart';

import '../data/database.dart';
import '../models/models.dart';

/// アプリ全体の状態。DB を読み書きしつつ画面へ変更を通知する。
class AppState extends ChangeNotifier {
  final AppDatabase _db = AppDatabase.instance;

  List<Category> categories = [];
  List<Receipt> receipts = [];
  List<LineItem> items = [];
  bool loading = true;

  Future<void> load() async {
    categories = await _db.getCategories();
    receipts = await _db.getReceipts();
    items = await _db.getAllItems();
    loading = false;
    notifyListeners();
  }

  Category? categoryById(int id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 固定カテゴリ（「その他」）。削除時の付け替え先にも使う。
  Category get otherCategory =>
      categories.firstWhere((c) => c.isFixed, orElse: () => categories.last);

  /// カテゴリは合計5個まで。
  bool get canAddCategory => categories.length < 5;

  Future<void> addCategory(String name, int color) async {
    if (!canAddCategory) return;
    await _db.insertCategory(name, color, categories.length);
    categories = await _db.getCategories();
    notifyListeners();
  }

  Future<void> updateCategory(Category c) async {
    await _db.updateCategory(c);
    categories = await _db.getCategories();
    notifyListeners();
  }

  Future<void> deleteCategory(int id) async {
    final other = otherCategory;
    if (id == other.id) return; // 固定カテゴリは削除しない
    await _db.deleteCategory(id, other.id);
    categories = await _db.getCategories();
    items = await _db.getAllItems();
    notifyListeners();
  }

  Future<void> reorderCategories(List<Category> ordered) async {
    await _db.reorderCategories(ordered);
    categories = await _db.getCategories();
    notifyListeners();
  }

  Future<int> saveReceipt(DateTime date, List<DraftItem> drafts) async {
    final id = await _db.saveReceipt(date, drafts);
    receipts = await _db.getReceipts();
    items = await _db.getAllItems();
    notifyListeners();
    return id;
  }

  Future<void> deleteReceipt(int id) async {
    await _db.deleteReceipt(id);
    receipts = await _db.getReceipts();
    items = await _db.getAllItems();
    notifyListeners();
  }
}

/// [AppState] を画面ツリーへ配る InheritedNotifier。
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope がツリー上に見つかりません');
    return scope!.notifier!;
  }
}
