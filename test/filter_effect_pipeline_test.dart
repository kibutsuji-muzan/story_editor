import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('Filter Pipeline & Effects Engine Tests', () {
    test('FilterPipeline contains all curated Instagram filters', () {
      final pipeline = FilterPipeline.instance;
      final filters = pipeline.allFilters;

      expect(filters.any((f) => f.id == 'normal'), isTrue);
      expect(filters.any((f) => f.id == 'clarendon'), isTrue);
      expect(filters.any((f) => f.id == 'juno'), isTrue);
      expect(filters.any((f) => f.id == 'valencia'), isTrue);
      expect(filters.any((f) => f.id == 'ludwig'), isTrue);
      expect(filters.any((f) => f.id == 'sepia'), isTrue);
      expect(filters.any((f) => f.id == 'monochrome'), isTrue);
      expect(filters.any((f) => f.id == 'cyberpunk'), isTrue);
      expect(filters.any((f) => f.id == 'dramatic'), isTrue);
      expect(filters.any((f) => f.id == 'sunset'), isTrue);
    });

    testWidgets('StoryFilter.apply wraps widget with ColorFiltered when matrix is provided', (tester) async {
      final filter = FilterPipeline.instance.getFilter('clarendon')!;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: filter.apply(const Text('Filter Test')),
          ),
        ),
      );

      expect(find.byType(ColorFiltered), findsOneWidget);
      expect(find.text('Filter Test'), findsOneWidget);
    });

    test('EffectsEngine contains all curated effects', () {
      final engine = EffectsEngine.instance;
      final effects = engine.allEffects;

      expect(effects.any((e) => e.id == 'none'), isTrue);
      expect(effects.any((e) => e.id == 'vignette'), isTrue);
      expect(effects.any((e) => e.id == 'light_leaks'), isTrue);
      expect(effects.any((e) => e.id == 'grain'), isTrue);
      expect(effects.any((e) => e.id == 'vhs'), isTrue);
      expect(effects.any((e) => e.id == 'sparkles'), isTrue);
    });

    testWidgets('StoryEffect.apply wraps widget with effect overlay', (tester) async {
      final effect = EffectsEngine.instance.getEffect('vignette')!;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => effect.apply(context, const Text('Effect Test')),
            ),
          ),
        ),
      );

      expect(find.text('Effect Test'), findsOneWidget);
    });
  });
}
