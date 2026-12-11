import 'package:flutter/material.dart';

/// Palet warna aplikasi Kasir Toko.
/// Dominan putih dengan aksen deep maroon. Tanpa gradasi.
class AppColors {
  AppColors._();

  // Background & surface
  static const Color background = Color(0xFFF8F9FA);
  static const Color surface = Color(0xFFFFFFFF);

  // Primary (maroon)
  static const Color primary = Color(0xFF801828);
  static const Color primaryPressed = Color(0xFF5E111D);
  static const Color primaryTint = Color(0xFFFDF2F4);

  // Border / divider
  static const Color border = Color(0xFFE5E7EB);

  // Teks
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);

  // Status
  static const Color success = Color(0xFF15803D);
  static const Color successBackground = Color(0xFFDCFCE7);

  static const Color warning = Color(0xFFB45309);
  static const Color warningBackground = Color(0xFFFEF3C7);

  static const Color error = Color(0xFFB91C1C);
  static const Color errorBackground = Color(0xFFFEE2E2);

  // Netral
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color transparent = Color(0x00000000);
}
