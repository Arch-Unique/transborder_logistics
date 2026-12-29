import 'dart:async';
import 'dart:typed_data';

import 'package:transborder_logistics/src/features/tracking/trip_tracker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:transborder_logistics/src/features/auth/controllers/excel.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/resource_history.dart';
import 'package:transborder_logistics/src/global/model/user.dart';
import 'package:transborder_logistics/src/global/ui/functions/ui_functions.dart';
import 'package:transborder_logistics/src/src_barrel.dart';
import 'package:transborder_logistics/src/global/services/barrel.dart';
import 'package:transborder_logistics/src/utils/constants/string/facilities.dart';

import '../repository/app_repo.dart';
import '../models/var_data.dart';

class DashboardController extends GetxController {
  RxList<User> allCustomers = <User>[].obs;
  RxList<User> allDrivers = <User>[].obs;
  RxList<User> allAdmins = <User>[].obs;
  RxList<User> allOperators = <User>[].obs;
  RxList<Vehicle> allVehicles = <Vehicle>[].obs;

  RxList<Delivery> allDeliveries = <Delivery>[].obs;
  RxList<Location> allLocation = <Location>[].obs;
  RxList<StateLocation> allStateLocations = <StateLocation>[].obs;
  RxList<Delivery> allCustomerDeliveries = <Delivery>[].obs;
  Rx<Delivery> currentDelivery = Delivery(createdAt: DateTime.now()).obs;
  Rx<Delivery?> trackingFocusDelivery = Rx<Delivery?>(null);
  RxString curLoc = "All".obs;
  RxList<VarRecord> allVarRecords = <VarRecord>[].obs;

  RxInt curPaginatorPage = 1.obs;
  RxInt curPaginatorTotal = 1.obs;
  RxInt curPaginatorTotalPages = 1.obs;
  RxInt curPaginatorRows = 10.obs;
  RxString curQuery = "".obs;
  RxInt curDashboardIndex = 0.obs;
  RxBool isSidebarCollapsed = false.obs;
  Rx<ResourceHistory> curResourceHistory = ResourceHistory(
    title: "Dashboard",
    filters: [],
    items: <Slugger>[],
  ).obs;

  RxInt curMode = 0.obs;
  Rx<Slugger> currentModel = User().obs;
  RxList<List<String>> curFilters = <List<String>>[].obs;
  RxInt currentModelIndex = 0.obs;
  final appRepo = Get.find<AppRepo>();
  final isLoading = false.obs;

  /// Why the driver's trips could not be loaded; empty when they were.
  final tripsError = "".obs;

  void resetApp() {
    allCustomers.clear();
    allDrivers.clear();
    allAdmins.clear();
    allOperators.clear();
    allVehicles.clear();
    allDeliveries.clear();
    allLocation.clear();
    allCustomerDeliveries.clear();
    allStateLocations.clear();
    allVarRecords.clear();
    tripsError.value = "";
    currentDelivery.value = Delivery(createdAt: DateTime.now());
    curLoc.value = "All";
    curPaginatorPage.value = 1;
    curPaginatorTotal.value = 1;
    curPaginatorTotalPages.value = 1;
    curPaginatorRows.value = 10;
    curQuery.value = "";
    curDashboardIndex.value = 0;
    curResourceHistory.value = ResourceHistory(
      title: "Dashboard",
      filters: [],
      items: [],
    );
    curMode.value = 0;
    curMaster.value = 0;
    managedTypes.clear();
    commodityTypesLoaded.value = false;
  }

  // ── Commodity types ──────────────────────────────────────────────────────
  /// Used only until the user's own list can be loaded, and to seed an empty
  /// list the first time. After that the saved list is the single source.
  static const defaultCommodityTypes = [
    "Drug Revolving Fund (DRF)",
    "Basic Health Care Provision Fund (BHCPF)",
    "Kano State Contributory Health Management Agency (KSCHMA)",
    "Maternal & Child Health Care (MNCH)",
    "Family Planning (FP)",
    "IMPACT Project",
  ];

  /// Always offered, because existing records use them. Commodity types have
  /// no fixed ones: their list is wholly the user's.
  static const standardTypes = {
    CommodityType.facilityKey: ["Hospital", "Clinic", "Warehouse"],
    CommodityType.vehicleKey: ["Bus", "Truck", "Pickup"],
    CommodityType.deliveryKey: ["Last Mile Delivery (LMD)", "Proxy Delivery"],
  };

  /// The names saved by the users, by list, with ids so they can be removed.
  final RxMap<String, List<CommodityType>> managedTypes =
      <String, List<CommodityType>>{}.obs;

  /// False when the saved lists could not be loaded.
  RxBool commodityTypesLoaded = false.obs;

  /// Which kind of record is open in Master data.
  RxInt curMaster = 0.obs;

  List<CommodityType> savedTypes(String key) => managedTypes[key] ?? const [];

  /// What the forms offer for one list.
  List<String> typeNames(String key) {
    final loaded = commodityTypesLoaded.value;
    final names = key == CommodityType.titleKey
        ? (loaded ? <String>[] : defaultCommodityTypes)
        : standardTypes[key]!;
    final seen = <String>{};
    return [...names, ...savedTypes(key).map((e) => e.name)]
        .where((n) => seen.add(n.toLowerCase()))
        .toList();
  }

  List<String> get commodityTypeNames => typeNames(CommodityType.titleKey);

  Future<void> fetchCommodityTypes() async {
    var lists = await appRepo.getManagedTypes();
    if (lists != null && !lists.containsKey(CommodityType.titleKey)) {
      // First run: seed the previous fixed list so nobody loses their options.
      // From here on they are ordinary, removable entries.
      for (final n in defaultCommodityTypes) {
        try {
          await appRepo.addManagedType(CommodityType.titleKey, n);
        } catch (_) {}
      }
      lists = await appRepo.getManagedTypes();
    }
    if (lists != null) managedTypes.value = lists;
    commodityTypesLoaded.value = lists != null;
  }

  /// Returns an error message, or null on success.
  Future<String?> addType(String key, String raw) async {
    final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return "Enter a name first";
    // Facility, vehicle and delivery types are stored on the record itself.
    final limit = key == CommodityType.titleKey ? 120 : 60;
    if (name.length > limit) return "Keep it under $limit letters";
    final same = name.toLowerCase();
    if (key == CommodityType.facilityKey && same == "loading point") {
      return "Loading points have their own list in Master data";
    }
    if (typeNames(key).any((e) => e.toLowerCase() == same)) {
      return "\"$name\" already exists";
    }
    try {
      await appRepo.addManagedType(key, name);
      await fetchCommodityTypes();
      if (!commodityTypesLoaded.value) {
        return "Saved, but the list could not be refreshed. Pull to refresh.";
      }
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> removeType(String key, CommodityType t) async {
    try {
      await appRepo.deleteManagedType(t.id);
      managedTypes[key] = savedTypes(key).where((e) => e.id != t.id).toList();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// The state a new record starts with.
  String get defaultState {
    if (curLoc.value != "All" && curLoc.value.isNotEmpty) return curLoc.value;
    final names = allActiveStateLocations.map((e) => e.name).toList();
    return names.contains("Kano") ? "Kano" : names.firstOrNull ?? "Kano";
  }

  /// Why this record can't be saved because it is already registered, or null.
  /// [obj] is the record being edited; it may keep its own values.
  String? duplicateOf(
    String title, {
    required String name,
    String email = "",
    String phone = "",
    String lga = "",
    String state = "",
    String regno = "",
    Slugger? obj,
  }) {
    String n(String? v) => (v ?? "").trim().toLowerCase();
    String tight(String? v) => n(v).replaceAll(RegExp(r'[^a-z0-9]'), '');
    // 0803… and +234803… are the same phone.
    String digits(String? v) {
      final d = (v ?? "").replaceAll(RegExp(r'\D'), '');
      return d.length > 10 ? d.substring(d.length - 10) : d;
    }

    switch (title.toLowerCase()) {
      case "facilities" || "loading points":
        // An old double entry must stay editable, so only a changed name counts.
        if (obj is Location &&
            n(obj.name) == n(name) &&
            n(obj.lga) == n(lga) &&
            n(obj.state) == n(state)) {
          return null;
        }
        final id = obj is Location ? obj.id : 0;
        final hit = allLocation.any((e) =>
            e.id != id &&
            n(e.name) == n(name) &&
            n(e.lga) == n(lga) &&
            n(e.state) == n(state));
        return hit ? "${name.trim()} is already registered in $lga" : null;
      case "vehicles":
        if (obj is Vehicle && tight(obj.regno) == tight(regno)) return null;
        final id = obj is Vehicle ? obj.id : 0;
        final hit = allVehicles
            .any((e) => e.id != id && tight(e.regno) == tight(regno));
        return hit ? "${regno.trim()} is already registered" : null;
      case "location":
        final id = obj is StateLocation ? obj.id : 0;
        final hit =
            allStateLocations.any((e) => e.id != id && n(e.name) == n(name));
        return hit ? "${name.trim()} is already registered" : null;
      case "users" || "drivers":
        if (obj is User &&
            digits(obj.phone) == digits(phone) &&
            n(obj.email) == n(email)) {
          return null;
        }
        final id = obj is User ? obj.id : 0;
        final hit = allCustomers.firstWhereOrNull((e) =>
            e.id != id &&
            ((digits(phone).isNotEmpty && digits(e.phone) == digits(phone)) ||
                (n(email).isNotEmpty && n(e.email) == n(email))));
        return hit == null
            ? null
            : "That phone or email already belongs to ${hit.name}";
    }
    return null;
  }

  /// Loads everything the admin screens need. One failing list does not stop
  /// the others, and keeps what it already had.
  Future<void> initApp() async {
    isLoading.value = true;
    Object? failure;
    final loads = <Future<void> Function()>[
      getAllCustomerDelivery,
      getAllCustomers,
      getLocations,
      getVehicles,
      getAllVarRecords,
      getStateLocations,
      fetchCommodityTypes,
    ];
    for (final load in loads) {
      try {
        await load();
      } catch (e) {
        failure ??= e;
      }
    }
    isLoading.value = false;
    if (failure != null) Ui.showError("Could not load everything: $failure");
  }

  void gotoNextPage() {
    //increase page
  }

  void gotoPreviousPage() {
    //decrease page
  }

  void gotoFirstPage() {
    //page = 1
  }

  void gotoLastPage() {
    //page = total
  }

  List<Delivery> get undeliveredDeliveries {
    return allDeliveries.where((delivery) => delivery.isNotDelivered).toList();
  }

  List<Delivery> get allUndeliveredDeliveries {
    return allCustomerDeliveries
        .where((delivery) => delivery.isNotDelivered)
        .toList();
  }

  /// Everything that is not a loading point, so own facility types count too.
  List<Location> get allFacilities {
    return allLocation
        .where((loc) => loc.facilityType != "Loading Point")
        .toList();
  }

  List<Location> get allLoadingPoints {
    return allLocation
        .where((loc) => loc.facilityType == "Loading Point")
        .toList();
  }

  List<User> get allUnavailableDrivers {
    return allDrivers
        .where((e) => allUndeliveredDeliveries.any((a) => a.driverId == e.id))
        .toList();
  }

  List<User> get allAvailableDrivers {
    return allDrivers
        .where((test) => !allUnavailableDrivers.contains(test))
        .toList();
  }

  List<StateLocation> get allActiveStateLocations {
    return allStateLocations
        .where((test) => test.isActive ?? false)
        .toList();
  }

  List<StateLocation> get allInactiveStateLocations {
    return allStateLocations
        .where((test) => !(test.isActive ?? false))
        .toList();
  }

  Future<bool> getLocations() async {
    final c = await appRepo.getLocations();
    if (curLoc.value != "All" && curLoc.value.isNotEmpty) {
      c.removeWhere((test) => !(test.state?.contains(curLoc.value) ?? false));
    }
    allLocation.value = c;
    if (c.isEmpty) return true;
    return true;
  }

    Future<bool> getStateLocations() async {
    final c = await appRepo.getStateLocations();
    allStateLocations.value = c;
    if (c.isEmpty) return true;
    return true;
  }

  Future<bool> getVehicles() async {
    final c = await appRepo.getVehicles();
    allVehicles.value = c;
    if (c.isEmpty) return true;
    return true;
  }

  Future<void> getAllVarRecords() async {
    try {
      final apiService = Get.find<DioApiService>();
      final res = await apiService.get("${AppUrls.varURL}?page=1&limit=0");
      if (res.statusCode != null &&
          res.statusCode! >= 200 &&
          res.statusCode! < 300) {
        final raw = res.data["data"];
        final list = raw['data'] as List;

        // Resolve display names using already-loaded lists
        allVarRecords.value = list.map((e) {
          final rec = VarRecord.fromJson(Map<String, dynamic>.from(e as Map));
          final driver = allDrivers.firstWhereOrNull(
            (u) => u.id == rec.driverid,
          );
          final vehicle = allVehicles.firstWhereOrNull(
            (v) => v.id == rec.vehicleid,
          );
          final origin = allLocation.firstWhereOrNull(
            (l) => l.id == rec.originid,
          );
          final dest = allLocation.firstWhereOrNull(
            (l) => l.id == rec.destinationid,
          );
          return VarRecord(
            id: rec.id,
            deliveryid: rec.deliveryid,
            driverid: rec.driverid,
            vehicleid: rec.vehicleid,
            originid: rec.originid,
            destinationid: rec.destinationid,
            joborderno: rec.joborderno,
            dateofarrival: rec.dateofarrival,
            temperaturerange: rec.temperaturerange,
            commodityDetails: rec.commodityDetails,
            temperatureMonitoring: rec.temperatureMonitoring,
            reverseLogistics: rec.reverseLogistics,
            signOff: rec.signOff,
            createdAt: rec.createdAt,
            driverName: driver?.name ?? '',
            vehicleName: vehicle != null
                ? '${vehicle.name ?? ''} (${vehicle.regno ?? ''})'
                : '',
            originName: origin?.desc ?? '',
            destinationName: dest?.desc ?? '',
            status: rec.status,
            deliveryComplete: rec.deliveryComplete,
            waybill: rec.waybill,
            
          );
        }).toList();
      }
    } catch (e) {
      print('VAR fetch error: $e');
    }
  }

  Future<bool> getCustomerDelivery() async {
    final List<Delivery> c;
    try {
      c = await appRepo.getCustomersDelivery();
      tripsError.value = "";
    } catch (e) {
      // Keep the trips already on screen: no network is not "no trips".
      tripsError.value = e.toString();
      return false;
    }

    allDeliveries.value = c;
    if (appRepo.appService.currentUser.value.role == "driver" &&
        Get.isRegistered<TripTracker>()) {
      unawaited(Get.find<TripTracker>().sync(c));
    }
    if (c.isEmpty) return true;
    _sortByDateTime(allDeliveries);
    return true;
  }

  Future<bool> startDelivery(int id) async {
    final dm = undeliveredDeliveries.where((test) => test.id == id).firstOrNull;
    if (dm == null) {
      return Ui.showError("An Error occurred, please try again");
    }
    return await appRepo.startDelivery(id, dm.waybill, dm.driverId);
  }

  /// Marks stop [i] of a trip as delivered, with its proof of delivery.
  ///
  /// Throws when the photo or signature cannot be uploaded, so a stop is never
  /// recorded as delivered without its proof.
  Future<bool> stopDelivery(
    int id,
    int i,
    String pic,
    String picName,
    String picContact,
    Uint8List sig,
  ) async {
    final dm = undeliveredDeliveries.where((test) => test.id == id).firstOrNull;
    if (dm == null) {
      return Ui.showError("An Error occurred, please try again");
    }
    var sd = List.from(dm.stopsDate);
    var oldPics = List.from(dm.picture);
    var oldrecv = List.from(dm.receiver);
    List<String?> ssd = [];
    List<String?> ops = [];
    List<List<String>?> ors = [];
    if (sd.isEmpty) {
      ssd = List.generate(dm.stops.length, (j) => null);
      ops = List.generate(dm.stops.length, (j) => null);
      ors = List.generate(dm.stops.length, (j) => null);
    } else {
      ssd = List.generate(dm.stops.length, (j) {
        try {
          return (sd[j] == null || sd[j] == "" || sd[j] == "null")
              ? null
              : DateFormat("yyyy-MM-dd HH:mm:ss").format(sd[j]);
        } catch (e) {
          return null;
        }
      });
      ops = List.generate(dm.stops.length, (j) {
        try {
          return (oldPics[j] == null ||
                  oldPics[j] == "" ||
                  oldPics[j] == "null")
              ? null
              : oldPics[j];
        } catch (e) {
          return null;
        }
      });
      ors = List.generate(dm.stops.length, (j) {
        try {
          return (oldrecv[j] == null ||
                  oldrecv[j] == "" ||
                  oldrecv[j] == "null")
              ? null
              : oldrecv[j];
        } catch (e) {
          return null;
        }
      });
    }
    List<String?> pics = List.from(ops);
    List<List<String>?> recvs = List.from(ors);

    final upic = await uploadImage(pic);
    if (upic == null) throw "Could not upload the photo. Please try again";
    final usig = await appRepo.uploadBytes(sig, filename: "signature.png");
    if (usig == null) throw "Could not upload the signature. Please try again";
    ssd[i] = DateFormat("yyyy-MM-dd HH:mm:ss").format(DateTime.now());
    pics[i] = upic;
    recvs[i] = [picName, picContact, usig];
    return await appRepo.stopDelivery(
      id,
      dm.waybill,
      dm.driverId,
      ssd,
      pics,
      recvs,
    );
  }

  Future<bool> resetPassword(String password) async {
    final c = await appRepo.resetPassword(password);

    return c;
  }

  Future<bool> getAllCustomerDelivery() async {
    final c = await appRepo.getAllCustomersDelivery();
    if (curLoc.value != "All" && curLoc.value.isNotEmpty) {
      c.removeWhere((test) => !test.stops.join(",").contains(curLoc.value));
    }
    allCustomerDeliveries.value = c;
    if (c.isEmpty) return true;
    _sortByDateTime(allCustomerDeliveries);
    return true;
  }

  Future<bool> getAllCustomers() async {
    allCustomers.value = await appRepo.getUsers();
    if (curLoc.value != "All" && curLoc.value.isNotEmpty) {
      allCustomers.removeWhere(
        (test) => !(test.location?.contains(curLoc.value) ?? true),
      );
    }
    allCustomers.removeWhere((test) => test.role == "customer");
    allDrivers.value = allCustomers
        .where((test) => test.role == "driver")
        .toList();
    allOperators.value = allCustomers
        .where((test) => test.role == "operator")
        .toList();
    allAdmins.value = allCustomers.where((test) => test.isAdmin).toList();
    return true;
  }

  void _sortByDateTime(List<Delivery> dlv) {
    dlv.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  //users
  Future<bool> addUser(
    String fullname,
    String email,
    String phone,
    String role,
    String address,
    String category, {
    String? truckno,
    String? image,
  }) async {
    if (image != null && image.isNotEmpty) {
      image = await uploadImage(image);
    }
    return await appRepo.addUser(
      fullname,
      address,
      phone,
      role,
      email,
      category,
      truckno: truckno,
      image: image,
    );
  }

  Future<bool> deleteUser(int id) async {
    return await appRepo.deleteUser(id);
  }

  Future<String?> uploadImage(String imagePath) async {
    return await appRepo.uploadPhoto(imagePath);
  }

  Future<bool> editUser(
    String fullname,
    String email,
    String phone,
    String role,
    String address,
    String category,
    int id, {
    String? truckno,
    String? image,
  }) async {
    if (image != null && image.isNotEmpty && UtilFunctions.isFile(image)) {
      image = await uploadImage(image);
    }
    return await appRepo.editUser(
      fullname,
      address,
      phone,
      role,
      id,
      email,
      category,
      truckno: truckno,
      image: image,
    );
  }

  //location
  Future<bool> addLocation(
    String name,
    String state,
    String lga,
    String type,
    String code,
    String address,
    String phone,
    double lat,
    double lng,
  ) async {
    return await appRepo.addLocation({
      "name": name,
      "state": state,
      "lga": lga,
      "type": type,
      "code": code,
      "address": address,
      "phone": phone,
      "lat": lat,
      "lng": lng,
    });
  }

  Future<bool> editLocation(
    String name,
    String state,
    String lga,
    String type,
    String code,
    String address,
    String phone,
    double lat,
    double lng,
    int id,
  ) async {
    return await appRepo.updateLocation({
      "name": name,
      "state": state,
      "lga": lga,
      "type": type,
      "code": code,
      "address": address,
      "phone": phone,
      "lat": lat,
      "lng": lng,
    }, id);
  }

  Future<bool> deleteLocation(int id) async {
    return await appRepo.deleteLocation(id);
  }

    //statelocation
  Future<bool> addStateLocation(
    String name,
    bool isActive,
    String code,
  ) async {
    return await appRepo.addStateLocation({
      "name": name,
      "isactive": isActive ? 1:0,
      "code": code,
    });
  }

  Future<bool> editStateLocation(
    String name,
    bool isActive,
    String code,
    int id,
  ) async {
    return await appRepo.updateStateLocation({
      "name": name,
      "isactive": isActive ? 1:0,
      "code": code,
    }, id);
  }

  Future<bool> deleteStateLocation(int id) async {
    return await appRepo.deleteStateLocation(id);
  }

  Future<bool> addDelivery(
    String waybill,
    List<String> loc,
    List<List<StopItem>> stopItems,
    int driver,
    int vehicle,
    String pickup,
    String truckno,
    String deliveryType,
    String receiverPhone,
    String receiverEmail,
  ) async {
    return await appRepo.addDelivery(
      waybill,
      driver,
      vehicle,
      loc,
      stopItems,
      pickup,
      truckno,
      deliveryType,
      receiverPhone,
      receiverEmail,
    );
  }

  Future<bool> deleteDelivery(int id) async {
    return await appRepo.deleteDelivery(id);
  }

  Future<bool> deleteVehicle(int id) async {
    return await appRepo.deleteVehicle(id);
  }

  Future<String> generateWayBill(StateLocation sl,String prefix) async {
    final lastId = await appRepo.getLastDeliveryID();
    final sd = DateFormat("MM/yy").format(DateTime.now());
    return "$prefix/${sl.code}/$sd/${(lastId + 1).toString().padLeft(4, "0")}";
  }

  Future changeLocation(String v) async {
    curLoc.value = v;
    await initApp();
  }

  Future exportData({List<Slugger>? items}) async {
    try {
      List<Slugger> allItems = items ?? curResourceHistory.value.items;
      final a = allItems[0];
      final f = await generateExcelReport(
        reportTitle:
            "Transborder Logistics ${curResourceHistory.value.title} Report",
        data: allItems
            .map((e) => Map.fromIterables(a.tableTitle, e.tableValue))
            .toList(),
        columnsToInclude: a.tableTitle,
        columnHeaders: Map.fromIterables(a.tableTitle, a.tableTitle),
      );
      if (f == null) {
        return Ui.showError("Failed to generate report");
      }
      return Ui.showInfo("Export saved to:\n$f");
    } catch (e) {
      Ui.showError("No data available to export");
    }
  }

  //filters
  void getFilters<T>(RxList<T> v, String s, String title) {
    if (title.toLowerCase() == "trips") {
      // if (s == "New") {
      //   v.value = List.from(
      //     allCustomerDeliveries
      //         .where((test) => !test.hasStarted && !test.isDelivered)
      //         .toList(),
      //   );
      // } else
      if (s == "In Progress") {
        v.value = List.from(
          allCustomerDeliveries.where((test) => test.isNotDelivered).toList(),
        );
      } else if (s == "Completed") {
        v.value = List.from(
          allCustomerDeliveries.where((test) => test.isDelivered).toList(),
        );
      } else if (s == "Cancelled") {
        v.value = List.from(
          allCustomerDeliveries.where((test) => test.isCanceled).toList(),
        );
      }
    } else if (title.toLowerCase() == "drivertrips") {
      // if (s == "New") {
      //   v.value = List.from(
      //     allDeliveries
      //         .where((test) => !test.hasStarted && !test.isDelivered)
      //         .toList(),
      //   );
      // } else
      if (s == "In Progress") {
        v.value = List.from(
          allDeliveries.where((test) => test.isNotDelivered).toList(),
        );
      } else if (s == "Completed") {
        v.value = List.from(
          allDeliveries.where((test) => test.isDelivered).toList(),
        );
      } else if (s == "Cancelled") {
        v.value = List.from(
          allDeliveries.where((test) => test.isCanceled).toList(),
        );
      }
    } else if (title.toLowerCase() == "users") {
      if (s == "Driver") {
        v.value = List.from(allDrivers);
      } else if (s == "Admin") {
        v.value = List.from(allAdmins);
      } else if (s == "Operator") {
        v.value = List.from(allOperators);
      }
    } else if (title.toLowerCase() == "drivers") {
      if (s == "Available") {
        v.value = List.from(allAvailableDrivers);
      } else if (s == "Busy") {
        v.value = List.from(allUnavailableDrivers);
      }
      // else if (s == "Inactive") {
      //   v.value = List.from(allDrivers);
      // }
    } else if (title.toLowerCase() == "facilities") {
      if (s == "Active") {
        v.value = List.from(allFacilities);
      } else if (s == "Inactive") {
        v.value = List.from(allFacilities);
      }
    } else if (title.toLowerCase() == "location") {
      if (s == "Active") {
        v.value = List.from(allActiveStateLocations);
      } else if (s == "Inactive") {
        v.value = List.from(allInactiveStateLocations);
      }
    } else if (title.toLowerCase() == "loading points") {
      if (s == "Active") {
        v.value = List.from(allLoadingPoints);
      } else if (s == "Inactive") {
        v.value = List.from(allLoadingPoints);
      }
    } else if (title.toLowerCase() == DashboardMode.varRecords.name.toLowerCase()) {
      if (s == "Pending") {
        v.value = List.from(
          allVarRecords.where((rec) => rec.status == 'pending').toList(),
        );
      } else if (s == "Trip Ended") {
        v.value = List.from(
          allVarRecords.where((rec) => rec.tripEnded).toList(),
        );
      } else if (s == "Closed") {
        v.value = List.from(
          allVarRecords.where((rec) => rec.isClosed).toList(),
        );
      } else if (s == "All") {
        v.value = List.from(allVarRecords);
      }
    }
    // v.refresh();
  }

  void refreshResource() {
    if (curResourceHistory.value.title == DashboardMode.trips.name) {
      curResourceHistory.value.items = allCustomerDeliveries;
    } else if (curResourceHistory.value.title == DashboardMode.users.name) {
      curResourceHistory.value.items = allCustomers;
    } else if (curResourceHistory.value.title == DashboardMode.drivers.name) {
      curResourceHistory.value.items = allDrivers;
    } else if (curResourceHistory.value.title == DashboardMode.location.name) {
      curResourceHistory.value.items = allStateLocations;
    } else if (curResourceHistory.value.title ==
        DashboardMode.facilities.name) {
      curResourceHistory.value.items = allFacilities;
    } else if (curResourceHistory.value.title == DashboardMode.pickups.name) {
      curResourceHistory.value.items = allLoadingPoints;
    } else if (curResourceHistory.value.title == DashboardMode.vehicles.name) {
      curResourceHistory.value.items = allVehicles;
    } else if (curResourceHistory.value.title ==
        DashboardMode.varRecords.name) {
      curResourceHistory.value.items = allVarRecords;
    } else {
      curResourceHistory.value.items = [];
    }
    curResourceHistory.refresh();
  }
}
