import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('Template Registry & Sticker Registry Tests', () {
    test('TemplateRegistry templates generate valid StoryDocuments', () {
      final registry = TemplateRegistry.instance;
      final templates = registry.allTemplates;

      expect(templates.length, greaterThanOrEqualTo(4));

      for (final t in templates) {
        final doc = t.createDocument();
        expect(doc.id, isNotEmpty);
        expect(doc.elements.isNotEmpty, isTrue);
      }
    });

    test('StickerRegistry provides categories and search filtering', () {
      final registry = StickerRegistry.instance;

      expect(registry.categories, contains('Reactions'));
      expect(registry.categories, contains('Emojis'));
      expect(registry.categories, contains('Shapes'));

      final reactions = registry.getByCategory('Reactions');
      expect(reactions.isNotEmpty, isTrue);

      final searchResults = registry.search('fire');
      expect(searchResults.any((s) => s.name.toLowerCase().contains('fire')), isTrue);
    });
  });
}
