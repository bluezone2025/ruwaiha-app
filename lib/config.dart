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

/// Colours taken from the website (ruwaihakw.com).
class RColors {
  static const Color brown = Color(0xFF997654); // top bar, buttons, marquee
  static const Color brownDark = Color(0xFF7A5C40);
  static const Color sand = Color(0xFFFEEDDB); // header
  static const Color sandSoft = Color(0xFFFBF5EE); // image backgrounds
  static const Color ink = Color(0xFF1C1C1C); // titles
  static const Color text = Color(0xFF2B2F38);
  static const Color muted = Color(0xFF8A8178);
  static const Color line = Color(0xFFEDE3D8);
  static const Color bg = Color(0xFFFFFFFF);
  static const Color dark = Color(0xFF1E1E1E); // dark buttons
  static const Color sale = Color(0xFFB4442E);
}
