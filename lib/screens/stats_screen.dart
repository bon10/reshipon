import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../util.dart';

/// 週／月の合計と、カテゴリ別の内訳を表示する集計画面。
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  bool _monthly = false; // false=週 / true=月
  DateTime _ref = DateTime.now();

  DateTime get _start => _monthly ? monthStart(_ref) : weekStart(_ref);
  DateTime get _end => _monthly ? addMonths(_start, 1) : _start.add(const Duration(days: 7));

  void _shift(int dir) {
    setState(() {
      _ref = _monthly
          ? addMonths(_ref, dir)
          : _ref.add(Duration(days: 7 * dir));
    });
  }

  String get _periodLabel {
    if (_monthly) return '${_start.year}年${_start.month}月';
    final last = _end.subtract(const Duration(days: 1));
    return '${_start.month}/${_start.day} 〜 ${last.month}/${last.day}';
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);

    final ids = app.receipts
        .where((r) => !r.date.isBefore(_start) && r.date.isBefore(_end))
        .map((r) => r.id)
        .toSet();
    final items =
        app.items.where((i) => ids.contains(i.receiptId)).toList();
    final total = items.fold<int>(0, (s, i) => s + i.amount);

    // カテゴリ別合計（カテゴリ並び順）。
    final byCat = <int, int>{};
    for (final i in items) {
      byCat[i.categoryId] = (byCat[i.categoryId] ?? 0) + i.amount;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('集計')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Center(
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('週')),
                  ButtonSegment(value: true, label: Text('月')),
                ],
                selected: {_monthly},
                onSelectionChanged: (s) =>
                    setState(() => _monthly = s.first),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                    onPressed: () => _shift(-1),
                    icon: const Icon(Icons.chevron_left)),
                Text(_periodLabel,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                IconButton(
                    onPressed: () => _shift(1),
                    icon: const Icon(Icons.chevron_right)),
              ],
            ),
            const SizedBox(height: 4),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text('合計',
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(yen(total),
                        style: const TextStyle(
                            fontSize: 32, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text('レシート ${ids.length} 枚',
                        style: TextStyle(color: Colors.grey.shade500)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Text('この期間のデータはまだありません',
                      style: TextStyle(color: Colors.grey.shade500)),
                ),
              )
            else ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text('カテゴリ別の内訳',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              for (final c in app.categories)
                if ((byCat[c.id] ?? 0) > 0)
                  _CategoryBar(
                    category: c,
                    amount: byCat[c.id]!,
                    total: total,
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  final Category category;
  final int amount;
  final int total;
  const _CategoryBar({
    required this.category,
    required this.amount,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(category.color);
    final ratio = total == 0 ? 0.0 : amount / total;
    final pct = (ratio * 100).round();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration:
                    BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(category.name,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('$pct%',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
              const SizedBox(width: 10),
              Text(yen(amount),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              children: [
                Container(
                    height: 10, color: color.withValues(alpha: 0.14)),
                FractionallySizedBox(
                  widthFactor: ratio.clamp(0.0, 1.0),
                  child: Container(height: 10, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
