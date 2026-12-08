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

  MoveMessage doAndSendMove(MultiPlayerGameEngine engine, Move move) {
    _commitMove(engine.play, move);
    var moveMessage = MoveMessage(engine.play.header.playId, engine.play.header.playSize, engine.play.header.currentRound, move);
    registerMessage(moveMessage, engine);
    return moveMessage;
  }

  check(MultiPlayerGameEngine engine, {Role? currentRole, PlayState? state, int? round, bool? isBoardLocked, bool? isGameOver}) {
    if (currentRole != null) expect(engine.play.currentRole, currentRole);
    if (state != null) expect(engine.play.header.state, state);
    if (round != null) expect(engine.play.currentRound, round);
    if (isBoardLocked != null) expect(engine.isBoardLocked(), isBoardLocked);
    if (isGameOver != null) expect(engine.play.isGameOver(), isGameOver);
  }

  checkNoError(Object? o) {
    expect(o, null);
  }

  // helper methods first - end

  group("Test game engine multi play", () {

    test('local invites remote, invitee rejected', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      // local invites remote

      final localEngine = createLocalInvitorPlay(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitor);
      final localInviteMessage = InviteMessage.fromHeaderAndUser(localEngine.play.header, localUser);
      registerMessage(localInviteMessage, localEngine);

      check(localEngine, state: PlayState.RemoteOpponentInvited);

      // remote rejects

      final remoteEngine = createRemoteInviteePlay(localInviteMessage);
      await PlayStateManager().doAndHandleRejectInvite(remoteEngine.play.header);
      final remoteRejectInviteMessage = RejectInviteMessage(remoteEngine.play.header.playId, remoteEngine.play.header.playSize, remoteEngine.user.id);
      registerMessage(remoteRejectInviteMessage, remoteEngine);

      check(remoteEngine,
          currentRole: Role.Chaos,
          state: PlayState.InvitationRejected,
          round: 1,
          isBoardLocked: true,
          isGameOver: true);
      expect(remoteEngine.play.header.opponentId, localUser.id);
      // remote cannot play further
      expect(() => _commitMove(remoteEngine.play, Move.placed(localEngine.play.currentChip!, Coordinate(0, 0))),
          throwsA(TypeMatcher<Exception>()));

      // local receives rejection

      checkNoError(await PlayStateManager().doAndHandleRejectInvite(localEngine.play.header, remoteRejectInviteMessage));
      check(localEngine,
          currentRole: Role.Chaos,
          state: PlayState.InvitationRejected,
          round: 1,
          isBoardLocked: true,
          isGameOver: true);
      expect(localEngine.play.header.opponentId, remoteUser.id);

      // local cannot play further
      expect(() => _commitMove(localEngine.play, Move.placed(localEngine.play.currentChip!, Coordinate(0, 0))),
          throwsA(TypeMatcher<Exception>()));


    });

    test('local invites remote, invitor starts, remote resigns', () async {

      TestWidgetsFlutterBinding.ensureInitialized();

      // local invites remote

      final localEngine = createLocalInvitorPlay(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitor);
      final localInviteMessage = InviteMessage.fromHeaderAndUser(localEngine.play.header, localUser);
      registerMessage(localInviteMessage, localEngine);

      check(localEngine,
          state: PlayState.RemoteOpponentInvited);

      // remote accepts, local starts

      final remoteEngine = createRemoteInviteePlay(localInviteMessage);
      remoteEngine.startGame();

      checkNoError(await PlayStateManager().doAcceptInvite(remoteEngine.play.header, PlayOpener.Invitor));

      final remoteAcceptMessage = AcceptInviteMessage(
          remoteEngine.play.header.playId,
          remoteEngine.play.header.playSize,
          PlayOpener.Invitor,
          remoteUser.id,
          remoteUser.name,
          null);
      registerMessage(remoteAcceptMessage, remoteEngine);

      check(remoteEngine,
          currentRole: Role.Chaos,
          state: PlayState.InvitationAccepted_WaitForOpponent,
          round: 1,
          isBoardLocked: true,
          isGameOver: false);

      // local receives acceptance and starts

      checkNoError(await PlayStateManager().handleInviteAcceptedByRemote(localEngine.play.header, remoteAcceptMessage));
      localEngine.startGame();

      check(localEngine,
          currentRole: Role.Chaos,
          state: PlayState.RemoteOpponentAccepted_ReadyToMove,
          round: 1,
          isBoardLocked: false,
          isGameOver: false);

      var localMoveMessage = doAndSendMove(localEngine, Move.placed(localEngine.play.currentChip!, Coordinate(0, 0)));
      await localEngine.nextPlayer();

      check(localEngine,
          currentRole: Role.Order,
          state: PlayState.WaitForOpponent,
          round: 1,
          isBoardLocked: true);

      // remote receives first move

      remoteEngine.opponentMoveReceived(localMoveMessage.move);

      check(remoteEngine,
          currentRole: Role.Order,
          state: PlayState.ReadyToMove,
          round: 1,
          isBoardLocked: false);

      // remote shares full state

      final fullStateMessage = FullStateMessage(localEngine.play, localEngine.user);
      final serialisedMessage = fullStateMessage.serialize(singleUser.userSeed);

      print("FullState: ${serialisedMessage.toString()}");

      // remote resigns

      checkNoError(await PlayStateManager().doResign(remoteEngine.play.header, remoteUser));
      final resignMessage = ResignMessage(remoteEngine.play.header.playId, remoteEngine.play.header.playSize, remoteEngine.play.header.currentRound);
      registerMessage(resignMessage, remoteEngine);

      check(remoteEngine,
          currentRole: Role.Order,
          state: PlayState.Resigned,
          round: 1,
          isBoardLocked: true,
          isGameOver: true);

      expect(remoteEngine.play.getWinnerRole(), Role.Chaos);
      expect(remoteEngine.play.getWinnerPlayer(), PlayerType.RemoteUser);

      // local receives resignation

      checkNoError(await PlayStateManager().handleResignedByRemote(localEngine.play.header, localUser));
      registerMessage(resignMessage, localEngine);

      check(localEngine,
          currentRole: Role.Order,
          state: PlayState.OpponentResigned,
          round: 1,
          isBoardLocked: true,
          isGameOver: true);

      expect(localEngine.play.getWinnerRole(), Role.Chaos);
      expect(localEngine.play.getWinnerPlayer(), PlayerType.LocalUser);


    });

    test('local invites remote, invitee starts', () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      // local invites remote

      final localEngine = createLocalInvitorPlay(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitee);
      final localInviteMessage = InviteMessage.fromHeaderAndUser(localEngine.play.header, localUser);
      registerMessage(localInviteMessage, localEngine);

      check(localEngine,
          state: PlayState.RemoteOpponentInvited);

      // remote accepted and start

      final remoteEngine = createRemoteInviteePlay(localInviteMessage);
      remoteEngine.startGame();
      final firstRemoteMove = _commitMove(remoteEngine.play, Move.placed(remoteEngine.play.currentChip!, Coordinate(0, 0)));

      checkNoError(await PlayStateManager().doAcceptInvite(remoteEngine.play.header, PlayOpener.Invitee));

      final remoteAcceptMessage = AcceptInviteMessage(
          remoteEngine.play.header.playId,
          remoteEngine.play.header.playSize,
          PlayOpener.Invitee,
          remoteUser.id,
          remoteUser.name,
          firstRemoteMove);
      registerMessage(remoteAcceptMessage, remoteEngine);

      check(remoteEngine,
          state: PlayState.InvitationAccepted_ReadyToMove);

      // local receives acceptance and first move

      checkNoError(await PlayStateManager().handleInviteAcceptedByRemote(localEngine.play.header, remoteAcceptMessage));
      localEngine.startGame();
      localEngine.opponentMoveReceived(remoteAcceptMessage.initialMove!);

      check(localEngine,
          currentRole: Role.Order,
          state: PlayState.RemoteOpponentAccepted_ReadyToMove,
          round: 1,
          isBoardLocked: false,
          isGameOver: false);
      expect(localEngine.play.header.opponentId, remoteUser.id);

    });

  });

 }


Move _commitMove(Play play, Move move) {
  play.applyStaleMove(move);
  play.commitMove();

  return move;
}



