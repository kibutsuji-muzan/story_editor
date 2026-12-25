import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

class FailingTestAddon implements StoryEditorAddon {
  @override
  String get id => 'failing_addon';
  @override
  String get name => 'Failing Addon';
  @override
  String get version => '1.0.0';
  @override
  String get description => 'Throws error intentionally';
  @override
  String get author => 'Test';
  @override
  List<AddonPermission> get requestedPermissions => [];

  @override
  void initialize(AddonContext context) {
    throw Exception('Intentional Addon Crash');
  }

  @override
  void destroy() {}
}

void main() {
  group('Addon Platform & Sandbox Tests', () {
    late StoryEditorController controller;
    late AddonManager addonManager;

    setUp(() {
      controller = StoryEditorController();
      addonManager = AddonManager.instance;
    });

    tearDown(() {
      controller.dispose();
    });

    test('AddonManager registers and enables ConfettiAddon and AIMagicAddon', () {
      final confetti = ConfettiAddon();
      addonManager.register(confetti);

      expect(addonManager.allAddons.any((a) => a.id == confetti.id), isTrue);
      expect(addonManager.isEnabled(confetti.id), isFalse);

      addonManager.enable(confetti.id, editorController: controller);
      expect(addonManager.isEnabled(confetti.id), isTrue);
      expect(ElementRegistry.instance.isRegistered('confetti'), isTrue);
      expect(ToolRegistry.instance.getTool('tool_confetti'), isNotNull);

      addonManager.disable(confetti.id);
      expect(addonManager.isEnabled(confetti.id), isFalse);
      expect(ElementRegistry.instance.isRegistered('confetti'), isFalse);
      expect(ToolRegistry.instance.getTool('tool_confetti'), isNull);
    });

    test('AddonManager isolates addon exceptions without crashing host editor', () {
      final failingAddon = FailingTestAddon();
      addonManager.register(failingAddon, autoEnable: false);

      // Should not throw or crash
      expect(
        () => addonManager.enable(failingAddon.id, editorController: controller),
        returnsNormally,
      );

      expect(addonManager.getError(failingAddon.id), contains('Intentional Addon Crash'));
    });
  });
}
