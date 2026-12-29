import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:transborder_logistics/src/features/dashboard/repository/app_repo.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';

/// Shown after signing in with 0000, which works for anyone who knows the phone
/// number until a PIN is set. It cannot be dismissed.
class SetPinDialog extends StatefulWidget {
  const SetPinDialog({super.key});

  @override
  State<SetPinDialog> createState() => _SetPinDialogState();
}

class _SetPinDialogState extends State<SetPinDialog> {
  final _pin = TextEditingController();
  final _again = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    _again.dispose();
    super.dispose();
  }

  String? _problem() {
    if (_pin.text.length != 4) return "Enter 4 digits";
    if (_pin.text == "0000") return "Choose a PIN other than 0000";
    if (_pin.text != _again.text) return "The PINs do not match";
    return null;
  }

  Future<void> _save() async {
    final problem = _problem();
    setState(() {
      _error = problem;
      _busy = problem == null;
    });
    if (problem != null) return;
    try {
      await Get.find<AppRepo>().resetPassword(_pin.text);
      if (mounted) Navigator.of(context).pop();
      Ui.showInfo("Your PIN is set");
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(TextEditingController controller, String label) => TextField(
        controller: controller,
        enabled: !_busy,
        obscureText: true,
        maxLength: 4,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label, counterText: ""),
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text("Choose your PIN"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(_pin, "New PIN"),
            _field(_again, "Repeat PIN"),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? "Saving..." : "Save"),
          ),
        ],
      ),
    );
  }
}
