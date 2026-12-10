import 'package:flutter/services.dart';

/// OCR が返す1観測（おおむねレシートの1行の一部）。
/// 座標は 0..1 に正規化され、原点は画像の左上。
class OcrLine {
  final String text;
  final double x;
  final double y;
  final double w;
  final double h;

  const OcrLine(this.text, this.x, this.y, this.w, this.h);

  /// 行の縦方向の中心（行グルーピングに使う）。
  double get cy => y + h / 2;
}

/// iOS ネイティブの Vision framework（VNRecognizeTextRequest）を
/// MethodChannel 経由で呼び、画像から文字を認識する。
///
/// Vision は iOS 16 以降で日本語に対応し、オンデバイス・無料で動く。
/// Android には未対応（iOS 先行のため）。
class OcrService {
  static const MethodChannel _channel = MethodChannel('reshipon/ocr');

  /// [imagePath] の画像を認識し、観測の一覧を返す。
  /// ネイティブ側が未実装のプラットフォーム等では [MissingPluginException] 等を投げる。
  static Future<List<OcrLine>> recognize(String imagePath) async {
    final res =
        await _channel.invokeMethod<List<dynamic>>('recognize', {'path': imagePath});
    if (res == null) return const [];
    return res.map((e) {
      final m = (e as Map).cast<String, dynamic>();
      return OcrLine(
        m['text'] as String? ?? '',
        (m['x'] as num?)?.toDouble() ?? 0,
        (m['y'] as num?)?.toDouble() ?? 0,
        (m['w'] as num?)?.toDouble() ?? 0,
        (m['h'] as num?)?.toDouble() ?? 0,
      );
    }).toList();
  }
}
