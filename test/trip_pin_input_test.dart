import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ride_sharing_user_app/features/map/screens/trip_otp_screen.dart';

/// Reads the digit shown in each of the 4 boxes, left to right.
List<String> boxes(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(AnimatedContainer),
    matching: find.byType(Text),
  );
  return tester.widgetList<Text>(finder).map((t) => t.data ?? '').toList();
}

void main() {
  late TextEditingController controller;
  late List<String> changes;
  late List<String> completed;

  Future<void> pump(WidgetTester tester) async {
    controller = TextEditingController();
    changes = [];
    completed = [];
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        // The app runs in Arabic (right to left).
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: TripPinInput(
              controller: controller,
              onChanged: changes.add,
              onCompleted: completed.add,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('each typed digit goes to the next box, left to right',
      (tester) async {
    await pump(tester);
    expect(boxes(tester), ['', '', '', '']);

    // The keyboard sends the whole field value after every key press.
    await tester.enterText(find.byType(TextField), '3');
    await tester.pumpAndSettle();
    expect(boxes(tester), ['3', '', '', '']);

    await tester.enterText(find.byType(TextField), '37');
    await tester.pumpAndSettle();
    expect(boxes(tester), ['3', '7', '', '']);

    await tester.enterText(find.byType(TextField), '371');
    await tester.pumpAndSettle();
    expect(boxes(tester), ['3', '7', '1', '']);
    expect(completed, isEmpty);

    await tester.enterText(find.byType(TextField), '3719');
    await tester.pumpAndSettle();
    expect(boxes(tester), ['3', '7', '1', '9']);
    expect(completed, ['3719']);
    print('PIN_TEST typed one by one -> ${boxes(tester)} completed=$completed');
  });

  testWidgets('backspace clears the last box', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '37');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '3');
    await tester.pumpAndSettle();
    expect(boxes(tester), ['3', '', '', '']);
    print('PIN_TEST backspace -> ${boxes(tester)}');
  });

  testWidgets('Arabic digits become 0-9 and letters are ignored',
      (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '٣٧a١٩');
    await tester.pumpAndSettle();
    expect(boxes(tester), ['3', '7', '1', '9']);
    expect(controller.text, '3719');
    print('PIN_TEST arabic -> ${boxes(tester)} text=${controller.text}');
  });

  testWidgets('no more than 4 digits', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(controller.text, '1234');
    print('PIN_TEST max4 -> ${controller.text}');
  });
}
