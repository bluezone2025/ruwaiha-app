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

  /// Fonts chosen in the platform's App Studio ('' = built-in choice: Shamel when its files are in the
  /// build, otherwise Alexandria; English Jost).
  static String arabicChoice = '';
  static String englishChoice = '';

  static const Map<String, String> _googleNames = {
    'alexandria': 'Alexandria',
    'ibm_plex_arabic': 'IBM Plex Sans Arabic',
    'readex_pro': 'Readex Pro',
    'cairo': 'Cairo',
    'tajawal': 'Tajawal',
    'almarai': 'Almarai',
    'jost': 'Jost',
    'montserrat': 'Montserrat',
    'poppins': 'Poppins',
    'inter': 'Inter',
    'lato': 'Lato',
    'playfair': 'Playfair Display',
  };

  static String? _google(String key) {
    final name = _googleNames[key];
    if (name == null) return null;
    try {
      return GoogleFonts.getFont(name).fontFamily;
    } catch (_) {
      return null;
    }
  }

  static String get english {
    if (englishChoice.isNotEmpty && englishChoice != 'jost') {
      final g = _google(englishChoice);
      if (g != null) return g;
    }
    return jostReady ? jost : (GoogleFonts.jost().fontFamily ?? 'Jost');
  }

  static String get arabicFallback => alexandriaReady ? alexandria : (GoogleFonts.alexandria().fontFamily ?? 'Alexandria');

  static String get arabic {
    switch (arabicChoice) {
      case '':
        return shamelReady ? shamel : arabicFallback;
      case 'shamel':
        return shamelReady ? shamel : arabicFallback;
      case 'alexandria':
        return arabicFallback;
      default:
        return _google(arabicChoice) ?? arabicFallback;
    }
  }

  /// Main family for the current language, then the fallbacks for letters it does not have.
  static String family(bool ar) => ar ? arabic : english;
  static List<String> fallback(bool ar) => ar ? [arabicFallback, english] : [arabic, arabicFallback];

  /// A text style in the app font for places that do not inherit it (button styles).
  static TextStyle style({double? size, FontWeight? weight, Color? color}) =>
      TextStyle(fontFamily: family(ar), fontFamilyFallback: fallback(ar), fontSize: size, fontWeight: weight, color: color);
}

/// The app type scale: every text role has one size and one weight, set here only.
/// Heavy weights are kept for prices; titles are light or medium, body text is regular.
class TX {
  static const FontWeight light = FontWeight.w300;
  static const FontWeight regular = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight strong = FontWeight.w600;

  static const TextStyle display = TextStyle(fontSize: 22, fontWeight: light, height: 1.45); // product name, hero titles
  static const TextStyle headline = TextStyle(fontSize: 19, fontWeight: regular, height: 1.4); // banners, sheet headlines
  static const TextStyle section = TextStyle(fontSize: 17, fontWeight: medium, height: 1.4); // "New arrivals", section heads
  static const TextStyle title = TextStyle(fontSize: 14.5, fontWeight: medium, height: 1.45); // list rows, labels of blocks
  static const TextStyle cardTitle = TextStyle(fontSize: 13, fontWeight: regular, height: 1.45); // product name on a card
  static const TextStyle body = TextStyle(fontSize: 14, fontWeight: regular, height: 1.8); // descriptions, page text
  static const TextStyle small = TextStyle(fontSize: 12.5, fontWeight: regular, height: 1.6); // secondary lines
  static const TextStyle label = TextStyle(fontSize: 12, fontWeight: medium); // chips, links
  static const TextStyle caption = TextStyle(fontSize: 11, fontWeight: regular); // tiny labels, nav
  static const TextStyle price = TextStyle(fontSize: 14, fontWeight: strong); // the only heavy text on a card
  static const TextStyle button = TextStyle(fontSize: 14, fontWeight: medium);
}
