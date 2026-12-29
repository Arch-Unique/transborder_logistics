import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:transborder_logistics/src/features/dashboard/controllers/dashboard_controller.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/dashboard.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/drawer.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/master_data.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/resource_history.dart';
import 'package:transborder_logistics/src/features/dashboard/views/admin/tracking_screen.dart';
import 'package:transborder_logistics/src/features/dashboard/views/shared.dart';
import 'package:transborder_logistics/src/global/model/user.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/src_barrel.dart';

import '../../controllers/var_controller.dart';

class AdminExplorer extends StatefulWidget {
  const AdminExplorer({super.key});

  @override
  State<AdminExplorer> createState() => _AdminExplorerState();
}

class _AdminExplorerState extends State<AdminExplorer> {
  final controller = Get.find<DashboardController>();
  final gkey = GlobalKey<ScaffoldState>();

  /// Record currently loaded into the desktop side drawer form.
  /// null = "Add" mode, non-null = "Edit" mode. Lives on the State so it
  /// survives rebuilds — always assign through `.value`, never reassign the
  /// field, or the drawer's Obx stops tracking it and stays in "Add" mode.
  final Rxn<dynamic> curObj = Rxn<dynamic>();

  /// Bumped every time the drawer is opened so the form rebuilds from scratch
  /// even when the same record is edited twice in a row.
  final RxInt formEpoch = 0.obs;

  @override
  void initState() {
    controller.initApp();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      print(controller.appRepo.appService.isDarkMode.value);
      return Ui.isBigScreen(context)
          ? desktopVersion()
          : Scaffold(
              key: gkey,
              drawer: AppDrawer(),
              appBar: backAppBar(
                titleWidget: Obx(() {
                  final title = controller.curResourceHistory.value.title;
                  return AppText.bold(
                    title == "Dashboard" ? "Control room" : title,
                    fontSize: 19,
                    color: AppColors.textColor,
                  );
                }),
                hasBack: false,
                leading: InkWell(
                  onTap: () {
                    //open drawer
                    gkey.currentState?.openDrawer();
                  },
                  child: Padding(
                    padding: EdgeInsets.only(left: 8.0, right: 8),
                    child: AppIcon(
                      HugeIcons.strokeRoundedMenu02,
                      color: AppColors.darkTextColor,
                    ),
                  ),
                ),
                trailing: [
                  const NotificationBell(),
                  Obx(() {
                    return const ["Dashboard", "Master Data"].contains(
                            controller.curResourceHistory.value.title)
                        ? SizedBox()
                        : InkWell(
                            onTap: () async {
                              await controller.exportData();
                            },
                            child: Padding(
                              padding: EdgeInsets.only(left: 8.0, right: 16),
                              child: AppIcon(
                                HugeIcons.strokeRoundedDownload01,
                                color: AppColors.primaryColor,
                              ),
                            ),
                          );
                  }),
                  Obx(() {
                    if (controller.curResourceHistory.value.title ==
                        DashboardMode.master.name) {
                      return const SizedBox();
                    }
                    return controller.curResourceHistory.value.title ==
                                "Dashboard"
                        ? InkWell(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 16),
                              child: AppIcon(HugeIcons.strokeRoundedQrCode),
                            ),
                            onTap: () {
                              Get.to(ScannerPage());
                            },
                          )
                        : InkWell(
                            onTap: () {
                              final rTitle =
                                  controller.curResourceHistory.value.title;
                                  if(rTitle == "VAR Records"){
                                    Get.find<VarController>().reset();
                                  }
                              Get.bottomSheet(
                                AddResource(
                                  rTitle,
                                ),
                                isScrollControlled: true,
                              );
                            },
                            child: Padding(
                              padding: EdgeInsets.only(left: 8.0, right: 16),
                              child: AppIcon(
                                HugeIcons.strokeRoundedAddCircle,
                                color: AppColors.primaryColor,
                              ),
                            ),
                          );
                  }),
                ],
              ),
              body: Obx(() {
                if (controller.isLoading.value) {
                  return Center(child: CircularProgressIndicator());
                }
                final title = controller.curResourceHistory.value.title;
                final pageChild = title == "Dashboard"
                    ? const DashboardScreen()
                    : title == "Tracking"
                    ? const TrackingScreen()
                    : title == DashboardMode.master.name
                    ? const MasterDataScreen()
                    : ResourceHistoryPage(
                        title,
                        controller.curResourceHistory.value.items,
                        filters: controller.curResourceHistory.value.filters,
                        onFilter: controller.curResourceHistory.value.onFilter,
                        hasDrawer: true,
                        key: ValueKey(title),
                      );
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.04, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(title),
                    child: pageChild,
                  ),
                );
              }),
            );
    });
  }

  Scaffold desktopVersion() {
    return Scaffold(
      drawer: Container(
        width: 400,
        height: Ui.height(context),
        color: AppColors.white,
        child: Obx(() {
          final title = controller.curResourceHistory.value.title;
          final obj = curObj.value;
          return AddResource(
            title,
            obj: obj,
            key: ValueKey("$title-${obj?.hashCode ?? 'new'}-${formEpoch.value}"),
          );
        }),
      ),
      key: gkey,
      body: Row(
        children: [
          Obx(() {
            final collapsed = controller.isSidebarCollapsed.value;
            final fullWidth = (Ui.width(context) / 5).clamp(210.0, 280.0);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  width: collapsed ? 72 : fullWidth,
                  child: AppDrawer(collapsed: collapsed),
                ),
                Positioned(
                  top: 24,
                  right: -14,
                  child: GestureDetector(
                    onTap: () => controller.isSidebarCollapsed.value = !collapsed,
                    child: Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(
                        color: Brand.indigoDeep,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color(0xFF3B4588), width: 1.5),
                      ),
                      child: Center(
                        child: AnimatedRotation(
                          turns: collapsed ? 0.5 : 0,
                          duration: const Duration(milliseconds: 220),
                          child: AppIcon(
                            HugeIcons.strokeRoundedArrowLeft02,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value) {
                return Center(child: CircularProgressIndicator());
              }
              final title = controller.curResourceHistory.value.title;
              final child = title == "Dashboard"
                  ? const DashboardScreen()
                  : title == "Tracking"
                  ? const TrackingScreen()
                  : title == DashboardMode.master.name
                  ? const MasterDataScreen()
                  : ResourceHistoryDesktopPage(
                      controller.curResourceHistory.value.title,
                      controller.curResourceHistory.value.items,
                      filters: controller.curResourceHistory.value.filters,
                      onFilter: controller.curResourceHistory.value.onFilter,
                      hasDrawer: false,
                      onAdd: () {
                        curObj.value = null;
                        formEpoch.value++;
                        gkey.currentState?.openDrawer();
                      },
                      onEdit: (v) {
                        curObj.value = v as Slugger;
                        formEpoch.value++;
                        gkey.currentState?.openDrawer();
                      },
                      onDelete: (v) {
                        curObj.value = v as Slugger;
                        Get.bottomSheet(
                          AppBottomSheet(
                            "Delete Record",
                            "Delete",
                            onTap: () async {
                              try {
                                bool success = false;
                                if (controller.curResourceHistory.value.title ==
                                    "Vehicles") {
                                  success = await controller.deleteVehicle(
                                    (v as Vehicle).id,
                                  );
                                } else if (controller
                                        .curResourceHistory
                                        .value
                                        .title ==
                                    "Trips") {
                                  success = await controller.deleteDelivery(
                                    (v as Delivery).id,
                                  );
                                } else if (controller
                                            .curResourceHistory
                                            .value
                                            .title ==
                                        "Users" ||
                                    controller.curResourceHistory.value.title ==
                                        "Drivers") {
                                  success = await controller.deleteUser(
                                    (v as User).id,
                                  );
                                } else if (controller
                                            .curResourceHistory
                                            .value
                                            .title ==
                                        "Facilities" ||
                                    controller.curResourceHistory.value.title ==
                                        "Loading Points") {
                                  success = await controller.deleteLocation(
                                    (v as Location).id,
                                  );
                                }else if (controller
                                            .curResourceHistory
                                            .value
                                            .title ==
                                        "Location") {
                                  success = await controller.deleteStateLocation(
                                    (v as StateLocation).id,
                                  );
                                }
                                if (success) {
                                  Ui.showInfo("Record deleted successfully");
                                  await controller.initApp();
                                  controller.refreshResource();

                                  Get.back();
                                  controller.currentModelIndex.value = 0;
                                } else {
                                  Ui.showError("Failed to delete record");
                                }
                              } catch (e) {
                                Ui.showError(e.toString());
                              }
                            },
                            actions: [
                              AppText.thin(
                                "Are you sure you want to delete this record ? \nThis action is irreversible.",
                                fontSize: 14,
                                alignment: TextAlign.center,
                              ),
                            ],
                          ),
                          isScrollControlled: true,
                        );
                      },
                    );
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.03, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey(title),
                child: child,
              ),
            );
            }),
          ),
        ],
      ),
    );
  }
}
