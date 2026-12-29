import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:transborder_logistics/src/features/auth/set_pin_dialog.dart';

void main() {
  testWidgets('rejects weak or mismatched PINs before saving', (t) async {
    await t.pumpWidget(const GetMaterialApp(home: SetPinDialog()));
    Future<void> attempt(String pin, String again, String problem) async {
      await t.enterText(find.byType(TextField).first, pin);
      await t.enterText(find.byType(TextField).last, again);
      await t.tap(find.text("Save"));
      await t.pump();
      expect(find.text(problem), findsOneWidget);
    }

    await attempt("12", "12", "Enter 4 digits");
    await attempt("0000", "0000", "Choose a PIN other than 0000");
    await attempt("4821", "4822", "The PINs do not match");
  });
}
