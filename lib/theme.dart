import 'package:flutter/material.dart';

const seedColor = Color(0xFFFF8A3D);
const appBackground = Color(0xFFFFF8F2);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: seedColor,
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: appBackground,
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// カテゴリの色候補（追加・編集で選ぶ）。
const categoryPalette = <int>[
  0xFFFF8A3D, // オレンジ
  0xFF4D9DE0, // ブルー
  0xFF3DBB73, // グリーン
  0xFFE05297, // ピンク
  0xFF8E6DE0, // パープル
  0xFFF2B705, // イエロー
  0xFF2BB5B5, // ティール
  0xFF9E9E9E, // グレー
];
