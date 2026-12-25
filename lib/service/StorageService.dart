import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../model/play.dart';
import '../model/user.dart';
import '../ui/pages/multi_player_matches.dart';
import 'PreferenceService.dart';



class StorageService {

  static final StorageService _service = StorageService._internal();

  static bool enableMocking = false;

  factory StorageService() {
    return _service;
  }

  StorageService._internal() {}


  Future<bool> saveUser(User user) {
    final jsonToSave = jsonEncode(user);
    debugPrint("Save current user:");
    //debugPrint(_getPrettyJSONString(user));
    if (enableMocking) return Future.value(true);
    return PreferenceService().setString(PreferenceService.DATA_CURRENT_USER, jsonToSave);
  }

  Future<User?> loadUser() async {
    if (enableMocking) return Future.value(null);

    final json = await PreferenceService().getString(PreferenceService.DATA_CURRENT_USER);
    if (json == null) return null;

    final map = jsonDecode(json);
    final user = User.fromJson(map);
    debugPrint("Loaded user: $user");
    return user;
  }
  
  bool _isStaleMultiPlayHeader(PlayHeader candidate, PlayHeader existing) {
    if (candidate.commContext.messageHistory.length < existing.commContext.messageHistory.length) {
      return true;
    }
    if (existing.state.isFinal && !candidate.state.isFinal) {
      return true;
    }
    if (existing.rolesSwapped == true && candidate.rolesSwapped != true) {
      return true;
    }
    return false;
  }

  bool _isStaleMultiPlay(Play candidate, PlayHeader? existingHeader, Play? existingPlay) {
    if (existingHeader != null && _isStaleMultiPlayHeader(candidate.header, existingHeader)) {
      return true;
    }
    if (existingPlay != null && candidate.journal.length < existingPlay.journal.length) {
      return true;
    }
    return false;
  }

  Future<bool> savePlay(Play play, {bool asSnapshot = false, bool force = false}) async {
    if (enableMocking) return Future.value(true);

    if (play.multiPlay) {
      if (!asSnapshot && !force) {
        final existingHeader = await _loadPlayHeader(_getPlayHeaderKeyForMultiPlay(play.header.playId, false));
        final existingPlay = await _loadPlay(_getPlayKeyForMultiPlay(play.header.playId, false));
        if (_isStaleMultiPlay(play, existingHeader, existingPlay)) {
          debugPrint("Skip saving stale multiplay ${play.header.playId} "
              "(candidate: state=${play.header.state}, journal=${play.journal.length}, messages=${play.header.commContext.messageHistory.length}; "
              "existing: state=${existingHeader?.state}, journal=${existingPlay?.journal.length}, messages=${existingHeader?.commContext.messageHistory.length})");
          return false;
        }
      }

      final results = await Future.wait([
        _saveRawPlayHeader(_getPlayHeaderKeyForMultiPlay(play.header.playId, asSnapshot), play.header),
        _saveRawPlay(_getPlayKeyForMultiPlay(play.header.playId, asSnapshot), play),
      ]);

      return !results.any((e) => !e);
    }
    else {
      final results = await Future.wait([
        _saveRawPlayHeader(PreferenceService.DATA_CURRENT_PLAY_HEADER, play.header),
        _saveRawPlay(PreferenceService.DATA_CURRENT_PLAY, play),
        _saveRawPlayHeader(_getPlayHeaderKeyForSinglePlay(play.header.playId), play.header),
        _saveRawPlay(_getPlayKeyForSinglePlay(play.header.playId), play),
      ]);

      return !results.any((e) => !e);
    }

  }

  Future<bool> _saveRawPlay(String key, Play play) {
    debugPrint("Save ${key} play:");
    debugPrint(_getPrettyJSONString(play));
    final jsonToSave = jsonEncode(play);
    return PreferenceService().setString(key, jsonToSave);
  }

  Future<bool> saveMultiPlayHeader(PlayHeader header, {bool force = false}) async {
    if (enableMocking) return Future.value(true);

    final key = _getPlayHeaderKeyForMultiPlay(header.playId, false);
    if (!force) {
      final existingHeader = await _loadPlayHeader(key);
      if (existingHeader != null && _isStaleMultiPlayHeader(header, existingHeader)) {
        debugPrint("Skip saving stale multiplay header ${header.playId} "
            "(candidate: state=${header.state}, messages=${header.commContext.messageHistory.length}; "
            "existing: state=${existingHeader.state}, messages=${existingHeader.commContext.messageHistory.length})");
        return false;
      }
    }

    var saved = await _saveRawPlayHeader(key, header);

    globalMultiPlayerMatchesKey.currentState?.playHeaderChanged();

    return saved;
  }

  Future<Play?> loadSinglePlayFromHeader(PlayHeader header) async {
    if (enableMocking) return Future.value(null);

    final play = await _loadPlay(_getPlayKeyForSinglePlay(header.playId));
    if (play == null) return null;
    play.header = header;
    return play;
  }

  Future<Play?> loadCurrentSinglePlay() async {
    if (enableMocking) return Future.value(null);

    final play = await _loadPlay(PreferenceService.DATA_CURRENT_PLAY);
    final header = await _loadPlayHeader(PreferenceService.DATA_CURRENT_PLAY_HEADER);
    if (play == null || header == null) return null;
    play.header = header;
    return play;
  }

  Future<List<PlayHeader>> loadAllSinglePlayHeaders() async {
    if (enableMocking) return Future.value([]);

    debugPrint("Load all single headers");
    final keys = await PreferenceService().getKeysWithPrefix(PreferenceService.DATA_CURRENT_PLAY_HEADER + "/");

    if (keys.isEmpty) {
      return Future.value(<PlayHeader>[]);
    }
    final futures = keys
        .map((key) => _loadPlayHeader(key));

    final headers = await Future.wait(futures);

    return headers.nonNulls.where((header) => !header.state.isFinal).toList();

  }

  Future<int> getAmountSinglePlays() async {
    if (enableMocking) return Future.value(0);

    final keys = await PreferenceService().getKeysWithPrefix(PreferenceService.DATA_CURRENT_PLAY_HEADER + "/"); // add / to ignore current
    debugPrint("xxxx $keys");
    return keys.length;
  }

  Future<PlayHeader?> loadMultiPlayHeader(String playId, {bool asSnapshot = false}) async {
    if (enableMocking) return Future.value(null);

    final key = _getPlayHeaderKeyForMultiPlay(playId, asSnapshot);
    return _loadPlayHeader(key);
  }

  Future<Play?> loadMultiPlayFromHeader(PlayHeader header, {bool asSnapshot = false}) async {
    if (enableMocking) return Future.value(null);

    debugPrint("Load multiplay from header $header");
    final reloadedHeader = await _loadPlayHeader(_getPlayHeaderKeyForMultiPlay(header.playId, asSnapshot));
    if (reloadedHeader == null) {
      return Future.value(null);
    }
    final play = await _loadPlay(_getPlayKeyForMultiPlay(header.playId, asSnapshot));
    play?.header = reloadedHeader;
    return play;
  }

  Future<List<PlayHeader>> loadAllMultiPlayHeaders() async {
    if (enableMocking) return Future.value([]);

    debugPrint("Load all multiplay headers");
    final keys = await PreferenceService().getKeysWithPrefix(PreferenceService.DATA_PLAY_HEADER_PREFIX);

    if (keys.isEmpty) {
      return Future.value(<PlayHeader>[]);
    }
    final futures = keys
        .map((key) => _loadPlayHeader(key));

    final headers = await Future.wait(futures);

    return headers.nonNulls.toList();

  }

  Future<void> deleteMultiPlayHeaderAndPlay(String playId) async {
    if (enableMocking) return Future.value(null);

    final headerKey = _getPlayHeaderKeyForMultiPlay(playId, false);
    final playKey = _getPlayKeyForMultiPlay(playId, false);
    final headerSnapshotKey = _getPlayHeaderKeyForMultiPlay(playId, true);
    final playSnapshotKey = _getPlayKeyForMultiPlay(playId, true);

    await Future.wait([
      PreferenceService().remove(headerKey),
      PreferenceService().remove(playKey),
      PreferenceService().remove(headerSnapshotKey),
      PreferenceService().remove(playSnapshotKey),
    ]);
  }

  Future<void> deleteMultiPlaySnapshot(String playId) async {
    if (enableMocking) return Future.value(null);

    final headerSnapshotKey = _getPlayHeaderKeyForMultiPlay(playId, true);
    final playSnapshotKey = _getPlayKeyForMultiPlay(playId, true);

    await Future.wait([
      PreferenceService().remove(headerSnapshotKey),
      PreferenceService().remove(playSnapshotKey),
    ]);
  }

  Future<bool> _saveRawPlayHeader(String key, PlayHeader header) {
    debugPrint("Save ${key} play header:");
    final jsonToSave = jsonEncode(header);
    debugPrint(_getPrettyJSONString(header));
    return PreferenceService().setString(key, jsonToSave);
  }

  String _getPlayHeaderKeyForSinglePlay(String playId) =>
      '${PreferenceService.DATA_CURRENT_PLAY_HEADER}/$playId';

  String _getPlayKeyForSinglePlay(String playId) =>
      '${PreferenceService.DATA_CURRENT_PLAY}/$playId';

  String _getPlayKeyForMultiPlay(String playId, bool asSnapshot) => '${asSnapshot
      ? PreferenceService.DATA_PLAY_SNAPSHOT_PREFIX
      : PreferenceService.DATA_PLAY_PREFIX}/$playId';

  String _getPlayHeaderKeyForMultiPlay(String playId, bool asSnapshot) => '${asSnapshot
      ? PreferenceService.DATA_PLAY_SNAPSHOT_HEADER_PREFIX
      : PreferenceService.DATA_PLAY_HEADER_PREFIX}/$playId';

  Future<Play?> _loadPlay(String key) async {
    final json = await PreferenceService().getString(key);
    if (json == null) return null;

    final map = jsonDecode(json);
    final play = Play.fromJson(map);
    debugPrint("Loaded play: $play");
    debugPrint(_getPrettyJSONString(json));
    return play;
  }

  Future<PlayHeader?> _loadPlayHeader(String key) async {
    final json = await PreferenceService().getString(key);
    if (json == null) return null;

    final map = jsonDecode(json);
    final header = PlayHeader.fromJson(map);
    debugPrint("Loaded play header: $header");
    debugPrint(_getPrettyJSONString(json));
    return header;
  }


  String _getPrettyJSONString(jsonObject){
    var encoder = const JsonEncoder.withIndent("     ");
    return encoder.convert(jsonObject);
  }

  Future<void> deleteSinglePlay(PlayHeader header) async {
    await PreferenceService().remove(_getPlayKeyForSinglePlay(header.playId));
    await PreferenceService().remove(_getPlayHeaderKeyForSinglePlay(header.playId));
    final currentHeader = await _loadPlayHeader(PreferenceService.DATA_CURRENT_PLAY_HEADER);
    debugPrint("xxx currentHeader=${currentHeader?.playId} == ${header.playId}");
    if (currentHeader != null && currentHeader.playId == header.playId) {
      await _deleteCurrentSinglePlay();
    }
  }


  Future<void> _deleteCurrentSinglePlay() async {
    await PreferenceService().remove(PreferenceService.DATA_CURRENT_PLAY);
    await PreferenceService().remove(PreferenceService.DATA_CURRENT_PLAY_HEADER);
  }

}

