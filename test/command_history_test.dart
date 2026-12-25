import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('Command Architecture & History Manager Tests', () {
    late StoryEditorController controller;
    late HistoryManager historyManager;

    setUp(() {
      controller = StoryEditorController();
      historyManager = HistoryManager(maxHistoryLength: 10);
    });

    tearDown(() {
      controller.dispose();
      historyManager.dispose();
    });

    test('AddElementCommand adds and removes element on undo', () {
      final layer = TextLayer(id: 'cmd_txt_1', text: 'Command Test');
      final command = AddElementCommand(layer);

      expect(controller.layers.isEmpty, isTrue);
      historyManager.execute(command, controller);
      expect(controller.layers.length, 1);
      expect(controller.layers.first.id, 'cmd_txt_1');
      expect(historyManager.canUndo, isTrue);
      expect(historyManager.canRedo, isFalse);

      historyManager.undo(controller);
      expect(controller.layers.isEmpty, isTrue);
      expect(historyManager.canUndo, isFalse);
      expect(historyManager.canRedo, isTrue);

      historyManager.redo(controller);
      expect(controller.layers.length, 1);
    });

    test('RemoveElementCommand deletes and restores element on undo', () {
      final layer = TextLayer(id: 'cmd_txt_2', text: 'To Delete');
      controller.addLayer(layer);
      expect(controller.layers.length, 1);

      final command = RemoveElementCommand(layer);
      historyManager.execute(command, controller);
      expect(controller.layers.isEmpty, isTrue);

      historyManager.undo(controller);
      expect(controller.layers.length, 1);
      expect(controller.layers.first.id, 'cmd_txt_2');
    });

    test('BatchCommand executes all actions and reverses them on undo', () {
      final layer1 = TextLayer(id: 'batch_1', text: 'One');
      final layer2 = TextLayer(id: 'batch_2', text: 'Two');

      final batch = BatchCommand([
        AddElementCommand(layer1),
        AddElementCommand(layer2),
      ]);

      historyManager.execute(batch, controller);
      expect(controller.layers.length, 2);

      historyManager.undo(controller);
      expect(controller.layers.isEmpty, isTrue);

      historyManager.redo(controller);
      expect(controller.layers.length, 2);
    });

    test('HistoryManager respects maxHistoryLength limit', () {
      for (int i = 0; i < 15; i++) {
        final layer = TextLayer(id: 'layer_$i', text: 'Layer $i');
        historyManager.execute(AddElementCommand(layer), controller);
      }

      expect(historyManager.undoStack.length, 10);
    });
  });
}
