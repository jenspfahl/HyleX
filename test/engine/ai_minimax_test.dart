import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hyle_x/engine/ai/ai.dart';
import 'package:hyle_x/engine/ai/strategy.dart';
import 'package:hyle_x/model/chip.dart';
import 'package:hyle_x/model/common.dart';
import 'package:hyle_x/model/coordinate.dart';
import 'package:hyle_x/model/matrix.dart';
import 'package:hyle_x/model/move.dart';

/// Exhaustive (unpruned) reference minimax matching MinimaxStrategy's exact rules.
class _ReferenceMinimax {
  int visitedLeaves = 0;

  int search(
    GameChip? currentChip,
    Role currentRole,
    Matrix matrix,
    AiPathConfig path,
    int depth,
    Move? lastMove,
  ) {
    if (depth == 0 || matrix.noFreeSpace()) {
      visitedLeaves++;
      return matrix.getTotalPointsForOrder();
    }

    int value = currentRole == Role.Chaos ? 100000000 : -100000000;
    final specialTransitionRole = path.specialTransitions[depth];
    final isLastOrderStep = lastMove != null && currentRole == specialTransitionRole;

    final moves = _getMoves(
      currentChip,
      matrix,
      currentRole,
      isLastOrderStep: isLastOrderStep,
      lastMove: lastMove,
    );

    final nextRole = currentRole == Role.Order ? Role.Chaos : Role.Order;
    for (final move in moves) {
      final cloned = matrix.clone();
      if (move.isMove()) {
        cloned.move(move.from!, move.to!);
      } else if (move.isPlaced()) {
        cloned.put(move.to!, currentChip!);
      }

      final newValue = search(currentChip, nextRole, cloned, path, depth - 1, move);
      if (currentRole == Role.Chaos) {
        value = min(value, newValue);
      } else {
        value = max(value, newValue);
      }
    }
    return value;
  }

  List<Move> _getMoves(
    GameChip? currentChip,
    Matrix matrix,
    Role role, {
    bool isLastOrderStep = false,
    Move? lastMove,
  }) {
    if (role == Role.Chaos) {
      return matrix
          .streamFreeSpots()
          .map((spot) => Move.placed(currentChip!, spot.where))
          .toList();
    }

    final moves = <Move>[Move.skipped()];
    final lastWhere = lastMove?.to;
    for (final from in matrix.streamOccupiedSpots()) {
      final targets = matrix.detectTraceForPossibleOrderMoves(from.where);
      for (final target in targets) {
        if (isLastOrderStep && lastWhere != null && from.where != lastWhere) {
          if (target.where.x != lastWhere.x && target.where.y != lastWhere.y) {
            continue;
          }
        }
        moves.add(Move.moved(from.content!, from.where, target.where));
      }
    }
    return moves;
  }
}

Matrix _buildBoard(int size, List<List<int?>> grid) {
  final matrix = Matrix(Coordinate(size, size));
  for (int y = 0; y < size; y++) {
    for (int x = 0; x < size; x++) {
      final chipId = grid[y][x];
      if (chipId != null) {
        matrix.put(Coordinate(x, y), GameChip(chipId));
      }
    }
  }
  return matrix;
}

void main() {
  group('MinimaxStrategy alpha-beta pruning', () {
    test('matches exhaustive minimax exactly on 4x4 mid-game board (Chaos depth 2 & 3)', () {
      final matrix = _buildBoard(4, [
        [0, 1, null, 0],
        [null, 2, 1, null],
        [1, null, 0, 2],
        [null, 0, null, null],
      ]);
      final chip = GameChip(1);
      final strategy = MinimaxStrategy();

      // Depth 2: Chaos -> Order
      final path2 = AiPathConfig(Role.Chaos, 2, {});
      final ref2 = _ReferenceMinimax();
      final expected2 = ref2.search(chip, Role.Chaos, matrix, path2, 2, null);

      final load2 = Load(1000000);
      final actual2 = strategy.minimax(chip, Role.Chaos, matrix, path2, 2, null, load2);

      expect(actual2, equals(expected2));
      expect(load2.curr, lessThan(ref2.visitedLeaves));

      // Depth 3: Chaos -> Order -> Chaos (with special transition)
      final path3 = AiPathConfig(Role.Chaos, 3, {2: Role.Order});
      final ref3 = _ReferenceMinimax();
      final expected3 = ref3.search(chip, Role.Chaos, matrix, path3, 3, null);

      final load3 = Load(1000000);
      final actual3 = strategy.minimax(chip, Role.Chaos, matrix, path3, 3, null, load3);

      expect(actual3, equals(expected3));
      expect(load3.curr, lessThan(ref3.visitedLeaves));
    });

    test('matches exhaustive minimax exactly on 4x4 mid-game board (Order depth 2 & 3)', () {
      final matrix = _buildBoard(4, [
        [0, 1, null, 0],
        [null, 2, 1, null],
        [1, null, 0, 2],
        [null, 0, null, null],
      ]);
      final chip = GameChip(0);
      final strategy = MinimaxStrategy();

      // Depth 2: Order -> Chaos
      final path2 = AiPathConfig(Role.Order, 2, {});
      final ref2 = _ReferenceMinimax();
      final expected2 = ref2.search(chip, Role.Order, matrix, path2, 2, null);

      final load2 = Load(1000000);
      final actual2 = strategy.minimax(chip, Role.Order, matrix, path2, 2, null, load2);

      expect(actual2, equals(expected2));
      expect(load2.curr, lessThan(ref2.visitedLeaves));

      // Depth 3: Order -> Chaos -> Order (with specialTransition at depth 1)
      final path3 = AiPathConfig(Role.Order, 3, {1: Role.Order});
      final ref3 = _ReferenceMinimax();
      final expected3 = ref3.search(chip, Role.Order, matrix, path3, 3, null);

      final load3 = Load(1000000);
      final actual3 = strategy.minimax(chip, Role.Order, matrix, path3, 3, null, load3);

      expect(actual3, equals(expected3));
      expect(load3.curr, lessThan(ref3.visitedLeaves));
    });

    test('matches exhaustive minimax on 5x5 tactical position with palindromes (Order depth 3)', () {
      final matrix = _buildBoard(5, [
        [0, 1, 0, null, 2],
        [null, 2, null, 1, null],
        [2, null, 1, null, 0],
        [null, 0, 2, 0, null],
        [1, null, null, 2, 1],
      ]);
      final chip = GameChip(2);
      final strategy = MinimaxStrategy();

      final path = AiPathConfig(Role.Order, 3, {1: Role.Order});
      final ref = _ReferenceMinimax();
      final expected = ref.search(chip, Role.Order, matrix, path, 3, null);

      final load = Load(1000000);
      final actual = strategy.minimax(chip, Role.Order, matrix, path, 3, null, load);

      expect(actual, equals(expected));
      expect(load.curr, lessThan(ref.visitedLeaves));
    });

    test('matches exhaustive minimax on near-full board hitting early terminal', () {
      final matrix = _buildBoard(3, [
        [0, 1, 0],
        [1, null, 2],
        [2, 1, null],
      ]);
      final chip = GameChip(0);
      final strategy = MinimaxStrategy();

      final path = AiPathConfig(Role.Chaos, 4, {});
      final ref = _ReferenceMinimax();
      final expected = ref.search(chip, Role.Chaos, matrix, path, 4, null);

      final load = Load(1000000);
      final actual = strategy.minimax(chip, Role.Chaos, matrix, path, 4, null, load);

      expect(actual, equals(expected));
      expect(load.curr, lessThanOrEqualTo(ref.visitedLeaves));
    });
  });
}
