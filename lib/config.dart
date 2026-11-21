import 'package:flutter/material.dart';

/// Everything that ties the app to the Ruwaiha store lives here.
class AppConfig {
  static const String siteUrl = 'https://ruwaihakw.com';
  static const String apiUrl = '$siteUrl/api';
  static const String appName = 'رويحه';
  static const String logoUrl = '$siteUrl/uploads/settings/6ac782fbbf1cf_1791460091.webp';
  static const String currencyAr = 'د.ك';
  static const String currencyEn = 'KWD';

  /// Online payment needs a server address that returns the gateway payment link for an app order.
  /// The store's API has none yet (the website pays through Hesabe), so the app offers cash on delivery.
  /// Turn this on once that address exists: the app already opens the returned link in a secure page.
  static const bool onlinePayment = false;
}

/// App colours: the burgundy identity of the new design (names kept so every screen follows it).
class RColors {
  static const Color brown = Color(0xFF6B1024); // ruby: buttons, accents
  static const Color brownDark = Color(0xFF3B0813); // burgundy
  static const Color sand = Color(0xFFF7F3EE); // cream header
  static const Color sandSoft = Color(0xFFFAF7F2); // soft cream
  static const Color ink = Color(0xFF1A1817); // titles
  static const Color text = Color(0xFF3A3A3A);
  static const Color muted = Color(0xFF8A817A);
  static const Color line = Color(0xFFEBE6DD); // stone hairlines
  static const Color bg = Color(0xFFFAF7F2);
  static const Color dark = Color(0xFF1A1817); // dark buttons
  static const Color sale = Color(0xFFB4442E);
}
