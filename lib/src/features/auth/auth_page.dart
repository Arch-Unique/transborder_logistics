import 'package:hugeicons/hugeicons.dart';
import 'package:transborder_logistics/src/features/auth/controllers/auth_controller.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/global/ui/widgets/fields/custom_textfield.dart';
import 'package:transborder_logistics/src/global/ui/widgets/others/containers.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:transborder_logistics/src/global/ui/widgets/text/app_text.dart';

import '../../app/app_barrel.dart';
import '../../utils/utils_barrel.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final controller = Get.find<AuthController>();

  @override
  Widget build(BuildContext context) {
    final wide = Ui.isBigScreen(context);
    final form = SingleChildScrollView(
      padding: EdgeInsets.all(wide ? 48 : 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.bold('Sign in', fontSize: 34),
            const SizedBox(height: 4),
            AppText.thin(
              'Use the email or phone number your admin registered.',
              fontSize: 14,
              color: AppColors.lightTextColor,
            ),
            const SizedBox(height: 28),
            _LoginForm(controller: controller),
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.primaryColorBackground,
      body: wide
          ? Row(
              children: [
                const Expanded(flex: 6, child: _RoadPanel()),
                Expanded(flex: 5, child: Center(child: form)),
              ],
            )
          : Column(
              children: [
                const SizedBox(
                    height: 250, child: _RoadPanel(compact: true)),
                Expanded(
                    child: Align(alignment: Alignment.topCenter, child: form)),
              ],
            ),
    );
  }
}

/// Indigo cloth with the logo's hexagon woven in, and the road a waybill takes.
class _RoadPanel extends StatelessWidget {
  const _RoadPanel({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Brand.indigoDeep,
      child: CustomPaint(
        painter: HexWeave(const Color(0x10FFFFFF), size: compact ? 40 : 64),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.all(compact ? 24 : 56),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset(Assets.mark, height: compact ? 42 : 60),
                    const SizedBox(width: 14),
                    Text(
                      "Transborder\nLogistics",
                      style: TextStyle(
                        fontFamily: Brand.display,
                        fontWeight: FontWeight.w700,
                        fontSize: compact ? 23 : 32,
                        height: 1,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  compact
                      ? "From the store to the signature."
                      : "From the store\nto the signature.",
                  style: TextStyle(
                    fontFamily: Brand.display,
                    fontWeight: FontWeight.w700,
                    fontSize: compact ? 28 : 72,
                    height: 1,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: compact ? 16 : 40),
                const _WaybillRoad(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A lorry driving once along the three places every waybill passes.
class _WaybillRoad extends StatelessWidget {
  const _WaybillRoad();

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontSize: 14, color: Color(0xFFC3C8E6));
    final still = MediaQuery.of(context).disableAnimations;
    return Column(
      children: [
        SizedBox(
          height: 34,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: still
                ? Duration.zero
                : const Duration(milliseconds: 2600),
            curve: Curves.easeInOutCubic,
            builder: (_, t, lorry) => Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _Road())),
                Align(alignment: Alignment(t * 2 - 1, 0), child: lorry),
              ],
            ),
            child: Container(
              width: 42,
              height: 34,
              decoration:
                  ShapeDecoration(color: Brand.red, shape: Brand.shape(10)),
              child: const Icon(Icons.local_shipping,
                  color: Colors.white, size: 23),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text("Loading point", style: label),
            Text("On the road", style: label),
            Text("Signed for", style: label),
          ],
        ),
      ],
    );
  }
}

class _Road extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    canvas.drawRect(Rect.fromLTRB(0, y - 9, size.width, y + 9),
        Paint()..color = const Color(0xFF03050F));
    final dash = Paint()
      ..color = const Color(0xFFF2C14E)
      ..strokeWidth = 2;
    for (var x = 6.0; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, y), Offset(x + 11, y), dash);
    }
    for (final x in [9.0, size.width / 2, size.width - 9]) {
      canvas.drawCircle(Offset(x, y), 7, Paint()..color = Brand.cotton);
    }
  }

  @override
  bool shouldRepaint(_Road old) => false;
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({required this.controller});
  final AuthController controller;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  @override
  Widget build(BuildContext context) {
    return Form(
      key: widget.controller.authFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.medium('Email or phone', fontSize: 14,
              color: AppColors.lightTextColor),
          const SizedBox(height: 8),
          CurvedContainer(
            border: Border.all(color: AppColors.borderColor),
            radius: 14,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: CustomTextField(
              'Email or phone number',
              widget.controller.textControllers[0],
              prefix: HugeIcons.strokeRoundedUser,
              label: '',
              fs: 16,
              textAlign: TextAlign.start,
            ),
          ),
          const SizedBox(height: 20),
          AppText.medium('PIN', fontSize: 14,
              color: AppColors.lightTextColor),
          const SizedBox(height: 8),
          CurvedContainer(
            border: Border.all(color: AppColors.borderColor),
            radius: 14,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: CustomTextField(
              '••••',
              widget.controller.textControllers[1],
              prefix: HugeIcons.strokeRoundedLockPassword,
              label: '',
              fs: 16,
              textAlign: TextAlign.start,
              varl: FPL.password,
            ),
          ),
          const SizedBox(height: 8),
          Obx(() => widget.controller.errorText.value.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: Brand.red, size: 14),
                      const SizedBox(width: 6),
                      AppText.thin(
                        widget.controller.errorText.value,
                        fontSize: 12,
                        color: AppColors.red,
                      ),
                    ],
                  ),
                )
              : const SizedBox(height: 8)),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              onPressed: () async =>
                  await widget.controller.onAuthPressed(),
              text: 'Sign in',
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: AppText.thin(
              'Forgot your PIN? Ask your admin to reset it.',
              fontSize: 14,
              color: AppColors.lightTextColor,
            ),
          ),
        ],
      ),
    );
  }
}
