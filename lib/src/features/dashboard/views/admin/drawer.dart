import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:transborder_logistics/src/features/dashboard/controllers/dashboard_controller.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/explorer.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/resource_history.dart';
import 'package:transborder_logistics/src/features/dashboard/views/shared.dart';
import 'package:transborder_logistics/src/global/model/user.dart';
import 'package:transborder_logistics/src/global/ui/widgets/others/containers.dart';
import 'package:transborder_logistics/src/src_barrel.dart';
import 'package:transborder_logistics/src/features/dashboard/models/var_data.dart';

import '../../../../global/services/barrel.dart';
import '../../../../global/ui/ui_barrel.dart';

/// The side menu: one road, every module a stop, the lorry where you are.
class AppDrawer extends StatelessWidget {
  const AppDrawer({this.collapsed = false, super.key});
  final bool collapsed;

  static const _stops = <(String, List<(DashboardMode, String)>)>[
    ("Operations", [
      (DashboardMode.dashboard, "Control room"),
      (DashboardMode.trips, "Trips"),
      (DashboardMode.tracking, "Tracking"),
      (DashboardMode.varRecords, "VAR records"),
    ]),
    ("Register", [
      (DashboardMode.master, "Master data"),
    ]),
    ("Modules", [
      (DashboardMode.facilities, "Facilities"),
      (DashboardMode.pickups, "Loading points"),
      (DashboardMode.location, "States"),
      (DashboardMode.vehicles, "Vehicles"),
      (DashboardMode.drivers, "Drivers"),
      (DashboardMode.users, "Users"),
    ]),
  ];

  /// Shows a module in the content area.
  static void open(DashboardController controller, DashboardMode e) {
    controller.curDashboardIndex.value = e.index;
    controller.currentModelIndex.value = 0;

    if (e != DashboardMode.dashboard &&
        e != DashboardMode.tracking &&
        e != DashboardMode.master) {
      ResourceHistory rh;
      if (e == DashboardMode.trips) {
        controller.currentModel = Delivery(createdAt: DateTime.now()).obs;
        rh = ResourceHistory<Delivery>(items: controller.allCustomerDeliveries);
      } else if (e == DashboardMode.users) {
        controller.currentModel = User().obs;
        rh = ResourceHistory<User>(items: controller.allCustomers);
      } else if (e == DashboardMode.drivers) {
        controller.currentModel = User().obs;
        rh = ResourceHistory<User>(items: controller.allDrivers);
      } else if (e == DashboardMode.location) {
        controller.currentModel = StateLocation().obs;
        rh = ResourceHistory<StateLocation>(items: controller.allStateLocations);
      } else if (e == DashboardMode.facilities) {
        controller.currentModel = Location().obs;
        rh = ResourceHistory<Location>(items: controller.allFacilities);
      } else if (e == DashboardMode.pickups) {
        controller.currentModel = Location().obs;
        rh = ResourceHistory<Location>(items: controller.allLoadingPoints);
      } else if (e == DashboardMode.vehicles) {
        controller.currentModel = Vehicle().obs;
        rh = ResourceHistory<Vehicle>(items: controller.allVehicles);
      } else if (e == DashboardMode.varRecords) {
        controller.currentModel = VarRecord().obs;
        rh = ResourceHistory<VarRecord>(items: controller.allVarRecords);
      } else {
        rh = ResourceHistory(items: []);
      }
      controller.currentModel.refresh();
      rh.title = e.name;
      rh.filters = e.filters;
      rh.onFilter = (v, s) => controller.getFilters(v, s, e.name);
      controller.curResourceHistory.value = rh;
    } else {
      controller.curResourceHistory.value = ResourceHistory(title: e.name);
    }
    controller.curResourceHistory.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<DashboardController>();
    final rows = <Widget>[
      for (final (heading, modules) in _stops) ...[
        _heading(heading, first: heading == _stops.first.$1),
        for (final (mode, label) in modules)
          _RoadItem(
            mode,
            label,
            controller: controller,
            collapsed: collapsed,
            last: mode == _stops.last.$2.last.$1,
            onTap: () {
              open(controller, mode);
              Get.back();
            },
          ),
      ],
    ];
    return Container(
      width: collapsed ? double.infinity : Ui.width(context) * 0.78,
      constraints: const BoxConstraints(maxWidth: 320),
      color: Brand.indigoDeep,
      child: CustomPaint(
        painter: const HexWeave(Color(0x08FFFFFF)),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                    collapsed ? 0 : 20, 20, collapsed ? 0 : 24, 14),
                child: Row(
                  mainAxisAlignment: collapsed
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: _profile,
                      child: Image.asset(Assets.mark, height: 38),
                    ),
                    if (!collapsed) ...[
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          "Transborder\nLogistics",
                          style: TextStyle(
                            fontFamily: Brand.display,
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            height: 1,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: ListView(padding: EdgeInsets.zero, children: rows),
              ),
              _footer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String text, {required bool first}) => SizedBox(
        height: collapsed ? 22 : 40,
        child: Row(
          mainAxisAlignment:
              collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!collapsed) const SizedBox(width: 18),
            // The road starts at the first stop.
            first ? const SizedBox(width: 34) : const RoadStop(stop: false),
            if (!collapsed) ...[
              const SizedBox(width: 12),
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(text,
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xFF8E96C4))),
                ),
              ),
            ],
          ],
        ),
      );

  Widget _footer() {
    final appService = Get.find<AppService>();
    return Container(
      color: const Color(0x33000000),
      child: Row(
        mainAxisAlignment:
            collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          if (!collapsed)
            Expanded(
              child: InkWell(
                onTap: _profile,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 14),
                  child: Obx(() {
                    final user = appService.currentUser.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name ?? "Profile",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          user.role.capitalizeFirst ?? "",
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFFAEB4D8)),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          Obx(() => IconButton(
                tooltip: appService.isDarkMode.value
                    ? "Light colours"
                    : "Dark colours",
                onPressed: appService.toggleDarkMode,
                icon: Icon(
                  appService.isDarkMode.value
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  size: 20,
                  color: const Color(0xFFC3C8E6),
                ),
              )),
          if (!collapsed) const SizedBox(width: 10),
        ],
      ),
    );
  }

  static void _profile() =>
      Get.to(SinglePageScaffold(title: "Profile", child: ProfilePage()));
}

class _RoadItem extends StatelessWidget {
  const _RoadItem(
    this.mode,
    this.label, {
    required this.controller,
    required this.collapsed,
    required this.last,
    required this.onTap,
  });
  final DashboardMode mode;
  final String label;
  final DashboardController controller;
  final bool collapsed, last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: collapsed ? label : "",
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 42,
            child: Obx(() {
              final here = controller.curDashboardIndex.value == mode.index;
              return Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!collapsed) const SizedBox(width: 18),
                  RoadStop(
                    here: here,
                    start: mode == DashboardMode.dashboard,
                    end: last,
                  ),
                  if (!collapsed) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          label,
                          style: TextStyle(
                            fontFamily: here ? Brand.display : null,
                            fontSize: here ? 21 : 15,
                            fontWeight:
                                here ? FontWeight.w700 : FontWeight.w400,
                            color:
                                here ? Colors.white : const Color(0xFFC3C8E6),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            }),
          ),
        ),
      );
}

class ToogleDarkModeWidget extends StatelessWidget {
  const ToogleDarkModeWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppService>();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        
        AppIcon(IconsaxPlusBold.sun_1),
        Ui.boxWidth(8),
        Obx(
           () {
            return Switch(
              activeTrackColor: AppColors.primaryColor,
              activeThumbColor: Colors.white,
              value: controller.isDarkMode.value,
              onChanged: (v) async {
                await controller.toggleDarkMode();
              },
            );
          }
        ),
        Ui.boxWidth(16),
        AppIcon(IconsaxPlusBold.moon,),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Notifications Panel
// ─────────────────────────────────────────────────────────────────────────────

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeCtrl;
  late final Animation<double> _shakeAnim;
  int _lastPending = 0;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _shakeAnim = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -0.08), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -0.08, end: 0.08), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.08, end: -0.08), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -0.08, end: 0.08), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.08, end: 0.0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _triggerShake() {
    _shakeCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<DashboardController>();
    return Obx(() {
      final pending = c.allCustomerDeliveries
          .where((d) => d.hasNotStarted && !d.isCanceled)
          .length;

      // Shake when new notifications arrive
      if (pending > _lastPending) {
        _lastPending = pending;
        WidgetsBinding.instance.addPostFrameCallback((_) => _triggerShake());
      } else {
        _lastPending = pending;
      }

      return InkWell(
        onTap: () => Get.bottomSheet(
          const _NotificationsSheet(),
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
        ),
        child: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: AnimatedBuilder(
            animation: _shakeAnim,
            builder: (_, child) => Transform.rotate(
              angle: _shakeAnim.value,
              child: child,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AppIcon(HugeIcons.strokeRoundedNotification01),
                if (pending > 0)
                  Positioned(
                    top: -4, right: -4,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.elasticOut,
                      width: 16, height: 16,
                      decoration: BoxDecoration(
                        color: AppColors.primaryColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: AppColors.primaryColorBackground,
                            width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          pending > 9 ? '9+' : '$pending',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _NotificationsSheet extends StatelessWidget {
  const _NotificationsSheet();

  @override
  Widget build(BuildContext context) {
    final c = Get.find<DashboardController>();
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      builder: (_, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.primaryColorBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
          ),
          child: Column(
            children: [
              // Handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40, height: 4,
                decoration: BoxDecoration(color: AppColors.borderColor, borderRadius: BorderRadius.circular(2)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    AppText.bold('Notifications', fontSize: 18),
                    const Spacer(),
                    Obx(() {
                      final count = c.allCustomerDeliveries.where((d) => d.hasNotStarted && !d.isCanceled).length;
                      if (count == 0) return const SizedBox.shrink();
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.primaryColor, borderRadius: BorderRadius.circular(3)),
                        child: AppText.medium('$count New', fontSize: 11, color: Colors.white),
                      );
                    }),
                  ],
                ),
              ),
              AppDivider(),
              Expanded(
                child: Obx(() {
                  final newTrips = c.allCustomerDeliveries.where((d) => d.hasNotStarted && !d.isCanceled).toList();
                  final inProgress = c.allCustomerDeliveries.where((d) => d.hasStarted && d.isNotDelivered).toList();
                  final completed = c.allCustomerDeliveries.where((d) => d.isDelivered).toList();

                  if (newTrips.isEmpty && inProgress.isEmpty && completed.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcon(HugeIcons.strokeRoundedNotificationOff01, size: 48, color: AppColors.lightTextColor),
                          const SizedBox(height: 12),
                          AppText.thin('No notifications', color: AppColors.lightTextColor),
                        ],
                      ),
                    );
                  }

                  return ListView(
                    controller: scrollController,
                    children: [
                      if (newTrips.isNotEmpty) ...[
                        _NotifSection(title: 'New Trips', color: AppColors.yellow, items: newTrips.map((d) => _NotifItem(
                          icon: HugeIcons.strokeRoundedAlertCircle,
                          color: AppColors.yellow,
                          title: 'New trip #${d.waybill}',
                          subtitle: '${d.pickup ?? "N/A"} → ${d.stops.isNotEmpty ? d.stops.last : "N/A"}',
                          time: d.created,
                        )).toList()),
                      ],
                      if (inProgress.isNotEmpty) ...[
                        _NotifSection(title: 'In Progress', color: AppColors.accentColor, items: inProgress.map((d) => _NotifItem(
                          icon: HugeIcons.strokeRoundedTruck,
                          color: AppColors.accentColor,
                          title: 'Trip #${d.waybill} in progress',
                          subtitle: 'Driver: ${d.driver ?? "N/A"}',
                          time: d.start,
                        )).toList()),
                      ],
                      if (completed.isNotEmpty) ...[
                        _NotifSection(title: 'Recently Completed', color: AppColors.green, items: completed.take(5).map((d) => _NotifItem(
                          icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                          color: AppColors.green,
                          title: 'Trip #${d.waybill} completed',
                          subtitle: '${d.stops.isNotEmpty ? d.stops.last : "N/A"}',
                          time: d.created,
                        )).toList()),
                      ],
                      const SizedBox(height: 24),
                    ],
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NotifSection extends StatelessWidget {
  const _NotifSection({required this.title, required this.color, required this.items});
  final String title;
  final Color color;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 12, bottom: 4),
          child: AppText.medium(title, fontSize: 12, color: color),
        ),
        ...items,
      ],
    );
  }
}

class _NotifItem extends StatelessWidget {
  const _NotifItem({required this.icon, required this.color, required this.title, required this.subtitle, required this.time});
  final dynamic icon;
  final Color color;
  final String title, subtitle, time;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.borderColor),
        borderRadius: BorderRadius.circular(3),
        color: color.withOpacity(0.04),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(3)),
            child: AppIcon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.medium(title, fontSize: 12),
                AppText.thin(subtitle, fontSize: 11, color: AppColors.lightTextColor, maxlines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          AppText.thin(time.split(' ').first, fontSize: 10, color: AppColors.lightTextColor),
        ],
      ),
    );
  }
}