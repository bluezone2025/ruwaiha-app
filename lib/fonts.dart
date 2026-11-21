import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// App fonts.
/// Arabic: FF Shamel Family Sans One. Its files are not free to download, so they are not in the code:
/// put the licensed .ttf / .otf files in assets/fonts/ and the app picks them up on the next build.
/// Until then Arabic falls back to Alexandria (Google Fonts) so the app still builds and looks consistent.
/// English: Jost (Google Fonts).
class AppFonts {
  static const String shamel = 'ShamelSansOne';
  static bool shamelReady = false;

  /// Loads every font file found in assets/fonts/ as the Shamel family.
  static Future<void> load() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final files = manifest.listAssets().where((a) {
        final l = a.toLowerCase();
        return l.startsWith('assets/fonts/') && (l.endsWith('.ttf') || l.endsWith('.otf'));
      }).toList();
      if (files.isEmpty) return;
      final loader = FontLoader(shamel);
      for (final f in files) {
        loader.addFont(rootBundle.load(f));
      }
      await loader.load();
      shamelReady = true;
    } catch (_) {
      shamelReady = false;
    }
  }

  static String get english => GoogleFonts.jost().fontFamily ?? 'Jost';
  static String get arabicFallback => GoogleFonts.alexandria().fontFamily ?? 'Alexandria';
  static String get arabic => shamelReady ? shamel : arabicFallback;

  /// Main family for the current language, then the fallbacks for letters it does not have.
  static String family(bool ar) => ar ? arabic : english;
  static List<String> fallback(bool ar) => ar ? [arabicFallback, english] : [arabic, arabicFallback];
}
