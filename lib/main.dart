import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hyle_x/app.dart';
import 'package:hyle_x/service/PreferenceService.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
      .then((_) async {

    await PreferenceService().loadThemeMode();
    await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom]); // bottom to show nav bar if enabled
    runApp(HylexApp());
  });
}

