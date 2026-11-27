import 'package:flutter/cupertino.dart';
import 'package:hyle_x/engine/ai/strategy.dart';
import 'package:hyle_x/model/achievements.dart';
import 'package:hyle_x/utils/fortune.dart';

import '../../model/common.dart';
import '../../model/move.dart';
import '../../model/play.dart';
import '../../model/user.dart';


abstract class Ai {
  late User user;

  Ai(this.user);

  Future<Move> think(Play play, Function(Load) aiProgressListener);
}

class DefaultChaosAi extends Ai {

  DefaultChaosAi(super.user);

  @override
  Future<Move> think(Play play, Function(Load) aiProgressListener) async {
    AiPathConfig depth = _getMaxDepthBasedOnWorkload(play);
    if (play.matrix.numberOfPlacedChips() == 0) {
      depth = AiPathConfig(play.currentRole, 1, {});
    }
    else if (play.matrix.numberOfPlacedChips() == 1) {
      depth = AiPathConfig(play.currentRole, 2, {});
    }
    return _getStrategyWithHandicap(play, user).nextMove(play, depth, aiProgressListener);
  }
}

class DefaultOrderAi extends Ai {

  DefaultOrderAi(super.user);


  @override
  Future<Move> think(Play play, Function(Load) aiProgressListener) async {
    AiPathConfig path = _getMaxDepthBasedOnWorkload(play);
    if (play.matrix.numberOfPlacedChips() == 1) {
      path = AiPathConfig(play.currentRole, 2, {});
    }
    return _getStrategyWithHandicap(play, user).nextMove(play, path, aiProgressListener);
  }
}

Strategy _getStrategyWithHandicap(Play play, User user) {
  if (play.isFullAutomaticPlay) {
    return MinimaxStrategy();
  }

  final gameCount = user.achievements.getOverallGameCount(Scope.All);
  final wonCount = user.achievements.getOverallWonCount(Scope.All);
  final level = user.achievements.getCurrentLevel();
  var stupidness = 0.0;

  if (gameCount == 0) {
    stupidness = 0.75;
  }
  else if (wonCount == 0) {
    stupidness = 0.60;
  }
  else if (level == 1) {
    stupidness = 0.50;
  }
  else if (level < 5) {
    stupidness = 0.33;
  }
  else if (level < 9) {
    stupidness = 0.10;
  }
  if (probabilityOf(stupidness)) {
    debugPrint("Using random strategy");
    return RandomStrategy();
  }
  debugPrint("Using minimax strategy");
  return MinimaxStrategy();
}

AiPathConfig _getMaxDepthBasedOnWorkload(Play play) {
  // 3 is the max to get reasonable predictions in time
  // Order--Chaos--Order-Chaos doesn't need a fourth Chaos as Chaos cannot remove gained points,
  // so we go with Order(3)--Chaos(2)--Order(1).
  if (play.currentRole == Role.Order) {
    if (play.dimension >= 9) {
      return AiPathConfig(Role.Order, 3, {1: Role.Order});
    }
    else {
      return AiPathConfig(Role.Order, 3, {});
    }
  }
  else { // current role
    if (play.dimension >= 9) {
      // Chaos(3)--Order(2)--Chaos(1) if larger dimension
      return AiPathConfig(Role.Chaos, 3, {2: Role.Order});
    }
    else {
      // Chaos(4)--Order(3)--Chaos(2)--Order(1)
      return AiPathConfig(Role.Chaos, 4, {3: Role.Order, 1: Role.Order});
    }
  }
}

class AiPathConfig {
  late Role startRole;
  late int _depth;
  late Map<int, Role> specialTransitions;

  AiPathConfig(this.startRole, this._depth, this.specialTransitions);

  int get depth => _depth;
}


