import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../util.dart';

/// 仕分け後の確認・計算画面。
/// レシート1枚のカテゴリ別合計を出し、金額/名前の修正・行追加・日付変更・保存を行う。
class ConfirmScreen extends StatefulWidget {
  final List<DraftItem> drafts;
  const ConfirmScreen({super.key, required this.drafts});

  @override
  State<ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends State<ConfirmScreen> {
  late final List<DraftItem> _items = widget.drafts
      .map((d) =>
          DraftItem(name: d.name, amount: d.amount, categoryId: d.categoryId))
      .toList();

  // 撮影日を既定にしつつ、ユーザーが変更できる購入日。
  DateTime _date = DateTime.now();

  int get _total => _items.fold(0, (s, i) => s + i.amount);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _date =
          DateTime(picked.year, picked.month, picked.day, _date.hour, _date.minute));
    }
  }

  Future<void> _addItem() async {
    final app = AppScope.of(context);
    final result = await _editItemDialog(
      categories: app.categories,
      initial: DraftItem(
          name: '', amount: 0, categoryId: app.categories.first.id),
    );
    if (result != null) setState(() => _items.add(result));
  }

  Future<void> _editItem(int index) async {
    final app = AppScope.of(context);
    final result = await _editItemDialog(
      categories: app.categories,
      initial: _items[index],
    );
    if (result != null) setState(() => _items[index] = result);
  }

  Future<DraftItem?> _editItemDialog({
    required List<Category> categories,
    required DraftItem initial,
  }) {
    final nameCtrl = TextEditingController(text: initial.name);
    final amountCtrl = TextEditingController(
        text: initial.amount == 0 ? '' : initial.amount.toString());
    int categoryId = initial.categoryId ?? categories.first.id;

    return showDialog<DraftItem>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('明細を編集'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: '品名'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                decoration: const InputDecoration(labelText: '金額（円・税込）'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: categoryId,
                decoration: const InputDecoration(labelText: 'カテゴリ'),
                items: [
                  for (final c in categories)
                    DropdownMenuItem(
                      value: c.id,
                      child: Row(
                        children: [
                          _dot(Color(c.color)),
                          const SizedBox(width: 8),
                          Text(c.name),
                        ],
                      ),
                    ),
                ],
                onChanged: (v) => setLocal(() => categoryId = v ?? categoryId),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('キャンセル')),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                final amount = int.tryParse(amountCtrl.text.trim()) ?? 0;
                if (name.isEmpty || amount <= 0) return;
                Navigator.pop(
                    ctx,
                    DraftItem(
                        name: name, amount: amount, categoryId: categoryId));
              },
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await app.saveReceipt(_date, _items);
    navigator.popUntil((r) => r.isFirst);
    messenger.showSnackBar(
        SnackBar(content: Text('${dateLabel(_date)} のレシートを保存しました（${yen(_total)}）')));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final categories = app.categories;

    // カテゴリ別にまとめる（カテゴリの並び順どおりに表示）。
    final grouped = <int, List<DraftItem>>{};
    for (final it in _items) {
      final cid = it.categoryId;
      if (cid == null) continue;
      grouped.putIfAbsent(cid, () => []).add(it);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('計算結果')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  _DateTile(date: _date, onTap: _pickDate),
                  const SizedBox(height: 12),
                  _TotalCard(total: _total, count: _items.length),
                  const SizedBox(height: 16),
                  if (_items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Text('明細がありません。\n「明細を追加」で入力してください。',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade600)),
                      ),
                    ),
                  for (final c in categories)
                    if (grouped[c.id] != null)
                      _CategorySection(
                        category: c,
                        items: grouped[c.id]!,
                        onEdit: (item) => _editItem(_items.indexOf(item)),
                        onDelete: (item) =>
                            setState(() => _items.remove(item)),
                      ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _addItem,
                    icon: const Icon(Icons.add),
                    label: const Text('明細を追加'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: FilledButton.icon(
                onPressed: _items.isEmpty ? null : _save,
                icon: const Icon(Icons.save),
                label: const Text('保存する'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _dot(Color c) => Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );

class _DateTile extends StatelessWidget {
  final DateTime date;
  final VoidCallback onTap;
  const _DateTile({required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.event),
        title: const Text('日付'),
        subtitle: Text('${date.year}/${dateLabel(date)}'),
        trailing: const Icon(Icons.edit_calendar),
        onTap: onTap,
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  final int total;
  final int count;
  const _TotalCard({required this.total, required this.count});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('このレシートの合計',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 2),
                Text('$count 件', style: TextStyle(color: Colors.grey.shade500)),
              ],
            ),
            Text(yen(total),
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  final Category category;
  final List<DraftItem> items;
  final void Function(DraftItem) onEdit;
  final void Function(DraftItem) onDelete;
  const _CategorySection({
    required this.category,
    required this.items,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(category.color);
    final subtotal = items.fold<int>(0, (s, i) => s + i.amount);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
            child: Row(
              children: [
                _dot(color),
                const SizedBox(width: 8),
                Text(category.name,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const Spacer(),
                Text(yen(subtotal),
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: color)),
              ],
            ),
          ),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    title: Text(items[i].name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(yen(items[i].amount),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          color: Colors.grey,
                          onPressed: () => onDelete(items[i]),
                        ),
                      ],
                    ),
                    onTap: () => onEdit(items[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
