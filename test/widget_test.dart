import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:inkflow/main.dart';

void main() {
  testWidgets('InkFlow app loads home screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: InkFlowApp()),
    );
    await tester.pumpAndSettle();

    // Verify the app title is displayed
    expect(find.text('InkFlow'), findsOneWidget);
    expect(find.text('Your notebooks'), findsOneWidget);
  });
}
