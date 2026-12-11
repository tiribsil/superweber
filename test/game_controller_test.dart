import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superweber/core/localization/app_localizations.dart';
import 'package:superweber/core/theme/theme_provider.dart';
import 'package:superweber/features/game/domain/models/difficulty_level.dart';
import 'package:superweber/features/game/domain/models/game_state.dart';
import 'package:superweber/features/game/domain/models/operator_token.dart';
import 'package:superweber/features/game/presentation/controllers/game_controller.dart';
import 'package:superweber/features/records/data/firestore_service.dart';

class _SpyFirestoreService extends FirestoreService {
  final List<(String plate, int score)> solvedPlateCalls = [];
  final List<(int score, DifficultyLevel difficulty)> finalScoreCalls = [];

  _SpyFirestoreService({super.prefs});

  @override
  Future<void> recordSolvedPlate(String plate, int currentScore) async {
    solvedPlateCalls.add((plate, currentScore));
    await super.recordSolvedPlate(plate, currentScore);
  }

  @override
  Future<void> recordFinalScore(
    int score, {
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
  }) async {
    finalScoreCalls.add((score, difficulty));
  }
}

class _TestGameController extends GameController {
  final List<int> initialDigits;

  _TestGameController(this.initialDigits);

  @override
  GameState build() {
    final base = super.build();
    return base.copyWith(digits: initialDigits);
  }
}

void main() {
  Future<(ProviderContainer, _SpyFirestoreService)> createContainer(
    List<int> digits,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final spyService = _SpyFirestoreService(prefs: prefs);

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        firestoreServiceProvider.overrideWithValue(spyService),
        gameControllerProvider.overrideWith(() => _TestGameController(digits)),
      ],
    );
    return (container, spyService);
  }

  group('GameController negative results validation', () {
    test('Accepts 3 - 4 = 1 - 2 when built with addOperatorToSlot', () async {
      final (container, _) = await createContainer([3, 4, 1, 2]);
      addTearDown(container.dispose);

      final controller = container.read(gameControllerProvider.notifier);
      controller.setDifficulty(DifficultyLevel.hard);

      expect(controller.addOperatorToSlot(1, OperatorToken.minus), isTrue);
      expect(controller.addOperatorToSlot(2, OperatorToken.equals), isTrue);
      expect(controller.addOperatorToSlot(3, OperatorToken.minus), isTrue);

      final state = container.read(gameControllerProvider);
      expect(state.evaluation.isValid, isTrue);
      expect(state.evaluation.isSolved, isTrue);
      expect(state.evaluation.lhsValue, equals(-1.0));
      expect(state.evaluation.rhsValue, equals(-1.0));
      expect(state.isMindDimmed, isTrue);
    });

    test(
      'Triggers win when removing an accidental operator completes 3 - 4 = 1 - 2',
      () async {
        final (container, _) = await createContainer([3, 4, 1, 2]);
        addTearDown(container.dispose);

        final controller = container.read(gameControllerProvider.notifier);
        controller.setDifficulty(DifficultyLevel.hard);

        // Place an extra '-' in slot 3 before '=' so the equation is not solved yet.
        expect(controller.addOperatorToSlot(1, OperatorToken.minus), isTrue);
        expect(controller.addOperatorToSlot(3, OperatorToken.minus), isTrue);
        expect(controller.addOperatorToSlot(3, OperatorToken.minus), isTrue);
        expect(controller.addOperatorToSlot(2, OperatorToken.equals), isTrue);

        var state = container.read(gameControllerProvider);
        expect(state.evaluation.isSolved, isFalse);
        expect(state.isMindDimmed, isFalse);

        // Removing the accidental '-' leaves 3 - 4 = 1 - 2, which must trigger win.
        controller.removeOperatorFromSlot(3, 0);

        state = container.read(gameControllerProvider);
        expect(state.evaluation.isValid, isTrue);
        expect(state.evaluation.isSolved, isTrue);
        expect(state.evaluation.lhsValue, equals(-1.0));
        expect(state.evaluation.rhsValue, equals(-1.0));
        expect(state.isMindDimmed, isTrue);
      },
    );
  });

  group('Score tracking and leaderboard sync', () {
    test(
      'Updates leaderboard score immediately when a car is destroyed and keeps match score non-cumulative on restart',
      () async {
        final (container, spyService) = await createContainer([3, 4, 1, 2]);
        addTearDown(container.dispose);

        final controller = container.read(gameControllerProvider.notifier);
        controller.setDifficulty(DifficultyLevel.intermediate);

        expect(controller.addOperatorToSlot(1, OperatorToken.minus), isTrue);
        expect(controller.addOperatorToSlot(2, OperatorToken.equals), isTrue);
        expect(controller.addOperatorToSlot(3, OperatorToken.minus), isTrue);

        // Allow async _saveProgressOnWin chain to finish.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(spyService.solvedPlateCalls, equals([('3412', 1)]));
        expect(
          spyService.finalScoreCalls,
          equals([(1, DifficultyLevel.intermediate)]),
        );

        // Wait for the win animation timer (1500ms) to increment match score.
        await Future<void>.delayed(const Duration(milliseconds: 1600));
        expect(container.read(gameControllerProvider).score, equals(1));

        // Surrender keeps match score (1) for the Game Over display.
        controller.surrender();
        var state = container.read(gameControllerProvider);
        expect(state.isGameOver, isTrue);
        expect(state.score, equals(1));

        // Starting a new match resets score to 0 (non-cumulative).
        controller.restartRun();
        state = container.read(gameControllerProvider);
        expect(state.isGameOver, isFalse);
        expect(state.score, equals(0));
      },
    );

    test('leaderboardTitle omits Public/Público in pt and en', () async {
      final ptL10n = await AppLocalizations.delegate.load(const Locale('pt'));
      final enL10n = await AppLocalizations.delegate.load(const Locale('en'));

      expect(ptL10n.leaderboardTitle, equals('Ranking'));
      expect(enL10n.leaderboardTitle, equals('Leaderboard'));
    });
  });
}
