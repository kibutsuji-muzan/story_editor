import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';

void main() {
  testWidgets('StoryEditorDemoApp renders initial view', (WidgetTester tester) async {
    await tester.pumpWidget(const StoryEditorDemoApp());
    expect(find.byType(StoryEditorDemoApp), findsOneWidget);
  });
}
