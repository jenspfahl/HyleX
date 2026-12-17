
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:hyle_x/model/messaging.dart';
import 'package:hyle_x/model/play.dart';
import 'package:hyle_x/service/MessageService.dart';
import 'package:hyle_x/service/PlayStateManager.dart';
import 'package:hyle_x/ui/dialogs.dart';

import '../model/common.dart';
import '../model/move.dart';
import '../model/user.dart';
import '../service/PreferenceService.dart';
import '../service/StorageService.dart';
import 'ai/ai.dart';
import 'ai/strategy.dart';

class PlayerAis {
  Ai? chaosAi;
  Ai? orderAi;


  void init(User user) {
    chaosAi = DefaultChaosAi(user);
    orderAi = DefaultOrderAi(user);
  }

}
abstract class GameEngine extends ChangeNotifier {

  User user;
  Play play;
  PlayerAis playerAis = PlayerAis();
  BuildContext Function()? contextProvider;
  Function() handleGameOver;

  GameEngine(this.play, this.user, this.contextProvider, this.handleGameOver);

  double? get progressRatio;

  void startGame();
  
  Future<void> stopGame() async {
    _cleanUp();
    play.reset();
    await savePlayState();
  }

  Future<void> nextPlayer() async {
    if (play.isGameOver()) {
      debugPrint("Game over detected, no next round");
      await _finish();
      return;
    }

    // check if player did a move
    final lastMove = play.journal.lastOrNull;
    if (lastMove == null || !lastMove.isFrom(play.currentRole)) {
      throw Exception("Cannot switch to next player, current player didn't apply a move.");
    }

    _doNextPlayerMove();

    await savePlayState();
    _afterNextPlayerSaved();
  }
  
  Future<void> pauseGame() async {
    await savePlayState();
    _cleanUp();
  }

  bool isBoardLocked() => play.waitForOpponent
      || play.header.state == PlayState.FirstGameFinished_ReadyToSwap
      || play.isGameOver();

  undoLastMove() async {
    final lastMove = play.undoLastMove();
    if (lastMove == null) {
      startGame();
    }
    await savePlayState();
  }

  Future<bool> savePlayState() async {
    final saved = await StorageService().savePlay(play);
    notifyListeners();
    return saved;
  }

  
  Future<Role> _finish() async {
    final winner = play.finishGame();
    if (!play.isFullAutomaticPlay && !play.isBothSidesSinglePlay) {
      if (winner == Role.Order) {
        if (play.orderPlayer == PlayerType.LocalUser) {
          play.header.state = PlayState.Won;
          user.achievements.incWonGame(Role.Order, play.dimension, play.multiPlay);
          user.achievements.registerPointsForScores(Role.Order, play.dimension, play.stats.getPoints(winner), play.multiPlay);
        }
        else if (play.chaosPlayer == PlayerType.LocalUser) {
          play.header.state = PlayState.Lost;
          user.achievements.incLostGame(Role.Chaos, play.dimension, play.multiPlay);
        }
      }
      else if (winner == Role.Chaos) {
        if (play.chaosPlayer == PlayerType.LocalUser) {
          play.header.state = PlayState.Won;
          user.achievements.incWonGame(Role.Chaos, play.dimension, play.multiPlay);
          user.achievements.registerPointsForScores(Role.Chaos, play.dimension, play.stats.getPoints(winner), play.multiPlay);
        }
        else if (play.orderPlayer == PlayerType.LocalUser) {
          play.header.state = PlayState.Lost;
          user.achievements.incLostGame(Role.Order, play.dimension, play.multiPlay);
        }
      }
      StorageService().saveUser(user);
    }
    else if (play.multiPlay) {
      if ((winner == Role.Chaos && play.chaosPlayer == PlayerType.LocalUser)
      || (winner == Role.Order && play.orderPlayer == PlayerType.LocalUser)) {
        play.header.state = PlayState.Won;
      }
      else {
        play.header.state = PlayState.Lost;
      }
    }
    else {
      play.header.state = PlayState.Closed;
    }

    await savePlayState();

    handleGameOver();
    _handleGameOver();

    return winner;
  }

  void _doNextPlayerMove();

  void _afterNextPlayerSaved() {}

  /**
   * Called when the opponent move is ready to be applied to the current game and play state.
   */
  Future<void> opponentMoveReceived(Move opponentMove) async {
    debugPrint("opponent move received");
    if (play.automaticPlayPaused) {
      debugPrint("ignoring opponent move");
      return;
    }

    final lastMove = play.journal.lastOrNull;
    if (lastMove == opponentMove) {
      print("opponent move $opponentMove already applied");
      if (!play.isFullAutomaticPlay) {
        showAlertDialog("Opponent's move already applied!");
      }
      return;
    }
    final result = play.validateMove(opponentMove);
    if (result != null) {
      print("opponent move $opponentMove is invalid: $result");
      if (!play.isFullAutomaticPlay) {
        showAlertDialog("Cannot apply opponent's move. Reason: $result");
      }
      return;
    }

    play.applyStaleMove(opponentMove, animate: true);
    play.opponentCursor.adaptFromMove(opponentMove);
    play.opponentCursor.markTraceForDoneMove();
    play.commitMove();

    await nextPlayer();

  }
  
  
  /**
   * What to do with the stored play once the game is over.
   */
  void _handleGameOver();
  
  void _cleanUp();

  resignGame();

}

class SinglePlayerGameEngine extends GameEngine {

  Load? aiLoad;
  SendPort? _aiControlPort;

  SinglePlayerGameEngine(
      Play play,
      User user,
      BuildContext Function()? contextProvider,
      Function() handleGameOver
      ) : super(play, user, contextProvider, handleGameOver);

  void startGame() {
    playerAis.init(user);
    play.automaticPlayPaused = false;
    _thinkOrWait();
  }

  void _doNextPlayerMove() {
    play.nextPlayer();
    _thinkOrWait();
  }

  void _thinkOrWait() {
    if (play.isGameOver() || play.automaticPlayPaused) {
      return;
    }
    if (play.currentPlayer == PlayerType.LocalAi) {
      play.waitForOpponent = true;
      _think();
    }
    else {
      play.waitForOpponent = false;
      savePlayState();
    }
  }
  
  _cleanUp() {
    _killAiAgents();
    aiLoad = null;
  }

  @override
  void _handleGameOver() {
    StorageService().deleteSinglePlay(play.header);
  }

  @override
  double? get progressRatio => aiLoad?.ratio;

  void _think() {
    aiLoad = null;
    savePlayState().then((_) {
      var autoplayDelayInMilliSec = PreferenceService().animateMoves ? 2500 : 700; // must be greater than animation duration
      var nonAutoplayDelayInMilliSec = PreferenceService().animateMoves ? 600 : 100; // must be greater than animation duration
      Future.delayed(Duration(milliseconds: play.isFullAutomaticPlay ? autoplayDelayInMilliSec : nonAutoplayDelayInMilliSec), () {

        _startThinking((Load load)
        {
          aiLoad = load;
          notifyListeners();
        },
            opponentMoveReceived,
                (SendPort aiIsolateControlPort) => _aiControlPort = aiIsolateControlPort);
      });
    });

  }

  _startThinking(
      Function(Load) aiProgressListener,
      Function(Move) nextMoveHandler,
      Function(SendPort) aiControlHandlerReceived) async {

    final resultPort = ReceivePort();
    resultPort.listen((message) {

      if (message is Move) {
        nextMoveHandler(message);

        // close this stream
        resultPort.close();
      }
      else if (message is Load) {
        aiProgressListener(message);
      }
      else if (message is SendPort) {
        aiControlHandlerReceived(message);
      }
    });
    debugPrint("Spawn main");
    final sendPort = resultPort.sendPort;
    Isolate.spawn(_startIsolatedThinking, [sendPort, play, playerAis]);
    debugPrint("End spawn main");
  }



  static void _startIsolatedThinking(List<dynamic> args) {
    SendPort sendPort = args[0];
    Play play = args[1];
    PlayerAis playerAis = args[2];

    final controlPort = ReceivePort();
    sendPort.send(controlPort.sendPort);

    controlPort.listen((message) {
      if (message == 'KILL') {
        debugPrint("Killing AI...");
        Isolate.current.kill(priority:  Isolate.immediate);
      }
    });

    final start = DateTime.now().millisecondsSinceEpoch;
    if (play.currentRole == Role.Chaos) {
      playerAis.chaosAi!.think(play, (load) => sendPort.send(load)).then((move) {
        sendPort.send(move);
        final time = DateTime.now().millisecondsSinceEpoch - start;
        debugPrint("Time to predict next Chaos move: $time ms");
      });
    }
    else { // _currentRole == Role.Order
      playerAis.orderAi!.think(play, (load) => sendPort.send(load)).then((move) {
        sendPort.send(move);
        final time = DateTime.now().millisecondsSinceEpoch - start;
        debugPrint("Time to predict next Order move: $time ms");
      });
    }
  }

  void _killAiAgents() {
    _aiControlPort?.send('KILL');
  }

  @override
  resignGame() {
    //not implemented for single player
  }

}


class MultiPlayerGameEngine extends GameEngine {

  bool _shouldShareAfterSave = false;
  bool _shouldTakeSnapshotAfterSave = false;

  MultiPlayerGameEngine(
      Play play,
      User user,
      BuildContext Function()? contextProvider,
      Function() handleGameOver)
      : super(play, user, contextProvider, handleGameOver);

  void startGame() {
  }

  @override
  Future<void> pauseGame() async {
    if (!isBoardLocked()) {
      await savePlayState();
    }
    _cleanUp();
  }

  void _doNextPlayerMove() {
    _shouldShareAfterSave = false;
    _shouldTakeSnapshotAfterSave = false;

    if (play.isFirstGameOverForClassicMode()) {
      if (play.header.getLocalRoleForMultiPlay() == Role.Order) {
        _readyForRoleSwapForClassicMode();
      }
      else {
        _waitForRoleSwapForClassicMode();
        _shouldShareAfterSave = true;
      }
    }
    else {
      play.nextPlayer();
      if (play.currentPlayer == PlayerType.RemoteUser && !play.waitForOpponent) {
        play.waitForOpponent = true;
        _shouldShareAfterSave = true;
        _shouldTakeSnapshotAfterSave = true;
      }
      else {
        play.waitForOpponent = false;
      }
    }

  }

  @override
  void _afterNextPlayerSaved() {
    if (_shouldShareAfterSave) {
      _shouldShareAfterSave = false;
      shareGameMove(false);
    }
    if (_shouldTakeSnapshotAfterSave) {
      _shouldTakeSnapshotAfterSave = false;
      Future.delayed(Duration(milliseconds: 800), () => _takeSnapshot(play)); // wait to get the commcontext saved after message sharing
    }
  }

  void _readyForRoleSwapForClassicMode() {
    play.header.state = PlayState.FirstGameFinished_ReadyToSwap;
    play.switchRole(); // to indicate that the other (remote Order) has to react
    play.currentChip = null;
    debugPrint("ready: Switch to ${play.header.state} and role ${play.currentRole}");
  }

  void _waitForRoleSwapForClassicMode() {
    play.header.state = PlayState.FirstGameFinished_WaitForOpponent;
    play.switchRole(); // to indicate that the other (remote Order) has to react
    play.currentChip = null;
    debugPrint("wait: Switch to ${play.header.state}");
  }

  void shareGameMove(bool showAllOptions) {

    if (play.header.isStateShareable()) {
      MessageService().sendCurrentPlayState(play.header, user, contextProvider, showAllOptions);
    }
  }

  @override
  void _handleGameOver() {
    // TODO keep instead of remove PreferenceService().remove(savePlayKey);
  }

  @override
  void _cleanUp() {
  }

  @override
  double? get progressRatio => null;

  @override
  Future<void> opponentMoveReceived(Move move) async {
    if (play.currentPlayer == PlayerType.RemoteUser) {

      if (play.isFirstGameOverForClassicMode()
        && play.header.state == PlayState.FirstGameFinished_WaitForOpponent) {

        play.swapGameForClassicMode();
        play.nextPlayer();
      }
      await super.opponentMoveReceived(move);
    }
  }

  @override
  resignGame() async {
    await PlayStateManager().doResign(play.header, user);
    await MessageService().sendResignation(play.header, user, contextProvider);
  }

  void _takeSnapshot(Play play) {
    debugPrint("Take snapshot for " + play.getReadablePlayId());
    StorageService().savePlay(play, asSnapshot: true);
  }

}