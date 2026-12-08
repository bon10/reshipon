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

/// カテゴリ名から表示用の絵文字を引く。該当が無ければ null（アイコンで代替）。
/// ユーザーが自由に名付けるため、よくある家計カテゴリ名だけ用意し、未知名は
/// フォールバックに委ねる。
String? emojiForCategory(String name) {
  const map = {
    'ゴミ箱': '🗑️',
    '食費': '🍚',
    '外食': '🍜',
    '日用品': '🧴',
    '消耗品': '🧻',
    'その他': '📦',
    '交通': '🚃',
    '交通費': '🚃',
    '娯楽': '🎮',
    '趣味': '🎨',
    '医療': '💊',
    '医療費': '💊',
    '衣服': '👕',
    '衣類': '👕',
    '美容': '💄',
    '教育': '📚',
    '光熱費': '💡',
    '水道光熱費': '💡',
    '通信': '📱',
    '通信費': '📱',
    'ペット': '🐾',
    '子供': '🧸',
    '子ども': '🧸',
    'お菓子': '🍬',
    '飲料': '🥤',
    '酒': '🍺',
    '家具': '🛋️',
    '家電': '🔌',
    '本': '📖',
    'ギフト': '🎁',
  };
  return map[name];
}

/// レシート明細をカテゴリ／ゴミ箱へ振り分ける画面。
///
/// 中央の明細カードを指で「方向にはじく」ことで仕分ける。向けた方向の振り分け
/// 先が画面全体に色＋絵文字のオーバーレイとして広がり、どこへ入れようとして
/// いるかを隠さず見せる。カテゴリは最大5個を方向スロット（左・上・右・左上・
/// 右上）に、ゴミ箱は常に下に割り当てる。各枠タップでも仕分けでき、「戻る」で
/// 1件ずつやり直せる。全件処理し終えると「計算する」へ進む。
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
    final app = AppScope.of(context);
    final name = categoryId == null
        ? 'ゴミ箱'
        : app.categories
            .firstWhere((c) => c.id == categoryId,
                orElse: () => app.categories.first)
            .name;
    setState(() {
      final item = _queue.removeAt(0);
      item.categoryId = categoryId;
      _history.add(_Assignment(item, categoryId));
    });
    // 離した瞬間に確定するため、直後にワンタップで取り消せる導線を出す。
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('「$name」に仕分けました'),
        duration: const Duration(milliseconds: 1800),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(label: '取り消す', onPressed: _undo),
      ));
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
    final kept =
        _history.where((a) => a.categoryId != null).map((a) => a.item).toList();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ConfirmScreen(drafts: kept)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final categories = app.categories;

    // 各振り分け先の件数（枠バッジ用）。null=ゴミ箱。
    final counts = <int?, int>{};
    for (final a in _history) {
      counts[a.categoryId] = (counts[a.categoryId] ?? 0) + 1;
    }

    final done = _queue.isEmpty;
    final targets = _buildTargets(categories, counts);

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
                  : _TossArea(
                      key: ValueKey(_queue.first),
                      item: _queue.first,
                      targets: targets,
                      onAssign: _assign,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 方向スロット（左・上・右・左上・右上）とゴミ箱（下）の割り当て先。
class _Target {
  final String label;
  final int colorValue; // ARGB
  final Offset dir; // はじく向き（画面座標・y は下向き）。正規化済み。
  final Alignment align; // 枠チップの配置
  final int? categoryId; // null=ゴミ箱
  final int count;
  const _Target({
    required this.label,
    required this.colorValue,
    required this.dir,
    required this.align,
    required this.categoryId,
    required this.count,
  });

  Color get color => Color(colorValue);
  String? get emoji => emojiForCategory(label);
}

/// カテゴリを方向スロットへ、ゴミ箱を下へ割り当てた一覧を作る。
/// 既定の3カテゴリなら 左=1番目 / 上=2番目 / 右=3番目 に並ぶ。
List<_Target> _buildTargets(List<Category> categories, Map<int?, int> counts) {
  const dirs = [
    Offset(-1, 0), // 左
    Offset(0, -1), // 上
    Offset(1, 0), // 右
    Offset(-0.7071, -0.7071), // 左上
    Offset(0.7071, -0.7071), // 右上
  ];
  const aligns = [
    Alignment(-1, 0.1), // 左
    Alignment(0, -1), // 上
    Alignment(1, 0.1), // 右
    Alignment(-1, -1), // 左上
    Alignment(1, -1), // 右上
  ];
  final out = <_Target>[];
  for (var i = 0; i < categories.length && i < 5; i++) {
    final c = categories[i];
    out.add(_Target(
      label: c.name,
      colorValue: c.color,
      dir: dirs[i],
      align: aligns[i],
      categoryId: c.id,
      count: counts[c.id] ?? 0,
    ));
  }
  out.add(_Target(
    label: 'ゴミ箱',
    colorValue: 0xFF607D8B,
    dir: const Offset(0, 1),
    align: const Alignment(0, 1),
    categoryId: null,
    count: counts[null] ?? 0,
  ));
  return out;
}

/// 中央のカードを方向にはじいて仕分けるゲーム的な操作領域。
class _TossArea extends StatefulWidget {
  final DraftItem item;
  final List<_Target> targets;
  final void Function(int? categoryId) onAssign;
  const _TossArea({
    super.key,
    required this.item,
    required this.targets,
    required this.onAssign,
  });

  @override
  State<_TossArea> createState() => _TossAreaState();
}

class _TossAreaState extends State<_TossArea>
    with SingleTickerProviderStateMixin {
  // はじく判定のしきい値（カード中心からの移動量, 論理ピクセル）。
  static const _activateDistance = 28.0; // これ以上で方向を認識し演出を出す
  static const _commitDistance = 90.0; // これ以上で離すと仕分け確定

  Offset _drag = Offset.zero;
  int? _active; // 現在向いている targets のインデックス
  _Target? _lastShown; // オーバーレイのフェードアウト中も内容を保つための直近値
  late final AnimationController _ctrl;
  Animation<Offset>? _anim;
  bool _committing = false; // 確定して飛ばしている最中か

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 260))
      ..addListener(() {
        if (_anim != null) setState(() => _drag = _anim!.value);
      })
      ..addStatusListener((s) {
        if (s != AnimationStatus.completed) return;
        if (_committing) {
          // 飛ばし終わったら親へ通知。親がカードを差し替えると ValueKey により
          // この State ごと作り直され、_drag などは初期化される。
          widget.onAssign(widget.targets[_active!].categoryId);
        } else {
          setState(() {
            _drag = Offset.zero;
            _active = null;
            _anim = null;
          });
        }
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// ドラッグベクトルから、最も向きの合う振り分け先を選ぶ。
  int? _computeActive(Offset d) {
    if (d.distance < _activateDistance) return null;
    final u = d / d.distance;
    double best = 0.30; // これ未満の一致度なら「どこでもない」
    int? idx;
    for (var i = 0; i < widget.targets.length; i++) {
      final t = widget.targets[i];
      final dot = u.dx * t.dir.dx + u.dy * t.dir.dy;
      if (dot > best) {
        best = dot;
        idx = i;
      }
    }
    return idx;
  }

  void _onPanStart(DragStartDetails _) {
    if (_committing) return;
    _ctrl.stop();
    _anim = null;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_committing) return;
    setState(() {
      _drag += d.delta;
      _active = _computeActive(_drag);
      if (_active != null) _lastShown = widget.targets[_active!];
    });
  }

  void _onPanEnd(double maxDistance) {
    if (_active != null && _drag.distance > _commitDistance) {
      // 確定：向けた方向へ画面外まで飛ばしてから仕分け。
      _committing = true;
      _lastShown = widget.targets[_active!];
      final dest = widget.targets[_active!].dir * maxDistance;
      _anim = Tween(begin: _drag, end: dest)
          .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeIn));
    } else {
      // 届かなかった：中央へ戻す。
      _anim = Tween(begin: _drag, end: Offset.zero)
          .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack));
    }
    _ctrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxDistance = constraints.biggest.longestSide + 240;
        final overlayVisible = _active != null || _committing;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd: (_) => _onPanEnd(maxDistance),
          child: Stack(
            children: [
              // チップと操作カードを中央のまとまった帯に収め、上下の余白を詰める。
              Center(
                child: SizedBox(
                  height: 520,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      // 方向チップ（常時表示。向いている先は強調）。タップでも仕分け可。
                      for (var i = 0; i < widget.targets.length; i++)
                        _DirectionChip(
                          target: widget.targets[i],
                          highlighted: _active == i,
                          dimmed: _active != null && _active != i,
                          onTap: () =>
                              widget.onAssign(widget.targets[i].categoryId),
                        ),
                      // 操作するカード（指に追従）。
                      Align(
                        alignment: Alignment.center,
                        child: Transform.translate(
                          offset: _drag,
                          child: Transform.rotate(
                            angle: (_drag.dx / 900).clamp(-0.18, 0.18),
                            child: _ItemCard(
                              item: widget.item,
                              elevated: _drag != Offset.zero,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 振り分け先オーバーレイ：カードの上を覆い、色＋絵文字＋名前で
              //    「どこへ入れるか」を隠さず最前面に見せる。指の邪魔をしない
              //    よう当たり判定は透過。
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: overlayVisible ? 1 : 0,
                    duration: const Duration(milliseconds: 140),
                    child: _TargetOverlay(
                      target: _lastShown,
                      committing: _committing,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// はじく方向の振り分け先を全面に見せるオーバーレイ。
class _TargetOverlay extends StatelessWidget {
  final _Target? target;
  final bool committing;
  const _TargetOverlay({required this.target, required this.committing});

  @override
  Widget build(BuildContext context) {
    final t = target;
    if (t == null) return const SizedBox.shrink();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      color: t.color,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 名前が変わるたびに軽く弾ませる（ゲーム的な手応え）。
          TweenAnimationBuilder<double>(
            key: ValueKey(t.label),
            tween: Tween(begin: 0.55, end: 1),
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: _Glyph(target: t, size: 104, color: Colors.white),
          ),
          const SizedBox(height: 14),
          Text(
            t.label,
            style: const TextStyle(
                fontSize: 42, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            committing ? 'ポイっ！' : 'はなすと仕分け',
            style: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

/// 振り分け先の見た目（絵文字。無ければ汎用アイコン）。
class _Glyph extends StatelessWidget {
  final _Target target;
  final double size;
  final Color? color; // アイコン時の色（絵文字には効かない）
  const _Glyph({required this.target, required this.size, this.color});

  @override
  Widget build(BuildContext context) {
    final e = target.emoji;
    if (e != null) {
      return Text(e, style: TextStyle(fontSize: size * 0.9));
    }
    return Icon(Icons.sell_rounded, size: size, color: color ?? target.color);
  }
}

/// 画面の端に置く振り分け先チップ。向けられると拡大・白地で強調する。
class _DirectionChip extends StatelessWidget {
  final _Target target;
  final bool highlighted;
  final bool dimmed; // 別の先が選ばれている間は控えめにする
  final VoidCallback onTap;
  const _DirectionChip({
    required this.target,
    required this.highlighted,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = target.color;
    final emoji = target.emoji;
    return Align(
      alignment: target.align,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedScale(
            scale: highlighted ? 1.18 : 1,
            duration: const Duration(milliseconds: 140),
            child: AnimatedOpacity(
              opacity: dimmed ? 0.35 : 1,
              duration: const Duration(milliseconds: 140),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: highlighted ? Colors.white : color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                      color: highlighted ? Colors.white : color.withValues(alpha: 0.5),
                      width: highlighted ? 0 : 1.5),
                  boxShadow: highlighted
                      ? [
                          BoxShadow(
                              color: color.withValues(alpha: 0.45),
                              blurRadius: 16,
                              offset: const Offset(0, 6))
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      emoji ?? '🏷️',
                      style: const TextStyle(fontSize: 18),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      target.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _darken(color),
                      ),
                    ),
                    if (target.count > 0) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('${target.count}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _darken(color))),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _darken(Color c) => HSLColor.fromColor(c).withLightness(0.32).toColor();
}

/// 明細カード本体（名前＋税込金額）。
class _ItemCard extends StatelessWidget {
  final DraftItem item;
  final bool elevated;
  const _ItemCard({required this.item, this.elevated = false});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: elevated ? 16 : 4,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: 262,
        height: 384,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              item.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(yen(item.amount),
                style:
                    const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            Text('指ではじいて仕分け',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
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
