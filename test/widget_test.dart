import 'package:flutter_test/flutter_test.dart';
import 'package:reshipon/services/ocr_service.dart';
import 'package:reshipon/services/receipt_parser.dart';
import 'package:reshipon/util.dart';

void main() {
  group('yen', () {
    test('3桁区切りで整形する', () {
      expect(yen(0), '¥0');
      expect(yen(218), '¥218');
      expect(yen(1234), '¥1,234');
      expect(yen(1000000), '¥1,000,000');
    });
  });

  group('ReceiptParser', () {
    test('同じ行の別観測から名前と金額を組み立てる', () {
      final lines = [
        const OcrLine('牛乳', 0.05, 0.10, 0.30, 0.03),
        const OcrLine('218', 0.80, 0.105, 0.10, 0.03),
        const OcrLine('食パン 158', 0.05, 0.16, 0.50, 0.03),
      ];
      final items = ReceiptParser.parse(lines);
      expect(items.length, 2);
      expect(items[0].name, '牛乳');
      expect(items[0].amount, 218);
      expect(items[1].name, '食パン');
      expect(items[1].amount, 158);
    });

    test('小計・合計・お釣りなどのノイズ行は除外する', () {
      final lines = [
        const OcrLine('合計 1,000', 0.05, 0.10, 0.50, 0.03),
        const OcrLine('お預り 2,000', 0.05, 0.16, 0.50, 0.03),
        const OcrLine('お釣り 1,000', 0.05, 0.22, 0.50, 0.03),
      ];
      expect(ReceiptParser.parse(lines), isEmpty);
    });
  });
}
