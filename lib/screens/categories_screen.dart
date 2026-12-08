import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// カテゴリ管理。合計5個まで、ドラッグで並べ替え、改名・色変更・削除ができる。
/// 「その他」は固定（削除不可・付け替え先）。
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final categories = app.categories;

    return Scaffold(
      appBar: AppBar(
        title: const Text('カテゴリ'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: Text('${categories.length}/5',
                  style: TextStyle(color: Colors.grey.shade600)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ReorderableListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: categories.length,
          onReorder: (oldIndex, newIndex) {
            if (newIndex > oldIndex) newIndex--;
            final list = [...categories];
            final moved = list.removeAt(oldIndex);
            list.insert(newIndex, moved);
            app.reorderCategories(list);
          },
          itemBuilder: (context, i) {
            final c = categories[i];
            return Card(
              key: ValueKey(c.id),
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                      color: Color(c.color), shape: BoxShape.circle),
                ),
                title: Text(c.name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: c.isFixed ? const Text('固定（削除不可）') : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _editDialog(context, app, c),
                    ),
                    if (!c.isFixed)
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        color: Colors.red.shade300,
                        onPressed: () => _confirmDelete(context, app, c),
                      ),
                    const Icon(Icons.drag_handle, color: Colors.grey),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: app.canAddCategory
          ? FloatingActionButton.extended(
              onPressed: () => _editDialog(context, app, null),
              icon: const Icon(Icons.add),
              label: const Text('追加'),
            )
          : null,
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, AppState app, Category c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('「${c.name}」を削除'),
        content: const Text('このカテゴリの保存済み明細は「その他」に移動します。よろしいですか？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('キャンセル')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('削除')),
        ],
      ),
    );
    if (ok == true) app.deleteCategory(c.id);
  }

  Future<void> _editDialog(
      BuildContext context, AppState app, Category? existing) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    int color = existing?.color ?? categoryPalette.first;

    final result = await showDialog<_CategoryDraft>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'カテゴリを追加' : 'カテゴリを編集'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'カテゴリ名'),
                autofocus: true,
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('色', style: TextStyle(color: Colors.grey.shade600)),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final p in categoryPalette)
                    GestureDetector(
                      onTap: () => setLocal(() => color = p),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Color(p),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: color == p
                                ? Colors.black87
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('キャンセル')),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                Navigator.pop(ctx, _CategoryDraft(name, color));
              },
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );

    if (result == null) return;
    if (existing == null) {
      await app.addCategory(result.name, result.color);
    } else {
      await app.updateCategory(
          existing.copyWith(name: result.name, color: result.color));
    }
  }
}

class _CategoryDraft {
  final String name;
  final int color;
  const _CategoryDraft(this.name, this.color);
}
