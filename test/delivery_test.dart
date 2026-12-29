import 'package:flutter_test/flutter_test.dart';
import 'package:transborder_logistics/src/global/model/user.dart';

Map<String, dynamic> trip([Map<String, dynamic> extra = const {}]) => {
      "id": 1,
      "waybill": "TBL-001",
      "driverid": 2,
      "ownerid": 1,
      "iscanceled": false,
      "createdat": "2026-12-29 08:00:00",
      "stops": '["Clinic A","Clinic A","Clinic B"]',
      ...extra,
    };

void main() {
  test('reads commodity lines per stop', () {
    final d = Delivery.fromJson(trip({
      "receiveremail": "r@x.ng",
      "stopitems":
          '[[{"type":"Vaccine","invoiceNo":"1"},{"type":"Bednets","invoiceNo":"2"}],[],[{"type":"Vaccine","invoiceNo":"3"}]]',
    }));
    expect(d.itemsForStop(0).map((e) => e.invoiceNo), ["1", "2"]);
    expect(d.itemsForStop(2).single.type, "Vaccine");
    expect(d.allCommodityTypes, ["Vaccine", "Bednets"]);
    expect(d.receiverEmail, "r@x.ng");
  });

  test('trips saved before this version still open', () {
    final d = Delivery.fromJson(
        trip({"commoditytype": "Vaccine", "invoiceno": "INV-9"}));
    expect(d.hasStopItems, isFalse);
    expect(d.itemsForStop(0).single.invoiceNo, "INV-9");
    expect(
        Delivery.fromJson(trip({"stopitems": "not json"})).stopItems, isEmpty);
  });

  test('a repeated facility is tracked by position', () {
    final d = Delivery.fromJson(trip({
      "startdate": "2026-01-01 09:00:00",
      "stopsdate": '["2026-01-01 10:00:00",null,null]',
    }));
    expect(d.pendingStopIndexes, [1, 2]);
    expect(d.isDelivered, isFalse);
    expect(Delivery.fromJson(trip()).pendingStopIndexes, [0, 1, 2]);
  });
}
