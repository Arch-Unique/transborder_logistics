import 'dart:typed_data';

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

  /// Saved types, with ids so they can be removed.
  RxList<CommodityType> savedCommodityTypes = <CommodityType>[].obs;

  /// False when the saved list could not be loaded (backend not ready/offline).
  RxBool commodityTypesLoaded = false.obs;

  /// What the trip and VAR forms offer.
  List<String> get commodityTypeNames {
    if (!commodityTypesLoaded.value) return List.of(defaultCommodityTypes);
    final seen = <String>{};
    return savedCommodityTypes
        .map((e) => e.name)
        .where((n) => seen.add(n.toLowerCase()))
        .toList();
  }

  Future<void> fetchCommodityTypes() async {
    final c = await appRepo.getCommodityTypes();
    if (c == null) {
      commodityTypesLoaded.value = false;
      return;
    }
    if (c.isEmpty) {
      // First run: seed the previous fixed list so nobody loses their options.
      // From here on they are ordinary, removable entries.
      for (final n in defaultCommodityTypes) {
        try {
          await appRepo.addCommodityType(n);
        } catch (_) {}
      }
      final again = await appRepo.getCommodityTypes();
      if (again == null) {
        commodityTypesLoaded.value = false;
        return;
      }
      savedCommodityTypes.value = again;
    } else {
      savedCommodityTypes.value = c;
    }
    commodityTypesLoaded.value = true;
  }

  /// Returns an error message, or null on success.
  Future<String?> addCommodityType(String raw) async {
    final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return "Enter a commodity type";
    if (name.length > 120) return "Commodity type is too long";
    if (commodityTypeNames.any((e) => e.toLowerCase() == name.toLowerCase())) {
      return "\"$name\" already exists";
    }
    try {
      await appRepo.addCommodityType(name);
      await fetchCommodityTypes();
      if (!commodityTypesLoaded.value) {
        return "Saved, but the list could not be refreshed. Pull to refresh.";
      }
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> removeCommodityType(CommodityType t) async {
    try {
      await appRepo.deleteCommodityType(t.id);
      savedCommodityTypes.removeWhere((e) => e.id == t.id);
      return null;
    } catch (e) {
      return e.toString();
    }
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

  List<Location> get allFacilities {
    return allLocation
        .where(
          (loc) =>
              loc.facilityType == "Hospital" || loc.facilityType == "Clinic",
        )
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
