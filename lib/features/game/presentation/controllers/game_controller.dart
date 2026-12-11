import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/engine/math_evaluator.dart';
import '../../domain/models/difficulty_level.dart';
import '../../domain/models/game_state.dart';
import '../../domain/models/operator_token.dart';
import '../../../records/data/firestore_service.dart';

class GameController extends Notifier<GameState> {
  Timer? _timer;
  final math.Random _random = math.Random();
  bool _isDisposed = false;

  @override
  GameState build() {
    _isDisposed = false;
    final initialGameState = GameState.initial();

    _startTimer();
    unawaited(_loadSolvedPlates());
    ref.onDispose(() {
      _isDisposed = true;
      _timer?.cancel();
    });
    return initialGameState;
  }

  Future<void> _loadSolvedPlates() async {
    final plates = await ref.read(firestoreServiceProvider).getSolvedPlates();
    if (_isDisposed) return;

    final solvedPlates = {...state.solvedPlates, ...plates};
    if (solvedPlates.contains(state.plateString)) {
      state = state.copyWith(solvedPlates: solvedPlates);
      _spawnNextCar();
      return;
    }

    state = state.copyWith(solvedPlates: solvedPlates);
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 5000), (timer) {
      if (state.isGameOver ||
          state.isExploding ||
          state.isWeberExploding ||
          state.isMindDimmed) {
        return;
      }

      final newTime = state.timeRemaining - 5;
      if (newTime <= 0) {
        _handleCarHitWeber();
      } else {
        state = state.copyWith(timeRemaining: newTime);
      }
    });
  }

  void _handleCarHitWeber() {
    state = state.copyWith(
      isMindDimmed: true,
      clearError: true,
    );

    Timer(const Duration(milliseconds: 1500), () {
      if (_isDisposed) return;
      final newHp = state.hp - 1;
      state = state.copyWith(
        hp: newHp < 0 ? 0 : newHp,
        isWeberExploding: true,
      );

      Timer(const Duration(milliseconds: 1100), () {
        if (_isDisposed) return;
        if (state.hp <= 0) {
          state = state.copyWith(
            hp: 0,
            isGameOver: true,
            isWeberExploding: false,
            isMindDimmed: false,
            timeRemaining: 0,
          );
          _timer?.cancel();
          _saveScoreToCloud();
        } else {
          _spawnNextCar();
        }
      });
    });
  }

  List<int> _generateUnsolvedDigits() {
    final availablePlates = List.generate(
      10000,
      (number) => number.toString().padLeft(4, '0'),
    ).where((plate) => !state.solvedPlates.contains(plate)).toList();
    if (availablePlates.isEmpty) {
      throw StateError('All four-digit plates have already been solved.');
    }

    final plate = availablePlates[_random.nextInt(availablePlates.length)];
    return plate.codeUnits.map((digit) => digit - 48).toList();
  }

  void _spawnNextCar({double? customTimeRemaining}) {
    final nextDigits = _generateUnsolvedDigits();
    final freshSlots = List.generate(5, (_) => <OperatorToken>[]);

    state = state.copyWith(
      digits: nextDigits,
      slots: freshSlots,
      timeRemaining: customTimeRemaining ?? GameState.defaultCarDuration,
      totalTime: GameState.defaultCarDuration,
      isExploding: false,
      isWeberExploding: false,
      isMindDimmed: false,
      clearError: true,
      evaluation: MathEvaluator.evaluate(
        slots: freshSlots,
        digits: nextDigits,
        allowFractionalDivision: state.difficulty.allowFractionalDivision,
      ),
    );
  }


  /// Attempts to insert an operator into a given slot.
  /// If [insertIndex] is provided, inserts at that position; otherwise appends.
  /// Returns false if rejected due to overflow (> 10000) or division by zero.
  bool addOperatorToSlot(
    int slotIndex,
    OperatorToken token, {
    int? insertIndex,
  }) {
    if (slotIndex < 0 || slotIndex >= 5) return false;
    if (state.isGameOver ||
        state.isExploding ||
        state.isWeberExploding ||
        state.isMindDimmed) {
      return false;
    }

    // Build speculative slots
    final newSlots = state.slots
        .map((s) => List<OperatorToken>.from(s))
        .toList();
    if (insertIndex != null &&
        insertIndex >= 0 &&
        insertIndex <= newSlots[slotIndex].length) {
      newSlots[slotIndex].insert(insertIndex, token);
    } else {
      newSlots[slotIndex].add(token);
    }

    // Validate if it violates hard constraints
    final isAllowed = MathEvaluator.canPlaceWithoutViolation(
      slots: newSlots,
      digits: state.digits,
      allowFractionalDivision: state.difficulty.allowFractionalDivision,
    );

    if (!isAllowed) {
      state = state.copyWith(lastError: 'action_rejected');
      return false;
    }

    final evaluation = MathEvaluator.evaluate(
      slots: newSlots,
      digits: state.digits,
      allowFractionalDivision: state.difficulty.allowFractionalDivision,
    );

    state = state.copyWith(
      slots: newSlots,
      evaluation: evaluation,
      clearError: true,
    );

    if (evaluation.isSolved) {
      _handleWinCondition();
    }

    return true;
  }

  void removeOperatorFromSlot(int slotIndex, int tokenIndex) {
    if (slotIndex < 0 || slotIndex >= 5) return;
    if (tokenIndex < 0 || tokenIndex >= state.slots[slotIndex].length) return;
    if (state.isGameOver ||
        state.isExploding ||
        state.isWeberExploding ||
        state.isMindDimmed) {
      return;
    }

    final newSlots = state.slots
        .map((s) => List<OperatorToken>.from(s))
        .toList();
    newSlots[slotIndex].removeAt(tokenIndex);

    final evaluation = MathEvaluator.evaluate(
      slots: newSlots,
      digits: state.digits,
      allowFractionalDivision: state.difficulty.allowFractionalDivision,
    );

    state = state.copyWith(
      slots: newSlots,
      evaluation: evaluation,
      clearError: true,
    );

    if (evaluation.isSolved) {
      _handleWinCondition();
    }
  }

  void clearSlots() {
    final freshSlots = List.generate(5, (_) => <OperatorToken>[]);
    state = state.copyWith(
      slots: freshSlots,
      clearError: true,
      evaluation: MathEvaluator.evaluate(
        slots: freshSlots,
        digits: state.digits,
        allowFractionalDivision: state.difficulty.allowFractionalDivision,
      ),
    );
  }

  void skipPlate() {
    if (state.isGameOver ||
        state.isExploding ||
        state.isWeberExploding ||
        state.isMindDimmed) {
      return;
    }

    final threshold = state.totalTime * 0.25;

    final newTime = state.timeRemaining > threshold
        ? (state.timeRemaining / 2)
        : state.timeRemaining;

    _spawnNextCar(customTimeRemaining: newTime);
  }

  void surrender() {
    if (state.isGameOver) return;
    state = state.copyWith(hp: 0, isGameOver: true, timeRemaining: 0);
    _timer?.cancel();
    _saveScoreToCloud();
  }

  void restartRun() {
    state = GameState.initial(difficulty: state.difficulty)
        .copyWith(solvedPlates: state.solvedPlates);
    _startTimer();
  }

  void setDifficulty(DifficultyLevel difficulty) {
    final freshSlots = List.generate(5, (_) => <OperatorToken>[]);
    state = state.copyWith(
      difficulty: difficulty,
      slots: freshSlots,
      clearError: true,
      evaluation: MathEvaluator.evaluate(
        slots: freshSlots,
        digits: state.digits,
        allowFractionalDivision: difficulty.allowFractionalDivision,
      ),
    );
  }

  void _handleWinCondition() {
    final solvedPlate = state.plateString;
    final nextScore = state.score + 1;
    final currentDifficulty = state.difficulty;
    final updatedSolved = Set<String>.from(state.solvedPlates)
      ..add(solvedPlate);

    unawaited(_saveProgressOnWin(solvedPlate, nextScore, currentDifficulty));

    state = state.copyWith(
      isMindDimmed: true,
      clearError: true,
      solvedPlates: updatedSolved,
    );

    Timer(const Duration(milliseconds: 1500), () {
      if (_isDisposed) return;
      state = state.copyWith(
        score: state.score + 1,
        isExploding: true,
      );

      Timer(const Duration(milliseconds: 1100), () {
        if (_isDisposed) return;
        _spawnNextCar();
      });
    });
  }

  Future<void> _saveProgressOnWin(
    String plate,
    int nextScore,
    DifficultyLevel difficulty,
  ) async {
    final service = ref.read(firestoreServiceProvider);
    await service.recordSolvedPlate(plate, nextScore);
    await service.recordFinalScore(nextScore, difficulty: difficulty);
  }

  void _saveScoreToCloud() {
    final service = ref.read(firestoreServiceProvider);
    service.recordFinalScore(state.score, difficulty: state.difficulty);
  }
}

final gameControllerProvider = NotifierProvider<GameController, GameState>(
  GameController.new,
);
