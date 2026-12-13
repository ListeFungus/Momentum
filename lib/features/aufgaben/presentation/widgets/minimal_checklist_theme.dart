import 'package:flutter/material.dart';

/// Local list palette. The rest of the app keeps its existing theme.
class MinimalChecklistColors {
  const MinimalChecklistColors._(this.dark);

  factory MinimalChecklistColors.of(BuildContext context) =>
      MinimalChecklistColors._(Theme.of(context).brightness == Brightness.dark);

  final bool dark;
  Color get background => Color(dark ? 0xFF14191C : 0xFFF4F6F5);
  Color get open => Color(dark ? 0xFF1B2226 : 0xFFFFFFFF);
  Color get recorded => Color(dark ? 0xFF1A2924 : 0xFFE5F1E9);
  Color get text => Color(dark ? 0xFFEEF2F1 : 0xFF202C28);
  Color get muted => Color(dark ? 0xFFA9B5B7 : 0xFF53655E);
  Color get line => Color(dark ? 0xFF333E42 : 0xFFD6DFDB);
  Color get accent => Color(dark ? 0xFF94D0B1 : 0xFF216744);
  Color get control => Color(dark ? 0xFF293338 : 0xFFEDF1EF);
  Color get success => Color(dark ? 0xFF316849 : 0xFFB9DFC5);
  Color get failure => Color(dark ? 0xFF7A4147 : 0xFFF0C4C6);
  Color get missing => Color(dark ? 0xFF3C484E : 0xFFD6DEDB);
  Color get outline => Color(dark ? 0xFF5B676B : 0xFF8D9B95);
  Color get successOutline => Color(dark ? 0xFF9DE2BB : 0xFF236541);
  Color get failureOutline => Color(dark ? 0xFFF2A4A8 : 0xFF9B353E);
  Color get measured => const Color(0xFF436879);
}
