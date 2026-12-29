import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:transborder_logistics/src/app/theme/colors.dart';
import 'package:transborder_logistics/src/features/dashboard/controllers/dashboard_controller.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/global/ui/widgets/others/containers.dart';

class DashboardAnalytics extends StatelessWidget {
  const DashboardAnalytics({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final c = Get.find<DashboardController>();
      if (c.isLoading.value) {
        return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 700) {
              return Column(
                children: [
                  _TripsBarChart(controller: c),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _TripLanes(controller: c)),
                      const SizedBox(width: 12),
                      Expanded(child: _Yard(controller: c)),
                    ],
                  ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: _TripsBarChart(controller: c)),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: _TripLanes(controller: c)),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: _Yard(controller: c)),
              ],
            );
          },
        ),
      );
    });
  }
}

class _TripsBarChart extends StatelessWidget {
  const _TripsBarChart({required this.controller});
  final DashboardController controller;

  List<MapEntry<String, int>> get _monthlyEntries {
    final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final now = DateTime.now();
    final map = <String, int>{};
    for (int i = 5; i >= 0; i--) {
      int m = now.month - i;
      int y = now.year;
      if (m <= 0) { m += 12; y -= 1; }
      map[months[m - 1]] = 0;
    }
    final from = DateTime(now.year, now.month - 5);
    for (final d in controller.allCustomerDeliveries) {
      if (d.createdAt.isBefore(from)) continue;
      final key = months[d.createdAt.month - 1];
      if (map.containsKey(key)) map[key] = (map[key] ?? 0) + 1;
    }
    return map.entries.toList();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _monthlyEntries;
    if (entries.isEmpty) return const SizedBox.shrink();
    final maxVal = entries.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    final maxY = (maxVal < 1 ? 5 : maxVal + 2).toDouble();

    return _AnalyticsCard(
      title: 'Trips, last 6 months',
      child: SizedBox(
        height: 180,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            minY: 0,
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.primaryColor,
                getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                  '${entries[gi].key}: ${rod.toY.toInt()}',
                  const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ),
            titlesData: FlTitlesData(
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= entries.length) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(entries[i].key, style: TextStyle(fontSize: 10, color: AppColors.lightTextColor)),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: maxY > 4 ? (maxY / 4).ceilToDouble() : 1,
                  getTitlesWidget: (v, _) => Text(v.toInt().toString(), style: TextStyle(fontSize: 10, color: AppColors.lightTextColor)),
                ),
              ),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(color: AppColors.borderColor, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            barGroups: List.generate(entries.length, (i) => BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: entries[i].value.toDouble(),
                  color: Brand.blue,
                  width: 26,
                  borderRadius: BorderRadius.zero,
                ),
              ],
            )),
          ),
        ),
      ),
    );
  }
}

class _TripLanes extends StatelessWidget {
  const _TripLanes({required this.controller});
  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final deliveries = controller.allCustomerDeliveries;
    final completed = deliveries.where((d) => d.isDelivered).length;
    final inProgress = deliveries.where((d) => d.hasStarted && d.isNotDelivered).length;
    final newTrips = deliveries.where((d) => d.hasNotStarted && !d.isCanceled).length;
    final cancelled = deliveries.where((d) => d.isCanceled).length;
    final total = completed + inProgress + newTrips + cancelled;

    return _AnalyticsCard(
      title: 'Where the trips are',
      child: SizedBox(
        height: 180,
        child: total == 0
            ? Center(child: AppText.thin('No trips yet', color: AppColors.lightTextColor))
            : Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _Lane('Not started', newTrips, total, Brand.amber),
                  _Lane('On the road', inProgress, total, Brand.sky),
                  _Lane('Completed', completed, total, Brand.leaf),
                  _Lane('Cancelled', cancelled, total, Brand.red),
                ],
              ),
      ),
    );
  }
}

/// One status, drawn as a lane as long as its share of all trips.
class _Lane extends StatelessWidget {
  const _Lane(this.label, this.value, this.total, this.color);
  final String label;
  final int value, total;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: AppText.thin(label, fontSize: 13)),
            CodeText('$value', size: 17, color: AppColors.textColor),
          ]),
          const SizedBox(height: 2),
          Container(
            height: 7,
            color: AppColors.surfaceColor,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value / total,
              child: ColoredBox(color: color, child: const SizedBox.expand()),
            ),
          ),
        ],
      );
}

/// Every driver as a lorry in the yard: standing free or out.
class _Yard extends StatelessWidget {
  const _Yard({required this.controller});
  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final busy = controller.allUnavailableDrivers.length;
    final free = controller.allAvailableDrivers.length;
    return _AnalyticsCard(
      title: 'The yard',
      child: SizedBox(
        height: 180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.thin('$free free, $busy with an open trip', fontSize: 13),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final d in controller.allAvailableDrivers)
                      _lorry(d.name, "free", Brand.leaf),
                    for (final d in controller.allUnavailableDrivers)
                      _lorry(d.name, "has an open trip",
                          AppColors.lightTextColor.withValues(alpha: 0.45)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lorry(String? name, String state, Color color) => Tooltip(
        message: "${name ?? "Driver"}, $state",
        child: Icon(Icons.local_shipping, size: 28, color: color),
      );
}

class _AnalyticsCard extends StatelessWidget {
  const _AnalyticsCard({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CurvedContainer(
      border: Border.all(color: AppColors.borderColor),
      radius: 12,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.bold(title, fontSize: 17),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}