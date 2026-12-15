import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';

/// A colour that follows the design published from the platform (App Studio).
/// It is a const Color, so every `const` widget that uses it keeps compiling, but its value is read
/// from [Tokens] each time it is painted. The app rebuilds itself when the design changes.
class TokColor extends Color {
  final String k;
  final int fb;
  const TokColor(this.k, this.fb) : super(fb);

  Color get _c => Tokens.resolve(k) ?? Color(fb);

  @override
  double get a => _c.a;
  @override
  double get r => _c.r;
  @override
  double get g => _c.g;
  @override
  double get b => _c.b;

  // Gradient stops of the dark hero, worked out from the design colours.
  static const TokColor heroLight = TokColor('heroLight', 0xFF7D1029);
  static const TokColor hero = TokColor('hero', 0xFF3E0712);
  static const TokColor heroDeep = TokColor('heroDeep', 0xFF170207);
  static const TokColor garnet = TokColor('garnet', 0xFF24040B);
}

/// The live design values. Empty = the built-in look (the app as it was before App Studio).
class Tokens {
  static final Map<String, Color> _live = {};
  static double radius = 18;
  static double scale = 1.0;

  /// The text size in use: the phone's own setting times [scale] (set by the app's builder).
  static double text = 1.0;

  static Color? resolve(String k) {
    if (_live.isEmpty) return null;
    final direct = _live[k];
    if (direct != null) return direct;
    final primary = _live['primary'], hero = _live['hero'], text = _live['text'];
    switch (k) {
      case 'primaryInk':
        if (primary == null) return null;
        return primary.computeLuminance() > .45 ? (text ?? const Color(0xFF1A1817)) : primary;
      case 'onPrimary':
        if (primary == null) return null;
        return primary.computeLuminance() > .5 ? (text ?? const Color(0xFF1A1817)) : Colors.white;
      case 'heroLight':
        return primary == null ? null : Color.lerp(primary, Colors.white, .06);
      case 'heroDeep':
        return hero == null ? null : Color.lerp(hero, Colors.black, .62);
      case 'garnet':
        return hero == null ? null : Color.lerp(hero, Colors.black, .35);
      case 'heroDark':
        return hero == null ? null : Color.lerp(hero, Colors.black, .45);
      case 'navOn':
        return hero == null ? null : Color.lerp(hero, Colors.white, .12);
      case 'text2':
        return text == null ? null : Color.lerp(text, Colors.white, .15);
    }
    return null;
  }

  /// Corner radius scaled to the published one ([x] is the radius the default design uses, 18 = 1:1).
  static double r(double x) => x * radius / 18;

  static Color? _hex(dynamic v) {
    final s = '$v'.replaceAll('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(s)) return null;
    return Color(int.parse('FF$s', radix: 16));
  }

  static void apply(Map<String, dynamic> cfg) {
    _live.clear();
    final colors = cfg['colors'];
    if (colors is Map) {
      colors.forEach((k, v) {
        final c = _hex(v);
        if (c != null) _live['$k'] = c;
      });
    }
    final shape = cfg['shape'];
    radius = (shape is Map && shape['radius'] is num) ? (shape['radius'] as num).toDouble().clamp(0, 32).toDouble() : 18;
    final fonts = cfg['fonts'];
    scale = (fonts is Map && fonts['scale'] is num) ? (fonts['scale'] as num).toDouble().clamp(.85, 1.2).toDouble() : 1.0;
    if (fonts is Map) {
      AppFonts.arabicChoice = '${fonts['arabic'] ?? ''}';
      AppFonts.englishChoice = '${fonts['english'] ?? ''}';
    }
  }
}

/// The client's app as set in the platform's App Studio: design, home blocks, tabs, features and the
/// store API. Builds without BZ_APP_KEY (like the Ruwaiha build) keep the built-in look and store.
class BzApp extends ChangeNotifier {
  BzApp._();
  static final BzApp instance = BzApp._();

  static const String key = String.fromEnvironment('BZ_APP_KEY');
  static const String platform = String.fromEnvironment('BZ_PLATFORM', defaultValue: 'https://bluezoneos.com');
  static const String _cacheKey = 'bz_app_config_v1';

  Map<String, dynamic> config = {};
  String? apiBase;
  String? appName;

  /// Goes up every time a new design is applied; the app uses it to rebuild everything.
  int revision = 0;

  /// Key used by the simulator (from its URL) instead of the built-in one.
  String _key = key;

  bool get active => config.isNotEmpty;

  List<Map<String, dynamic>> get home {
    final h = config['home'];
    if (h is! List || h.isEmpty) {
      return const ['hero', 'categories', 'new_arrivals', 'offers', 'curated', 'featured_ad', 'all_products']
          .map((t) => <String, dynamic>{'type': t, 'on': true})
          .toList();
    }
    return h.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
  }

  bool nav(String k) {
    final n = config['nav'];
    return !(n is Map && n[k] == false);
  }

  bool feature(String k) {
    final f = config['features'];
    return !(f is Map && f[k] == false);
  }

  String brandName(bool ar) {
    final b = config['brand'];
    if (b is Map) {
      final v = '${ar ? b['name_ar'] : b['name_en']}'.trim();
      if (v.isNotEmpty && v != 'null') return v;
      final other = '${ar ? b['name_en'] : b['name_ar']}'.trim();
      if (other.isNotEmpty && other != 'null') return other;
    }
    return appName ?? '';
  }

  String get logo {
    final b = config['brand'];
    return b is Map ? '${b['logo'] ?? ''}' : '';
  }

  /// The shape of the top of the home page and its settings (App Studio "شكل الهيرو").
  Map<String, dynamic> get hero {
    final h = config['hero'];
    return h is Map ? Map<String, dynamic>.from(h) : const {'style': 'products'};
  }

  String get heroStyle => '${hero['style'] ?? 'products'}';

  /// A settings group of the design (e.g. 'categories', 'products'); empty when not set.
  Map<String, dynamic> group(String k) {
    final g = config[k];
    return g is Map ? Map<String, dynamic>.from(g) : const <String, dynamic>{};
  }

  /// One choice inside a settings group, or [def] when the design does not set it.
  String opt(String g, String k, String def) {
    final v = group(g)[k];
    final t = v == null ? '' : '$v'.trim();
    return t.isEmpty || t == 'null' ? def : t;
  }

  void _apply(Map<String, dynamic> data, {bool restart = true}) {
    final cfg = data['config'];
    if (cfg is! Map) return;
    config = Map<String, dynamic>.from(cfg);
    final api = '${data['api_base'] ?? ''}'.trim();
    if (api.startsWith('https://')) apiBase = api.endsWith('/') ? api.substring(0, api.length - 1) : api;
    final name = '${data['app_name'] ?? ''}'.trim();
    if (name.isNotEmpty) appName = name;
    Tokens.apply(config);
    if (restart) revision++;
  }

  /// Before the first frame: the last design saved on the phone. Then a fresh copy from the platform.
  Future<void> init({String? overrideKey, String? overrideApi}) async {
    if (overrideKey != null && overrideKey.isNotEmpty) _key = overrideKey;
    if (overrideApi != null && overrideApi.startsWith('https://')) apiBase = overrideApi;
    if (_key.isEmpty) return;
    bool hadCache = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_cacheKey:$_key');
      if (raw != null) {
        _apply(Map<String, dynamic>.from(jsonDecode(raw) as Map));
        hadCache = true;
      }
    } catch (_) {}
    // A new design is saved now and shown from the next start, so an open screen never changes under
    // the customer; on the very first start (nothing saved yet) it is shown at once.
    final fresh = refresh(applyNow: !hadCache);
    if (!hadCache) await fresh.timeout(const Duration(seconds: 4), onTimeout: () {});
  }

  Future<void> refresh({bool applyNow = false}) async {
    if (_key.isEmpty) return;
    try {
      final res = await http.get(Uri.parse('$platform/api/bz/app/$_key'), headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return;
      final body = jsonDecode(res.body);
      final data = body is Map ? body['data'] : null;
      if (data is! Map) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_cacheKey:$_key', jsonEncode(data));
      if (applyNow) {
        _apply(Map<String, dynamic>.from(data));
        notifyListeners();
      }
    } catch (_) {}
  }

  /// The studio asks the simulator to open a screen: 'home', 'products' or 'categories'.
  final ValueNotifier<String> openScreen = ValueNotifier<String>('');

  void open(String screen) {
    openScreen.value = '';
    openScreen.value = screen;
  }

  /// True while the start screen is held on (at app start, or replayed from the studio).
  bool splashing = false;
  Timer? _splashTimer;

  void showSplash(Duration d) {
    splashing = true;
    notifyListeners();
    _splashTimer?.cancel();
    _splashTimer = Timer(d, () {
      splashing = false;
      notifyListeners();
    });
  }

  /// The studio's simulator: a draft design sent from the page around it (not saved on the device).
  /// It does not restart the app: the open screen, tab and scroll stay, and every screen is drawn again
  /// at once with the new design (a restart jumped back to the top of the home page and reloaded it,
  /// so a change lower down or on another screen was never seen).
  void preview(Map<String, dynamic> cfg, Map<String, dynamic>? meta) {
    _apply({
      'config': cfg,
      'api_base': meta?['api_base'],
      'app_name': meta?['app_name'],
    }, restart: false);
    notifyListeners();
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }
    final root = WidgetsBinding.instance.rootElement;
    if (root != null) mark(root);
  }
}
