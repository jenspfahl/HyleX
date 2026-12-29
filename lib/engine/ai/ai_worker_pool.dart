import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../model/chip.dart';
import '../../model/common.dart';
import '../../model/matrix.dart';
import '../../model/move.dart';
import 'ai.dart';
import 'strategy.dart';

final parallelCount = max(Platform.numberOfProcessors - 2, 2); // save two processors for UI

class AiWorkerPool {
  final int workerCount;
  final List<Isolate> _isolates = [];
  final List<ReceivePort> _receivePorts = [];
  final List<SendPort?> _sendPorts = [];
  Completer<void>? _initCompleter;
  Completer<void>? _activeDoneCompleter;
  bool _disposed = false;

  void Function(int value, Move move)? _onResult;

  AiWorkerPool({int? workerCount}) : workerCount = workerCount ?? parallelCount;

  Future<void> _ensureInitialized() {
    if (_initCompleter != null) {
      return _initCompleter!.future;
    }
    final completer = Completer<void>();
    _initCompleter = completer;

    int readyCount = 0;
    final spawnFutures = <Future<Isolate>>[];

    for (int i = 0; i < workerCount; i++) {
      final receivePort = ReceivePort("ai_worker_$i");
      _receivePorts.add(receivePort);
      _sendPorts.add(null);

      final workerIdx = i;
      receivePort.listen(
        (message) {
          if (_disposed) return;
          if (message is SendPort) {
            _sendPorts[workerIdx] = message;
            readyCount++;
            if (readyCount == workerCount && !completer.isCompleted) {
              debugPrint("$workerCount isolates ready to work!");
              completer.complete();
            }
          } else if (message is List) {
            _onResult?.call(message[0] as int, message[1] as Move);
          }
        },
        onError: (e) => debugPrint("isolate $workerIdx error: $e"),
      );

      spawnFutures.add(Isolate.spawn(_aiWorkerMain, receivePort.sendPort));
    }

    Future.wait(spawnFutures).then((isolates) {
      if (_disposed) {
        for (final iso in isolates) {
          iso.kill(priority: Isolate.immediate);
        }
      } else {
        _isolates.addAll(isolates);
      }
    });

    return completer.future;
  }

  Future<void> evaluateMoves({
    required GameChip? currentChip,
    required Role currentRole,
    required Matrix matrix,
    required List<Move> moves,
    required AiPathConfig path,
    required void Function(int value, Move move) onResult,
  }) async {
    if (moves.isEmpty || _disposed) return;

    await _ensureInitialized();
    if (_disposed) return;

    final doneCompleter = Completer<void>();
    _activeDoneCompleter = doneCompleter;
    int collected = 0;

    _onResult = (int value, Move move) {
      onResult(value, move);
      collected++;
      if (collected >= moves.length && !doneCompleter.isCompleted) {
        _onResult = null;
        _activeDoneCompleter = null;
        doneCompleter.complete();
      }
    };

    for (int i = 0; i < moves.length; i++) {
      final slot = i % workerCount;
      _sendPorts[slot]?.send([currentChip, currentRole, matrix, moves[i], path]);
    }

    await doneCompleter.future;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _onResult = null;

    for (final sendPort in _sendPorts) {
      sendPort?.send("DONE");
    }
    for (final iso in _isolates) {
      iso.kill(priority: Isolate.immediate);
    }
    _isolates.clear();

    for (final port in _receivePorts) {
      port.close();
    }
    _receivePorts.clear();
    _sendPorts.clear();

    if (_initCompleter != null && !_initCompleter!.isCompleted) {
      _initCompleter!.complete();
    }
    if (_activeDoneCompleter != null && !_activeDoneCompleter!.isCompleted) {
      _activeDoneCompleter!.complete();
    }
    _activeDoneCompleter = null;
  }
}

void _aiWorkerMain(SendPort resultPort) {
  final controlPort = ReceivePort();
  resultPort.send(controlPort.sendPort);

  final strategy = MinimaxStrategy();

  controlPort.listen((message) {
    if (message == "DONE") {
      controlPort.close();
      return;
    }
    if (message is List) {
      final GameChip? currentChip = message[0];
      final Role currentRole = message[1];
      final Matrix matrix = message[2];
      final Move move = message[3];
      final AiPathConfig path = message[4];

      final newValue = strategy.tryNextMove(
        currentChip,
        currentRole,
        matrix,
        move,
        path,
        path.depth,
        null,
      );
      resultPort.send([newValue, move]);
    }
  });
}
