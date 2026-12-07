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
import 'package:hyle_x/service/PlayStateManager.dart';
import 'package:hyle_x/service/StorageService.dart';

Future<void> main() async {
  StorageService.enableMocking = true;
  MessageService.enableMocking = true;

  final singleUser = User();
  await singleUser.awaitKeys();

  group("Test game engine single play", () {

    test('without AI', () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      final header = PlayHeader.singlePlay(PlaySize.Size5x5, SinglePlayType.HumanIsOrderAndChaos);
      final play = Play.newSinglePlay(
          header, PlayerType.LocalUser, PlayerType.LocalUser);

      final engine = SinglePlayerGameEngine(play, singleUser, null, () {});

      engine.startGame();

      expect(play.currentRole, Role.Chaos);
      expect(play.currentRound, 1);
      expect(play.header.state, PlayState.ReadyToMove);
      expect(engine.isBoardLocked(), false);

      _commitMove(play, Move.placed(play.currentChip!, Coordinate(0, 0)));

      await engine.nextPlayer();

      expect(play.currentRole, Role.Order);
      expect(play.currentRound, 1);
      expect(play.header.state, PlayState.ReadyToMove);
      expect(engine.isBoardLocked(), false);

      _commitMove(play, Move.moved(GameChip(1), Coordinate(0, 0), Coordinate(0, 3)));


      await engine.nextPlayer();

      expect(play.currentRole, Role.Chaos);
      expect(play.currentRound, 2);
      expect(engine.isBoardLocked(), false);
    });

    test('with Order AI', () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      final header = PlayHeader.singlePlay(PlaySize.Size5x5, SinglePlayType.HumanIsChaos);
      final play = Play.newSinglePlay(
          header, PlayerType.LocalUser, PlayerType.LocalAi);

      final engine = SinglePlayerGameEngine(play, singleUser, null, () {});

      engine.startGame();

      expect(play.currentRole, Role.Chaos);
      expect(play.currentRound, 1);
      expect(play.header.state, PlayState.ReadyToMove);
      expect(engine.isBoardLocked(), false);

      _commitMove(play, Move.placed(play.currentChip!, Coordinate(0, 0)));

      await engine.nextPlayer();

      expect(play.currentRole, Role.Order);
      expect(play.currentRound, 1);
      expect(play.header.state, PlayState.WaitForOpponent);
      expect(engine.isBoardLocked(), true);
    });
  });


  final localUser = User();
  localUser.name = "local";
  final remoteUser = User();
  remoteUser.name = "remote";
  await localUser.awaitKeys();
  await remoteUser.awaitKeys();


  // helper methods first - start

  MultiPlayerGameEngine createLocalInvitorPlay(PlaySize playSize, PlayMode playMode, PlayOpener playOpener) {
    final localPlay = Play.newMultiPlay(PlayHeader.multiPlayInvitor(
        playSize, playMode, playOpener));
    return MultiPlayerGameEngine(localPlay, localUser, null, () {});
  }

  MultiPlayerGameEngine createLocalInviteePlay(InviteMessage remoteInviteMessage) {
    final localHeader = PlayHeader.multiPlayInvitee(
        remoteInviteMessage, null, PlayState.InvitationPending);

    final localPlay = Play.newMultiPlay(localHeader);
    return MultiPlayerGameEngine(localPlay, localUser, null, () {});
  }

  MultiPlayerGameEngine createRemoteInvitorPlay(PlaySize playSize, PlayMode playMode, PlayOpener playOpener) {
    final remoteHeader = PlayHeader.multiPlayInvitor(
        playSize, playMode, playOpener);
    final remotePlay = Play.newMultiPlay(remoteHeader);
    return MultiPlayerGameEngine(remotePlay, remoteUser, null, () {});
  }

  MultiPlayerGameEngine createRemoteInviteePlay(InviteMessage inviteMessage) {
    final remoteHeader = PlayHeader.multiPlayInvitee(inviteMessage, null, PlayState.InvitationPending);
    final remotePlay = Play.newMultiPlay(remoteHeader);
    return MultiPlayerGameEngine(remotePlay, remoteUser, null, () {});
  }

  SerializedMessage registerMessage(Message message, GameEngine gameEngine) {
    final serializedMessage = message.serialize(gameEngine.user.userSeed);
    gameEngine.play.header.commContext.registerSentMessage(serializedMessage);
    print("Send ${message} ${serializedMessage.toString()} from ${gameEngine.user.name}");
    return serializedMessage;
  }

  // helper methods first - end

  group("Test game engine multi play, invitor perspective", () {

    test('local invites remote, invitee rejected', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      // local

      final localEngine = createLocalInvitorPlay(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitor);
      final localInviteMessage = InviteMessage.fromHeaderAndUser(localEngine.play.header, localUser);
      registerMessage(localInviteMessage, localEngine);
      expect(localEngine.play.header.state, PlayState.RemoteOpponentInvited);

      // remote

      final remoteEngine = createRemoteInviteePlay(localInviteMessage);
      await PlayStateManager().doAndHandleRejectInvite(remoteEngine.play.header);
      final remoteRejectInviteMessage = RejectInviteMessage(remoteEngine.play.header.playId, remoteEngine.play.header.playSize, remoteEngine.user.id);
      registerMessage(remoteRejectInviteMessage, remoteEngine);

      // local

      expect(await PlayStateManager().doAndHandleRejectInvite(localEngine.play.header, remoteRejectInviteMessage), null);

      expect(localEngine.play.header.opponentId, remoteUser.id);
      expect(localEngine.play.currentRole, Role.Chaos);
      expect(localEngine.play.header.state, PlayState.InvitationRejected);
      expect(localEngine.play.currentRound, 1);
      expect(localEngine.isBoardLocked(), true);
      expect(localEngine.play.isGameOver(), true);

      // remote

      expect(remoteEngine.play.header.opponentId, localUser.id);
      //expect(remoteEngine.play.currentRole, Role.Order);
      expect(remoteEngine.play.header.state, PlayState.InvitationRejected);
      //expect(remoteEngine.play.currentRound, 1);
      expect(remoteEngine.isBoardLocked(), true);
      expect(remoteEngine.play.isGameOver(), true);

      expect(() => _commitMove(localEngine.play, Move.placed(localEngine.play.currentChip!, Coordinate(0, 0))),
          throwsA(TypeMatcher<Exception>()));

    });

    test('local invites remote, invitor starts', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      // local

      final localEngine = createLocalInvitorPlay(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitor);
      final localInviteMessage = InviteMessage.fromHeaderAndUser(localEngine.play.header, localUser);
      registerMessage(localInviteMessage, localEngine);
      expect(localEngine.play.header.state, PlayState.RemoteOpponentInvited);

      // remote

      final remoteEngine = createRemoteInviteePlay(localInviteMessage);
      remoteEngine.startGame();
      expect(await PlayStateManager().doAcceptInvite(remoteEngine.play.header, PlayOpener.Invitor), null);

      final remoteAcceptMessage = AcceptInviteMessage(
          remoteEngine.play.header.playId,
          remoteEngine.play.header.playSize,
          PlayOpener.Invitor,
          remoteUser.id,
          remoteUser.name,
          null);
      registerMessage(remoteAcceptMessage, remoteEngine);
      expect(remoteEngine.play.header.state, PlayState.InvitationAccepted_WaitForOpponent);

      // local

      expect(await PlayStateManager().handleInviteAcceptedByRemote(localEngine.play.header, remoteAcceptMessage), null);
      localEngine.startGame();

      expect(localEngine.play.currentRole, Role.Chaos);
      expect(localEngine.play.header.state, PlayState.RemoteOpponentAccepted_ReadyToMove);
      expect(localEngine.play.currentRound, 1);
      expect(localEngine.isBoardLocked(), false);
      expect(localEngine.play.isGameOver(), false);

      _commitMove(localEngine.play, Move.placed(localEngine.play.currentChip!, Coordinate(0, 0)));

      await localEngine.nextPlayer();

      expect(localEngine.play.currentRole, Role.Order);
      expect(localEngine.play.header.state, PlayState.WaitForOpponent);
      expect(localEngine.play.currentRound, 1);
      expect(localEngine.isBoardLocked(), true);

    });

    test('local invites remote, invitee starts', () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      // local

      final localEngine = createLocalInvitorPlay(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitee);
      final localInviteMessage = InviteMessage.fromHeaderAndUser(localEngine.play.header, localUser);
      registerMessage(localInviteMessage, localEngine);
      expect(localEngine.play.header.state, PlayState.RemoteOpponentInvited);

      // remote

      final remoteEngine = createRemoteInviteePlay(localInviteMessage);
      remoteEngine.startGame();
      final firstRemoteMove = _commitMove(remoteEngine.play, Move.placed(remoteEngine.play.currentChip!, Coordinate(0, 0)));

      expect(await PlayStateManager().doAcceptInvite(remoteEngine.play.header, PlayOpener.Invitee), null);

      final remoteAcceptMessage = AcceptInviteMessage(
          remoteEngine.play.header.playId,
          remoteEngine.play.header.playSize,
          PlayOpener.Invitee,
          remoteUser.id,
          remoteUser.name,
          firstRemoteMove);
      registerMessage(remoteAcceptMessage, remoteEngine);
      expect(remoteEngine.play.header.state, PlayState.InvitationAccepted_ReadyToMove);

      // local

      expect(await PlayStateManager().handleInviteAcceptedByRemote(localEngine.play.header, remoteAcceptMessage), null);
      localEngine.startGame();

      expect(localEngine.play.currentRole, Role.Chaos);
      expect(localEngine.play.header.state, PlayState.RemoteOpponentAccepted_ReadyToMove);
      expect(localEngine.play.currentRound, 1);
      expect(localEngine.isBoardLocked(), false);
      expect(localEngine.play.isGameOver(), false);

      localEngine.opponentMoveReceived(remoteAcceptMessage.initialMove!);

      expect(localEngine.play.currentRole, Role.Order);
      expect(localEngine.play.header.state, PlayState.RemoteOpponentAccepted_ReadyToMove);
      expect(localEngine.play.currentRound, 1);
      expect(localEngine.isBoardLocked(), false);

    });

    test('invitor resigns', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      final loalPlay = Play.newMultiPlay(PlayHeader.multiPlayInvitor(
          PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitee));

      expect(loalPlay.header.state, PlayState.RemoteOpponentInvited);

      final remoteAcceptMessage = AcceptInviteMessage(
          loalPlay.header.playId,
          loalPlay.header.playSize,
          PlayOpener.Invitee,
          remoteUser.id,
          remoteUser.name,
          Move.placed(GameChip(0), Coordinate(0, 0)));

      expect(await PlayStateManager().handleInviteAcceptedByRemote(loalPlay.header, remoteAcceptMessage), null);

      final engine = MultiPlayerGameEngine(loalPlay, localUser, null, () {});

      await engine.opponentMoveReceived(remoteAcceptMessage.initialMove!);

      expect(loalPlay.currentRole, Role.Order);
      expect(loalPlay.currentRound, 1);
      expect(loalPlay.header.state, PlayState.RemoteOpponentAccepted_ReadyToMove);
      expect(engine.isBoardLocked(), false);
      expect(loalPlay.isGameOver(), false);

      expect(await PlayStateManager().doResign(loalPlay.header, localUser), null);

      expect(loalPlay.header.state, PlayState.Resigned);

      expect(loalPlay.isGameOver(), true);
      expect(loalPlay.getWinnerRole(), Role.Chaos);
      expect(loalPlay.getWinnerPlayer(), PlayerType.RemoteUser);
      expect(engine.isBoardLocked(), true);

    });

    test('invitee resigns', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      final localPlay = Play.newMultiPlay(PlayHeader.multiPlayInvitor(
          PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitee));

      expect(localPlay.header.state, PlayState.RemoteOpponentInvited);

      final remoteAcceptMessage = AcceptInviteMessage(
          localPlay.header.playId,
          localPlay.header.playSize,
          PlayOpener.Invitee,
          remoteUser.id,
          remoteUser.name,
          Move.placed(GameChip(0), Coordinate(0, 0)));

      expect(await PlayStateManager().handleInviteAcceptedByRemote(localPlay.header, remoteAcceptMessage), null);

      final engine = MultiPlayerGameEngine(localPlay, localUser, null, () {});

      await engine.opponentMoveReceived(remoteAcceptMessage.initialMove!);

      expect(localPlay.currentRole, Role.Order);
      expect(localPlay.currentRound, 1);
      expect(localPlay.header.state, PlayState.RemoteOpponentAccepted_ReadyToMove);
      expect(engine.isBoardLocked(), false);
      expect(localPlay.isGameOver(), false);

      _commitMove(localPlay, Move.skipped());

      await engine.nextPlayer();

      expect(localPlay.currentRole, Role.Chaos);
      expect(localPlay.currentRound, 2);
      expect(localPlay.header.state, PlayState.WaitForOpponent);
      expect(engine.isBoardLocked(), true);
      expect(localPlay.isGameOver(), false);

      expect(await PlayStateManager().handleResignedByRemote(localPlay.header, remoteUser), null);

      expect(localPlay.header.state, PlayState.OpponentResigned);

      expect(localPlay.currentRole, Role.Chaos);
      expect(localPlay.currentRound, 2);
      expect(engine.isBoardLocked(), true);
      expect(localPlay.isGameOver(), true);
      expect(localPlay.getWinnerRole(), Role.Order);
      expect(localPlay.getWinnerPlayer(), PlayerType.LocalUser);

    });


  });

  final remotePlayId = "remote_id";

  group("Test game engine multi play, invitee perspective", () {

    test('invitor starts', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      final playOpener = PlayOpener.Invitor;

      final remoteInviteMessage = InviteMessage(
          remotePlayId,
          PlaySize.Size5x5,
          PlayMode.HyleX,
          playOpener,
          remoteUser.id,
          remoteUser.name);

      final localHeader = PlayHeader.multiPlayInvitee(
          remoteInviteMessage, null, PlayState.InvitationPending);

      expect(await PlayStateManager().doAcceptInvite(localHeader, playOpener), null);
      expect(localHeader.state, PlayState.InvitationAccepted_WaitForOpponent);

      final localPlay = Play.newMultiPlay(localHeader);
      final engine = MultiPlayerGameEngine(localPlay, localUser, null, () {});

      engine.startGame();
      expect(localPlay.currentRole, Role.Chaos);
      expect(localPlay.currentRound, 1);
      expect(localPlay.isGameOver(), false);
      expect(engine.isBoardLocked(), true);
    });

    test('invitee starts', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      final playOpener = PlayOpener.Invitee;

      final remoteInviteMessage = InviteMessage(
          remotePlayId,
          PlaySize.Size5x5,
          PlayMode.HyleX,
          playOpener,
          remoteUser.id,
          remoteUser.name);

      final localHeader = PlayHeader.multiPlayInvitee(
          remoteInviteMessage, null, PlayState.InvitationPending);

      expect(await PlayStateManager().doAcceptInvite(localHeader, playOpener), null);
      expect(localHeader.state, PlayState.InvitationAccepted_ReadyToMove);

      final localPlay = Play.newMultiPlay(localHeader);
      final engine = MultiPlayerGameEngine(localPlay, localUser, null, () {});

      engine.startGame();
      expect(localPlay.currentRole, Role.Chaos);
      expect(localPlay.currentRound, 1);
      expect(localPlay.isGameOver(), false);
      expect(engine.isBoardLocked(), false);

      _commitMove(localPlay, Move.placed(localPlay.currentChip!, Coordinate(0, 0)));

      await engine.nextPlayer();

      expect(localHeader.state, PlayState.InvitationAccepted_WaitForOpponent);
      expect(localPlay.currentRole, Role.Order);
      expect(localPlay.currentRound, 1);
      expect(localPlay.isGameOver(), false);
      expect(engine.isBoardLocked(), true);

    });

    test('invitee resigns', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      final playOpener = PlayOpener.Invitee;

      final remoteInviteMessage = InviteMessage(
          remotePlayId,
          PlaySize.Size5x5,
          PlayMode.HyleX,
          playOpener,
          remoteUser.id,
          remoteUser.name);

      final localHeader = PlayHeader.multiPlayInvitee(
          remoteInviteMessage, null, PlayState.InvitationPending);

      expect(await PlayStateManager().doAcceptInvite(localHeader, playOpener), null);
      expect(localHeader.state, PlayState.InvitationAccepted_ReadyToMove);

      final localPlay = Play.newMultiPlay(localHeader);
      final engine = MultiPlayerGameEngine(localPlay, localUser, null, () {});

      engine.startGame();
      expect(localPlay.currentRole, Role.Chaos);
      expect(localPlay.currentRound, 1);
      expect(localPlay.isGameOver(), false);
      expect(engine.isBoardLocked(), false);

      expect(await PlayStateManager().doResign(localHeader, localUser), null);

      expect(localPlay.header.state, PlayState.Resigned);
      expect(localPlay.isGameOver(), true);
      expect(localPlay.getWinnerRole(), Role.Order);
      expect(localPlay.getWinnerPlayer(), PlayerType.RemoteUser);
      expect(engine.isBoardLocked(), true);

    });

    test('invitor resigns', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      final playOpener = PlayOpener.Invitor;

      final remoteInviteMessage = InviteMessage(
          remotePlayId,
          PlaySize.Size5x5,
          PlayMode.HyleX,
          playOpener,
          remoteUser.id,
          remoteUser.name);

      final localHeader = PlayHeader.multiPlayInvitee(
          remoteInviteMessage, null, PlayState.InvitationPending);

      expect(await PlayStateManager().doAcceptInvite(localHeader, playOpener), null);
      expect(localHeader.state, PlayState.InvitationAccepted_WaitForOpponent);

      final localPlay = Play.newMultiPlay(localHeader);
      final engine = MultiPlayerGameEngine(localPlay, localUser, null, () {});

      engine.startGame();
      expect(localPlay.currentRole, Role.Chaos);
      expect(localPlay.currentRound, 1);
      expect(localPlay.isGameOver(), false);
      expect(engine.isBoardLocked(), true);

      expect(await PlayStateManager().handleResignedByRemote(localHeader, localUser), null);

      expect(localPlay.header.state, PlayState.OpponentResigned);

      expect(localPlay.isGameOver(), true);
      expect(localPlay.getWinnerRole(), Role.Order);
      expect(localPlay.getWinnerPlayer(), PlayerType.LocalUser);
      expect(engine.isBoardLocked(), true);
    });
    

  });

  group("Others", () {

    test('full state message, remote invites local', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      final remoteEngine = createRemoteInvitorPlay(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitee);
      remoteEngine.startGame();
      final remoteInviteMessage = InviteMessage.fromHeaderAndUser(remoteEngine.play.header, remoteUser);
      registerMessage(remoteInviteMessage, remoteEngine);

      final localEngine = createLocalInviteePlay(remoteInviteMessage);
      localEngine.startGame();

      var currentChip = localEngine.play.currentChip!;
      var move = Move.placed(currentChip, Coordinate(0, 0));
      _commitMove(localEngine.play, move);

      var moveMessage = MoveMessage(localEngine.play.header.playId, localEngine.play.header.playSize, localEngine.play.header.currentRound, move);
      registerMessage(moveMessage, localEngine);
      await localEngine.nextPlayer();

      final fullStateMessage = FullStateMessage(localEngine.play, localEngine.user);
      final serialisedMessage = fullStateMessage.serialize(singleUser.userSeed);

      print("FullState: ${serialisedMessage.toString()}");

    });

  });

}

Move _commitMove(Play play, Move move) {
  play.applyStaleMove(move);
  play.commitMove();

  return move;
}



