import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  runApp(ReshiponApp(state: state));
}

class ReshiponApp extends StatelessWidget {
  final AppState state;
  const ReshiponApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'レシポン',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: (context, child) {
          // iOS 26 + Flutter 3.38 の UIScene 構成では、縦向きのとき上部セーフ
          // エリア（Dynamic Island）分だけ描画位置と当たり判定がずれ、タップ／
          // ドラッグが全て外れる。MediaQuery が報告する上部インセットを 0 にし、
          // 同じ値を実レイアウトの余白として付け直すことで、描画と当たり判定の
          // 座標系を一致させる回避策。
          final mq = MediaQuery.of(context);
          final top = mq.padding.top;
          return MediaQuery(
            data: mq.copyWith(
              padding: mq.padding.copyWith(top: 0),
              viewPadding: mq.viewPadding.copyWith(top: 0),
            ),
            child: ColoredBox(
              color: appBackground,
              child: Padding(
                padding: EdgeInsets.only(top: top),
                child: child!,
              ),
            ),
          );
        },
        home: const HomeScreen(),
      ),
    );
  }
}
