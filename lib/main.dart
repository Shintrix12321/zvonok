import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'services/college_api.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    final host = Uri.base.host;
    final local = host == 'localhost' || host == '127.0.0.1';
    // На GitHub Pages живого сервера нет: читаем готовый срез /data.
    // В локальном предпросмотре работает прокси /api/ishnk.
    CollegeApi.configure(staticData: !local, localProxy: local);
  }
  // На web браузер сам рисует рамку с Dynamic Island, трогать окно нельзя.
  if (!kIsWeb) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }
  final state = AppState();
  await state.init();
  runApp(ZvonokApp(state: state));
}
