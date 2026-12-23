// Inventory / invoice palette.
//
// These names are unchanged so the inventory and invoice widgets keep
// compiling; the values now point at the shared tokens in theme/app_theme.dart
// so those screens match the rest of the app.

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

const inventoryGreen = AppPalette.success;
const inventoryGreenDark = Color(0xFF115E33);
const inventoryMint = AppPalette.successSoft;
const inventoryPage = AppPalette.canvas;
const inventoryLine = AppPalette.line;
const inventoryMuted = AppPalette.muted;
const inventoryInk = AppPalette.ink;
const inventoryLow = AppPalette.danger;
const inventoryLowBg = AppPalette.dangerSoft;
const inventoryWarn = AppPalette.warning;
const inventoryWarnBg = AppPalette.warningSoft;

const inventoryMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
