import 'package:flutter/material.dart';

import 'app_config.dart';

/// Everything that ties the app to the Ruwaiha store lives here.
class AppConfig {
  static const String defaultSite = 'https://ruwaihakw.com';
  static const String appName = 'رويحه';

  /// The store API: the one set in App Studio when the app has a key there, otherwise Ruwaiha's.
  static String get apiUrl => BzApp.instance.apiBase ?? '$defaultSite/api';
  static String get siteUrl {
    final a = apiUrl;
    return a.endsWith('/api') ? a.substring(0, a.length - 4) : a;
  }

  static String get logoUrl => BzApp.instance.logo.isNotEmpty
      ? BzApp.instance.logo
      : (BzApp.instance.apiBase == null ? '$defaultSite/uploads/settings/6ac782fbbf1cf_1791460091.webp' : '');
  static const String currencyAr = 'د.ك';
  static const String currencyEn = 'KWD';

  /// Online payment needs a server address that returns the gateway payment link for an app order.
  /// The store's API has none yet (the website pays through Hesabe), so the app offers cash on delivery.
  /// Turn this on once that address exists: the app already opens the returned link in a secure page.
  static const bool onlinePayment = false;
}

/// App colours. They follow the design published from the platform (App Studio) and fall back to the
/// built-in burgundy identity (names kept so every screen follows it).
class RColors {
  static const Color brown = TokColor('primary', 0xFF6B1024); // buttons, accents
  /// [brown] for writing and lines on white: the text colour instead when [brown] is too light to read.
  static const Color brownInk = TokColor('primaryInk', 0xFF6B1024);
  /// The writing on a [brown] button: white on a dark colour, the text colour on a light one.
  static const Color onBrown = TokColor('onPrimary', 0xFFFFFFFF);
  static const Color brownDark = TokColor('hero', 0xFF3B0813); // dark burgundy
  static const Color sand = TokColor('background', 0xFFF7F3EE); // header
  static const Color sandSoft = TokColor('background', 0xFFFAF7F2);
  static const Color ink = TokColor('text', 0xFF1A1817); // titles
  static const Color text = TokColor('text2', 0xFF3A3A3A);
  static const Color muted = TokColor('muted', 0xFF8A817A);
  static const Color line = Color(0xFFEBE6DD); // hairlines
  static const Color bg = TokColor('background', 0xFFFAF7F2);
  static const Color surface = TokColor('surface', 0xFFFFFFFF); // cards
  static const Color dark = TokColor('text', 0xFF1A1817); // dark buttons
  static const Color sale = Color(0xFFB4442E);
}
