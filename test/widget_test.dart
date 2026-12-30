import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temubarang/main.dart';

void main() {
  testWidgets('StatusBadge dan ItemStatusBadge tampil sesuai label', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              StatusBadge(status: 'Hilang'),
              ItemStatusBadge(itemStatus: 'Ketemu'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Hilang'), findsOneWidget);
    expect(find.text('Ketemu'), findsOneWidget);
  });

  testWidgets('ItemStatusBadge Dikembalikan tampil sesuai label', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ItemStatusBadge(itemStatus: 'Dikembalikan'),
        ),
      ),
    );
    expect(find.text('Dikembalikan'), findsOneWidget);
  });
}
