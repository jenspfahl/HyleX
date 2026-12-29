
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:hyle_x/model/chip.dart';

import '../../model/common.dart';
import '../../model/coordinate.dart';
import '../../utils/fortune.dart';
import '../../model/matrix.dart';
import '../../model/move.dart';
import '../../model/play.dart';
import '../../model/spot.dart';
import 'ai.dart';
import 'ai_worker_pool.dart';

const POSSIBLE_PALINDROME_REWARD_1 = 2.5;
const POSSIBLE_PALINDROME_REWARD_2 = 1.75;
const POSSIBLE_PALINDROME_REWARD_AT_EDGE = 0.75;

abstract class Strategy {

  Future<Move> nextMove(
    Play play,
    AiPathConfig path,
    Function(Load)? loadChangeListener, {
    AiWorkerPool? workerPool,
  });
}

class RandomStrategy extends Strategy {

  late double skipMoveProbabilty;

  RandomStrategy({required this.skipMoveProbabilty});

  @override
  Future<Move> nextMove(
    Play play,
    AiPathConfig path,
    Function(Load)? loadChangeListener, {
    AiWorkerPool? workerPool,
  }) async {
    final currentRole = play.currentRole;

    if (currentRole == Role.Chaos) {
      final freeSpots = play.matrix.streamFreeSpots();
      if (freeSpots.isEmpty || play.currentChip == null) {
        return Move.skipped();
      }
      final where = freeSpots.first.where; // freeSports is already shuffled
      debugPrint("AI: random move for ${currentRole.name} is place ${play.currentChip} on $where");
      return Move.placed(play.currentChip!, where);
    }
    else { // Order

      if (probabilityOf(skipMoveProbabilty)) {
        debugPrint("AI: ${currentRole.name} randomly skipped");
        return Move.skipped();
      }
      final occupiedSpotsWithFreeNeighbor = play.matrix.streamOccupiedSpots().where((spot) => spot.hasFreeNeighbor());
      if (occupiedSpotsWithFreeNeighbor.isEmpty) {
        debugPrint("AI: ${currentRole.name} nothing to move; skipped");
        return Move.skipped();
      }
      final moves = _getPossibleMovesFor(play.matrix, occupiedSpotsWithFreeNeighbor.first).toList(); // occupiedSpots is already shuffled
      if (moves.isEmpty) {
        debugPrint("AI: ${currentRole.name} no possible move for ${occupiedSpotsWithFreeNeighbor.first}; skipped");
        return Move.skipped();
      }
      moves.shuffle();
      final move = moves.first;
      if (move.from == move.to) {
        debugPrint("AI: ${currentRole.name} nothing to move for $move; skipped");
        return Move.skipped();
      }
      debugPrint("AI: random move for ${currentRole.name} is $move");
      return move;
    }
  }

}

class MinimaxStrategy extends Strategy {

  int? decreaseDepthBy;
  bool? usePatternStrategy;

  MinimaxStrategy({this.decreaseDepthBy, this.usePatternStrategy});

  @override
  Future<Move> nextMove(
    Play play,
    AiPathConfig path,
    Function(Load)? loadChangeListener, {
    AiWorkerPool? workerPool,
  }) async {

    if (decreaseDepthBy != null) {
      path.decreaseDepthBy(decreaseDepthBy!);
    }

    final currentRole = play.currentRole;
    final currentChip = currentRole == Role.Order ? play.stock.getChipOfMostStock(): play.currentChip;

    final values = SplayTreeMap<num, Move>((a, b) => a.compareTo(b));
    var moves = _getPossibleMoves(currentChip, play.matrix, currentRole);

    final load = Load(max(1, moves.length));
    if (loadChangeListener != null) {
      final notifyStep = max(1, load.max ~/ 100);
      load.addListener(() {
        if (load.curr % notifyStep == 0 || load.curr == load.max) {
          loadChangeListener(load);
        }
      });
      loadChangeListener(load);
    }

    final ownsPool = workerPool == null;
    final pool = workerPool ?? AiWorkerPool();
    try {
      await pool.evaluateMoves(
        currentChip: currentChip,
        currentRole: currentRole,
        matrix: play.matrix,
        moves: moves,
        path: path,
        onResult: (int rawValue, Move move) {
          num value = rawValue;
          // correct value for move to avoid common patterns
          if (usePatternStrategy != false && !move.skipped) {
            value = _simplePatternDetection(play, move, value);
          }

          values.putIfAbsent(value, () => move);
          load.incProgress();
        },
      );
    } finally {
      if (ownsPool) {
        pool.dispose();
      }
    }

    debugPrint("All isolates are done, load: $load");
    if (values.isEmpty) {
      return Move.skipped();
    }
    if (currentRole == Role.Chaos) {
      final value = values.firstKey();
      final move = values[value!]!;
      //debugPrint("AI: ${currentRole.name}  $values");
      debugPrint("AI: least valuable move for ${currentRole.name} is $move with a value of $value");
      return move;
    }
    else { // Order
      final value = values.lastKey();
      final move = values[value!]!;

      if (value == 0 && !move.skipped) {
        debugPrint("AI: ${currentRole.name} no valuable move, skipped");
        return Move.skipped();
      }
      //debugPrint("AI: ${currentRole.name}  $values");
      debugPrint("AI: most valuable move for ${currentRole.name} is $move with a value of $value");
      return move;
    }
  }

  num _simplePatternDetection(Play play, Move move, num value) {
    final spotTo = play.matrix.getSpot(move.to!);
    var currentChip = play.currentChip;
    if (move.isMove()) {
      currentChip = play.matrix.getChip(move.from!);
    }
    if (currentChip == null) {
      return value;
    }

    final moveFrom = move.from != null ? play.matrix.getSpot(move.from!) : null;
    var gainedPatternPoints = _getValueByPatterns(currentChip, moveFrom, spotTo);
    //if (gainedPatternPoints > 0) debugPrint("AI: to: $spotTo --> increased by $gainedPatternPoints");

    value += gainedPatternPoints;
    if (move.isMove()) {
      // decrease from if move
      final spotFrom = play.matrix.getSpot(move.from!);
      var lostPatternPoints = _getValueByPatterns(currentChip, null, spotFrom);
      //if (lostPatternPoints > 0) debugPrint("AI: from: $spotFrom --> decreased by $lostPatternPoints");

      value -= lostPatternPoints;

    }

    return value;
  }

  num _getValueByPatterns(GameChip currentChip, Spot? moveFrom, Spot moveTo) { //TODO why from nullable???
    num value = 0;
    //top
    if (_isSecondNeighborTheSame(Direction.North, currentChip, moveFrom, moveTo)) {
      value += POSSIBLE_PALINDROME_REWARD_1;
    }
    //bottom
    if (_isSecondNeighborTheSame(Direction.South, currentChip, moveFrom, moveTo)) {
      value += POSSIBLE_PALINDROME_REWARD_1;
    }
    //left
    if (_isSecondNeighborTheSame(Direction.West, currentChip, moveFrom, moveTo)) {
      value += POSSIBLE_PALINDROME_REWARD_1;
    }
    //right
    if (_isSecondNeighborTheSame(Direction.East, currentChip, moveFrom, moveTo)) {
      value += POSSIBLE_PALINDROME_REWARD_1;
    }
    
    // one more possible palindrome
    //top
    if (_isFourthNeighborTheSame(Direction.North, currentChip, moveFrom, moveTo)) {
      value += POSSIBLE_PALINDROME_REWARD_2;
    }
    //bottom
    if (_isFourthNeighborTheSame(Direction.South, currentChip, moveFrom, moveTo)) {
      value += POSSIBLE_PALINDROME_REWARD_2;
    }
    //left
    if (_isFourthNeighborTheSame(Direction.West, currentChip, moveFrom, moveTo)) {
      value += POSSIBLE_PALINDROME_REWARD_2;
    }
    //right
    if (_isFourthNeighborTheSame(Direction.East, currentChip, moveFrom, moveTo)) {
      value += POSSIBLE_PALINDROME_REWARD_2;
    }
    
    // prefer to place at edges
    if (moveFrom != null && !_isInCorner(moveFrom)) {
      //top
      if (_isDirectAtEdge(Direction.North, moveTo)) {
        value += POSSIBLE_PALINDROME_REWARD_AT_EDGE;
      }
      //bottom
      if (_isDirectAtEdge(Direction.South, moveTo)) {
        value += POSSIBLE_PALINDROME_REWARD_AT_EDGE;
      }
      //left
      if (_isDirectAtEdge(Direction.West, moveTo)) {
        value += POSSIBLE_PALINDROME_REWARD_AT_EDGE;
      }
      //right
      if (_isDirectAtEdge(Direction.East, moveTo)) {
        value += POSSIBLE_PALINDROME_REWARD_AT_EDGE;
      }
    }
    return value;
  }

  static const int _initialMinScore = -100000000;
  static const int _initialMaxScore = 100000000;

  int minimax(
    GameChip? currentChip,
    Role currentRole,
    Matrix matrix,
    AiPathConfig path,
    int depth,
    Move? lastMove,
    Load? load, {
    int minScore = _initialMinScore,
    int maxScore = _initialMaxScore,
  }) {
    if (_isTerminal(matrix, depth)) {
      load?.incProgress();
      return _getValue(matrix);
    }

    int value;
    if (currentRole == Role.Chaos) { // min
      value = _initialMaxScore;
    }
    else { // (currentRole == Role.Order) // max
      value = _initialMinScore;
    }

    final specialTransitionRole = path.specialTransitions[depth];
    final isLastOrderStep = lastMove != null && currentRole == specialTransitionRole;

    var moves = _getPossibleMoves(
      currentChip,
      matrix,
      currentRole,
      isLastOrderStep: isLastOrderStep,
      lastMove: lastMove,
      prioritizeSkip: true,
    );
    for (final move in moves) {
      int newValue = tryNextMove(
        currentChip,
        currentRole,
        matrix,
        move,
        path,
        depth,
        load,
        minScore: minScore,
        maxScore: maxScore,
      );
      if (currentRole == Role.Chaos) { // min
        value = min(value, newValue);
        maxScore = min(maxScore, value);
        if (maxScore <= minScore) {
          break;
        }
      }
      else { // (currentRole == Role.Order) // max
        value = max(value, newValue);
        minScore = max(minScore, value);
        if (minScore >= maxScore) {
          break;
        }
      }
    }

    return value;
  }

  int tryNextMove(
    GameChip? currentChip,
    Role currentRole,
    Matrix matrix,
    Move move,
    AiPathConfig path,
    int depth,
    Load? load, {
    int minScore = _initialMinScore,
    int maxScore = _initialMaxScore,
  }) {
    final clonedMatrix = matrix.clone();
    _doMove(currentChip, clonedMatrix, move);
    return minimax(
      currentChip,
      _oppositeRole(currentRole),
      clonedMatrix,
      path,
      depth - 1,
      move,
      load,
      minScore: minScore,
      maxScore: maxScore,
    );
  }

  bool _isTerminal(Matrix matrix, int depth) {
    return depth == 0 || matrix.noFreeSpace();
  }

  int _getValue(Matrix matrix) {
    return matrix.getTotalPointsForOrder();
  }

  List<Move> _getPossibleMoves(
    GameChip? currentChip,
    Matrix matrix,
    Role forRole, {
    bool isLastOrderStep = false,
    Move? lastMove,
    bool prioritizeSkip = false,
  }) {
    if (forRole == Role.Chaos) {
      // Chaos can only place new chips on free spots
      return matrix.streamFreeSpots().map(((spot) => Move.placed(currentChip!, spot.where))).toList();
    }
    else { // (forRole == Role.Order)

      // Order can only move placed chips, try that,
      // but consider if isLastOrderStep == true:
      // 1. move last placed chip to everywhere as usual
      // 2. move all the other chips only to x and y axis of last places chip
      Iterable<Move> moves;
      final lastWhere = lastMove?.to;
     // if (isLastOrderStep) {
     //   debugPrint("isLastOrderStep pre = $isLastOrderStep lastMove=$lastMove at $lastWhere");
    //  }
      if (isLastOrderStep && lastWhere != null) {
       // debugPrint("isLastOrderStep with lastMove=$lastMove at $lastWhere");

        moves = matrix.streamOccupiedSpots()
            .expand((from) {
              if (from.where == lastWhere) {
               // debugPrint("found last placed $from on $lastWhere");

                final m = _getPossibleMovesFor(matrix, from);
               // debugPrint("found move size = ${m.length}");
                return m;
              }
              else {
                final m = _getPossibleMovesForLandingOnAxisOf(matrix, from, lastWhere);
               // debugPrint("found shorter move size = ${m.length}");
                return m;
              }
            });
      }
      else {
        moves = matrix.streamOccupiedSpots()
            .expand((from) => _getPossibleMovesFor(matrix, from));
      }


      final finalMoves = moves.toList();
      if (prioritizeSkip) {
        // Evaluating skip first at interior Order nodes establishes a strong
        // lower bound immediately, maximizing beta cutoffs.
        finalMoves.insert(0, Move.skipped());
      } else {
        // Try to skip at random position at root for tie-breaking variety
        int pos = finalMoves.isEmpty ? 0 : diceInt(finalMoves.length);
        finalMoves.insert(pos, Move.skipped());
      }

      return finalMoves;
    }
  }

  _doMove(GameChip? currentChip, Matrix matrix, Move move) {
    if (move.isMove()) {
      matrix.move(move.from!, move.to!);
    }
    else if (move.isPlaced()) {
      matrix.put(move.to!, currentChip!);
    }
  }

  Role _oppositeRole(Role role) => role == Role.Order ? Role.Chaos : Role.Order;

  bool _isInCorner(Spot from) {
    var northNeighbor = from.getNeighbor(Direction.North);
    var southNeighbor = from.getNeighbor(Direction.South);
    var eastNeighbor = from.getNeighbor(Direction.East);
    var westNeighbor = from.getNeighbor(Direction.West);

    return (northNeighbor == null && eastNeighbor == null)
        || (northNeighbor == null && westNeighbor == null)
        || (southNeighbor == null && eastNeighbor == null)
        || (southNeighbor == null && westNeighbor == null);

  }

  bool _isDirectAtEdge(Direction direction, Spot moveTarget) {
    var neighbor = moveTarget.getNeighbor(direction);
    return neighbor == null;
  }

  bool _isSecondNeighborTheSame(Direction direction, GameChip chip, Spot? from, Spot moveTarget) {
    var neighbor = moveTarget.getNeighbor(direction)?.getNeighbor(direction);
    return neighbor?.where != from?.where && neighbor?.content == chip;
  }

  bool _isFourthNeighborTheSame(Direction direction, GameChip chip, Spot? from, Spot moveTarget) {
    var neighbor = moveTarget.getNeighbor(direction)?.getNeighbor(direction)?.getNeighbor(direction)?.getNeighbor(direction);
    return neighbor?.where != from?.where && neighbor?.content == chip;
  }
}



Iterable<Move> _getPossibleMovesFor(Matrix matrix, Spot from) {
  return matrix.detectTraceForPossibleOrderMoves(from.where)
      .map((to) => Move.moved(from.content!, from.where, to.where));
}

Iterable<Move> _getPossibleMovesForLandingOnAxisOf(Matrix matrix, Spot from, Coordinate lastWhere) {
  return matrix.detectTraceForPossibleOrderMoves(from.where)
      .where((to) => to.where.x == lastWhere.x ||to.where.y == lastWhere.y)
      .map((to) => Move.moved(from.content!, from.where, to.where));
}



class Load extends ChangeNotifier {
  int curr = 0;
  final int max;

  Load(this.max) {
    notifyListeners();
  }

  incProgress() {
    curr++;
    notifyListeners();
  }


  double get ratio => max <= 0 ? 1.0 : (curr / max).clamp(0.0, 1.0);
  int get readableRatio => (ratio * 100).ceil().clamp(0, 100);

  @override
  String toString() {
    return '$curr/$max ($ratio)';
  }

}


