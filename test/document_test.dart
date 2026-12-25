import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('Story Document & Draft Manager Tests', () {
    test('StoryDocument serializes and deserializes correctly', () {
      final doc = StoryDocument(
        id: 'test_doc_1',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 2),
        filterId: 'clarendon',
        effectId: 'grain',
        backgroundColor: 0xFF000000,
        backgroundGradient: [0xFFFF5E3A, 0xFFFF2A68],
        elements: [
          {'widget': 'text', 'key': 'txt_1', 'data': 'Hello Story'},
        ],
      );

      final json = doc.toJson();
      expect(json['version'], StoryDocument.currentSchemaVersion);
      expect(json['id'], 'test_doc_1');
      expect(json['filterId'], 'clarendon');
      expect(json['effectId'], 'grain');

      final deserialized = StoryDocument.fromJson(json);
      expect(deserialized.id, doc.id);
      expect(deserialized.filterId, 'clarendon');
      expect(deserialized.effectId, 'grain');
      expect(deserialized.elements.length, 1);
    });

    test('Document migration pipeline converts legacy v0 document to v1', () {
      final legacyJson = {
        'layers': [
          {'widget': 'text', 'key': 'old_1', 'data': 'Legacy text'},
        ],
      };

      final migrated = migrateStoryDocument(legacyJson);
      expect(migrated['version'], 1);
      expect(migrated.containsKey('canvas'), isTrue);
      expect(migrated.containsKey('elements'), isTrue);

      final doc = StoryDocument.fromJson(legacyJson);
      expect(doc.version, 1);
      expect(doc.elements.length, 1);
    });

    test('DraftManager saves, retrieves, and deletes drafts', () async {
      final draftManager = DraftManager.instance;
      draftManager.clearAll();

      final doc = StoryDocument.empty();
      await draftManager.saveDraft(doc);

      expect(draftManager.latestDraft, isNotNull);
      expect(draftManager.getDraft(doc.id)?.id, doc.id);
      expect(draftManager.allDrafts.length, 1);

      draftManager.deleteDraft(doc.id);
      expect(draftManager.getDraft(doc.id), isNull);
      expect(draftManager.allDrafts.isEmpty, isTrue);
    });
  });
}
