import 'package:flutter/material.dart';
import '/src/app/app_barrel.dart';
import '/src/global/ui/brand/brand.dart';

///This is the general widget for text in this app
///use this rather than the flutter provided text widget
///
/// static methods are provided for fontWeights
/// eg. AppText.semiBoldItalic(
///       "my text",
///       fontSize: 20,
///      )...
///   for -> fontWeight = 600
///          fontSize = 20
///          fontStyle = italic
///
/// if there are font weight that are not provided here
/// feel free to add a  method for it.
/// happy coding :)
///
class AppText extends StatelessWidget {
  final String text;
  final FontWeight? weight;
  final double? fontSize;
  final FontStyle? style;
  final String? fontFamily;
  final Color? color;
  final TextAlign? alignment;
  final TextDecoration? decoration;
  final TextOverflow overflow;
  final int? maxlines;

  ///fontSize = 14
  const AppText(
    this.text, {
    Key? key,
    this.weight = FontWeight.w500,
    this.fontSize,
    this.style = FontStyle.normal,
    this.color,
    this.fontFamily,
    this.alignment = TextAlign.start,
    this.overflow = TextOverflow.visible,
    this.maxlines,
    this.decoration,
  }) : super(key: key);

  ///fontSize: 15
  ///weight: w700
  static AppText bold(
    String text, {
    Color? color,
    String? fontFamily,
    TextAlign? alignment,
    double? fontSize = 16,
  }) =>
      AppText(
        text,
        weight: FontWeight.w700,
        fontFamily: fontFamily,
        color: color,
        alignment: alignment,
        fontSize: fontSize,
      );

  ///fontSize: 15
  ///weight: w300
  static AppText thin(
    String text, {
    Color? color,
    String? fontFamily,
    TextAlign? alignment,
    TextOverflow overflow = TextOverflow.visible,
    int? maxlines,
    double? fontSize = 16,
  }) =>
      AppText(
        text,
        weight: FontWeight.w400,
        color: color,
        alignment: alignment,
        fontFamily: fontFamily,
        fontSize: fontSize,
        overflow: overflow,
        maxlines: maxlines,
      );

  ///weight: w500
  static AppText medium(
    String text, {
    Color? color,
    String? fontFamily,
    double fontSize = 16,
    int? maxlines,
    TextAlign? alignment,
    TextOverflow overflow = TextOverflow.visible,
  }) =>
      AppText(
        text,
        fontSize: fontSize,
        weight: FontWeight.w500,
        overflow: overflow,
        maxlines: maxlines,
        alignment: alignment,
        fontFamily: fontFamily,
        color: color,
      );

      ///weight: w500
  static AppText semiBold(
    String text, {
    Color? color,
    String? fontFamily,
    double fontSize = 16,
    TextAlign? alignment,
    TextOverflow overflow = TextOverflow.visible,
  }) =>
      AppText(
        text,
        fontSize: fontSize,
        weight: FontWeight.w600,
        overflow: overflow,
        alignment: alignment,
        fontFamily: fontFamily,
        color: color,
      );

  ///weight: w300
  ///fontSize: 16
  ///color: #FFFFFF
  static AppText button(
    String text, {
    Color? color,
    double fontSize = 16,
    TextAlign? alignment,
    TextDecoration? decoration,
  }) =>
      AppText(
        text,
        fontSize: fontSize,
        weight: FontWeight.w500,
        decoration: decoration,
        alignment: alignment,
        color: color ?? AppColors.white,
      );

  @override
  Widget build(BuildContext context) {
    // Headings use the condensed lettering of road signs. It is narrower, so it
    // is set a little larger to read at the size asked for.
    final heading = weight == FontWeight.w700 && fontFamily == null;
    final size = fontSize ?? 14;
    return Text(
      text,
      maxLines: maxlines,
      // softWrap: false,

      style: TextStyle(
          decoration: decoration,
          fontSize: heading ? size * 1.2 : size,
          color: color ?? AppColors.textColor,
          fontWeight: weight,
          overflow: overflow,
          fontStyle: style,
          fontFamily: heading ? Brand.display : fontFamily,
          height: heading ? 1.15 : 1.5),
      textAlign: alignment,
    );
  }
}
