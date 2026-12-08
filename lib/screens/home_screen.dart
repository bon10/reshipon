import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/ocr_service.dart';
import '../services/receipt_parser.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../util.dart';
import 'categories_screen.dart';
import 'confirm_screen.dart';
import 'sort_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          _StartTab(),
          StatsScreen(),
          CategoriesScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.swipe_outlined),
              selectedIcon: Icon(Icons.swipe),
              label: '仕分け'),
          NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: '集計'),
          NavigationDestination(
              icon: Icon(Icons.category_outlined),
              selectedIcon: Icon(Icons.category),
              label: 'カテゴリ'),
        ],
      ),
    );
  }
}

/// 「仕分け」タブ：レシートの取り込み方法を選ぶ入口。
class _StartTab extends StatelessWidget {
  const _StartTab();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);

    // 今月の合計をざっくり表示する。
    final from = monthStart(DateTime.now());
    final to = addMonths(from, 1);
    final ids = app.receipts
        .where((r) => !r.date.isBefore(from) && r.date.isBefore(to))
        .map((r) => r.id)
        .toSet();
    final monthTotal = app.items
        .where((i) => ids.contains(i.receiptId))
        .fold<int>(0, (s, i) => s + i.amount);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text('🧾', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 8),
                Text('レシポン',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            Text('レシートをポイポイ仕分けしよう',
                style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 20),
            _MonthSummaryCard(total: monthTotal),
            const SizedBox(height: 24),
            Text('レシートを取り込む',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            _ActionButton(
              icon: Icons.photo_camera,
              label: 'カメラで撮る',
              onTap: () => _start(context, ImageSource.camera),
            ),
            const SizedBox(height: 10),
            _ActionButton(
              icon: Icons.photo_library,
              label: '写真から選ぶ',
              filled: false,
              onTap: () => _start(context, ImageSource.gallery),
            ),
            const SizedBox(height: 10),
            _ActionButton(
              icon: Icons.auto_awesome,
              label: 'サンプルで試す',
              filled: false,
              onTap: () => _goSort(context, sampleDrafts()),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _start(BuildContext context, ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: source, imageQuality: 100);
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(source == ImageSource.camera
              ? 'カメラを利用できませんでした（シミュレータでは未対応）。写真から選ぶかサンプルをお試しください。'
              : '写真を取得できませんでした: $e')));
      return;
    }
    if (picked == null) return;
    if (!context.mounted) return;

    // OCR 実行中のインジケータ。
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    List<DraftItem> drafts = [];
    String? error;
    try {
      final lines = await OcrService.recognize(picked.path);
      drafts = ReceiptParser.parse(lines);
    } catch (e) {
      error = '$e';
    }
    navigator.pop(); // インジケータを閉じる

    if (error != null) {
      messenger.showSnackBar(SnackBar(
          content: Text('OCR を実行できませんでした（iOS 実機/シミュレータで利用可）。手入力で追加できます。')));
      _goConfirmEmpty(navigator);
      return;
    }
    if (drafts.isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content: Text('明細を読み取れませんでした。手入力で追加してください。')));
      _goConfirmEmpty(navigator);
      return;
    }
    if (!context.mounted) return;
    _goSort(context, drafts);
  }

  void _goSort(BuildContext context, List<DraftItem> drafts) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SortScreen(drafts: drafts)),
    );
  }

  void _goConfirmEmpty(NavigatorState navigator) {
    navigator.push(
      MaterialPageRoute(builder: (_) => const ConfirmScreen(drafts: [])),
    );
  }
}

class _MonthSummaryCard extends StatelessWidget {
  final int total;
  const _MonthSummaryCard({required this.total});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: seedColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.calendar_month, color: seedColor),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('今月の合計',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 2),
                Text(yen(total),
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w800)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    if (filled) {
      return FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
      );
    }
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }
}
