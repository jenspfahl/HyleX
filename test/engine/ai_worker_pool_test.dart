import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hyle_x/engine/ai/ai.dart';
import 'package:hyle_x/engine/ai/ai_worker_pool.dart';
import 'package:hyle_x/engine/ai/strategy.dart';
import 'package:hyle_x/engine/game_engine.dart';
import 'package:hyle_x/model/common.dart';
import 'package:hyle_x/model/play.dart';
import 'package:hyle_x/model/user.dart';
import 'package:hyle_x/service/PreferenceService.dart';
import 'package:hyle_x/service/StorageService.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AiWorkerPool lifecycle & reuse', () {
    test('reuses warm worker pool across multiple consecutive moves and disposes cleanly', () async {
      final header = PlayHeader.singlePlay(PlaySize.Size5x5, SinglePlayType.HumanIsOrder);
      final play = Play.newSinglePlay(header, PlayerType.LocalAi, PlayerType.LocalUser);

      final pool = AiWorkerPool(workerCount: 2);
      final strategy = MinimaxStrategy();

      try {
        // Move 1: Chaos depth 1
        final move1 = await strategy.nextMove(
          play,
          AiPathConfig(Role.Chaos, 1, {}),
          null,
          workerPool: pool,
        );
        expect(move1.isPlaced(), isTrue);
        play.applyStaleMove(move1);
        play.commitMove();
        play.nextPlayer();

        // Move 2: Order depth 2 on the SAME warm pool
        final move2 = await strategy.nextMove(
          play,
          AiPathConfig(Role.Order, 2, {}),
          null,
          workerPool: pool,
        );
        expect(play.validateMove(move2), isNull);
        play.applyStaleMove(move2);
        play.commitMove();
        play.nextPlayer();

        // Move 3: Chaos depth 2 on the SAME warm pool
        final move3 = await strategy.nextMove(
          play,
          AiPathConfig(Role.Chaos, 2, {}),
          null,
          workerPool: pool,
        );
        expect(move3.isPlaced(), isTrue);
        expect(play.validateMove(move3), isNull);
      } finally {
        pool.dispose();
      }
    });

    test('standalone MinimaxStrategy without external pool completes and cleans up', () async {
      final header = PlayHeader.singlePlay(PlaySize.Size5x5, SinglePlayType.HumanIsOrder);
      final play = Play.newSinglePlay(header, PlayerType.LocalAi, PlayerType.LocalUser);

      final move = await MinimaxStrategy().nextMove(
        play,
        AiPathConfig(Role.Chaos, 1, {}),
        null,
      );
      expect(move.isPlaced(), isTrue);
      expect(play.validateMove(move), isNull);
    });

    test('disposing pool mid-evaluation unblocks without hanging or throwing', () async {
      final header = PlayHeader.singlePlay(PlaySize.Size5x5, SinglePlayType.HumanIsOrder);
      final play = Play.newSinglePlay(header, PlayerType.LocalAi, PlayerType.LocalUser);
      final pool = AiWorkerPool(workerCount: 2);

      final future = MinimaxStrategy().nextMove(
        play,
        AiPathConfig(Role.Chaos, 3, {}),
        null,
        workerPool: pool,
      );

      await Future.delayed(const Duration(milliseconds: 20));
      pool.dispose();

      final result = await future.timeout(const Duration(seconds: 3));
      expect(result, isNotNull);
    });

    test('SinglePlayerGameEngine automatic play executes multiple AI moves with progress updates', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        PreferenceService.PREF_ANIMATE_MOVES: false,
      });
      PreferenceService().animateMoves = false;
      StorageService.enableMocking = true;

      final user = User();
      await user.awaitKeys();

      final header = PlayHeader.singlePlay(PlaySize.Size5x5, SinglePlayType.HumanJustObserves);
      final play = Play.newSinglePlay(header, PlayerType.LocalAi, PlayerType.LocalAi);
      final engine = SinglePlayerGameEngine(play, user, null, () {});

      final threeMovesDone = Completer<void>();
      final seenRatios = <double>[];

      engine.addListener(() {
        final ratio = engine.progressRatio;
        if (ratio != null) {
          seenRatios.add(ratio);
        }
        if (play.journal.length >= 3 && !threeMovesDone.isCompleted) {
          threeMovesDone.complete();
        }
      });

      try {
        engine.startGame();
        await threeMovesDone.future.timeout(const Duration(seconds: 15));
        expect(play.journal.length, greaterThanOrEqualTo(3));
        expect(seenRatios, isNotEmpty);
        expect(seenRatios.every((r) => r >= 0.0 && r <= 1.0), isTrue);
        expect(seenRatios.any((r) => r == 1.0), isTrue);
      } finally {
        engine.dispose();
      }
    });
  });
}
