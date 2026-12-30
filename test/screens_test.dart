import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:transborder_logistics/src/features/auth/auth_page.dart';
import 'package:transborder_logistics/src/features/auth/controllers/auth_controller.dart';
import 'package:transborder_logistics/src/features/dashboard/controllers/dashboard_controller.dart';
import 'package:transborder_logistics/src/features/dashboard/repository/app_repo.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/dashboard.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/drawer.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/master_data.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/resource_history.dart';
import 'package:transborder_logistics/src/features/dashboard/views/driver/driver_home.dart';
import 'package:transborder_logistics/src/features/dashboard/views/shared.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/tracking_screen.dart';
import 'package:transborder_logistics/src/features/dashboard/views/driver/trip_actions.dart';
import 'package:transborder_logistics/src/features/importer/import_plan.dart';
import 'package:transborder_logistics/src/features/importer/import_screen.dart';
import 'package:transborder_logistics/src/features/importer/spreadsheet.dart';
import 'package:transborder_logistics/src/features/tracking/live_fleet.dart';
import 'package:transborder_logistics/src/features/tracking/tracking_banner.dart';
import 'package:transborder_logistics/src/features/tracking/trip_tracker.dart';
import 'package:latlong2/latlong.dart';
import 'package:transborder_logistics/src/global/model/barrel.dart';
import 'package:transborder_logistics/src/global/services/barrel.dart';
import 'package:transborder_logistics/src/src_barrel.dart';
import 'package:transborder_logistics/src/utils/utils_barrel.dart';

/// Lays out the main screens with sample records, so a screen that breaks or
/// overflows fails here. With --dart-define=shots=true (and --update-goldens)
/// it also saves a picture of each for review.
const shots = bool.fromEnvironment("shots");

const phone = Size(412, 915);
const desk = Size(1440, 900);

late DashboardController c;

Future<void> loadFonts() async {
  final fonts = json.decode(
      await rootBundle.loadString("FontManifest.json")) as List<dynamic>;
  for (final f in fonts) {
    final loader = FontLoader(f["family"] as String);
    for (final a in f["fonts"] as List<dynamic>) {
      loader.addFont(rootBundle.load(a["asset"] as String));
    }
    await loader.load();
  }
}

Future<void> show(WidgetTester t, String name, Size size, Widget child,
    {bool dark = false}) async {
  Get.find<AppService>().isDarkMode.value = dark;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  // Get keeps one navigator, so the previous screen has to go first.
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(GetMaterialApp(
    key: UniqueKey(),
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      scaffoldBackgroundColor: AppColors.primaryColorBackground,
      fontFamily: Assets.appFontFamily,
      primarySwatch: AppColors.primaryColor,
      brightness: dark ? Brightness.dark : Brightness.light,
    ),
    home: Scaffold(body: child),
  ));
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      final image = (e.widget as Image).image;
      if (image is AssetImage) await precacheImage(image, e);
    }
  });
  await t.pump(const Duration(seconds: 1));
  // Sections of the waybill come in one after the other.
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(seconds: 1));
  }
  if (shots) {
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile("shots/$name.png"));
  }
}

Widget shell(DashboardMode mode, Widget page) {
  c.curDashboardIndex.value = mode.index;
  return Row(children: [
    const SizedBox(width: 280, child: AppDrawer()),
    Expanded(child: page),
  ]);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel("plugins.flutter.io/path_provider"),
            (_) async => dir.path);
    // Without the real fonts every letter is a square and nothing fits.
    await loadFonts();
    Get.put(MyPrefService(), permanent: true);
    Get.put(DioApiService(), permanent: true);
    final app = Get.put(AppService(), permanent: true);
    app.currentUser.value =
        User(id: 1, name: "Test Admin", role: "admin", location: "All");
    Get.put(TripTracker(), permanent: true);
    Get.put(LiveFleet(), permanent: true);
    Get.put(AppRepo(), permanent: true);
    c = Get.put(DashboardController(), permanent: true);
    Get.put(AuthController(), permanent: true);

    c.allStateLocations.value = [
      StateLocation(id: 1, name: "Kano", code: "KN", isActive: true),
      StateLocation(id: 2, name: "Kaduna", code: "KD", isActive: false),
    ];
    c.allLocation.value = [
      for (final (i, n) in ["Sample Hospital", "Sample Clinic", "Sample Post"].indexed)
        Location(
          id: i + 1,
          name: n,
          lga: "Fagge",
          state: "Kano",
          code: "KN-00${i + 1}",
          facilityType: i == 0 ? "Hospital" : "Clinic",
        ),
      Location(
          id: 9,
          name: "Sample Store",
          lga: "Nassarawa",
          state: "Kano",
          facilityType: "Loading Point"),
    ];
    final people = [
      for (var i = 1; i <= 8; i++)
        User(
          id: 10 + i,
          name: "Sample Driver $i",
          role: "driver",
          phone: "0800000000$i",
          email: "d$i@example.com",
          location: "Kano",
        ),
    ];
    c.allDrivers.value = people;
    c.allCustomers.value = [app.currentUser.value, ...people];
    c.allAdmins.value = [app.currentUser.value];
    c.allVehicles.value = [
      Vehicle(id: 1, name: "Sample Bus", regno: "KAN 123 XY", type: "Bus"),
    ];
    c.commodityTypesLoaded.value = true;
    c.managedTypes.value = {
      CommodityType.titleKey: [
        CommodityType(1, "Family Planning (FP)"),
        CommodityType(2, "Drug Revolving Fund (DRF)"),
      ],
    };
    final day = DateTime.now().subtract(const Duration(hours: 5));
    Delivery trip(int i, {DateTime? start, List<DateTime?> done = const []}) =>
        Delivery(
          id: i,
          driverId: 10 + i,
          driver: "Sample Driver $i",
          truckno: "KAN 12$i XY",
          waybill: "TBL/KN/12/26/010$i",
          pickup: "Sample Store, Nassarawa, Kano",
          stops: const [
            "Sample Hospital, Fagge, Kano",
            "Sample Clinic, Fagge, Kano",
          ],
          stopItems: [
            [StopItem(type: "Family Planning (FP)", invoiceNo: "INV-1")],
            [StopItem(type: "Family Planning (FP)", invoiceNo: "INV-2")],
          ],
          startDate: start,
          stopsDate: done,
          createdAt: day,
        );
    c.allCustomerDeliveries.value = [
      trip(1),
      trip(2, start: day),
      trip(3, start: day, done: [day, null]),
      trip(4, start: day, done: [day, day]),
    ];
    c.allDeliveries.value = c.allCustomerDeliveries.toList();
  });

  testWidgets("sign in", (t) async {
    await show(t, "signin_desk", desk, const AuthScreen());
    await show(t, "signin_phone", phone, const AuthScreen());
    expect(find.text("Sign in"), findsWidgets);
  });

  testWidgets("control room", (t) async {
    await show(t, "control_desk", desk,
        shell(DashboardMode.dashboard, const DashboardScreen()));
    await show(t, "control_desk_dark", desk,
        shell(DashboardMode.dashboard, const DashboardScreen()),
        dark: true);
    await show(t, "control_phone", phone, const DashboardScreen());
    expect(find.text("Waiting to start"), findsOneWidget);
  });

  testWidgets("menu", (t) async {
    c.curDashboardIndex.value = DashboardMode.trips.index;
    await show(t, "menu_phone", phone,
        const Align(alignment: Alignment.topLeft, child: AppDrawer()));
    await show(t, "menu_small", const Size(72, 900),
        const AppDrawer(collapsed: true));
  });

  testWidgets("every master list opens", (t) async {
    for (final m in MasterType.values) {
      c.curMaster.value = m.index;
      await show(t, "master_${m.name}", desk,
          shell(DashboardMode.master, const MasterDataScreen()));
      expect(find.text(m.goesTo), findsOneWidget);
      expect(t.takeException(), isNull);
    }
    c.curMaster.value = MasterType.commodityTypes.index;
    await show(t, "master_phone", phone, const MasterDataScreen());
    await t.tap(find.text("Register"));
    await t.pump(const Duration(seconds: 1));
    expect(find.text("Enter a name first"), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
  });

  testWidgets("every form opens", (t) async {
    for (final title in [
      "Facilities", "Loading Points", "Location", "Vehicles", "Drivers", "Users"
    ]) {
      await show(t, "form_$title", const Size(440, 900), AddResource(title));
      expect(t.takeException(), isNull, reason: title);
    }
    await show(t, "form_driver_edit", const Size(440, 900),
        AddResource<Slugger>("Drivers", obj: c.allDrivers.first));
    expect(find.text("Reset PIN"), findsOneWidget);
  });

  testWidgets("a commodity can be picked on a new trip", (t) async {
    const size = Size(440, 1100);
    await show(t, "form_trip", size, AddResource<Delivery>("Trips"));
    expect(find.text("Select commodity"), findsOneWidget);

    // From the field itself.
    await t.tap(find.text("Select commodity"));
    await t.pumpAndSettle();
    await t.tap(find.text("Family Planning (FP)"));
    await t.pumpAndSettle();
    expect(find.text("Select commodity"), findsNothing);
    expect(find.text("Family Planning (FP)"), findsOneWidget);

    // From the list behind "Manage commodity types".
    await show(t, "form_trip_again", size, AddResource<Delivery>("Trips"));
    await t.tap(find.text("Manage commodity types"));
    await t.pumpAndSettle();
    expect(find.text("Tap a name to use it for Facility 1"), findsOneWidget);
    await t.tap(find.text("Drug Revolving Fund (DRF)"));
    await t.pumpAndSettle();
    expect(find.text("Commodity Types"), findsNothing);
    expect(find.text("Drug Revolving Fund (DRF)"), findsOneWidget);
    if (shots) {
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile("shots/form_trip_picked.png"));
    }
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
  });

  testWidgets("trips", (t) async {
    await show(
      t,
      "trips_desk",
      desk,
      shell(
        DashboardMode.trips,
        ResourceHistoryDesktopPage<Delivery>("Trips", c.allCustomerDeliveries),
      ),
    );
    await show(
      t,
      "tickets_phone",
      phone,
      ListView(children: [
        for (final d in c.allCustomerDeliveries) DeliveryInfo(d),
      ]),
    );
    expect(find.text("ON THE ROAD"), findsNWidgets(2));
    await show(t, "waybill_phone", const Size(412, 1500),
        WaybillDetailPage(c.allCustomerDeliveries[2]));
    await show(t, "driver_bar", const Size(300, 90),
        Center(child: BottomNavBar()));
  });

  testWidgets("the whole waybill fits the picture, on any screen", (t) async {
    await show(t, "waybill_desk", const Size(1920, 1400),
        WaybillDetailPage(c.allCustomerDeliveries[0]));
    final sheet = t.getSize(find
        .ancestor(
            of: find.text("Precise. Progressive. People."),
            matching: find.byType(RepaintBoundary))
        .first);
    expect(sheet.width, lessThanOrEqualTo(680));
    for (final s in [sheet, const Size(396, 1100), const Size(680, 3000)]) {
      final r = captureRatio(s);
      expect(s.width * r, lessThanOrEqualTo(4000));
      expect(s.height * r, lessThanOrEqualTo(4000));
      expect(r, greaterThanOrEqualTo(1));
    }
  });

  testWidgets("live tracking", (t) async {
    final fleet = Get.find<LiveFleet>();
    LivePosition at(int id, double lat, double lng, Duration age) =>
        LivePosition(
          deliveryId: id,
          at: LatLng(lat, lng),
          seen: DateTime.now().subtract(age),
          driver: "Sample Driver $id",
          waybill: "TBL/KN/12/26/010$id",
          speed: 12,
        );
    fleet.positions.value = {
      2: at(2, 11.2, 7.9, const Duration(seconds: 20)),
      3: at(3, 9.6, 8.4, const Duration(minutes: 40)),
    };
    c.trackingFocusDelivery.value = c.allCustomerDeliveries[1];
    await show(t, "tracking_desk", desk,
        shell(DashboardMode.tracking, const TrackingScreen()));
    fleet.trail.value = [
      const LatLng(11.9, 8.5),
      const LatLng(11.6, 8.3),
      const LatLng(11.2, 7.9),
    ];
    await t.pump(const Duration(seconds: 1));
    expect(find.text("43 km/h, just now"), findsWidgets);
    expect(find.text("Last seen 40 min ago"), findsWidgets);
    expect(find.text("Sample"), findsWidgets);
    await t.pumpWidget(const SizedBox());
    fleet.reset();
    // The route lookups of the page give up.
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets("the driver is told about sharing", (t) async {
    final tracker = Get.find<TripTracker>();
    await show(t, "start_trip", const Size(412, 420),
        StartTripSheet(c.allCustomerDeliveries[0]));
    tracker.state.value = TrackerState.notAllowed;
    await show(t, "driver_banner", const Size(412, 160), const TrackingBanner());
    expect(find.text("Share my location"), findsOneWidget);
    tracker.state.value = TrackerState.idle;
    await t.pump();
    expect(find.text("Share my location"), findsNothing);
  });

  test("only readings that say something are kept", () {
    bool keep(double m, int s, double a) => worthKeeping(
        metres: m, since: Duration(seconds: s), accuracy: a);
    expect(keep(300, 10, 8), isTrue);
    expect(keep(8, 10, 8), isFalse);
    expect(keep(40, 10, 60), isFalse, reason: "within the GPS error");
    expect(keep(0, 130, 8), isTrue, reason: "sign of life");
    expect(keep(5000, 10, 900), isFalse, reason: "a wild guess");
  });

  test("a spreadsheet is recognised and put in place", () {
    const csv = "KANO STATE HEALTH FACILITIES 2026,,,,\n"
        ",,,,\n"
        "S/N,Name of Health Facility,LGA,Phone No,GPS Coordinates\n"
        "1,Sample Hospital,Fagge,8030000001,\"12.0, 8.52\"\n"
        "2,New General Hospital,Nasarawa,08030000002,\n"
        "3,New Health Post,Kumbotsoo,,\n"
        "4,New Health Post,Kumbotso,,\n"
        "5,,Fagge,,\n";
    final plan = ImportPlan(
        readSpreadsheet("facilities.csv", utf8.encode(csv)), importContext(c));
    final sheet = plan.sheets.single;
    expect(sheet.kind, ImportKind.facilities);
    expect(sheet.rows.map((r) => r.state), [
      RowState.exists, RowState.ready, RowState.ready, RowState.exists, //
      RowState.problem,
    ]);
    final places = plan.toJson()["locations"] as List;
    expect(places.first, containsPair("state", "Kano"));
    expect(places.first, containsPair("type", "Hospital"));
    expect(places.last, containsPair("lga", "Kumbotso"));
    expect(sheet.rows.last.line, 8);
  });

  test("vehicles find a driver who is in the same file", () {
    final plan = ImportPlan([
      const SheetData("Fleet", [
        ["Vehicle Reg No", "Make/Model", "Assigned Driver"],
        ["KAN 555 AA", "Toyota Hilux", "Musa Sample"],
        ["kan-123-xy", "Bus", ""],
      ]),
      const SheetData("Drivers", [
        ["Driver Name", "GSM Number", "Email"],
        ["Musa Sample", "2348031112222", "not-an-email"],
        ["Sample Driver 1", "8000000001", ""],
      ]),
      const SheetData("Notes", [
        ["Remember to call the office"],
      ]),
    ], importContext(c));
    expect(plan.sheets.map((s) => s.kind),
        [ImportKind.vehicles, ImportKind.people, null]);
    final body = plan.toJson();
    expect(body["vehicles"], hasLength(1));
    expect(body["vehicles"][0], containsPair("driver", "Musa Sample"));
    expect(body["vehicles"][0], containsPair("type", "Pickup"));
    expect(body["users"], hasLength(1));
    expect(body["users"][0], containsPair("phone", "08031112222"));
    expect(body["users"][0], containsPair("role", "driver"));
    expect(body["users"][0]["email"], isNull);
  });

  test("the template is read back as what it is", () {
    final sheets = readSpreadsheet(
        "t.xlsx", Uint8List.fromList(importTemplate()));
    final plan = ImportPlan(sheets, importContext(c));
    expect(plan.sheets.map((s) => s.kind).toSet(), ImportKind.values.toSet());
    expect(() => readSpreadsheet("a.xls", Uint8List.fromList([0xD0, 0xCF])),
        throwsA(contains("old Excel format")));
  });

  testWidgets("the import is shown before it is registered", (t) async {
    await show(t, "import_start", desk, const ImportScreen());
    final plan = ImportPlan([
      const SheetData("Facilities", [
        ["Facility", "Type", "LGA", "Remarks"],
        ["Sample Hospital", "Hospital", "Fagge", ""],
        ["Example Primary Health Centre", "Health Post", "Kumbotso", ""],
        ["Example General Hospital", "", "Tarauni", "new"],
        ["", "Clinic", "Fagge", ""],
      ]),
      const SheetData("Drivers", [
        ["Name", "Phone"],
        ["Example Driver", "8031112222"],
      ]),
    ], importContext(c));
    await show(t, "import_desk", desk, ImportScreen(plan: plan));
    expect(find.text("Register 3 records"), findsOneWidget);
    await show(t, "import_phone", phone, ImportScreen(plan: plan));
  });

  test("a record already registered is refused, but stays editable", () {
    final f = c.allLocation.first;
    String? facility(String name, {Slugger? obj}) => c.duplicateOf("Facilities",
        name: name, lga: "Fagge", state: "Kano", obj: obj);
    expect(facility(" sample hospital "), isNotNull);
    expect(facility("Sample Hospital", obj: f), isNull);
    expect(facility("Another"), isNull);
    expect(c.duplicateOf("Vehicles", name: "x", regno: "kan-123-xy"), isNotNull);
    expect(c.duplicateOf("Drivers", name: "x", phone: "+2348000000001"),
        contains("Sample Driver 1"));
  });

  test("own types join the standard ones", () async {
    expect(c.typeNames(CommodityType.vehicleKey), ["Bus", "Truck", "Pickup"]);
    expect(await c.addType(CommodityType.vehicleKey, " truck "),
        contains("already exists"));
    expect(await c.addType(CommodityType.facilityKey, "Loading Point"), isNotNull);
  });
}
