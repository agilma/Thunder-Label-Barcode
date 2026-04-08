import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:barcode_printer/main.dart';
import 'package:provider/provider.dart';
import 'package:barcode_printer/providers/app_state.dart';

void main() {
  testWidgets('App launches and shows navigation rail', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppState(),
        child: const BarcodePrinterApp(),
      ),
    );
    await tester.pumpAndSettle();
    // Verify navigation rail destinations are present
    expect(find.byIcon(Icons.inventory_2_outlined), findsWidgets);
    expect(find.byIcon(Icons.settings_outlined), findsWidgets);
  });
}
