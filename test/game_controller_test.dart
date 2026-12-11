import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superweber/core/theme/theme_provider.dart';
import 'package:superweber/features/game/domain/models/difficulty_level.dart';
import 'package:superweber/features/game/domain/models/game_state.dart';
import 'package:superweber/features/game/domain/models/operator_token.dart';
import 'package:superweber/features/game/presentation/controllers/game_controller.dart';
import 'package:superweber/features/records/data/firestore_service.dart';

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
  Future<ProviderContainer> createContainer(List<int> digits) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    return ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        firestoreServiceProvider.overrideWithValue(
          FirestoreService(prefs: prefs),
        ),
        gameControllerProvider.overrideWith(() => _TestGameController(digits)),
      ],
    );
  }

  group('GameController negative results validation', () {
    test('Accepts 3 - 4 = 1 - 2 when built with addOperatorToSlot', () async {
      final container = await createContainer([3, 4, 1, 2]);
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
        final container = await createContainer([3, 4, 1, 2]);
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
}
