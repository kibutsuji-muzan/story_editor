import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('EventBus System Tests', () {
    test('EventBus emits and receives typed events', () async {
      final bus = EventBus.global;
      ElementCreatedEvent? receivedCreated;
      FilterChangedEvent? receivedFilter;

      final sub1 = bus.on<ElementCreatedEvent>((e) => receivedCreated = e);
      final sub2 = bus.on<FilterChangedEvent>((e) => receivedFilter = e);

      bus.emit(ElementCreatedEvent(elementId: 'el_100', elementType: 'text'));
      bus.emit(FilterChangedEvent(filterId: 'cyberpunk'));

      await Future.delayed(const Duration(milliseconds: 20));

      expect(receivedCreated, isNotNull);
      expect(receivedCreated!.elementId, 'el_100');
      expect(receivedCreated!.elementType, 'text');

      expect(receivedFilter, isNotNull);
      expect(receivedFilter!.filterId, 'cyberpunk');

      await sub1.cancel();
      await sub2.cancel();
    });
  });
}
