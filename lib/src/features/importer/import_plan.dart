import 'package:transborder_logistics/src/features/importer/spreadsheet.dart';
import 'package:transborder_logistics/src/global/model/user.dart';

/// What the rows of a sheet are.
enum ImportKind {
  facilities("Facilities"),
  loadingPoints("Loading points"),
  states("States"),
  vehicles("Vehicles"),
  people("Drivers and staff"),
  commodities("Commodity types");

  const ImportKind(this.label);
  final String label;
}

enum ImportField {
  name, type, state, lga, code, address, phone, email, lat, lng, gps, //
  regno, category, driver, role, location,
}

enum RowState { ready, exists, problem }

class ImportRow {
  ImportRow(this.line, this.values, this.state, this.note);

  /// The row number shown in Excel.
  final int line;
  final Map<ImportField, String> values;
  RowState state;

  /// Why it is not ready, or what was worked out for the user.
  String note;

  String operator [](ImportField f) => values[f] ?? "";
}

/// What is registered already.
class ImportContext {
  ImportContext({
    required this.lgas,
    this.states = const [],
    this.defaultState = "",
    this.facilityTypes = const [],
    this.vehicleTypes = const [],
    this.commodityTypes = const [],
    this.places = const [],
    this.people = const [],
    this.plates = const [],
  });

  /// Every state of the country with its LGAs.
  final Map<String, List<String>> lgas;
  final List<String> states, facilityTypes, vehicleTypes, commodityTypes, plates;
  final String defaultState;
  final List<Location> places;
  final List<User> people;
}

class ImportSheet {
  ImportSheet(this.data);
  final SheetData data;
  ImportKind? kind;
  int headerRow = -1;
  Map<ImportField, int> columns = {};
  List<ImportRow> rows = [];

  int count(RowState s) => rows.where((r) => r.state == s).length;
}

String _norm(String v) => v.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
String _tight(String v) => v.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

const _phoneWords = [
  "phone", "phonenumber", "phoneno", "contact", "contactnumber", "contactno",
  "contactphone", "mobile", "mobilenumber", "gsm", "gsmnumber", "telephone",
  "tel", "telno",
];
const _place = <ImportField, List<String>>{
  ImportField.state: ["state", "statename"],
  ImportField.lga: [
    "lga", "lgas", "lganame", "localgovernment", "localgovernmentarea",
    "localgovt", "localgovtarea",
  ],
  ImportField.code: ["code", "facilitycode", "sitecode", "hfcode"],
  ImportField.address: ["address", "facilityaddress", "streetaddress"],
  ImportField.phone: _phoneWords,
  ImportField.lat: ["latitude", "lat", "gpslatitude", "latitudegps"],
  ImportField.lng: ["longitude", "long", "lng", "lon", "gpslongitude"],
  ImportField.gps: [
    "gps", "coordinates", "coordinate", "gpscoordinates", "gpscoordinate",
    "latlong", "latlng", "latitudelongitude", "gpslocation",
  ],
};

/// The headings each kind of sheet uses. The first names of `name` say what the
/// sheet holds; plain "name" fits several kinds and says nothing.
const _words = <ImportKind, Map<ImportField, List<String>>>{
  ImportKind.facilities: {
    ImportField.name: [
      "facility", "facilities", "facilityname", "nameoffacility",
      "healthfacility", "healthfacilityname", "nameofhealthfacility",
      "healthfacilities", "hf", "hfname", "hospital", "hospitalname", "clinic",
      "clinicname", "site", "sitename", "name",
    ],
    ImportField.type: [
      "facilitytype", "type", "typeoffacility", "facilitylevel", "level",
    ],
    ..._place,
  },
  ImportKind.loadingPoints: {
    ImportField.name: [
      "loadingpoint", "loadingpointname", "nameofloadingpoint", "warehouse",
      "warehousename", "store", "storename", "depot", "depotname", "pickup",
      "pickuppoint", "pickuplocation", "name",
    ],
    ..._place,
  },
  ImportKind.states: {
    ImportField.name: ["state", "statename", "states", "name"],
    ImportField.code: ["code", "statecode", "abbreviation", "shortcode"],
  },
  ImportKind.vehicles: {
    ImportField.regno: [
      "regno", "registration", "registrationnumber", "registrationno",
      "regnumber", "platenumber", "plateno", "plate", "numberplate", "truckno",
      "trucknumber", "vehicleno", "vehiclenumber", "vehiclereg",
      "vehicleregno", "vehicleregistration", "vehicleplatenumber",
    ],
    ImportField.name: [
      "makemodel", "makeandmodel", "vehiclename", "vehicle", "vehiclemodel",
      "vehiclemake", "make", "model", "brand", "truck", "name",
    ],
    ImportField.type: ["vehicletype", "type", "typeofvehicle", "bodytype"],
    ImportField.category: ["category", "ownership", "ownedby"],
    ImportField.driver: [
      "driver", "drivername", "assigneddriver", "nameofdriver", "driversname",
    ],
  },
  ImportKind.people: {
    ImportField.name: [
      "driver", "drivername", "nameofdriver", "driversname", "staff",
      "staffname", "nameofstaff", "employeename", "username", "user",
      "fullname", "name", "names",
    ],
    ImportField.phone: _phoneWords,
    ImportField.email: ["email", "emailaddress", "mail"],
    ImportField.role: [
      "role", "accounttype", "position", "designation", "usertype", "jobtitle",
    ],
    ImportField.location: [
      "location", "state", "station", "base", "dutystation", "address",
    ],
  },
  ImportKind.commodities: {
    ImportField.name: [
      "commodity", "commodities", "commoditytype", "commoditytypes",
      "commodityname", "product", "productname", "item", "itemname", "name",
    ],
  },
};

const _required = <ImportKind, List<ImportField>>{
  ImportKind.facilities: [ImportField.name, ImportField.lga],
  ImportKind.loadingPoints: [ImportField.name, ImportField.lga],
  ImportKind.states: [ImportField.name, ImportField.code],
  ImportKind.vehicles: [ImportField.regno],
  ImportKind.people: [ImportField.name, ImportField.phone],
  ImportKind.commodities: [ImportField.name],
};

const _sheetHints = <ImportKind, List<String>>{
  ImportKind.facilities: ["facilit", "hospital", "clinic", "phc"],
  ImportKind.loadingPoints: ["loading", "warehouse", "depot", "store"],
  ImportKind.states: ["state"],
  ImportKind.vehicles: ["vehicle", "truck", "fleet", "bus"],
  ImportKind.people: ["driver", "staff", "user", "operator", "admin", "people"],
  ImportKind.commodities: ["commodit", "product", "item"],
};

/// Names that fit several kinds, so they are no evidence for one.
const _vague = {"name", "names", "fullname", "state", "states"};

Map<ImportField, int> _match(List<String> row, ImportKind kind) {
  final heads = row.map(_tight).toList();
  final out = <ImportField, int>{};
  _words[kind]!.forEach((field, words) {
    for (final w in words) {
      final at = heads.indexOf(w);
      if (at >= 0 && !out.containsValue(at)) {
        out[field] = at;
        return;
      }
    }
  });
  return out;
}

/// Finds the heading row and what the sheet holds. Files often start with a
/// title or a logo, so the headings may be some rows down.
void detect(ImportSheet sheet, {ImportKind? only}) {
  sheet
    ..kind = only
    ..headerRow = -1
    ..columns = {};
  final title = sheet.data.name.toLowerCase();
  var best = 0;
  final rows = sheet.data.rows;
  for (var r = 0; r < rows.length && r < 25; r++) {
    for (final kind in only == null ? ImportKind.values : [only]) {
      final cols = _match(rows[r], kind);
      if (!_required[kind]!.every(cols.containsKey)) continue;
      final hinted = _sheetHints[kind]!.any(title.contains);
      final head = _tight(rows[r][cols[ImportField.name] ?? cols[ImportField.regno]!]);
      final named = !_vague.contains(head);
      // A lone "Name" column could be anything.
      if (only == null &&
          kind == ImportKind.commodities &&
          !named &&
          !hinted) {
        continue;
      }
      final score = cols.length * 2 + (named ? 3 : 0) + (hinted ? 4 : 0);
      if (score > best) {
        best = score;
        sheet
          ..kind = kind
          ..headerRow = r
          ..columns = cols;
      }
    }
  }
}

/// 08030000001. Excel drops the first zero of a phone number.
String fixPhone(String raw) {
  final first = raw.split(RegExp(r'[,/;]')).first.trim();
  final digits = first.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 10 && RegExp(r'^[789]').hasMatch(digits)) {
    return "0$digits";
  }
  if (digits.length == 13 && digits.startsWith("234")) {
    return "0${digits.substring(3)}";
  }
  return digits.isEmpty ? "" : digits;
}

String phoneKey(String? v) {
  final d = (v ?? "").replaceAll(RegExp(r'\D'), '');
  return d.length > 10 ? d.substring(d.length - 10) : d;
}

/// True when one letter was added, left out or changed.
bool _oneOff(String a, String b) {
  if ((a.length - b.length).abs() > 1 || a.length < 5) return false;
  if (a.length > b.length) return _oneOff(b, a);
  var i = 0;
  while (i < a.length && a[i] == b[i]) {
    i++;
  }
  return a.length == b.length
      ? a.substring(i + 1 > a.length ? a.length : i + 1) ==
          b.substring(i + 1 > b.length ? b.length : i + 1)
      : a.substring(i) == b.substring(i + 1);
}

String? _closest(String value, Iterable<String> known) {
  final t = _tight(value);
  if (t.isEmpty) return null;
  for (final k in known) {
    if (_tight(k) == t) return k;
  }
  final near = known.where((k) => _oneOff(t, _tight(k))).toList();
  return near.length == 1 ? near.first : null;
}

String? _stateName(String raw, Iterable<String> known) {
  final v = raw.replaceAll(RegExp(r'\bstate\b', caseSensitive: false), '').trim();
  if (["fct", "abuja", "fctabuja"].contains(_tight(v))) {
    return known
        .where((k) => RegExp(r'fct|abuja|federalcapital').hasMatch(_tight(k)))
        .firstOrNull;
  }
  return _closest(v, known);
}

double? _coordinate(String raw, double limit) {
  final m = RegExp(r'-?\d+(\.\d+)?').firstMatch(raw.replaceAll(",", "."));
  final v = m == null ? null : double.tryParse(m.group(0)!);
  return v == null || v.abs() > limit ? null : v;
}

/// Turns the rows of every sheet into records, and says which are new.
class ImportPlan {
  ImportPlan(List<SheetData> data, this.context)
      : sheets = data
            .where((s) => s.rows.any((r) => r.any((c) => c.isNotEmpty)))
            .map(ImportSheet.new)
            .toList() {
    for (final s in sheets) {
      detect(s);
    }
    build();
  }

  final List<ImportSheet> sheets;
  final ImportContext context;

  void setKind(ImportSheet sheet, ImportKind? kind) {
    if (kind == null) {
      sheet
        ..kind = null
        ..headerRow = -1
        ..columns = {};
    } else {
      detect(sheet, only: kind);
    }
    build();
  }

  int count(RowState s) => sheets.fold(0, (n, e) => n + e.count(s));

  /// Works out every row again. Done for all sheets together, because one may
  /// hold the drivers that another refers to.
  void build() {
    final seen = <String>{
      for (final p in context.places)
        "place|${_norm(p.name ?? "")}|${_norm(p.lga ?? "")}|${_norm(p.state ?? "")}",
      for (final s in context.states) "state|${_norm(s)}",
      for (final p in context.plates) "plate|${_tight(p)}",
      for (final c in context.commodityTypes) "commodity|${_norm(c)}",
      for (final u in context.people) ...[
        if (phoneKey(u.phone).isNotEmpty) "phone|${phoneKey(u.phone)}",
        if (_norm(u.email ?? "").isNotEmpty) "email|${_norm(u.email!)}",
      ],
    };
    // People first: vehicles look for their driver among them.
    final drivers = {
      for (final u in context.people)
        if (u.role == "driver") _norm(u.name ?? ""),
    };
    final order = [...sheets]..sort((a, b) =>
        (a.kind == ImportKind.people ? 0 : 1) -
        (b.kind == ImportKind.people ? 0 : 1));
    for (final sheet in order) {
      sheet.rows = [];
      final kind = sheet.kind;
      if (kind == null || sheet.headerRow < 0) continue;
      for (var i = sheet.headerRow + 1; i < sheet.data.rows.length; i++) {
        final cells = sheet.data.rows[i];
        final v = {
          for (final c in sheet.columns.entries)
            c.key: _clip(cells.elementAtOrNull(c.value) ?? ""),
        };
        if (v.values.every((e) => e.isEmpty)) continue;
        final row = ImportRow(i + 1, v, RowState.ready, "");
        final keys = switch (kind) {
          ImportKind.facilities => _placeRow(row, loading: false),
          ImportKind.loadingPoints => _placeRow(row, loading: true),
          ImportKind.states => _stateRow(row),
          ImportKind.vehicles => _vehicleRow(row, drivers),
          ImportKind.people => _personRow(row, sheet.data.name),
          ImportKind.commodities => _commodityRow(row),
        };
        if (row.state == RowState.ready) {
          if (keys.any(seen.contains)) {
            row
              ..state = RowState.exists
              ..note = "Already registered, or twice in this file";
          } else {
            seen.addAll(keys);
            if (kind == ImportKind.people && row[ImportField.role] == "driver") {
              drivers.add(_norm(row[ImportField.name]));
            }
          }
        }
        sheet.rows.add(row);
      }
    }
  }

  static String _clip(String v) {
    final t = v.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length > 250 ? t.substring(0, 250) : t;
  }

  static List<String> _problem(ImportRow row, String why) {
    row
      ..state = RowState.problem
      ..note = why;
    return const [];
  }

  List<String> _placeRow(ImportRow row, {required bool loading}) {
    final v = row.values;
    if (row[ImportField.name].length < 3) {
      return _problem(row, "The name is missing");
    }
    if (row[ImportField.lga].isEmpty) return _problem(row, "The LGA is missing");
    final notes = <String>[];

    final typed = row[ImportField.state];
    var state = typed.isEmpty ? null : _stateName(typed, context.lgas.keys);
    if (typed.isNotEmpty && state == null) {
      return _problem(row, "\"$typed\" is not a state");
    }
    if (state == null) {
      final having = [
        for (final e in context.lgas.entries)
          if (_closest(row[ImportField.lga], e.value) != null) e.key,
      ];
      state = having.contains(context.defaultState)
          ? context.defaultState
          : having.length == 1
              ? having.first
              : null;
      if (state == null) return _problem(row,
            "\"${row[ImportField.lga]}\" does not say which state. Add a State column");
      notes.add("State taken from the LGA");
    }
    v[ImportField.state] = state;

    final lga = _closest(row[ImportField.lga], context.lgas[state] ?? const []);
    if (lga == null) {
      notes.add("\"${row[ImportField.lga]}\" is not a known LGA of $state");
    } else {
      v[ImportField.lga] = lga;
    }

    if (loading || _tight(row[ImportField.type]) == "loadingpoint") {
      v[ImportField.type] = "Loading Point";
    } else if (row[ImportField.type].isEmpty) {
      final name = row[ImportField.name].toLowerCase();
      v[ImportField.type] = RegExp(r'hospital|medical cent').hasMatch(name)
          ? "Hospital"
          : "Clinic";
      notes.add("Type taken from the name");
    } else {
      v[ImportField.type] =
          _known(row[ImportField.type], context.facilityTypes);
    }

    if (row[ImportField.gps].isNotEmpty) {
      final parts = row[ImportField.gps]
          .split(RegExp(r'[,;\s]+'))
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.length == 2) {
        v[ImportField.lat] = parts[0];
        v[ImportField.lng] = parts[1];
      }
    }
    final lat = _coordinate(row[ImportField.lat], 90);
    final lng = _coordinate(row[ImportField.lng], 180);
    if (lat == null || lng == null) {
      if (row[ImportField.lat].isNotEmpty || row[ImportField.gps].isNotEmpty) {
        notes.add("Coordinates could not be read");
      }
      v
        ..remove(ImportField.lat)
        ..remove(ImportField.lng);
    } else {
      v[ImportField.lat] = "$lat";
      v[ImportField.lng] = "$lng";
    }
    v[ImportField.phone] = fixPhone(row[ImportField.phone]);
    row.note = notes.join(". ");
    return [
      "place|${_norm(row[ImportField.name])}|${_norm(row[ImportField.lga])}|${_norm(state)}"
    ];
  }

  List<String> _stateRow(ImportRow row) {
    if (row[ImportField.name].isEmpty) {
      return _problem(row, "The name is missing");
    }
    final name = _stateName(row[ImportField.name], context.lgas.keys);
    if (name == null) {
      return _problem(row, "\"${row[ImportField.name]}\" is not a state");
    }
    row.values[ImportField.name] = name;
    if (row[ImportField.code].isEmpty) {
      row.values[ImportField.code] = stateCode(name);
    }
    return ["state|${_norm(name)}"];
  }

  List<String> _vehicleRow(ImportRow row, Set<String> drivers) {
    final v = row.values;
    if (_tight(row[ImportField.regno]).length < 3) {
      return _problem(row, "The plate number is missing");
    }
    final notes = <String>[];
    if (row[ImportField.type].isEmpty) {
      final name = row[ImportField.name].toLowerCase();
      v[ImportField.type] = RegExp(r'pick|hilux').hasMatch(name)
          ? "Pickup"
          : RegExp(r'truck|lorry|trailer').hasMatch(name)
              ? "Truck"
              : "Bus";
      notes.add("Type taken as ${v[ImportField.type]}");
    } else {
      v[ImportField.type] = _known(row[ImportField.type], context.vehicleTypes);
    }
    if (row[ImportField.name].isEmpty) {
      v[ImportField.name] = v[ImportField.type]!;
    }
    v[ImportField.category] =
        row[ImportField.category].toLowerCase().contains("commerc")
            ? "Commercial"
            : "TBL";
    final driver = row[ImportField.driver];
    if (driver.isNotEmpty && !drivers.contains(_norm(driver))) {
      v[ImportField.driver] = "";
      notes.add("Driver \"$driver\" is not registered, so left empty");
    }
    row.note = notes.join(". ");
    return ["plate|${_tight(row[ImportField.regno])}"];
  }

  List<String> _personRow(ImportRow row, String sheetName) {
    final v = row.values;
    if (row[ImportField.name].length < 3) {
      return _problem(row, "The name is missing");
    }
    v[ImportField.phone] = fixPhone(row[ImportField.phone]);
    if (row[ImportField.phone].length < 7) {
      return _problem(row, "The phone number is missing or not complete");
    }
    final notes = <String>[];
    final role = row[ImportField.role].toLowerCase();
    final sheet = sheetName.toLowerCase();
    // An admin only when the file says so.
    v[ImportField.role] = role.contains("admin")
        ? "admin"
        : role.contains("operator") ||
                (role.isEmpty &&
                    (sheet.contains("staff") || sheet.contains("operator")))
            ? "operator"
            : "driver";
    final email = row[ImportField.email];
    if (email.isNotEmpty &&
        !RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$').hasMatch(email)) {
      v[ImportField.email] = "";
      notes.add("\"$email\" is not an email address, so left empty");
    }
    final place = _stateName(row[ImportField.location], context.lgas.keys);
    if (place != null) v[ImportField.location] = place;
    row.note = notes.join(". ");
    return [
      "phone|${phoneKey(row[ImportField.phone])}",
      if (row[ImportField.email].isNotEmpty)
        "email|${_norm(row[ImportField.email])}",
    ];
  }

  List<String> _commodityRow(ImportRow row) {
    final name = row[ImportField.name];
    if (name.isEmpty) return _problem(row, "The name is missing");
    if (name.length > 120) return _problem(row, "The name is too long");
    return ["commodity|${_norm(name)}"];
  }

  static String _known(String raw, List<String> list) {
    final hit = list.where((e) => _norm(e) == _norm(raw)).firstOrNull ??
        (raw.length > 60 ? raw.substring(0, 60) : raw);
    return hit;
  }

  List<ImportRow> _ready(ImportKind kind) => [
        for (final s in sheets)
          if (s.kind == kind)
            ...s.rows.where((r) => r.state == RowState.ready),
      ];

  /// States used by a facility but not registered yet. Without them the new
  /// facilities would not show in the forms.
  List<String> get newStates {
    final known = {
      ...context.states.map(_norm),
      ..._ready(ImportKind.states).map((r) => _norm(r[ImportField.name])),
    };
    final out = <String>[];
    for (final r in [
      ..._ready(ImportKind.facilities),
      ..._ready(ImportKind.loadingPoints),
    ]) {
      if (known.add(_norm(r[ImportField.state]))) out.add(r[ImportField.state]);
    }
    return out;
  }

  /// Types used in the file that are not offered yet.
  List<(String, String)> get newTypes {
    final out = <(String, String)>[];
    void scan(ImportKind kind, String key, List<String> offered) {
      final known = {...offered.map(_norm), "loading point"};
      for (final r in _ready(kind)) {
        if (known.add(_norm(r[ImportField.type]))) {
          out.add((key, r[ImportField.type]));
        }
      }
    }

    scan(ImportKind.facilities, CommodityType.facilityKey, context.facilityTypes);
    scan(ImportKind.vehicles, CommodityType.vehicleKey, context.vehicleTypes);
    return out;
  }

  /// The body of POST /utils/import.
  Map<String, dynamic> toJson() {
    String? opt(String v) => v.isEmpty ? null : v;
    return {
      "states": [
        for (final r in _ready(ImportKind.states))
          {"name": r[ImportField.name], "code": r[ImportField.code]},
        for (final s in newStates) {"name": s, "code": stateCode(s)},
      ],
      "types": [
        for (final r in _ready(ImportKind.commodities))
          {"title": CommodityType.titleKey, "name": r[ImportField.name]},
        for (final (key, name) in newTypes) {"title": key, "name": name},
      ],
      "locations": [
        for (final r in [
          ..._ready(ImportKind.facilities),
          ..._ready(ImportKind.loadingPoints),
        ])
          {
            "name": r[ImportField.name],
            "state": r[ImportField.state],
            "lga": r[ImportField.lga],
            "type": r[ImportField.type],
            "code": opt(r[ImportField.code]),
            "address": opt(r[ImportField.address]),
            "phone": opt(r[ImportField.phone]),
            "lat": double.tryParse(r[ImportField.lat]) ?? 0,
            "lng": double.tryParse(r[ImportField.lng]) ?? 0,
          },
      ],
      "users": [
        for (final r in _ready(ImportKind.people))
          {
            "fullname": r[ImportField.name],
            "phone": r[ImportField.phone],
            "email": opt(r[ImportField.email]),
            "address": opt(r[ImportField.location]) ??
                opt(context.defaultState),
            "role": r[ImportField.role],
          },
      ],
      "vehicles": [
        for (final r in _ready(ImportKind.vehicles))
          {
            "name": r[ImportField.name],
            "regno": r[ImportField.regno],
            "type": r[ImportField.type],
            "category": r[ImportField.category],
            "driver": opt(r[ImportField.driver]),
          },
      ],
    };
  }
}

/// The usual two-letter code of a state, used in waybill numbers.
String stateCode(String state) {
  const codes = {
    "abia": "AB", "adamawa": "AD", "akwaibom": "AK", "anambra": "AN",
    "bauchi": "BA", "bayelsa": "BY", "benue": "BE", "borno": "BO",
    "crossriver": "CR", "delta": "DE", "ebonyi": "EB", "edo": "ED",
    "ekiti": "EK", "enugu": "EN", "gombe": "GO", "imo": "IM", "jigawa": "JI",
    "kaduna": "KD", "kano": "KN", "katsina": "KT", "kebbi": "KE",
    "kogi": "KO", "kwara": "KW", "lagos": "LA", "nasarawa": "NA",
    "nassarawa": "NA", "niger": "NI", "ogun": "OG", "ondo": "ON",
    "osun": "OS", "oyo": "OY", "plateau": "PL", "rivers": "RI",
    "sokoto": "SO", "taraba": "TA", "yobe": "YO", "zamfara": "ZA",
  };
  final t = _tight(state);
  return codes[t] ??
      (RegExp(r'fct|abuja|federalcapital').hasMatch(t)
          ? "FC"
          : t.padRight(2, "x").substring(0, 2).toUpperCase());
}
