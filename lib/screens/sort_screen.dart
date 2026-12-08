import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../util.dart';
import 'confirm_screen.dart';

/// 1件の仕分け結果。[categoryId] が null なら「ゴミ箱」に捨てた（保存しない）。
class _Assignment {
  final DraftItem item;
  final int? categoryId;
  const _Assignment(this.item, this.categoryId);
}

/// レシート明細をカテゴリ／ゴミ箱へ振り分ける画面。
///
/// 中央の明細カードを下部のカテゴリ枠へドラッグ&ドロップ（枠タップでも可）。
/// 「戻る」ボタンで1件ずつやり直せる。全件処理し終えると「計算する」へ進む。
class SortScreen extends StatefulWidget {
  final List<DraftItem> drafts;
  const SortScreen({super.key, required this.drafts});

  @override
  State<SortScreen> createState() => _SortScreenState();
}

class _SortScreenState extends State<SortScreen> {
  late final List<DraftItem> _queue =
      widget.drafts.map((d) => DraftItem(name: d.name, amount: d.amount)).toList();
  final List<_Assignment> _history = [];

  int get _total => _queue.length + _history.length;

  /// 現在のカードを [categoryId]（null ならゴミ箱）へ振り分ける。
  void _assign(int? categoryId) {
    if (_queue.isEmpty) return;
    setState(() {
      final item = _queue.removeAt(0);
      item.categoryId = categoryId;
      _history.add(_Assignment(item, categoryId));
    });
  }

  void _undo() {
    if (_history.isEmpty) return;
    setState(() {
      final last = _history.removeLast();
      last.item.categoryId = null;
      _queue.insert(0, last.item);
    });
  }

  /// 保存対象（ゴミ箱以外）の下書きを確認画面へ渡す。
  void _goConfirm() {
    final kept = _history
        .where((a) => a.categoryId != null)
        .map((a) => a.item)
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ConfirmScreen(drafts: kept)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final categories = app.categories;

    // 各振り分け先の件数（ライブ集計のバッジ用）。null=ゴミ箱。
    final counts = <int?, int>{};
    for (final a in _history) {
      counts[a.categoryId] = (counts[a.categoryId] ?? 0) + 1;
    }

    final done = _queue.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('仕分け'),
        actions: [
          TextButton.icon(
            onPressed: _history.isEmpty ? null : _undo,
            icon: const Icon(Icons.undo),
            label: const Text('戻る'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _Progress(done: _history.length, total: _total),
            Expanded(
              child: done
                  ? _DoneView(
                      kept: counts.entries
                          .where((e) => e.key != null)
                          .fold<int>(0, (s, e) => s + e.value),
                      trashed: counts[null] ?? 0,
                      onConfirm: _goConfirm,
                    )
                  : _CardDeck(queue: _queue, onAssign: _assign),
            ),
            if (!done)
              _DropZones(
                categories: categories,
                counts: counts,
                onAssign: _assign,
              ),
          ],
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final int done;
  final int total;
  const _Progress({required this.done, required this.total});

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 1.0 : done / total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('残り ${total - done} 件',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('$done / $total',
                  style: TextStyle(color: Colors.grey.shade600)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: Colors.black.withValues(alpha: 0.06),
            ),
          ),
        ],
      ),
    );
  }
}

/// 中央の明細カード（デッキ風に次のカードを少し覗かせる）。
class _CardDeck extends StatelessWidget {
  final List<DraftItem> queue;
  final void Function(int? categoryId) onAssign;
  const _CardDeck({required this.queue, required this.onAssign});

  @override
  Widget build(BuildContext context) {
    final top = queue.first;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (queue.length > 1)
            Transform.translate(
              offset: const Offset(0, 14),
              child: Transform.scale(
                scale: 0.94,
                child: _ItemCard(item: queue[1], faded: true),
              ),
            ),
          Draggable<DraftItem>(
            data: top,
            feedback: Transform.rotate(
              angle: 0.04,
              child: _ItemCard(item: top, elevated: true),
            ),
            childWhenDragging: _ItemCard(item: top, faded: true),
            child: _ItemCard(item: top),
          ),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  final DraftItem item;
  final bool faded;
  final bool elevated;
  const _ItemCard(
      {required this.item, this.faded = false, this.elevated = false});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: faded ? 0.35 : 1,
      child: Material(
        color: Colors.white,
        elevation: elevated ? 10 : 2,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: 300,
          height: 340,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                item.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              Text(yen(item.amount),
                  style: const TextStyle(
                      fontSize: 34, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Text('ドラッグ、またはカテゴリをタップ',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 下部のカテゴリ枠＋ゴミ箱。ドロップでもタップでも振り分けできる。
class _DropZones extends StatelessWidget {
  final List<Category> categories;
  final Map<int?, int> counts;
  final void Function(int? categoryId) onAssign;
  const _DropZones({
    required this.categories,
    required this.counts,
    required this.onAssign,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (final c in categories)
            _Zone(
              label: c.name,
              color: Color(c.color),
              count: counts[c.id] ?? 0,
              onAssign: () => onAssign(c.id),
            ),
          _Zone(
            label: 'ゴミ箱',
            color: Colors.blueGrey,
            icon: Icons.delete_outline,
            count: counts[null] ?? 0,
            onAssign: () => onAssign(null),
          ),
        ],
      ),
    );
  }
}

class _Zone extends StatelessWidget {
  final String label;
  final Color color;
  final int count;
  final IconData? icon;
  final VoidCallback onAssign;
  const _Zone({
    required this.label,
    required this.color,
    required this.count,
    required this.onAssign,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<DraftItem>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (_) => onAssign(),
      builder: (context, candidate, rejected) {
        final active = candidate.isNotEmpty;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onAssign,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.symmetric(
                horizontal: active ? 22 : 16, vertical: active ? 16 : 12),
            decoration: BoxDecoration(
              color: active ? color : color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: color.withValues(alpha: active ? 1 : 0.5),
                  width: active ? 2.5 : 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      size: 18,
                      color: active ? Colors.white : color),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : _darken(color),
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: active
                          ? Colors.white.withValues(alpha: 0.9)
                          : color.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('$count',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: active ? color : _darken(color))),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Color _darken(Color c) =>
      HSLColor.fromColor(c).withLightness(0.32).toColor();
}

class _DoneView extends StatelessWidget {
  final int kept;
  final int trashed;
  final VoidCallback onConfirm;
  const _DoneView(
      {required this.kept, required this.trashed, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🎉', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 12),
          const Text('ぜんぶ仕分け完了！',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('仕分け $kept 件 ・ ゴミ箱 $trashed 件',
              style: TextStyle(color: Colors.grey.shade600)),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: onConfirm,
            icon: const Icon(Icons.calculate),
            label: const Text('計算する'),
          ),
        ],
      ),
    );
  }
}
