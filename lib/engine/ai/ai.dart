import 'package:flutter/cupertino.dart';
import 'package:hyle_x/engine/ai/ai_worker_pool.dart';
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

  Future<Move> think(
    Play play,
    Function(Load) aiProgressListener, {
    AiWorkerPool? workerPool,
  });
}

class DefaultChaosAi extends Ai {

  DefaultChaosAi(super.user);

  @override
  Future<Move> think(
    Play play,
    Function(Load) aiProgressListener, {
    AiWorkerPool? workerPool,
  }) async {
    AiPathConfig depth = _getMaxDepthBasedOnWorkload(play);
    if (play.matrix.numberOfPlacedChips() == 0) {
      depth = AiPathConfig(play.currentRole, 1, {});
    }
    else if (play.matrix.numberOfPlacedChips() == 1) {
      depth = AiPathConfig(play.currentRole, 2, {});
    }
    return _getStrategyWithHandicap(play, user)
        .nextMove(play, depth, aiProgressListener, workerPool: workerPool);
  }
}

class DefaultOrderAi extends Ai {

  DefaultOrderAi(super.user);


  @override
  Future<Move> think(
    Play play,
    Function(Load) aiProgressListener, {
    AiWorkerPool? workerPool,
  }) async {
    AiPathConfig path = _getMaxDepthBasedOnWorkload(play);
    if (play.matrix.numberOfPlacedChips() == 1) {
      path = AiPathConfig(play.currentRole, 2, {});
    }
    return _getStrategyWithHandicap(play, user)
        .nextMove(play, path, aiProgressListener, workerPool: workerPool);
  }
}

Strategy _getStrategyWithHandicap(Play play, User user) {
  if (play.isFullAutomaticPlay || user.experienceLevel == ExperienceLevel.Expert) {
    return MinimaxStrategy();
  }


  final gameCount = user.achievements.getOverallGameCount(Scope.All);
  final wonCount = user.achievements.getOverallWonCount(Scope.All);
  final level = user.achievements.getCurrentLevel();
  final isBeginner = user.experienceLevel == ExperienceLevel.Beginner;

  var stupidness = 0.0;
  var decreaseDepthBy = 0;

  if (gameCount == 0) {
    stupidness = isBeginner ? 0.75 : 0.50;
    decreaseDepthBy = 3;
  }
  else if (wonCount == 0) {
    stupidness = isBeginner ? 0.60 : 0.40;
    decreaseDepthBy = 2;
  }
  else if (level == 1) {
    stupidness = isBeginner ? 0.50 : 0.33;
    decreaseDepthBy = 1;
  }
  else if (level < 5) {
    stupidness = isBeginner ? 0.33 : 0.25;
    decreaseDepthBy = 1;
  }
  else if (level < 9) {
    stupidness = 0.10;
  }

  debugPrint("Experience: ${user.experienceLevel}, stupidness: $stupidness");

  if (probabilityOf(stupidness)) {
    debugPrint("Using random strategy");
    return RandomStrategy(skipMoveProbabilty: level <= 1 ? 0.00 : 0.05);
  }
  else {
    debugPrint("Using minimax strategy");
    return MinimaxStrategy(
      decreaseDepthBy: probabilityOf(stupidness) ? decreaseDepthBy : null,
      usePatternStrategy: probabilityOf(1 - stupidness),
    );
  }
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

  void decreaseDepthBy(int decreaseDepthBy) {
    if (decreaseDepthBy < _depth) {
      _depth = _depth - decreaseDepthBy;
    }
    else {
      _depth = 1;
    }
    debugPrint("applyMaxDepth to $_depth (decreased by $decreaseDepthBy)");
  }
}


