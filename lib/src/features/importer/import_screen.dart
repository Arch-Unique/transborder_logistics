import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:transborder_logistics/src/features/auth/controllers/excel.dart';
import 'package:transborder_logistics/src/features/dashboard/controllers/dashboard_controller.dart';
import 'package:transborder_logistics/src/features/dashboard/views/shared.dart'
    show lgas;
import 'package:transborder_logistics/src/features/importer/import_plan.dart';
import 'package:transborder_logistics/src/features/importer/spreadsheet.dart';
import 'package:transborder_logistics/src/global/model/barrel.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/global/ui/widgets/others/containers.dart';
import 'package:transborder_logistics/src/src_barrel.dart';

ImportContext importContext(DashboardController c) => ImportContext(
      lgas: {
        for (final e in lgas) e["state"] as String: e["lgas"] as List<String>,
      },
      states: c.allStateLocations.map((e) => e.name).toList(),
      defaultState: c.defaultState,
      facilityTypes: c.typeNames(CommodityType.facilityKey),
      vehicleTypes: c.typeNames(CommodityType.vehicleKey),
      commodityTypes: c.commodityTypeNames,
      places: c.allLocation.toList(),
      people: c.allCustomers.toList(),
      plates: c.allVehicles.map((e) => e.regno ?? "").toList(),
    );

/// A workbook with the headings the import knows, to fill in.
List<int> importTemplate() {
  final book = xl.Excel.createExcel();
  const sheets = {
    "Facilities": [
      ["Facility name", "Facility type", "State", "LGA", "Code", "Address",
        "Phone", "Latitude", "Longitude"],
    ],
    "Loading points": [
      ["Loading point", "State", "LGA", "Code", "Address", "Phone", "Latitude",
        "Longitude"],
    ],
    "Drivers and staff": [
      ["Full name", "Phone number", "Email", "Role", "State"],
    ],
    "Vehicles": [
      ["Plate number", "Make and model", "Vehicle type", "Category", "Driver"],
    ],
    "Commodity types": [
      ["Commodity type"],
    ],
    "States": [
      ["State", "Code"],
    ],
  };
  sheets.forEach((name, rows) {
    for (final row in rows) {
      book[name].appendRow([for (final h in row) xl.TextCellValue(h)]);
    }
    for (var i = 0; i < rows.first.length; i++) {
      book[name].setColumnWidth(i, 22);
    }
  });
  book.delete("Sheet1");
  return book.encode()!;
}

/// Reads a spreadsheet, shows what was recognised, then registers it.
class ImportScreen extends StatefulWidget {
  const ImportScreen({this.plan, super.key});

  /// For tests: skips choosing a file.
  final ImportPlan? plan;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final c = Get.find<DashboardController>();
  late ImportPlan? plan = widget.plan;
  String file = "";
  String busy = "";
  int open = 0;
  RowState? only;

  Future<void> choose() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ["xlsx", "xls", "csv"],
        withData: true,
      );
      final f = picked?.files.firstOrNull;
      if (f == null) return;
      if (f.bytes == null) throw "The file could not be read";
      if (f.size > 15 * 1024 * 1024) throw "The file is larger than 15 MB";
      setState(() => busy = "Reading ${f.name}");
      // Lets the message appear before the work starts.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final next = ImportPlan(readSpreadsheet(f.name, f.bytes!), importContext(c));
      if (next.sheets.isEmpty) throw "This file is empty";
      if (!mounted) return;
      setState(() {
        plan = next;
        file = f.name;
        only = null;
        final first = next.sheets.indexWhere((s) => s.kind != null);
        open = first < 0 ? 0 : first;
      });
    } catch (e) {
      Ui.showError(e is String ? e : "This file could not be read");
    } finally {
      if (mounted) setState(() => busy = "");
    }
  }

  Future<void> template() async {
    try {
      final saved = await saveFileDesktop(
          Uint8List.fromList(importTemplate()), "TBL_import_template.xlsx");
      if (saved != null) Ui.showInfo("Saved: $saved");
    } catch (e) {
      Ui.showError("The template could not be saved: $e");
    }
  }

  Future<void> register() async {
    final p = plan!;
    if (busy.isNotEmpty) return;
    final body = p.toJson();
    if ((body["locations"] as List).length > 10000) {
      return Ui.showError("Import at most 10,000 places at a time");
    }
    final admins = (body["users"] as List)
        .where((u) => u["role"] == "admin")
        .length;
    if (admins > 0) {
      if (!c.appRepo.appService.currentUser.value.isSuperAdmin) {
        return Ui.showError(
            "The file has $admins admin accounts. Only an admin can register those");
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
              "Give $admins ${admins == 1 ? "person" : "people"} admin access?"),
          content: const Text(
              "The file marks them as admin. They will be able to see and change everything."),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text("Cancel")),
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text("Give access")),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => busy = "Registering ${p.count(RowState.ready)} records");
    try {
      final result = await c.appRepo.importMasterData(body);
      final added = result.values
          .whereType<Map>()
          .fold<int>(0, (n, e) => n + ((e["added"] as num?)?.toInt() ?? 0));
      if (mounted) Navigator.of(context).pop();
      Ui.showInfo("$added records registered");
      await c.initApp();
    } catch (e) {
      Ui.showError("Nothing was registered: $e");
    } finally {
      if (mounted) setState(() => busy = "");
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = plan;
    return Scaffold(
      backgroundColor: AppColors.primaryColorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.textColor,
        title: AppText.bold("Import from Excel", fontSize: 21),
      ),
      body: busy.isNotEmpty
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                AppText.thin(busy, fontSize: 14),
              ]),
            )
          : p == null
              ? _start()
              : _review(p),
    );
  }

  Widget _button(String label, VoidCallback onTap, {bool main = true}) =>
      CurvedContainer(
        color: main ? Brand.red : AppColors.white,
        border: main ? null : Border.all(color: AppColors.borderColor),
        radius: 10,
        onPressed: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        child: AppText.medium(label,
            fontSize: 15, color: main ? Colors.white : AppColors.textColor),
      );

  Widget _start() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.bold("Choose a spreadsheet", fontSize: 28),
                const SizedBox(height: 6),
                AppText.thin(
                  "Use the file you already have. Facilities, loading points, "
                  "drivers and staff, vehicles, commodity types and states are "
                  "recognised by their column headings, one kind per sheet. "
                  "You check everything before it is registered.",
                  fontSize: 15,
                  color: AppColors.lightTextColor,
                ),
                const SizedBox(height: 22),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  _button("Choose file", choose),
                  _button("Download template", template, main: false),
                ]),
                const SizedBox(height: 14),
                AppText.thin("Excel (.xlsx) or .csv",
                    fontSize: 13, color: AppColors.lightTextColor),
              ],
            ),
          ),
        ),
      );

  Widget _review(ImportPlan p) {
    final sheet = p.sheets[open];
    final ready = p.count(RowState.ready);
    final rows = only == null
        ? sheet.rows
        : sheet.rows.where((r) => r.state == only).toList();
    final extra = [
      if (p.newStates.isNotEmpty)
        "New states to register: ${p.newStates.join(", ")}",
      if (p.newTypes.isNotEmpty)
        "New types to register: ${p.newTypes.map((e) => e.$2).join(", ")}",
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (file.isNotEmpty)
                      AppText.thin(file,
                          fontSize: 13, color: AppColors.lightTextColor),
                    if (p.sheets.length > 1) ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final (i, s) in p.sheets.indexed)
                          CurvedContainer(
                            radius: 10,
                            color: i == open ? Brand.indigo : AppColors.white,
                            border: Border.all(
                                color: i == open
                                    ? Brand.indigo
                                    : AppColors.borderColor),
                            onPressed: () => setState(() {
                              open = i;
                              only = null;
                            }),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            child: AppText.medium(s.data.name,
                                fontSize: 14,
                                color: i == open
                                    ? Colors.white
                                    : AppColors.textColor),
                          ),
                      ]),
                    ],
                    const SizedBox(height: 16),
                    _kind(p, sheet),
                    if (sheet.kind != null) ...[
                      const SizedBox(height: 12),
                      _columns(sheet),
                      const SizedBox(height: 16),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        _filter(sheet, null, "All", sheet.rows.length),
                        _filter(sheet, RowState.ready, "New",
                            sheet.count(RowState.ready)),
                        _filter(sheet, RowState.exists, "Already there",
                            sheet.count(RowState.exists)),
                        _filter(sheet, RowState.problem, "Can't be used",
                            sheet.count(RowState.problem)),
                      ]),
                    ],
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (_, i) => _row(sheet.kind!, rows[i]),
              ),
            ),
          ]),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border(top: BorderSide(color: AppColors.borderColor)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final e in extra)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: AppText.thin(e, fontSize: 13),
                  ),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (ready > 0)
                      _button(
                          "Register $ready ${ready == 1 ? "record" : "records"}",
                          register)
                    else
                      AppText.medium("Nothing new to register", fontSize: 15),
                    _button("Choose another file", choose, main: false),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _kind(ImportPlan p, ImportSheet sheet) => Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AppText.bold("This sheet holds", fontSize: 19),
          DropdownButton<ImportKind?>(
            value: sheet.kind,
            dropdownColor: AppColors.white,
            style: TextStyle(
                fontFamily: Assets.appFontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textColor),
            items: [
              const DropdownMenuItem(value: null, child: Text("Nothing, skip it")),
              for (final k in ImportKind.values)
                DropdownMenuItem(value: k, child: Text(k.label)),
            ],
            onChanged: (k) {
              setState(() => p.setKind(sheet, k));
              if (k != null && sheet.headerRow < 0) {
                Ui.showError(
                    "The headings of this sheet don't fit ${k.label.toLowerCase()}");
              }
            },
          ),
          if (sheet.kind == null)
            AppText.thin("Not recognised. Choose what it is, or skip it.",
                fontSize: 13, color: AppColors.lightTextColor),
        ],
      );

  /// Which column was taken for what, so a wrong guess is easy to see.
  Widget _columns(ImportSheet sheet) {
    if (sheet.headerRow < 0) return const SizedBox();
    final heads = sheet.data.rows[sheet.headerRow];
    final used = sheet.columns.values.toSet();
    final left = [
      for (final (i, h) in heads.indexed)
        if (h.isNotEmpty && !used.contains(i)) h,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AppText.thin(
        "Columns used: ${sheet.columns.values.map((i) => heads[i]).join(", ")}",
        fontSize: 13,
      ),
      if (left.isNotEmpty)
        AppText.thin("Not used: ${left.join(", ")}",
            fontSize: 13, color: AppColors.lightTextColor),
    ]);
  }

  Widget _filter(ImportSheet sheet, RowState? state, String label, int n) {
    final on = only == state;
    return CurvedContainer(
      radius: 8,
      color: on ? Brand.red : AppColors.white,
      border: Border.all(color: on ? Brand.red : AppColors.borderColor),
      onPressed: () => setState(() => only = state),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: AppText.medium("$label $n",
          fontSize: 14, color: on ? Colors.white : AppColors.textColor),
    );
  }

  Widget _row(ImportKind kind, ImportRow r) {
    final (label, color) = switch (r.state) {
      RowState.ready => ("New", Brand.leaf),
      RowState.exists => ("There", Brand.sky),
      RowState.problem => ("Problem", Brand.red),
    };
    final name = r[ImportField.name].isNotEmpty
        ? r[ImportField.name]
        : r[ImportField.regno];
    final detail = [
      for (final f in const [
        ImportField.type, ImportField.role, ImportField.lga, ImportField.state,
        ImportField.regno, ImportField.phone, ImportField.email,
        ImportField.driver, ImportField.location, ImportField.code,
      ])
        if (r[f].isNotEmpty && r[f] != name) r[f],
    ].join(" · ");
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderColor)),
      ),
      child: Row(children: [
        SizedBox(
          width: 44,
          child: CodeText("${r.line}", color: AppColors.lightTextColor),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.medium(name.isEmpty ? "No name" : name, fontSize: 15),
              if (detail.isNotEmpty)
                AppText.thin(detail,
                    fontSize: 13, color: AppColors.lightTextColor),
              if (r.note.isNotEmpty) AppText.thin(r.note, fontSize: 13),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Stamp(label, color),
      ]),
    );
  }
}
