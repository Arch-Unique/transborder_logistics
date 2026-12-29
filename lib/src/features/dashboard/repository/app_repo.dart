import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:intl/intl.dart';
import 'package:transborder_logistics/src/global/services/barrel.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/src_barrel.dart';

import '../../../global/model/user.dart';
import 'package:dio/dio.dart' as d;

class AppRepo extends GetxController {
  final apiService = Get.find<DioApiService>();

  final appService = Get.find<AppService>();

  /// Returns true on success, throws the server's error message otherwise.
  ///
  /// The error interceptor turns failures into resolved responses, so a write
  /// that the backend rejected (duplicate email, validation, auth) arrives here
  /// as an ordinary response. Without this the caller just sees `false` and the
  /// UI reports success.
  bool _check(d.Response res) {
    if (res.statusCode!.isSuccess()) return true;
    final data = res.data;
    throw (data is Map && data["error"] != null)
        ? data["error"].toString()
        : (res.statusMessage ?? "Request failed");
  }

  Future<void> login(String email, String password) async {
    final res = await apiService.post(
      "${AppUrls.authURL}/login",
      data: {"email": email, "password": password, "userType": "user"},
      hasToken: false,
    );
    if (res.statusCode!.isSuccess()) {
      await appService.loginUser(
        res.data["data"]["jwt"],
        res.data["data"]["refresh"],
      );
    } else {
      throw res.data["error"];
    }
  }

  Future<User?> getUser() async {
    const uri = "${AppUrls.profileURL}/user/p";

    final res = await apiService.get(uri);
    if (res.statusCode!.isSuccess()) {
      final c = res.data["data"];
      User user = User.fromJson(c);
      return user;
    }

    return null;
  }

  Future<bool> forgotPassword(String email) async {
    const uri = "${AppUrls.authURL}/forgot-password";

    final res = await apiService.post(uri, data: {"email": email});

    if (res.statusCode!.isSuccess()) {
      return true;
    }

    return false;
  }

  Future<bool> resetPassword(String password) async {
    const uri = "${AppUrls.profileURL}/reset-password";

    final res = await apiService.post(uri, data: {"password": password});
    return _check(res);
  }

  Future<bool> startDelivery(int id, String a, int c) async {
    final uri = "${AppUrls.deliveryURL}/deliveries/driver/$id";

    final res = await apiService.patch(
      uri,
      data: {
        "startdate": DateFormat("yyyy-MM-dd HH:mm:ss").format(DateTime.now()),
        "waybill": a,
        "driverid": c,
      },
    );

    return _check(res);
  }

  Future<bool> stopDelivery(
    int id,
    String a,
    int c,
    List<String?> sd,
    List<String?> pics,
    List<List<String>?> recv,
  ) async {
    final uri = "${AppUrls.deliveryURL}/deliveries/driver/$id";

    final res = await apiService.patch(
      uri,
      data: {
        "stopsdate": sd,
        "waybill": a,
        "driverid": c,
        "picture": pics,
        "receiver": recv
      },
    );

    return _check(res);
  }

  Future<String?> uploadPhoto(String imagePath) async {
    // XFile reads real paths and the blob: URLs browsers hand out.
    return uploadBytes(
      await XFile(imagePath).readAsBytes(),
      filename: imagePath.split('/').last,
    );
  }

  /// Uploads an image and returns its stored name, or null when it failed.
  Future<String?> uploadBytes(
    Uint8List bytes, {
    String filename = "image.png",
  }) async {
    final res = await apiService.post(
      "/upload/upload",
      data: d.FormData.fromMap({
        'type': 2,
        'file': d.MultipartFile.fromBytes(bytes, filename: filename),
      }),
    );

    if (res.statusCode!.isSuccess()) {
      return res.data["data"];
    }
    return null;
  }

  Future<bool> addUser(
    String name,
    String location,
    String phone,
    String role,
    String email,
    String category, {
    String? truckno,String? image
  }) async {
    const uri = "${AppUrls.profileURL}/user";
    final res = await apiService.post(
      uri,
      data: {
        "fullname": name,
        "address": location,
        "phone": phone,
        "role": role,
        "email": email,
        "truckno": truckno,
        // `category` is a MySQL enum; sending "" fails with
        // "Data truncated for column 'category'". Omit it so the
        // column default (TBL) applies instead.
        if (category.isNotEmpty) "category": category,
        if (image != null || (image?.isEmpty ?? false)) "image": image
      },
    );
    return _check(res);
  }

  Future<bool> editUser(
    String name,
    String location,
    String phone,
    String role,
    int id,
    String email,String category, {
    String? truckno,String? image
  }) async {
    final uri = "${AppUrls.profileURL}/user/$id";

    final res = await apiService.patch(
      uri,
      data: {
        "fullname": name,
        "address": location,
        "phone": phone,
        "role": role,
        "truckno": truckno,
        "email": email,
        // Same enum guard as addUser — an empty value would be rejected
        // outright, so leave the existing category untouched instead.
        if (category.isNotEmpty) "category": category,
        if (image != null || (image?.isEmpty ?? false)) "image": image
      },
    );
    return _check(res);
  }

  Future<bool> updateFCM(String fcm) async {
    final uri = "${AppUrls.profileURL}/user/${appService.currentUser.value.id}";

    final res = await apiService.patch(uri, data: {"fcmtoken": fcm});
    // Background token registration — never surface this to the user.
    return res.statusCode!.isSuccess();
  }

  /// The user signs in with 0000 again and has to choose a new PIN.
  Future<bool> resetPin(int id) async {
    final res = await apiService.post(
      "${AppUrls.profileURL}/user/$id/reset-pin",
      data: {},
    );
    return _check(res);
  }

  Future<bool> deleteUser(int id) async {
    final uri = "${AppUrls.profileURL}/user/$id";

    final res = await apiService.delete(uri);
    return _check(res);
  }

  Future<List<User>> getUsers({String? id}) async {
    final uri =
        "${AppUrls.profileURL}/user${id == null ? "?page=1&pageSize=0" : "/$id"}";

    final res = await apiService.get(uri);
    _check(res);
    final c = res.data["data"]["data"] as List;
    return c.map<User>((e) => User.fromJson(e)).toList();
  }

  Future<List<Delivery>> getCustomersDelivery() async {
    const uri = "${AppUrls.profileURL}/delivery";

    final res = await apiService.get(uri);
    _check(res);
    List<Delivery> delivery = [];
    if (res.statusCode!.isSuccess()) {
      final c = res.data["data"]["data"] as List;
      delivery.addAll(c.map<Delivery>((e) => Delivery.fromJson(e)));
      return delivery;
    }
    return delivery;
  }

  Future<int> getLastDeliveryID() async {
    const uri = "${AppUrls.deliveryURL}/last";

    final res = await apiService.get(uri);
    // Falling back to 0 here would hand out a waybill number already in use.
    _check(res);
    return res.data["data"] as int;
  }

  Future<bool> addLocation(
    Map<String, dynamic> data,
  ) async {
    const uri = "${AppUrls.utilsURL}/location";

    final res = await apiService.post(
      uri,
      data: data
    );
    return _check(res);
  }

  Future<bool> updateLocation(
    
    Map<String, dynamic> data,
    int id,
  ) async {
    final uri = "${AppUrls.utilsURL}/location/$id";

    final res = await apiService.patch(
      uri,
      data: data
    );
    return _check(res);
  }

  Future<bool> deleteLocation(int id) async {
    final uri = "${AppUrls.utilsURL}/location/$id";

    final res = await apiService.delete(uri);
    return _check(res);
  }

  Future<List<Location>> getLocations() async {
    const uri = "${AppUrls.utilsURL}/location?page=1&pageSize=0";

    final res = await apiService.get(uri);
    _check(res);
    List<Location> locations = [];
    if (res.statusCode!.isSuccess()) {
      final c = res.data["data"]["data"] as List;
      locations.addAll(c.map<Location>((e) => Location.fromJson(e)));
      return locations;
    }
    return locations;
  }

   Future<bool> addStateLocation(
    Map<String, dynamic> data,
  ) async {
    const uri = "${AppUrls.utilsURL}/statelocation";

    final res = await apiService.post(
      uri,
      data: data
    );
    return _check(res);
  }

  Future<bool> updateStateLocation(
    
    Map<String, dynamic> data,
    int id,
  ) async {
    final uri = "${AppUrls.utilsURL}/statelocation/$id";

    final res = await apiService.patch(
      uri,
      data: data
    );
    return _check(res);
  }

  Future<bool> deleteStateLocation(int id) async {
    final uri = "${AppUrls.utilsURL}/statelocation/$id";

    final res = await apiService.delete(uri);
    return _check(res);
  }

  Future<List<StateLocation>> getStateLocations() async {
    const uri = "${AppUrls.utilsURL}/statelocation?page=1&pageSize=0";

    final res = await apiService.get(uri);
    _check(res);
    List<StateLocation> locations = [];
    if (res.statusCode!.isSuccess()) {
      final c = res.data["data"]["data"] as List;
      locations.addAll(c.map<StateLocation>((e) => StateLocation.fromJson(e)));
      return locations;
    }
    return locations;
  }

  /// Fields shared by create and edit.
  ///
  /// `stops` stays a flat list of facility names (the driver flow, VAR and the
  /// filters all index into it). The commodity lines for each stop go in
  /// `stopitems`, index-aligned with `stops`. `commoditytype` / `invoiceno`
  /// are still filled in as comma-joined summaries so exports, search and any
  /// older client keep working.
  Map<String, dynamic> _tripPayload(
    String waybill,
    List<String> stops,
    List<List<StopItem>> stopItems,
    int driver,
    int vehicle,
    String pickup,
    String truckno,
    String deliveryType,
    String receiverPhone,
    String receiverEmail,
  ) {
    String clip(String v) => v.length > 255 ? v.substring(0, 255) : v;
    final all = stopItems.expand((e) => e).where((e) => !e.isEmpty).toList();
    final types = <String>[];
    for (final e in all) {
      if (e.type.isNotEmpty && !types.contains(e.type)) types.add(e.type);
    }
    return {
      "waybill": waybill,
      "driverid": driver,
      "vehicleid": vehicle,
      "ownerid": appService.currentUser.value.id,
      "stops": stops,
      "stopitems": stopItems
          .map((l) => l.where((e) => !e.isEmpty).map((e) => e.toJson()).toList())
          .toList(),
      "pickup": pickup,
      "truckno": truckno,
      "commoditytype": clip(types.join(", ")),
      "invoiceno": clip(
        all.map((e) => e.invoiceNo).where((e) => e.isNotEmpty).join(", "),
      ),
      "deliverytype": deliveryType,
      "receiverphone": receiverPhone,
      "receiveremail": receiverEmail.trim(),
    };
  }

  Future<bool> addDelivery(
    String waybill,
    int driver,
    int vehicle,
    List<String> stops,
    List<List<StopItem>> stopItems,
    String pickup,
    String truckno,
    String deliveryType,
    String receiverPhone,
    String receiverEmail,
  ) async {
    const uri = "${AppUrls.deliveryURL}/deliveries";

    final data = _tripPayload(waybill, stops, stopItems, driver, vehicle,
        pickup, truckno, deliveryType, receiverPhone, receiverEmail);
    // Nothing to store -> leave the column out rather than send "".
    if (receiverEmail.trim().isEmpty) data.remove("receiveremail");

    final res = await apiService.post(uri, data: data);
    return _check(res);
  }

  Future<bool> updateDelivery(
    String waybill,
    List<String> stops,
    List<List<StopItem>> stopItems,
    int driver,
    int vehicle,
    String pickup,
    String truckno,
    String deliveryType,
    String receiverPhone,
    String receiverEmail,
    int id,
  ) async {
    final uri = "${AppUrls.deliveryURL}/deliveries/admin/$id";

    // On edit an empty email is sent as-is so it can be cleared.
    final res = await apiService.patch(
      uri,
      data: _tripPayload(waybill, stops, stopItems, driver, vehicle, pickup,
          truckno, deliveryType, receiverPhone, receiverEmail),
    );
    return _check(res);
  }

  Future<bool> cancelDelivery(
    String waybill,
    int driver,
    int id,
  ) async {
    final uri = "${AppUrls.deliveryURL}/deliveries/admin/$id";

    final res = await apiService.patch(
      uri,
      data: {
        "waybill": waybill,
        "driverid": driver,
        "iscanceled": true
      },
    );
    return _check(res);
  }

  Future<bool> deleteDelivery(int id) async {
    final uri = "${AppUrls.deliveryURL}/deliveries/$id";

    final res = await apiService.delete(uri);
    return _check(res);
  }

  Future<List<Delivery>> getAllCustomersDelivery() async {
    const uri = "${AppUrls.deliveryURL}/deliveries?page=1&pageSize=0";

    final res = await apiService.get(uri);
    _check(res);
    List<Delivery> delivery = [];
    if (res.statusCode!.isSuccess()) {
      final c = res.data["data"]["data"] as List;
      delivery.addAll(c.map<Delivery>((e) => Delivery.fromJson(e)));
      return delivery;
    }
    return delivery;
  }

  Future<List<Vehicle>> getVehicles() async {
    const uri = "${AppUrls.utilsURL}/vehicle?page=1&pageSize=0";

    final res = await apiService.get(uri);
    _check(res);
    List<Vehicle> vehicles = [];
    if (res.statusCode!.isSuccess()) {
      final c = res.data["data"]["data"] as List;
      vehicles.addAll(c.map<Vehicle>((e) => Vehicle.fromJson(e)));
      return vehicles;
    }
    return vehicles;
  }

  Future<bool> addVehicle(
    String name,
    String regno,
    String type,
    bool isActive, String category,{
    String? driver,String?  image,
    int? driverid,
  }) async {
    const uri = "${AppUrls.utilsURL}/vehicle";
    if (image != null && image.isNotEmpty) {
      image = await uploadPhoto(image);
    }

    final res = await apiService.post(
      uri,
      data: {
        "name": name,
        "regno": regno,
        "type": type,
        "isactive": isActive,
"category": category,
        if (image != null || (image?.isEmpty ?? false)) "image": image,
        if (driver != null) "driver": driver,
        if (driverid != null) "driverid": driverid,
      },
    );
    return _check(res);
  }

  Future<bool> updateVehicle(
    String name,
    String regno,
    String type,
    bool isActive,
    String category,
    int id, {
    String? driver,String?  image,
    int? driverid,
  }) async {
    final uri = "${AppUrls.utilsURL}/vehicle/$id";
    if (image != null && image.isNotEmpty && UtilFunctions.isFile(image)) {
      image = await uploadPhoto(image);
    }

    final res = await apiService.patch(
      uri,
      data: {
        "name": name,
        "regno": regno,
        "type": type,
        "isactive": isActive,
"category": category,

        if (image != null || (image?.isEmpty ?? false)) "image": image,
        // if (driver != null) 
        "driver": driver,
        // if (driverid != null) 
        "driverid": driverid,
      },
    );
    return _check(res);
  }

  Future<bool> deleteVehicle(int id) async {
    final uri = "${AppUrls.utilsURL}/vehicle/$id";

    final res = await apiService.delete(uri);
    return _check(res);
  }

  // ── Commodity types (user-managed, one `appinfos` row each) ───────────────

  /// Returns the saved commodity types, or null when they could not be loaded
  /// (so the caller can tell "none yet" apart from "backend unreachable").
  Future<Map<String, List<CommodityType>>?> getManagedTypes() async {
    try {
      final res = await apiService.get("${AppUrls.utilsURL}/appinfos?page=1&pageSize=0");
      if (!res.statusCode!.isSuccess()) return null;
      var data = res.data["data"];
      if (data is Map) data = data["data"];
      if (data is! List) return null;
      final lists = <String, List<CommodityType>>{};
      for (final e in data.whereType<Map>()) {
        final name =
            (e["stringValue"] ?? e["stringvalue"] ?? "").toString().trim();
        if (name.isEmpty) continue;
        lists
            .putIfAbsent(e["title"].toString(), () => [])
            .add(CommodityType((e["id"] as num).toInt(), name));
      }
      return lists;
    } catch (_) {
      return null;
    }
  }

  /// Registers what a spreadsheet holds. The server does all of it or nothing.
  Future<Map> importMasterData(Map<String, dynamic> body) async {
    final res = await apiService.post("${AppUrls.utilsURL}/import", data: body);
    _check(res);
    return res.data["data"] as Map;
  }

  Future<bool> addManagedType(String key, String name) async {
    final res = await apiService.post(
      "${AppUrls.utilsURL}/appinfos",
      data: {"title": key, "stringValue": name},
    );
    return _check(res);
  }

  Future<bool> deleteManagedType(int id) async {
    final res = await apiService.delete("${AppUrls.utilsURL}/appinfos/$id");
    return _check(res);
  }

  // ── VAR Module Endpoints ───────────────────────────────────────────────────

  Future<bool> createVar(Map<String, dynamic> data) async {
    const uri = "${AppUrls.varURL}/create";
    final res = await apiService.post(uri, data: data);
    return _check(res);
  }

  Future<bool> updateVar(int id, Map<String, dynamic> data) async {
    final uri = "${AppUrls.varURL}/$id";
    final res = await apiService.patch(uri, data: data);
    return _check(res);
  }

  Future<bool> closeVar(int id) async {
    final uri = "${AppUrls.varURL}/$id/close";
    final res = await apiService.patch(uri, data: {});
    return _check(res);
  }
}
