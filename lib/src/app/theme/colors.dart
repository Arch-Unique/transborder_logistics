import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../global/services/app_service.dart';

abstract class AppColors {
  // static const Color primaryColorBackground = Color(0xFFFFFFFF);

  //Text Colors
  // static const Color textColor = Color(0xFF1A1A1A);
  static const Color accentColor = Color(0xFF3E9BDC);
  // static const Color darkTextColor = Color(0xFF000000);
  // static  const Color lightTextColor = Color(0xFFA3A3A3);

  //Action Colors
  // static const Color disabledColor = Color(0xFFE8E8E8);
  // static const Color borderColor = Color(0xFFE8E8E8);
  // static const Color circleBorderColor = Color(0xFFE8E8E8);
  // static const Color textBorderColor = Color(0xFFE8E8E8);
  static const Color textFieldColorOld = Colors.transparent;
  static const Color textFieldColor = Colors.transparent;

  //Other Colors
  static const Color red = Color(0xFFE5384A);
  static const Color green = Color(0xFF17A673);
  static const Color yellow = Color(0xFFC98200);
  // static const Color white = Colors.white;
  // static const Color black = Colors.black;
  // static const Color grey = Colors.grey;
  static const Color transparent = Colors.transparent;
  static final appService = Get.find<AppService>();

  static Color get primaryColorBackground {
    return appService.isDarkMode.value
        ? const Color(0xFF10163F)
        : const Color(0xFFE9ECF5);
  }

  /// The sheet a waybill is printed on.
  static Color get paper {
    return appService.isDarkMode.value
        ? const Color(0xFF1A2155)
        : const Color(0xFFF4EFE3);
  }

  static Color get textColor {
    return appService.isDarkMode.value
        ? const Color(0xFFF6F2E8)
        : const Color(0xFF171C3D);
  }

  static Color get darkTextColor {
    return appService.isDarkMode.value
        ? const Color(0xFFE4E0D6)
        : const Color(0xFF0D1130);
  }

  static Color get lightTextColor {
    return appService.isDarkMode.value
        ? const Color(0xFFAEB4D8)
        : const Color(0xFF565B7D);
  }

  static Color get borderColor {
    return appService.isDarkMode.value
        ? const Color(0xFF2F3872)
        : const Color(0xFFC9CFE3);
  }

  static Color get disabledColor {
    return appService.isDarkMode.value
        ? const Color(0xFF6F77A8)
        : const Color(0xFF9BA3C2);
  }

  static Color get circleBorderColor {
    return appService.isDarkMode.value
        ? const Color(0xFF6F77A8)
        : const Color(0xFF9BA3C2);
  }

  // Convenience getters for common colors
  static Color get white {
    return appService.isDarkMode.value ? const Color(0xFF1A2155) : const Color(0xFFFFFFFF);
  }

  static Color get black {
    return appService.isDarkMode.value ? const Color(0xFFFFFFFF) : const Color(0xFF171C3D);
  }

  static Color get grey {
    return appService.isDarkMode.value ? const Color(0xFFAEB4D8) : const Color(0xFF6B6F8C);
  }

  static Color get textBorderColor {
    return appService.isDarkMode.value
        ? const Color(0xFF6F77A8)
        : const Color(0xFF9BA3C2);
  }

  static const int _primaryColorValue = 0xFFCF2233;

  static const MaterialColor primaryColor =
      MaterialColor(_primaryColorValue, <int, Color>{
        50: Color(0xFFFBE9E7),
        100: Color(0xFFFFCDD2),
        200: Color(0xFFEF9A9A),
        300: Color(0xFFE57373),
        400: Color(0xFFEF5350),
        500: Color(_primaryColorValue),
        600: Color(0xFFC62828),
        700: Color(0xFFB71C1C),
        800: Color(0xFF8B1515),
        900: Color(0xFF5F0E0E),
      });
      static Color get cardBackground {
    return appService.isDarkMode.value
        ? const Color(0xFF1A2155)
        : const Color(0xFFFFFFFF);
  }

  static Color get surfaceColor {
    return appService.isDarkMode.value
        ? const Color(0xFF222A66)
        : const Color(0xFFDCE1F0);
  }
}
