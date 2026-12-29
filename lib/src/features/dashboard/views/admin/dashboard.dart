import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:transborder_logistics/src/features/dashboard/controllers/dashboard_controller.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/dashboard_analytics.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/drawer.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/resource_history.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/route_map.dart';
import 'package:transborder_logistics/src/features/dashboard/views/shared.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/global/ui/widgets/fields/custom_dropdown.dart';
import 'package:transborder_logistics/src/global/ui/widgets/others/containers.dart';
import 'package:transborder_logistics/src/src_barrel.dart';

import '../../../../global/model/barrel.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final controller = Get.find<DashboardController>();

  /// The four numbers a dispatcher acts on, each with what it means.
  Widget _board() {
    final trips = controller.allCustomerDeliveries;
    final waiting =
        trips.where((d) => d.hasNotStarted && d.isNotDelivered).length;
    final moving = trips.where((d) => d.hasStarted && d.isNotDelivered).length;
    final now = DateTime.now();
    final delivered = trips.where((d) {
      if (!d.isDelivered) return false;
      final at = d.stopsDate.whereType<DateTime>().lastOrNull ?? d.createdAt;
      return at.year == now.year && at.month == now.month;
    }).length;
    final free = controller.allAvailableDrivers.length;
    final cells = [
      (waiting, "Waiting to start", Brand.amber),
      (moving, "On the road", Brand.sky),
      (delivered, "Delivered this month", Brand.leaf),
      (free, "Drivers free, of ${controller.allDrivers.length}", Brand.red),
    ];
    Widget cell((int, String, Color) c) => Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 12, 14),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: c.$3, width: 5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              CodeText(c.$1.toCurrencyWS(), size: 44, color: Colors.white),
              Text(c.$2,
                  maxLines: 2,
                  style:
                      const TextStyle(fontSize: 14, color: Color(0xFFC3C8E6))),
            ],
          ),
        );
    return ClipPath(
      clipper: ShapeBorderClipper(shape: Brand.shape(22)),
      child: ColoredBox(
        color: Brand.indigo,
        child: CustomPaint(
          painter: const HexWeave(Color(0x0CFFFFFF)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(builder: (context, box) {
              final perRow = box.maxWidth > 700 ? 4 : 2;
              return Wrap(
                runSpacing: 14,
                children: [
                  for (final c in cells)
                    SizedBox(width: box.maxWidth / perRow, child: cell(c)),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _stateFilter() => AppContainer('', [
        CustomDropdown.city(
          hint: 'Select state',
          label: 'State',
          selectedValue: controller.curLoc.value,
          onChanged: (v) async => await controller.changeLocation(v ?? 'All'),
          cities: [
            'All',
            ...controller.allActiveStateLocations.map((e) => e.name),
          ],
          hasBottomPadding: false,
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return Ui.isBigScreen(context)
          ? _desktopVersion()
          : _mobileVersion();
    });
  }

  Widget _mobileVersion() {
    return RefreshScrollView(
      onExtend: () async {},
      onRefreshed: () async => await controller.initApp(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _stateFilter(),
            const SizedBox(height: 16),
            _board(),
            const SizedBox(height: 16),
            const DashboardAnalytics(),
            const SizedBox(height: 16),
            AppText.bold('Open waybills', fontSize: 20),
            const SizedBox(height: 8),
            if (controller.allUndeliveredDeliveries.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AppText.thin('No ongoing trips', color: AppColors.lightTextColor),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: controller.allUndeliveredDeliveries.length,
                itemBuilder: (_, i) => DeliveryInfo(controller.allUndeliveredDeliveries[i]),
              ),
          ],
        ),
      ),
    );
  }

  Widget _desktopVersion() {
    return ColoredBox(
      color: AppColors.primaryColorBackground,
      child: LayoutBuilder(builder: (context, box) => Obx(() {
        // Short windows scroll instead of squeezing the list and the map.
        final lower = (box.maxHeight - 480).clamp(460.0, 2000.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 20, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText.bold('Control room', fontSize: 28),
                        AppText.thin(
                          DateFormat('EEEE d MMMM yyyy').format(DateTime.now()),
                          fontSize: 14,
                          color: AppColors.lightTextColor,
                        ),
                      ],
                    ),
                  ),
                  const NotificationBell(),
                  const SizedBox(width: 12),
                  SizedBox(width: 240, child: _stateFilter()),
                ],
              ),
              const SizedBox(height: 16),
              _board(),
              const SizedBox(height: 16),
              const DashboardAnalytics(),
              const SizedBox(height: 16),
              SizedBox(
                height: lower,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 400,
                      child: ResourceHistoryPage<Delivery>(
                        'Trips',
                        controller.allUndeliveredDeliveries,
                        hasDrawer: true,
                        filters: [],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ClipPath(
                        clipper: ShapeBorderClipper(shape: Brand.shape(22)),
                        child: const DeliveryRouteMap(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      })),
    );
  }
}
