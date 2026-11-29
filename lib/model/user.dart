import 'dart:convert';

import 'package:flutter/cupertino.dart';

import '../l10n/app_localizations.dart';
import '../utils/crypto.dart';
import '../utils/fortune.dart';
import 'achievements.dart';
import 'messaging.dart';

enum ExperienceLevel {
  Beginner,
  Intermediate,
  Expert;

  String getName(AppLocalizations l10n) {
    return switch(this) {
      ExperienceLevel.Beginner => l10n.experienceLevel_beginner,
      ExperienceLevel.Intermediate => l10n.experienceLevel_intermediate,
      ExperienceLevel.Expert => l10n.experienceLevel_expert,
    };
  }
}

class User {
  String id = "";
  String name = "";
  late Achievements achievements;
  ExperienceLevel? experienceLevel;

  String userSeed = "";

  User() {
    generateKeys();
    achievements = Achievements();
  }

  User.forTesting(String idSeed) {
    generateKeys(idSeed);
    achievements = Achievements();
  }

  generateKeys([String? seed]) async {
    final keyPair = await generateKeyPair(seed);
    final privateKeyBase64 = Base64Codec.urlSafe().encode(await keyPair.extractPrivateKeyBytes());
    final publicKeyBase64 = Base64Codec.urlSafe().encode((await keyPair.extractPublicKey()).bytes);

    this.id = publicKeyBase64;
    this.userSeed = privateKeyBase64;
  }

  Future<void> awaitKeys() async {
    var value = 0;
    return Future.doWhile(() async {
      value++;
      if (value > 500) { // 5 seconds waiting time
        print("Cannot determine Keys, generate random ID without signing capabilities");
        id = generateRandomString(userIdLength);
        userSeed = generateRandomString(fallbackUserSeedLength);
        return false;
      }
      await Future.delayed(const Duration(milliseconds: 100));
      debugPrint("id l: ${id.length}");
      debugPrint("seed l: ${userSeed.length}");
      return id.length != userPubicKey || userSeed.length != userPrivateKey;
    } );
  }

  bool hasSigningCapability() => userSeed.length == userPrivateKey;

  User.fromJson(Map<String, dynamic> map) {
    id = map['id'];
    userSeed = map['userSeed'] ?? "";
    name = map['name'];
    achievements = Achievements.fromJson(map['achievements']!);
    if (map['experienceLevel'] != null) {
      experienceLevel = ExperienceLevel.values.firstWhere((p) =>
      p.name ==
          map['experienceLevel']);
    }
  }

  Map<String, dynamic> toJson() => {
    "id": id,
    "userSeed": userSeed,
    "name" : name,
    "achievements" : achievements.toJson(),
    "experienceLevel" : experienceLevel?.name,
  };

  String getReadableId() {
    return toReadableUserId(id);
  }

}
