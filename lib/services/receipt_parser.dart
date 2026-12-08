import '../models/models.dart';
import 'ocr_service.dart';

/// OCR の観測列を「商品名＋金額」の下書き明細に組み直すヒューリスティック。
///
/// レシートは店ごとにレイアウトが違い、OCR も完璧ではないため、
/// ここでの抽出は「下書き」に過ぎない。取りこぼしや誤りは
/// ユーザーが仕分け後に手修正・手追加で直す前提（確認画面で編集可能）。
class ReceiptParser {
  /// 商品行でない可能性が高い行を落とすためのキーワード。
  static final RegExp _noise = RegExp(
    r'(小計|合計|税|内税|外税|お?釣|お?預|現金|クレジット|カード|ポイント|point|領収|電話|TEL|登録番号|買上|バーコード|レジ|責任者|来店|点数|合計点)',
    caseSensitive: false,
  );

  /// 行末の金額トークン（¥1,234 / 1234 / 1,234- / 500* など）。
  static final RegExp _trailingPrice =
      RegExp(r'[¥￥]?\s?(\d{1,3}(?:,\d{3})+|\d+)\s?[-ー*]?$');

  /// 下書き明細の一覧に変換する。
  static List<DraftItem> parse(List<OcrLine> lines) {
    if (lines.isEmpty) return [];

    // 縦方向に並べ、近い y の観測を同じ「行」にまとめる。
    final sorted = [...lines]..sort((a, b) => a.cy.compareTo(b.cy));
    const rowThreshold = 0.018;
    final rows = <List<OcrLine>>[];
    for (final l in sorted) {
      if (rows.isEmpty || (l.cy - rows.last.first.cy).abs() > rowThreshold) {
        rows.add([l]);
      } else {
        rows.last.add(l);
      }
    }

    final items = <DraftItem>[];
    for (final row in rows) {
      row.sort((a, b) => a.x.compareTo(b.x)); // 左→右
      final joined = row.map((e) => e.text).join(' ').trim();
      if (joined.isEmpty) continue;
      if (_noise.hasMatch(joined)) continue;

      final amount = _extractAmount(row, joined);
      if (amount == null || amount <= 0) continue;

      final name = _stripPrice(joined);
      if (name.isEmpty) continue;

      items.add(DraftItem(name: name, amount: amount));
    }
    return items;
  }

  /// 行の右端から金額を取り出す。右端の観測を優先し、無ければ連結文字列の末尾を見る。
  static int? _extractAmount(List<OcrLine> row, String joined) {
    for (final l in row.reversed) {
      final m = _trailingPrice.firstMatch(l.text.trim());
      if (m != null) {
        final v = int.tryParse(m.group(1)!.replaceAll(',', ''));
        if (v != null) return v;
      }
    }
    final m = _trailingPrice.firstMatch(joined);
    if (m != null) return int.tryParse(m.group(1)!.replaceAll(',', ''));
    return null;
  }

  /// 末尾の金額表記を取り除き、商品名部分を整える。
  static String _stripPrice(String joined) {
    var s = joined
        .replaceAll(
            RegExp(r'[¥￥]?\s?\d{1,3}(?:,\d{3})+\s?[-ー*]?$'), '') // 1,234
        .replaceAll(RegExp(r'[¥￥]?\s?\d+\s?[-ー*]?$'), ''); // 1234
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    s = s.replaceFirst(RegExp(r'^[*※・\-]+'), '').trim();
    return s;
  }
}

/// OCR が無い環境（シミュレータでの素振り等）で仕分けを試すためのサンプル明細。
List<DraftItem> sampleDrafts() => [
      DraftItem(name: '牛乳 1000ml', amount: 218),
      DraftItem(name: '食パン', amount: 158),
      DraftItem(name: '卵 10個', amount: 268),
      DraftItem(name: 'トイレットペーパー12R', amount: 398),
      DraftItem(name: '食器用洗剤', amount: 248),
      DraftItem(name: 'バナナ', amount: 128),
      DraftItem(name: '鶏むね肉', amount: 462),
      DraftItem(name: '歯ブラシ 3本', amount: 198),
      DraftItem(name: 'ドリップコーヒー', amount: 348),
      DraftItem(name: '乾電池 単3', amount: 498),
      DraftItem(name: 'ヨーグルト', amount: 138),
      DraftItem(name: 'ラップ 30cm', amount: 178),
    ];
