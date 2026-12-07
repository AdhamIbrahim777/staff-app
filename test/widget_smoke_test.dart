import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:staff/ui/theme.dart';
import 'package:staff/ui/widgets/common.dart';

void main() {
  testWidgets('status chips render in light and dark themes', (tester) async {
    for (final b in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(b),
        home: const Scaffold(body: Column(children: [StatusChip('approved'), StatusChip('denied'), StatusChip('pending')])),
      ));
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Denied'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
    }
  });
}
