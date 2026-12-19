import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Resolves iOS semantic colors against the app theme, including an in-app
/// appearance override that may differ from the device appearance.
Color resolveIosSystemColor(BuildContext context, CupertinoDynamicColor color) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final highContrast = MediaQuery.highContrastOf(context);
  final elevated =
      CupertinoUserInterfaceLevel.maybeOf(context) ==
      CupertinoUserInterfaceLevelData.elevated;

  if (elevated) {
    if (isDark) {
      return highContrast
          ? color.darkHighContrastElevatedColor
          : color.darkElevatedColor;
    }
    return highContrast ? color.highContrastElevatedColor : color.elevatedColor;
  }
  if (isDark) {
    return highContrast ? color.darkHighContrastColor : color.darkColor;
  }
  return highContrast ? color.highContrastColor : color.color;
}
