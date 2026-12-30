import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:syncfusion_flutter_signaturepad/signaturepad.dart';
import 'package:transborder_logistics/src/features/dashboard/controllers/dashboard_controller.dart';
import 'package:transborder_logistics/src/features/tracking/trip_tracker.dart';
import 'package:transborder_logistics/src/global/model/barrel.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/global/ui/widgets/others/containers.dart';
import 'package:transborder_logistics/src/global/ui/widgets/others/others.dart';
import 'package:transborder_logistics/src/src_barrel.dart';

/// The driver's one action on a trip: start it, then confirm each delivery.
class DriverTripButton extends StatelessWidget {
  const DriverTripButton(this.delivery, {super.key});
  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    return AppButton(
      text: delivery.hasNotStarted ? "Start Trip" : "Confirm Delivery",
      onPressed: () async {
        final done = await Get.bottomSheet<bool>(
          delivery.hasNotStarted
              ? StartTripSheet(delivery)
              : ConfirmDeliverySheet(delivery),
          isScrollControlled: true,
          // Dragging would steal the strokes of the signature.
          enableDrag: false,
        );
        if (done != true) return;
        // This page shows the trip as it was, so go back to the fresh list.
        if (context.mounted) Navigator.of(context).pop();
        await Get.find<DashboardController>().getCustomerDelivery();
      },
    );
  }
}

/// Runs [action], closing the sheet with `true` on success and showing the
/// reason, with the sheet still open, on failure.
mixin _SheetAction<T extends StatefulWidget> on State<T> {
  bool busy = false;

  Future<void> run(String success, Future<bool> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!await action()) return;
      if (mounted) Navigator.of(context).pop(true);
      Ui.showInfo(success);
    } catch (e) {
      Ui.showError(e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget sheet(String title, List<Widget> children, VoidCallback onConfirm) {
    return SingleChildScrollView(
      child: CurvedContainer(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(3),
          topRight: Radius.circular(3),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText.medium(title),
              const SizedBox(height: 16),
              ...children,
              const SizedBox(height: 24),
              if (busy)
                const Center(child: CircularProgressIndicator())
              else ...[
                AppButton(text: "Confirm", onPressed: onConfirm),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text("Not now"),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class StartTripSheet extends StatefulWidget {
  const StartTripSheet(this.delivery, {super.key});
  final Delivery delivery;

  @override
  State<StartTripSheet> createState() => _StartTripSheetState();
}

class _StartTripSheetState extends State<StartTripSheet> with _SheetAction {
  @override
  Widget build(BuildContext context) {
    return sheet(
      "Start Trip",
      [
        AppText.thin(
          "Start trip ${widget.delivery.waybill} now?",
          fontSize: 15,
        ),
        const SizedBox(height: 10),
        AppText.thin(
          "From the start until the last delivery, Transborder Logistics records "
          "where this phone is, also when the screen is off, so the office can "
          "follow the trip. It stops when the trip ends.",
          fontSize: 14,
          color: AppColors.lightTextColor,
        ),
      ],
      () => run(
        "Trip started",
        () async {
          await Get.find<TripTracker>().askPermission();
          return Get.find<DashboardController>()
              .startDelivery(widget.delivery.id);
        },
      ),
    );
  }
}

class ConfirmDeliverySheet extends StatefulWidget {
  const ConfirmDeliverySheet(this.delivery, {super.key});
  final Delivery delivery;

  @override
  State<ConfirmDeliverySheet> createState() => _ConfirmDeliverySheetState();
}

class _ConfirmDeliverySheetState extends State<ConfirmDeliverySheet>
    with _SheetAction {
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final _pad = GlobalKey<SfSignaturePadState>();
  late final List<int> _pending = widget.delivery.pendingStopIndexes;
  late int? _stop = _pending.length == 1 ? _pending.first : null;
  String _photo = "";
  bool _signed = false;

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final stop = _stop;
    if (stop == null) throw "Select the facility";
    if (_name.text.trim().isEmpty) throw "Enter the receiver's name";
    if (_contact.text.trim().isEmpty) throw "Enter the receiver's contact";
    if (_photo.isEmpty) throw "Add a photo as proof of delivery";
    if (!_signed) throw "The receiver must sign";

    final image = await _pad.currentState!.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw "Could not read the signature. Please sign again";

    return Get.find<DashboardController>().stopDelivery(
      widget.delivery.id,
      stop,
      _photo,
      _name.text.trim(),
      _contact.text.trim(),
      Uint8List.sublistView(png),
    );
  }

  Widget _field(TextEditingController controller, String label,
      [TextInputType? type]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        enabled: !busy,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stops = widget.delivery.stops;
    return sheet(
      "Confirm Delivery",
      [
        // By position, not name: a trip may visit the same facility twice.
        DropdownButtonFormField<int>(
          initialValue: _stop,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: "Facility",
            border: OutlineInputBorder(),
          ),
          items: [
            for (final i in _pending)
              DropdownMenuItem(
                value: i,
                child: Text(
                  "${i + 1}. ${stops[i]}",
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: busy ? null : (v) => setState(() => _stop = v),
        ),
        if (_stop != null)
          for (final item in widget.delivery.itemsForStop(_stop!))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AppText.thin(
                item.invoiceNo.isEmpty
                    ? item.type
                    : "${item.type} (Invoice ${item.invoiceNo})",
                fontSize: 12,
              ),
            ),
        const SizedBox(height: 12),
        _field(_name, "Receiver's name"),
        _field(_contact, "Receiver's contact", TextInputType.phone),
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () async {
                  final path = await Get.bottomSheet<String>(const ChooseCam());
                  if (path != null && mounted) setState(() => _photo = path);
                },
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(_photo.isEmpty ? "Add photo" : "Change photo"),
        ),
        if (_photo.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: UniversalImage(_photo, height: 120, fit: BoxFit.contain),
          ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            AppText.thin("Receiver's signature", fontSize: 13),
            TextButton(
              onPressed: busy
                  ? null
                  : () {
                      _pad.currentState?.clear();
                      setState(() => _signed = false);
                    },
              child: const Text("Clear"),
            ),
          ],
        ),
        Container(
          height: 140,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.borderColor),
          ),
          child: SfSignaturePad(
            key: _pad,
            // Always dark on white, so it stays readable on the waybill.
            backgroundColor: Colors.white,
            strokeColor: Colors.black,
            onDrawEnd: () => setState(() => _signed = true),
          ),
        ),
      ],
      () => run("Delivery confirmed", _submit),
    );
  }
}
