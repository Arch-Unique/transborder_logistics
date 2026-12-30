import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:transborder_logistics/src/features/dashboard/controllers/dashboard_controller.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/drawer.dart';
import 'package:transborder_logistics/src/features/dashboard/views/shared.dart';
import 'package:transborder_logistics/src/features/importer/import_screen.dart';
import 'package:transborder_logistics/src/global/model/barrel.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/global/ui/widgets/others/containers.dart';
import 'package:transborder_logistics/src/src_barrel.dart';

/// One kind of record that can be registered in Master data.
///
/// Either [form] is set (the full form of that module) or [typeKey] is (a plain
/// list of names, such as commodity types).
enum MasterType {
  facilities("Facilities", "Facility", HugeIcons.strokeRoundedBuilding05,
      "Offered as a delivery stop on new trips.",
      form: "Facilities", module: DashboardMode.facilities),
  loadingPoints("Loading points", "Loading point",
      HugeIcons.strokeRoundedShippingLoading,
      "Offered as the place a trip starts from.",
      form: "Loading Points", module: DashboardMode.pickups),
  states("States", "State", HugeIcons.strokeRoundedLocation05,
      "Its code goes into the waybill number. Enabled states show in every form.",
      form: "Location", module: DashboardMode.location),
  facilityTypes("Facility types", "Facility type",
      HugeIcons.strokeRoundedBuilding05,
      "Offered when a facility is registered.",
      typeKey: CommodityType.facilityKey),
  vehicles("Vehicles", "Vehicle", HugeIcons.strokeRoundedCar01,
      "Offered on new trips once it is enabled.",
      form: "Vehicles", module: DashboardMode.vehicles),
  vehicleTypes("Vehicle types", "Vehicle type",
      HugeIcons.strokeRoundedContainerTruck01,
      "Offered when a vehicle is registered.",
      typeKey: CommodityType.vehicleKey),
  drivers("Drivers", "Driver", HugeIcons.strokeRoundedUserMultiple02,
      "Can be put on a trip. Signs in with their email or phone and PIN 0000, then chooses a new PIN.",
      form: "Drivers", module: DashboardMode.drivers),
  staff("Admins and operators", "User", HugeIcons.strokeRoundedUser,
      "Signs in to the dashboard with PIN 0000, then chooses a new PIN.",
      form: "Users", module: DashboardMode.users),
  commodityTypes("Commodity types", "Commodity type",
      HugeIcons.strokeRoundedPackage,
      "Offered for every facility on a trip, and on VAR records.",
      typeKey: CommodityType.titleKey),
  deliveryTypes("Delivery types", "Delivery type",
      HugeIcons.strokeRoundedRoute03, "Offered on new trips.",
      typeKey: CommodityType.deliveryKey);

  const MasterType(this.label, this.one, this.icon, this.goesTo,
      {this.form, this.typeKey, this.module});
  final String label, one, goesTo;
  final dynamic icon;
  final String? form, typeKey;
  final DashboardMode? module;
}

class _Row {
  const _Row(this.name, this.detail, {this.code = "", this.obj, this.type});
  final String name, detail, code;

  /// The record to edit, for types with a form.
  final Slugger? obj;

  /// The saved name, for plain lists. Null for the built-in ones.
  final CommodityType? type;
}

List<_Row> _rowsOf(DashboardController c, MasterType t) {
  _Row place(Location e) => _Row(
        e.name ?? "",
        [e.facilityType, e.lga, e.state]
            .where((x) => x?.isNotEmpty ?? false)
            .join(" · "),
        code: e.code ?? "",
        obj: e,
      );
  _Row person(User e) => _Row(
        e.name ?? "",
        [e.role.capitalizeFirst, e.phone, e.location]
            .where((x) => x?.isNotEmpty ?? false)
            .join(" · "),
        obj: e,
      );
  if (t.typeKey != null) {
    final saved = c.savedTypes(t.typeKey!);
    return [
      for (final n in c.typeNames(t.typeKey!))
        () {
          final s = saved.firstWhereOrNull(
              (e) => e.name.toLowerCase() == n.toLowerCase());
          return _Row(n, s == null ? "Standard, always available" : "",
              type: s);
        }(),
    ];
  }
  return switch (t) {
    MasterType.facilities => c.allFacilities.map(place).toList(),
    MasterType.loadingPoints => c.allLoadingPoints.map(place).toList(),
    MasterType.states => c.allStateLocations
        .map((e) => _Row(e.name, (e.isActive ?? false) ? "Enabled" : "Off",
            code: e.code, obj: e))
        .toList(),
    MasterType.vehicles => c.allVehicles
        .map((e) => _Row(
              e.name ?? "",
              [e.type, e.driver, if (!e.isActive) "Off"]
                  .where((x) => x?.isNotEmpty ?? false)
                  .join(" · "),
              code: e.regno ?? "",
              obj: e,
            ))
        .toList(),
    MasterType.drivers => c.allDrivers.map(person).toList(),
    _ => c.allAdmins.map(person).toList(),
  };
}

class MasterDataScreen extends StatelessWidget {
  const MasterDataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<DashboardController>();
    final wide = Ui.width(context) > 900;
    return ColoredBox(
      color: AppColors.primaryColorBackground,
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 290, child: _Index(c)),
                Expanded(child: Obx(() {
                  final t = MasterType.values[c.curMaster.value];
                  return _Ledger(t, key: ValueKey(t));
                })),
              ],
            )
          : Column(
              children: [
                SizedBox(height: 62, child: _Tabs(c)),
                Expanded(child: Obx(() {
                  final t = MasterType.values[c.curMaster.value];
                  return _Ledger(t, key: ValueKey(t));
                })),
              ],
            ),
    );
  }
}

/// The record types, on a wide screen.
class _Index extends StatelessWidget {
  const _Index(this.c);
  final DashboardController c;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: AppColors.borderColor)),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
          children: [
            AppText.bold("Master data", fontSize: 26),
            AppText.thin("Register it once here. It then shows in its module.",
                fontSize: 13, color: AppColors.lightTextColor),
            const SizedBox(height: 14),
            CurvedContainer(
              radius: 10,
              color: AppColors.white,
              border: Border.all(color: AppColors.borderColor),
              onPressed: () => Get.to(() => const ImportScreen()),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(children: [
                Icon(Icons.upload_file, size: 20, color: AppColors.textColor),
                const SizedBox(width: 10),
                Expanded(
                  child: AppText.medium("Import from Excel", fontSize: 15),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            for (final t in MasterType.values)
              Obx(() {
                final on = c.curMaster.value == t.index;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: CurvedContainer(
                    radius: 10,
                    color: on ? Brand.red : Colors.transparent,
                    onPressed: () => c.curMaster.value = t.index,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 9),
                    child: Row(children: [
                      Expanded(
                        child: AppText.medium(t.label,
                            fontSize: 14,
                            color: on ? Colors.white : AppColors.textColor),
                      ),
                      CodeText(_rowsOf(c, t).length.toCurrencyWS(),
                          size: 18,
                          color:
                              on ? Colors.white : AppColors.lightTextColor),
                    ]),
                  ),
                );
              }),
          ],
        ),
      );
}

/// The record types, on a phone.
class _Tabs extends StatelessWidget {
  const _Tabs(this.c);
  final DashboardController c;

  @override
  Widget build(BuildContext context) => ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        children: [
          for (final t in MasterType.values)
            Obx(() {
              final on = c.curMaster.value == t.index;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: CurvedContainer(
                  radius: 10,
                  color: on ? Brand.red : AppColors.white,
                  border: Border.all(
                      color: on ? Brand.red : AppColors.borderColor),
                  onPressed: () => c.curMaster.value = t.index,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: AppText.medium(t.label,
                        fontSize: 14,
                        color: on ? Colors.white : AppColors.textColor),
                  ),
                ),
              );
            }),
        ],
      );
}

/// The records of one type: search, register, edit.
class _Ledger extends StatefulWidget {
  const _Ledger(this.type, {super.key});
  final MasterType type;

  @override
  State<_Ledger> createState() => _LedgerState();
}

class _LedgerState extends State<_Ledger> {
  final c = Get.find<DashboardController>();
  final search = TextEditingController();
  final name = TextEditingController();
  bool busy = false;

  MasterType get t => widget.type;

  @override
  void dispose() {
    search.dispose();
    name.dispose();
    super.dispose();
  }

  void openForm([Slugger? obj]) {
    if (Ui.isBigScreen(context)) {
      Get.dialog(
        Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.white,
            child: SizedBox(
              width: 440,
              height: double.infinity,
              child: AddResource(t.form!, obj: obj),
            ),
          ),
        ),
      );
    } else {
      Get.bottomSheet(AddResource(t.form!, obj: obj), isScrollControlled: true);
    }
  }

  Future<void> addName() async {
    if (busy) return;
    setState(() => busy = true);
    final error = await c.addType(t.typeKey!, name.text);
    if (!mounted) return;
    setState(() => busy = false);
    if (error != null) return Ui.showError(error);
    Ui.showInfo("${name.text.trim()} registered");
    name.clear();
  }

  Future<void> removeName(CommodityType type) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Remove ${type.name}?"),
        content: const Text(
            "It will no longer be offered. Records that already use it keep it."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text("Remove"),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final error = await c.removeType(t.typeKey!, type);
    if (error != null) Ui.showError(error);
  }

  @override
  Widget build(BuildContext context) {
    final wide = Ui.width(context) > 900;
    final pad = wide ? 28.0 : 16.0;
    return Obx(() {
      final all = _rowsOf(c, t);
      return ListenableBuilder(
        listenable: search,
        builder: (context, _) {
          final q = search.text.trim().toLowerCase();
          final rows = q.isEmpty
              ? all
              : all
                  .where((r) =>
                      "${r.name} ${r.code} ${r.detail}".toLowerCase().contains(q))
                  .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(pad, wide ? 22 : 8, pad, 12),
                child: _header(rows.length, all.length, wide),
              ),
              Expanded(
                child: rows.isEmpty
                    ? Center(
                        child: AppText.thin(
                          all.isEmpty
                              ? "None registered yet"
                              : "Nothing matches \"${search.text.trim()}\"",
                          fontSize: 14,
                          color: AppColors.lightTextColor,
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
                        itemCount: rows.length,
                        itemBuilder: (_, i) => _line(rows[i]),
                      ),
              ),
            ],
          );
        },
      );
    });
  }

  Widget _header(int shown, int total, bool wide) {
    final fields = InputDecoration(
      isDense: true,
      filled: true,
      fillColor: AppColors.white,
      hintStyle: TextStyle(color: AppColors.lightTextColor),
      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: AppColors.borderColor),
      ),
    );
    final style = TextStyle(fontSize: 15, color: AppColors.textColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: AppText.bold(t.label, fontSize: 24)),
          if (!wide)
            IconButton(
              tooltip: "Import from Excel",
              onPressed: () => Get.to(() => const ImportScreen()),
              icon: Icon(Icons.upload_file, color: AppColors.textColor),
            ),
          if (t.module != null)
            TextButton(
              onPressed: () => AppDrawer.open(c, t.module!),
              child: AppText.medium("Open module",
                  fontSize: 15, color: AppColors.textColor),
            ),
        ]),
        AppText.thin(t.goesTo, fontSize: 14, color: AppColors.lightTextColor),
        const SizedBox(height: 14),
        if (t.typeKey != null) ...[
          if (!c.commodityTypesLoaded.value)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppText.thin(
                "The saved list could not be loaded, so only the standard ones show.",
                fontSize: 13,
                color: AppColors.primaryColor,
              ),
            ),
          Row(children: [
            Expanded(
              child: TextField(
                controller: name,
                style: style,
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => addName(),
                decoration: fields.copyWith(
                    hintText: "New ${t.one.toLowerCase()}"),
              ),
            ),
            const SizedBox(width: 10),
            _register(busy ? "Saving" : "Register", addName),
          ]),
          const SizedBox(height: 10),
        ],
        Row(children: [
          Expanded(
            child: TextField(
              controller: search,
              style: style,
              decoration: fields.copyWith(
                hintText: "Search ${t.label.toLowerCase()}",
                prefixIcon:
                    Icon(Icons.search, size: 20, color: AppColors.lightTextColor),
              ),
            ),
          ),
          if (t.form != null) ...[
            const SizedBox(width: 10),
            _register(wide ? "Register ${t.one.toLowerCase()}" : "Register",
                openForm),
          ],
        ]),
        const SizedBox(height: 10),
        AppText.thin(
          shown == total ? "$total registered" : "$shown of $total",
          fontSize: 13,
          color: AppColors.lightTextColor,
        ),
      ],
    );
  }

  Widget _register(String label, VoidCallback onTap) => CurvedContainer(
        color: Brand.red,
        radius: 10,
        onPressed: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        child: AppText.medium(label, fontSize: 15, color: Colors.white),
      );

  Widget _line(_Row r) {
    return InkWell(
      onTap: r.obj == null ? null : () => openForm(r.obj),
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.borderColor)),
        ),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText.medium(r.name.isEmpty ? "No name" : r.name,
                    fontSize: 15),
                if (r.detail.isNotEmpty)
                  AppText.thin(r.detail,
                      fontSize: 13, color: AppColors.lightTextColor),
              ],
            ),
          ),
          if (r.code.isNotEmpty) ...[
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: CodeText(r.code, color: AppColors.lightTextColor),
            ),
          ],
          if (r.obj != null)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Icon(Icons.edit_outlined,
                  size: 19, color: AppColors.lightTextColor),
            ),
          if (r.type != null)
            IconButton(
              tooltip: "Remove ${r.name}",
              onPressed: () => removeName(r.type!),
              icon: Icon(Icons.delete_outline,
                  size: 20, color: AppColors.lightTextColor),
            ),
        ]),
      ),
    );
  }
}
