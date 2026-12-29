import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:syncfusion_flutter_signaturepad/signaturepad.dart';
import 'package:transborder_logistics/src/features/dashboard/views/driver/trip_actions.dart';
import 'package:transborder_logistics/src/global/model/user.dart';
import 'package:transborder_logistics/src/global/services/barrel.dart';

Future<void> show(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(GetMaterialApp(home: Scaffold(body: child)));
}

Delivery trip({DateTime? started}) => Delivery(
      id: 1,
      waybill: "TBL-001",
      stops: const ["Clinic A", "Clinic B"],
      stopsDate: started == null ? const [] : [started, null],
      startDate: started,
      stopItems: [
        [],
        [StopItem(type: "Vaccine", invoiceNo: "INV-2")],
      ],
      createdAt: DateTime(2026),
    );

void main() {
  // The theme reads dark mode from AppService.
  setUpAll(() {
    Get.put(MyPrefService(), permanent: true);
    Get.put(DioApiService(), permanent: true);
    Get.put(AppService(), permanent: true);
  });

  testWidgets('offers the right action for the state of the trip', (t) async {
    await show(t, DriverTripButton(trip()));
    expect(find.text("Start Trip"), findsOneWidget);
    await show(t, DriverTripButton(trip(started: DateTime(2026))));
    expect(find.text("Confirm Delivery"), findsOneWidget);
  });

  testWidgets('confirming needs proof, and lays out on a phone', (t) async {
    await show(t, ConfirmDeliverySheet(trip(started: DateTime(2026))));
    // The only stop left is chosen already, with what is due there.
    expect(find.text("2. Clinic B"), findsOneWidget);
    expect(find.text("Vaccine (Invoice INV-2)"), findsOneWidget);
    expect(find.byType(SfSignaturePad), findsOneWidget);
    expect(t.takeException(), isNull);

    await t.ensureVisible(find.text("Confirm"));
    await t.tap(find.text("Confirm"));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text("Enter the receiver's name"), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
  });
}
