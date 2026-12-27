
import 'package:flutter/material.dart';
import 'package:hyle_x/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';


enum AppThemeMode {
  System, Light, Dark;

  String getName(AppLocalizations l10n) {
    return switch (this) {
      AppThemeMode.System => l10n.settings_theme_System,
      AppThemeMode.Light => l10n.settings_theme_Light,
      AppThemeMode.Dark => l10n.settings_theme_Dark,
    };
  }

  ThemeMode toThemeMode() {
    return switch (this) {
      AppThemeMode.System => ThemeMode.system,
      AppThemeMode.Light => ThemeMode.light,
      AppThemeMode.Dark => ThemeMode.dark,
    };
  }
}

enum SignMessages {
  Never, OnDemand, Always;

  String getName(AppLocalizations l10n) {
    return switch(this) {
      SignMessages.Never => l10n.settings_signMessages_Never,
      SignMessages.OnDemand => l10n.settings_signMessages_OnDemand,
      SignMessages.Always => l10n.settings_signMessages_Always,
    };
  }
}

class PreferenceService {

  static final DATA_CURRENT_USER = 'data/user/current';

  static final DATA_PLAY_PREFIX = 'data/play';
  static final DATA_PLAY_HEADER_PREFIX = 'data/playHeader';
  static final DATA_PLAY_SNAPSHOT_PREFIX = 'data/snapshot/play';
  static final DATA_PLAY_SNAPSHOT_HEADER_PREFIX = 'data/snapshot/playHeader';
  static final DATA_CURRENT_PLAY = '${DATA_PLAY_PREFIX}/current';
  static final DATA_CURRENT_PLAY_HEADER = '${DATA_CURRENT_PLAY}/header';

  static final DATA_LOGO_COLOR_PREFIX = 'data/logoColor';
  static final DATA_LOGO_COLOR_H = '$DATA_LOGO_COLOR_PREFIX/h';
  static final DATA_LOGO_COLOR_Y = '$DATA_LOGO_COLOR_PREFIX/y';
  static final DATA_LOGO_COLOR_L = '$DATA_LOGO_COLOR_PREFIX/l';
  static final DATA_LOGO_COLOR_E = '$DATA_LOGO_COLOR_PREFIX/e';

  static final DATA_NOTIFICATION_PROPS = 'data/notificationProperties';
  static final DATA_DISCORD_LINK_OPENED = 'data/discordLinkOpened';

  static final PREF_PREFIX = 'pref';
  static final PREF_ANIMATE_MOVES = '$PREF_PREFIX/animateMoves';
  static final PREF_SHOW_COORDINATES = '$PREF_PREFIX/showCoordinates';
  static final PREF_SHOW_HINTS = '$PREF_PREFIX/showHints';
  static final PREF_SHOW_POINTS = '$PREF_PREFIX/showPoints';
  static final PREF_SHOW_CHIP_ERRORS = '$PREF_PREFIX/showChipErrors';
  static final PREF_SINGLE_PLAY_SORT_ORDER = '$PREF_PREFIX/singlePlaySortOrder';
  static final PREF_MATCH_SORT_ORDER = '$PREF_PREFIX/matchSortOrder';
  static final PREF_SIGN_ALL_MESSAGES = '$PREF_PREFIX/signAllMessages';
  static final PREF_SEND_MESSAGE_IN_DIFFERENT_LANGUAGES = '$PREF_PREFIX/sendMessagesInDifferentLanguages';
  static final PREF_THEME_MODE = '$PREF_PREFIX/themeMode';

  static final PreferenceService _service = PreferenceService._internal();
  

  bool animateMoves = true;
  bool showCoordinates = true;
  bool showHints = true;
  bool showPoints = true;
  bool showChipErrors = true;
  bool showLanguageSelectorForMessages = false;
  SignMessages signMessages = SignMessages.Never;
  final ValueNotifier<AppThemeMode> themeModeNotifier = ValueNotifier(AppThemeMode.System);

  AppThemeMode get themeMode => themeModeNotifier.value;

  Future<void> setThemeMode(AppThemeMode mode) async {
    themeModeNotifier.value = mode;
    await setInt(PREF_THEME_MODE, mode.index);
  }

  Future<void> loadThemeMode() async {
    final value = await getInt(PREF_THEME_MODE);
    if (value != null && value >= 0 && value < AppThemeMode.values.length) {
      themeModeNotifier.value = AppThemeMode.values[value];
    }
  }

  factory PreferenceService() {
    return _service;
  }

  PreferenceService._internal() {
    // load cache
    loadCache();
  }

  void loadCache() {
    // load cache
    _loadCachedBoolPref(PREF_ANIMATE_MOVES, (v) => animateMoves = v);
    _loadCachedBoolPref(PREF_SHOW_COORDINATES, (v) => showCoordinates = v);
    _loadCachedBoolPref(PREF_SHOW_POINTS, (v) => showPoints = v);
    _loadCachedBoolPref(PREF_SHOW_HINTS, (v) => showHints = v);
    _loadCachedBoolPref(PREF_SHOW_CHIP_ERRORS, (v) => showChipErrors = v);
    _loadCachedBoolPref(PREF_SEND_MESSAGE_IN_DIFFERENT_LANGUAGES, (v) => showLanguageSelectorForMessages = v);
    getInt(PREF_SIGN_ALL_MESSAGES).then((value) {
      if (value != null) {
        signMessages = SignMessages.values.firstWhere((e) => e.index == value);
      }
    });
    loadThemeMode();
  }

  Future<Object?> get(String key) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.get(key);
  }

  Future<String?> getString(String key) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.getString(key);
  }
  
  Future<List<String>?> getStringList(String key) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.getStringList(key);
  }

  Future<int?> getInt(String key) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.getInt(key);
  }

  Future<bool?> getBool(String key) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.getBool(key);
  }

  Future<List<String>> getKeysWithPrefix(String prefix) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.getKeys().where((key) => key.startsWith(prefix)).toList();
  }

  Future<bool> setString(String key, String value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.setString(key, value);
  }
  
  Future<bool> setStringList(String key, List<String> value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.setStringList(key, value);
  }

  Future<bool> setInt(String key, int value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.setInt(key, value);
  }

  Future<bool> setBool(String key, bool value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.setBool(key, value);
  }

  Future<bool> remove(String key) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.remove(key);
  }

  _loadCachedBoolPref(String key, Function(bool) setter) {
    getBool(key).then((value) {
      if (value != null) {
        setter(value);
      }
    });
  }
}

