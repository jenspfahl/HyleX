import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:hyle_x/service/PreferenceService.dart';
import 'package:hyle_x/ui/pages/start_page.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hyle_x/ui/theme.dart';
import 'package:hyle_x/ui/ui_utils.dart';

import 'l10n/app_localizations.dart';


const String APP_NAME = 'HyleX';
final HOMEPAGE_SCHEME = 'https://';
final HYLEX_HOMEPAGE = 'hylex.jepfa.de';
final GITHUB_HOMEPAGE = 'github.com';
final GITHUB_HOMEPAGE_PATH = '/jenspfahl/hylex';
final PLAY_STORE_URL = "https://play.google.com/store/apps/details?id=de.jepfa.hyle_x";
final DISCORD_SERVER = "https://discord.gg/p2mDKmskPe";

var isDebug = kDebugMode;

final isForPlayStore = true;

class HylexApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final smartDialogBuilder = FlutterSmartDialog.init();

    return ValueListenableBuilder<AppThemeMode>(
      valueListenable: PreferenceService().themeModeNotifier,
      builder: (context, appThemeMode, _) {
        return MaterialApp(
          navigatorObservers: [FlutterSmartDialog.observer],
          debugShowCheckedModeBanner: false,
          builder: (context, child) {
            final brightness = Theme.of(context).brightness;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppColors.systemUiOverlayStyle(brightness),
              child: smartDialogBuilder(context, child),
            );
          },
          localizationsDelegates: [
            AppLocalizations.delegate, // use  flutter gen-l10n if you add new languages
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: ensureEnglishFirst(AppLocalizations.supportedLocales),
          theme: AppColors.buildLightTheme(),
          darkTheme: AppColors.buildDarkTheme(),
          themeMode: appThemeMode.toThemeMode(),
          home: StartPage(
            key: globalStartPageKey
          ),
        );
      },
    );
  }

}