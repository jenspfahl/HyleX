import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyle_x/engine/game_engine.dart';
import 'package:hyle_x/model/chip.dart';
import 'package:hyle_x/model/common.dart';
import 'package:hyle_x/model/coordinate.dart';
import 'package:hyle_x/model/messaging.dart';
import 'package:hyle_x/model/move.dart';
import 'package:hyle_x/model/play.dart';
import 'package:hyle_x/model/user.dart';
import 'package:hyle_x/service/MessageService.dart';
import 'package:hyle_x/service/StorageService.dart';
import 'package:hyle_x/ui/pages/multi_player_matches.dart';
import 'package:hyle_x/ui/pages/start_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late User localUser;
  late User remoteUser;

  setUpAll(() async {
    localUser = User.forTesting("Local Test Seed");
    localUser.name = "Local";
    remoteUser = User.forTesting("Remote Test Seed");
    remoteUser.name = "Remote";
    await localUser.awaitKeys();
    await remoteUser.awaitKeys();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    StorageService.enableMocking = false;
    MessageService.enableMocking = true;
  });

  group("StorageService multiplayer staleness protection", () {
    test("rejects stale savePlay with fewer messages or moves", () async {
      final header = PlayHeader.multiPlayInvitor(
        PlaySize.Size5x5,
        PlayMode.HyleX,
        PlayOpener.Invitor,
      );
      final inviteMsg = InviteMessage.fromHeaderAndUser(header, localUser);
      inviteMsg.serializeWithContext(header.commContext, localUser.userSeed);
      header.state = PlayState.RemoteOpponentAccepted_ReadyToMove;
      header.opponentId = remoteUser.id;
      header.opponentName = remoteUser.name;

      final oldPlay = Play.newMultiPlay(header);
      final firstChip = oldPlay.currentChip!;
      final firstMove = Move.placed(firstChip, Coordinate(0, 0));
      oldPlay.applyStaleMove(firstMove);
      oldPlay.commitMove();
      oldPlay.nextPlayer();
      oldPlay.waitForOpponent = true;
      final outMoveMsg = MoveMessage(header.playId, header.playSize, 1, firstMove);
      outMoveMsg.serializeWithContext(header.commContext, localUser.userSeed);

      expect(await StorageService().savePlay(oldPlay), true);

      // Simulate receiving opponent's move: reload fresh header & play, register incoming message and apply move.
      final newHeader = (await StorageService().loadMultiPlayHeader(header.playId))!;
      final opponentMove = Move.moved(firstChip, Coordinate(0, 0), Coordinate(0, 2));
      final inMoveMsg = MoveMessage(newHeader.playId, newHeader.playSize, 1, opponentMove);
      final inSerialized = inMoveMsg.serialize(remoteUser.userSeed);
      newHeader.commContext.registerReceivedMessage(inSerialized);
      expect(await StorageService().saveMultiPlayHeader(newHeader), true);

      final newPlay = (await StorageService().loadMultiPlayFromHeader(newHeader))!;
      newPlay.applyStaleMove(opponentMove);
      newPlay.commitMove();
      newPlay.nextPlayer();
      newPlay.waitForOpponent = false;
      expect(await StorageService().savePlay(newPlay), true);

      // Now simulate an old HyleXGround trying to save its outdated play & header.
      expect(await StorageService().savePlay(oldPlay), false);
      expect(await StorageService().saveMultiPlayHeader(oldPlay.header), false);

      // Verify persisted state is still the latest state.
      final persistedHeader = (await StorageService().loadMultiPlayHeader(header.playId))!;
      final persistedPlay = (await StorageService().loadMultiPlayFromHeader(persistedHeader))!;
      expect(persistedHeader.state, PlayState.ReadyToMove);
      expect(persistedHeader.commContext.messageHistory.length, 3);
      expect(persistedPlay.journal.length, 2);

      // Explicit force save (e.g., snapshot rollback / backup restore) is still allowed.
      expect(await StorageService().savePlay(oldPlay, force: true), true);
      final rolledBackPlay = (await StorageService().loadMultiPlayFromHeader(oldPlay.header))!;
      expect(rolledBackPlay.journal.length, 1);
    });

    test("rejects stale savePlay overwriting a final (OpponentResigned) state", () async {
      final header = PlayHeader.multiPlayInvitor(
        PlaySize.Size5x5,
        PlayMode.HyleX,
        PlayOpener.Invitor,
      );
      header.state = PlayState.RemoteOpponentAccepted_ReadyToMove;
      header.opponentId = remoteUser.id;

      final oldPlay = Play.newMultiPlay(header);
      expect(await StorageService().savePlay(oldPlay), true);

      final resignedHeader = (await StorageService().loadMultiPlayHeader(header.playId))!;
      resignedHeader.state = PlayState.WaitForOpponent;
      resignedHeader.state = PlayState.OpponentResigned;
      expect(await StorageService().saveMultiPlayHeader(resignedHeader), true);

      // Old non-final play must not overwrite final state.
      expect(await StorageService().savePlay(oldPlay), false);

      final persistedHeader = (await StorageService().loadMultiPlayHeader(header.playId))!;
      expect(persistedHeader.state, PlayState.OpponentResigned);
    });

    test("MultiPlayerGameEngine.pauseGame skips saving when board is locked", () async {
      final header = PlayHeader.multiPlayInvitor(
        PlaySize.Size5x5,
        PlayMode.HyleX,
        PlayOpener.Invitor,
      );
      header.state = PlayState.RemoteOpponentAccepted_ReadyToMove;
      header.opponentId = remoteUser.id;

      final play = Play.newMultiPlay(header);
      play.waitForOpponent = true;
      final engine = MultiPlayerGameEngine(play, localUser, null, () {});

      expect(engine.isBoardLocked(), true);
      await engine.pauseGame();

      // Nothing should have been written while locked.
      expect(await StorageService().loadMultiPlayHeader(header.playId), isNull);
    });

    test("force save on full-state restore overwrites existing match, clears old snapshot, and blocks stale saves", () async {
      final header = PlayHeader.multiPlayInvitor(
        PlaySize.Size5x5,
        PlayMode.HyleX,
        PlayOpener.Invitor,
      );
      header.state = PlayState.RemoteOpponentAccepted_ReadyToMove;
      header.opponentId = remoteUser.id;
      header.opponentName = remoteUser.name;
      final playId = header.playId;
      final oldPlay = Play.newMultiPlay(header);

      // Existing local match has 2 messages in history + a snapshot
      final invite = InviteMessage.fromHeaderAndUser(header, localUser);
      invite.serializeWithContext(header.commContext, localUser.userSeed);
      final move1 = Move.placed(GameChip(0), Coordinate(0, 0));
      oldPlay.applyStaleMove(move1);
      oldPlay.commitMove();
      oldPlay.nextPlayer();
      header.state = PlayState.WaitForOpponent;
      MoveMessage(playId, header.playSize, 1, move1)
          .serializeWithContext(header.commContext, localUser.userSeed);

      expect(await StorageService().savePlay(oldPlay), true);
      expect(await StorageService().savePlay(oldPlay, asSnapshot: true), true);
      expect(await StorageService().loadMultiPlayFromHeader(header, asSnapshot: true), isNotNull);

      // Restore from a FullStateMessage: preserve history + append FullStateMessage, force save, delete old snapshot
      final restoredHeader = PlayHeader.internal(
        playId,
        PlaySize.Size5x5,
        PlayMode.HyleX,
        PlayState.ReadyToMove,
        1,
        Actor.Invitor,
        PlayOpener.Invitor,
        remoteUser.id,
        remoteUser.name,
      );
      restoredHeader.commContext.messageHistory.addAll(header.commContext.messageHistory);
      restoredHeader.commContext.messageHistory.add(
        ChannelMessage(Channel.In, SerializedMessage("payload", "fullSig1")),
      );
      final restoredPlay = Play.newMultiPlay(restoredHeader);
      restoredPlay.header.forceState(PlayState.ReadyToMove);

      expect(await StorageService().savePlay(restoredPlay, force: true), true);
      await StorageService().deleteMultiPlaySnapshot(playId);

      // Old snapshot is gone
      expect(await StorageService().loadMultiPlayFromHeader(restoredHeader, asSnapshot: true), isNull);

      // Attempting to save the old stale play (e.g., from a disposing HyleXGround) is rejected!
      expect(await StorageService().savePlay(oldPlay), false);

      final persisted = await StorageService().loadMultiPlayHeader(playId);
      expect(persisted?.state, PlayState.ReadyToMove);
      expect(persisted?.commContext.messageHistory.length, 3);
    });
  });

  group("Multiplayer route replacement with open modal bottom sheet", () {
    testWidgets("pushAndRemoveUntil removes modal bottom sheet and old HyleXGround, preserving MultiPlayerMatches",
        (WidgetTester tester) async {
      final navKey = GlobalKey<NavigatorState>();
      var oldDisposed = false;

      await tester.pumpWidget(MaterialApp(
        navigatorKey: navKey,
        home: const Scaffold(body: Text("StartPage")),
      ));

      // Push MultiPlayerMatches with its route name.
      navKey.currentState!.push(MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text("MultiPlayerMatches")),
        settings: const RouteSettings(name: MULTI_PLAYER_MATCHES),
      ));
      await tester.pumpAndSettle();

      // Push old HyleXGround.
      navKey.currentState!.push(MaterialPageRoute(
        builder: (_) => _DisposeTracker(
          label: "OldGround",
          onDispose: () => oldDisposed = true,
        ),
        settings: const RouteSettings(name: PLAY_GROUND),
      ));
      await tester.pumpAndSettle();

      // Open an unclosed modal bottom sheet (like MessageService._share).
      showModalBottomSheet(
        context: navKey.currentContext!,
        builder: (_) => const SizedBox(height: 200, child: Text("ShareBottomSheet")),
      );
      await tester.pumpAndSettle();
      expect(find.text("ShareBottomSheet"), findsOneWidget);

      // Incoming app link triggers pushAndRemoveUntil with the fixed predicate.
      navKey.currentState!.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text("NewGround")),
          settings: const RouteSettings(name: PLAY_GROUND),
        ),
        (r) => r.settings.name == MULTI_PLAYER_MATCHES || r.isFirst,
      );
      await tester.pumpAndSettle();

      expect(find.text("NewGround"), findsOneWidget);
      expect(find.text("ShareBottomSheet"), findsNothing);
      expect(find.text("OldGround"), findsNothing);
      expect(oldDisposed, true);

      // Navigating back once should land directly on MultiPlayerMatches, NOT OldGround.
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text("MultiPlayerMatches"), findsOneWidget);
      expect(find.text("OldGround"), findsNothing);
    });
  });
}

class _DisposeTracker extends StatefulWidget {
  final String label;
  final VoidCallback onDispose;

  const _DisposeTracker({required this.label, required this.onDispose});

  @override
  State<_DisposeTracker> createState() => _DisposeTrackerState();
}

class _DisposeTrackerState extends State<_DisposeTracker> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Text(widget.label));
  }
}
