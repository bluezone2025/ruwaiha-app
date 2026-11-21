import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// App fonts.
/// Arabic: FF Shamel Family Sans One. Its files are not free to download, so they are not in the code:
/// put the licensed .ttf / .otf files in assets/fonts/ and the app picks them up on the next build.
/// Until then Arabic uses Alexandria. English: Jost.
/// Jost and Alexandria are downloaded as real files with every weight while building (tool/setup.sh, into
/// assets/gfonts/), so bold and light text use the true weights; if that download ever fails the app
/// falls back to fetching them from Google Fonts at run time.
class AppFonts {
  static const String shamel = 'ShamelSansOne';
  static const String jost = 'JostApp';
  static const String alexandria = 'AlexandriaApp';

  /// Current language, set by the app on every build (for styles made outside a widget).
  static bool ar = true;

  static bool shamelReady = false, jostReady = false, alexandriaReady = false;

  /// Registers every font file found in [folder] under [family]; each file keeps its own weight.
  static Future<bool> _family(List<String> assets, String family, String folder) async {
    final files = assets.where((a) {
      final l = a.toLowerCase();
      return l.startsWith(folder) && (l.endsWith('.ttf') || l.endsWith('.otf'));
    }).toList();
    if (files.isEmpty) return false;
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(rootBundle.load(f));
    }
    await loader.load();
    return true;
  }

  static Future<void> load() async {
    try {
      final assets = (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets();
      final r = await Future.wait([
        _family(assets, shamel, 'assets/fonts/').catchError((_) => false),
        _family(assets, jost, 'assets/gfonts/en/').catchError((_) => false),
        _family(assets, alexandria, 'assets/gfonts/ar/').catchError((_) => false),
      ]);
      shamelReady = r[0];
      jostReady = r[1];
      alexandriaReady = r[2];
    } catch (_) {}
  }

  static String get english => jostReady ? jost : (GoogleFonts.jost().fontFamily ?? 'Jost');
  static String get arabicFallback => alexandriaReady ? alexandria : (GoogleFonts.alexandria().fontFamily ?? 'Alexandria');
  static String get arabic => shamelReady ? shamel : arabicFallback;

  /// Main family for the current language, then the fallbacks for letters it does not have.
  static String family(bool ar) => ar ? arabic : english;
  static List<String> fallback(bool ar) => ar ? [arabicFallback, english] : [arabic, arabicFallback];

  /// A text style in the app font for places that do not inherit it (button styles).
  static TextStyle style({double? size, FontWeight? weight, Color? color}) =>
      TextStyle(fontFamily: family(ar), fontFamilyFallback: fallback(ar), fontSize: size, fontWeight: weight, color: color);
}
