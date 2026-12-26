import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../booo/kit.dart';
import '../app_config.dart';
import '../config.dart';
import '../screens/cart_screen.dart';
import '../screens/categories_screen.dart';
import '../screens/category_products_screen.dart';
import '../screens/product_screen.dart';
import '../screens/products_screen.dart';
import '../screens/search_screen.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'effects.dart';

/// Home blocks that copy the store website (App Studio, "استيراد تصميم الموقع"):
///   - the light hero: white header, logo, outlined search, cart in an accent circle, then a slider
///   - colour banners (config "promos"), placed with the home blocks promos_1 .. promos_4
///   - the brands row (config "brands")
/// Everything here is opt-in: an app whose design does not use these keys looks exactly as before.

const TokColor _accent = TokColor('accent', 0xFFC8A367);
const Color _hair = Color(0xFFECECEC);

Color? hexColor(dynamic v) {
  final s = '${v ?? ''}'.replaceAll('#', '').trim();
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(s)) return null;
  return Color(int.parse('FF$s', radix: 16));
}

String _txt(Map<String, dynamic> m, String key, bool ar) {
  String clean(dynamic v) {
    final t = '${v ?? ''}'.trim();
    return t == 'null' ? '' : t;
  }

  final a = clean(m['${key}_ar']), e = clean(m['${key}_en']);
  return ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
}

/// Opens what a banner or a brand points to. Unknown or empty links open all products.
void openSiteLink(BuildContext context, String type, String value, {String title = ''}) {
  final v = value.trim();
  final id = int.tryParse(v) ?? 0;
  final nav = Navigator.of(context);
  final t = title.trim().isEmpty ? null : title.trim();
  switch (type) {
    case 'product':
      if (id > 0) {
        nav.push(MaterialPageRoute(builder: (_) => ProductScreen(productId: id)));
        return;
      }
      break;
    case 'category':
      if (id > 0) {
        nav.push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(categoryId: id)));
        return;
      }
      break;
    case 'new':
      nav.push(MaterialPageRoute(builder: (_) => ProductsScreen(type: 'new', title: t)));
      return;
    case 'sale':
      nav.push(MaterialPageRoute(builder: (_) => ProductsScreen(type: 'sale', title: t)));
      return;
    case 'under':
      final max = double.tryParse(v) ?? 0;
      if (max > 0) {
        nav.push(MaterialPageRoute(builder: (_) => ProductsScreen(title: t, filter: ProductFilter()..max = max)));
        return;
      }
      break;
    case 'sub_category':
      if (id > 0) {
        nav.push(MaterialPageRoute(builder: (_) => ProductsScreen(title: t, filter: ProductFilter()..extra = {'sub_category_id': '$id'})));
        return;
      }
      break;
    case 'brand':
      if (id > 0) {
        nav.push(MaterialPageRoute(builder: (_) => ProductsScreen(title: t, filter: ProductFilter()..brand = id)));
        return;
      }
      break;
    case 'attr':
      final i = v.indexOf('=');
      if (i > 0 && i < v.length - 1) {
        nav.push(MaterialPageRoute(
            builder: (_) => ProductsScreen(title: t, filter: ProductFilter()
              ..attrKey = v.substring(0, i)
              ..attrVal = v.substring(i + 1))));
        return;
      }
      break;
    case 'categories':
      nav.push(MaterialPageRoute(builder: (_) => const CategoriesScreen(back: true)));
      return;
    case 'query':
      // one of the website's own lists (e.g. tag=best, audience=girls, section=2)
      final q = ProductFilter.parse(v);
      if (q.isNotEmpty) {
        nav.push(MaterialPageRoute(builder: (_) => ProductsScreen(title: t, type: q['tag'] == 'new' ? 'new' : null, filter: ProductFilter()..extra = q)));
        return;
      }
      break;
    case 'url':
      if (v.startsWith('https://')) {
        launchUrl(Uri.parse(v), mode: LaunchMode.externalApplication);
        return;
      }
      break;
  }
  nav.push(MaterialPageRoute(builder: (_) => const ProductsScreen()));
}

// ---------------------------------------------------------------- colour banners

/// One colour banner from App Studio: colours, picture, small label, title, line, button and link.
class Promo {
  final Map<String, dynamic> m;
  Promo(this.m);

  String text(String key, bool ar) => _txt(m, key, ar);
  Color get bg => hexColor(m['bg']) ?? RColors.surface;
  Color get fg => hexColor(m['fg']) ?? RColors.ink;
  Color get btnBg => hexColor(m['btn_bg']) ?? _accent;
  Color get btnFg => hexColor(m['btn_fg']) ?? fg;
  String get image {
    final u = '${m['image'] ?? ''}'.trim();
    return u.startsWith('https://') ? u : '';
  }

  bool get half => '${m['size']}' == 'half';
  String get group => '${m['group'] ?? '1'}';
  String get linkType => '${m['link_type'] ?? 'all'}';
  String get linkValue => '${m['link_value'] ?? ''}';
}

/// BOOO: the website's hero slides and home banners, read from the store's own database every time the home
/// page loads (/api/booo/home), so the app shows what the website shows: a slide or banner added, changed or
/// removed in the dashboard changes both. App Studio keeps only the shape (cover, height, dim, speed).
class LiveBanners {
  /// null = not read (another store, or the store did not answer): App Studio's banners are shown.
  static List<Map<String, dynamic>>? hero;

  /// The banner rows, in the website's page order: row 1 is App Studio's group '1', and so on.
  static List<List<Map<String, dynamic>>> rows = [];

  /// The store's own home rows (dashboard «أقسام الرئيسية»), in order: they are the home's rows 1, 2, 3 …
  static List<Map<String, dynamic>>? sections;

  /// The list of a home row: a live «أقسام الرئيسية» row, else App Studio's ('new', 'best', 'more', 'row1' …).
  static String query(String key) {
    final m = RegExp(r'^row(\d+)$').firstMatch(key);
    final l = sections;
    if (m != null && l != null) {
      final i = int.parse(m.group(1)!) - 1;
      if (i >= l.length) return '';
      if (l[i].containsKey('query')) return '${l[i]['query'] ?? ''}'; // BZ_APP_HOME_CANVAS: the row's own list
      return 'section=${l[i]['id']}';
    }
    final q = '${BzApp.instance.group('sections')['${key}_query'] ?? ''}'.trim();
    return q == 'null' ? '' : q;
  }

  /// The title of a live home row (null = App Studio's).
  static String? title(String key, bool ar) {
    final m = RegExp(r'^row(\d+)$').firstMatch(key);
    final l = sections;
    if (m == null || l == null) return null;
    final i = int.parse(m.group(1)!) - 1;
    if (i >= l.length) return null;
    final t = '${l[i][ar ? 'title_ar' : 'title_en'] ?? ''}'.trim();
    return t.isEmpty ? '${l[i]['title_ar'] ?? ''}' : t;
  }

  /// BZ_APP_LIVE_HOME: the store's featured brands from its dashboard (null = App Studio's).
  static List<Map<String, dynamic>>? brands;

  /// BZ_APP_HOME_CANVAS: the home's blocks in the website's order (App Studio block types), or null = App Studio's list.
  static List<Map<String, dynamic>>? blocks;
  static bool _canvasSections = false;

  static Future<void> load() async {
    if (!_none) {
      try {
        final r = await ApiClient.instance.get('/booo/home');
        final d = dig(r, ['data']);
        if (d is! Map) return;
        rows = [for (final p in asList(d['banners'])) asList(p['items'])];
        if (d['sections'] is List) sections = asList(d['sections']);
        hero = asList(d['hero']);
        return;
      } on ApiException catch (e) {
        if (e.status != 404) return;
        _none = true; // not a booo store: do not ask again
      } catch (_) {
        return;
      }
    }
    await _appHome();
  }

  /// BZ_APP_LIVE_HOME: any store, when App Studio's «الرئيسية من لوحة تحكم المتجر» is on: the hero slides,
  /// the banners (in the website's page order: row 1 = App Studio's group '1' …) and the featured brands,
  /// read from the store's dashboard (GET /api/app/home) each time the home loads. Off, or a store without
  /// /api/app/home: nothing changes, App Studio's banners stay.
  static Future<void> _appHome() async {
    if (BzApp.instance.group('live')['home'] != true) {
      // switched off (e.g. in the studio's phone): back to App Studio's banners
      hero = null;
      rows = [];
      brands = null;
      blocks = null;
      if (_canvasSections) sections = null;
      return;
    }
    if (_noApp) return;
    try {
      final r = await ApiClient.instance.get('/app/home');
      final d = dig(r, ['data']);
      if (d is! Map) return;
      hero = _phone(asList(d['hero']));
      rows = [for (final p in asList(d['banners'])) _phone(asList(p['items']))]..removeWhere((l) => l.isEmpty);
      // BZ_APP_HOME_CANVAS: a store drawn by the BlueZone Builder sends its home order too
      final bl = asList(d['blocks']);
      if (bl.isNotEmpty) {
        final secs = <Map<String, dynamic>>[];
        final order = <Map<String, dynamic>>[];
        for (final b in bl) {
          switch ('${b['kind']}') {
            case 'hero':
              order.add({'type': 'hero', 'on': true});
              break;
            case 'categories':
              order.add({'type': 'categories', 'on': true});
              break;
            case 'products':
              secs.add({'title_ar': b['title_ar'], 'title_en': b['title_en'], 'query': '${b['query'] ?? ''}'});
              order.add({'type': 'row_${secs.length}', 'on': true});
              break;
            case 'banners':
              order.add({'type': 'promos_${b['n']}', 'on': true});
              break;
            case 'brands':
              order.add({'type': 'brands', 'on': true});
              break;
          }
        }
        sections = secs;
        _canvasSections = true;
        blocks = order;
      } else {
        blocks = null;
      }
      final b = asList(d['brands']);
      brands = [
        for (final m in b)
          {'name': '${m['name_ar'] ?? m['name_en'] ?? ''}', 'image': '${m['logo'] ?? ''}', 'link_type': 'brand', 'link_value': '${m['id'] ?? ''}'},
      ];
    } on ApiException catch (e) {
      if (e.status == 404) _noApp = true; // an older store: do not ask again
    } catch (_) {}
  }

  /// The pictures made for phones first: a slide set to «الكمبيوتر» only is left out when others are there.
  static List<Map<String, dynamic>> _phone(List<Map<String, dynamic>> l) {
    final p = l.where((m) => '${m['device'] ?? ''}' != 'desktop').toList();
    return p.isNotEmpty ? p : l;
  }

  static bool _none = false;
  static bool _noApp = false;
}

/// The banners of one group ('hero', '1' .. '4'), in their order.
List<Promo> promosFor(String group) {
  if (LiveBanners.hero != null) {
    if (group == 'hero') return LiveBanners.hero!.map(Promo.new).toList();
    final i = int.tryParse(group);
    if (i != null) return i >= 1 && i <= LiveBanners.rows.length ? LiveBanners.rows[i - 1].map(Promo.new).toList() : const [];
  }
  final l = BzApp.instance.config['promos'];
  if (l is! List) return const [];
  return l.whereType<Map>().map((x) => Promo(Map<String, dynamic>.from(x))).where((p) => p.group == group && p.m['on'] != false).toList();
}

class PromoBanner extends StatelessWidget {
  final Promo p;

  /// Half width: the picture goes on top of the text.
  final bool compact;

  /// Fixed height (inside the hero slider); otherwise the banner is as tall as its text.
  final double? height;
  const PromoBanner(this.p, {super.key, this.compact = false, this.height});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final tag = p.text('tag', s.ar), title = p.text('title', s.ar), sub = p.text('sub', s.ar), btn = p.text('btn', s.ar), big = p.text('big', s.ar);
    final fixed = height != null;
    // a picture banner (only a picture, e.g. from the website's picture banners): the whole picture, rounded
    if (p.image.isNotEmpty && tag.isEmpty && title.isEmpty && sub.isEmpty && btn.isEmpty && big.isEmpty) {
      return Pressable(
        onTap: () => openSiteLink(context, p.linkType, p.linkValue),
        child: Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(Tokens.r(22)),
            boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 18, offset: Offset(0, 6))],
          ),
          child: fixed ? NetImage(p.image) : AspectRatio(aspectRatio: compact ? 1 : 1.6, child: NetImage(p.image)),
        ),
      );
    }
    final picSide = compact ? 0.0 : (fixed ? (height! - 40).clamp(70.0, 120.0).toDouble() : 112.0);
    Widget? pic;
    if (p.image.isNotEmpty) {
      final frame = Container(
        width: compact ? double.infinity : picSide,
        height: compact ? 92 : picSide,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Tokens.r(18)),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x29000000), blurRadius: 14, offset: Offset(0, 6))],
        ),
        child: ClipRRect(borderRadius: BorderRadius.circular(Tokens.r(15)), child: NetImage(p.image)),
      );
      pic = compact ? frame : Transform.rotate(angle: .05, child: frame);
    }
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (tag.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: Text(tag, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: p.fg)),
          ),
          const SizedBox(height: 7),
        ],
        if (title.isNotEmpty)
          Text(title,
              maxLines: fixed ? 2 : 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: compact ? 15 : (fixed ? 17 : 19), fontWeight: FontWeight.w800, height: 1.35, color: p.fg)),
        if (sub.isNotEmpty && !(fixed && tag.isNotEmpty)) ...[
          const SizedBox(height: 4),
          Text(sub,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: compact ? 11.5 : 12.5, fontWeight: FontWeight.w500, height: 1.5, color: p.fg.withValues(alpha: .85))),
        ],
        if (big.isNotEmpty) ...[
          const SizedBox(height: 2),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(big, maxLines: 1, style: TextStyle(fontSize: compact ? 30 : 52, fontWeight: FontWeight.w900, height: 1.1, color: p.fg)),
          ),
        ],
        if (btn.isNotEmpty) ...[
          SizedBox(height: fixed ? 9 : 12),
          Container(
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: fixed ? 7 : 8),
            decoration: BoxDecoration(
              color: p.btnBg,
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 3))],
            ),
            child: Text('$btn ${s.ar ? '←' : '→'}', maxLines: 1, style: TextStyle(fontSize: compact ? 11.5 : 12.5, fontWeight: FontWeight.w800, color: p.btnFg)),
          ),
        ],
      ],
    );
    final body = compact
        ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (pic != null) ...[pic, const SizedBox(height: 12)],
            texts,
          ])
        : Row(children: [
            Expanded(child: texts),
            if (pic != null) ...[const SizedBox(width: 14), pic],
          ]);
    final white = p.bg.computeLuminance() > .93;
    return Pressable(
      onTap: () => openSiteLink(context, p.linkType, p.linkValue, title: title),
      child: Container(
        height: height,
        constraints: BoxConstraints(minHeight: compact || fixed ? 0 : 150),
        padding: EdgeInsets.all(compact ? 14 : (fixed ? 16 : 20)),
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: BorderRadius.circular(Tokens.r(22)),
          border: white ? Border.all(color: _hair) : null,
          boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 18, offset: Offset(0, 6))],
        ),
        child: body,
      ),
    );
  }
}

/// The banners of one home block. Two half-width banners in a row share one line.
class PromoGroup extends StatelessWidget {
  final List<Promo> items;
  const PromoGroup(this.items, {super.key});
  @override
  Widget build(BuildContext context) {
    // App Studio «عرض بانرات المجموعة الواحدة: سلايدر»: two or more banners turn side to side
    if (items.length >= 2 && BzApp.instance.opt('promo_look', 'layout', 'stack') == 'slider') {
      return PromoSlider(items, seconds: int.tryParse(BzApp.instance.opt('promo_look', 'auto', '4')) ?? 4);
    }
    final rows = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
      final a = items[i];
      if (a.half && i + 1 < items.length && items[i + 1].half) {
        final b = items[i + 1];
        rows.add(IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: PromoBanner(a, compact: true)),
            const SizedBox(width: 12),
            Expanded(child: PromoBanner(b, compact: true)),
          ]),
        ));
        i++;
      } else {
        rows.add(PromoBanner(a));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

/// The banners of one home group as a slider: swiped by hand, turning by itself every [seconds] (0 = never).
class PromoSlider extends StatefulWidget {
  final List<Promo> items;
  final int seconds;
  const PromoSlider(this.items, {super.key, this.seconds = 4});
  @override
  State<PromoSlider> createState() => _PromoSliderState();
}

class _PromoSliderState extends State<PromoSlider> {
  final ctrl = PageController();
  Timer? timer;
  int page = 0;

  @override
  void initState() {
    super.initState();
    if (widget.seconds > 0) {
      timer = Timer.periodic(Duration(seconds: widget.seconds), (_) {
        if (!mounted || !ctrl.hasClients) return;
        final next = (page + 1) % widget.items.length;
        ctrl.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = (MediaQuery.of(context).size.width - 40) / 1.6;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: h.clamp(150.0, 260.0).toDouble(),
        child: PageView.builder(
          controller: ctrl,
          itemCount: widget.items.length,
          onPageChanged: (i) => setState(() => page = i),
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: PromoBanner(widget.items[i], height: h.clamp(150.0, 260.0).toDouble()),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (int i = 0; i < widget.items.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == page ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(color: i == page ? TokColor('text', 0xFF1F1F1F) : const Color(0xFFD9D9D9), borderRadius: BorderRadius.circular(3)),
          ),
      ]),
    ]);
  }
}

// ---------------------------------------------------------------- section tiles

/// The store's own section tiles from App Studio (e.g. copied from the website: girls, boys, baby),
/// shown instead of the store sections when there are any.
List<Map<String, dynamic>> categoryTiles() {
  final l = BzApp.instance.group('categories')['tiles'];
  if (l is! List) return const [];
  return l.whereType<Map>().map((x) => Map<String, dynamic>.from(x)).where((m) => '${m['image'] ?? ''}'.trim().startsWith('https://')).toList();
}

/// Picture cards, two in a row; the name in a white pill on top when the tile asks for it
/// (some tiles already have the name drawn in the picture).
class CategoryTiles extends StatelessWidget {
  final List<Map<String, dynamic>> tiles;
  const CategoryTiles(this.tiles, {super.key});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return LayoutBuilder(builder: (_, box) {
      final w = (box.maxWidth - 12) / 2;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (int i = 0; i < tiles.length; i++)
          Builder(builder: (context) {
            final m = tiles[i];
            final name = _txt(m, 'name', ar);
            return SizedBox(
              width: w,
              height: w * 16 / 15,
              child: Reveal(
                index: i,
                child: Pressable(
                  onTap: () => openSiteLink(context, '${m['link_type'] ?? 'all'}', '${m['link_value'] ?? ''}', title: name),
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(Tokens.r(20)),
                      border: Border.all(color: _hair),
                      boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 5))],
                    ),
                    child: Stack(fit: StackFit.expand, children: [
                      NetImage('${m['image']}'.trim()),
                      if (m['pill'] != false && name.isNotEmpty)
                        Positioned(
                          top: 10,
                          left: 12,
                          right: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: _hair),
                              boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 3))],
                            ),
                            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: RColors.ink)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            );
          }),
      ]);
    });
  }
}

// ---------------------------------------------------------------- brands

List<Map<String, dynamic>> brandItems() {
  final live = LiveBanners.brands; // BZ_APP_LIVE_HOME
  if (live != null && live.isNotEmpty) return live;
  final l = BzApp.instance.group('brands')['items'];
  if (l is! List) return const [];
  return l
      .whereType<Map>()
      .map((x) => Map<String, dynamic>.from(x))
      .where((m) => '${m['name'] ?? ''}'.trim().isNotEmpty || '${m['image'] ?? ''}'.trim().startsWith('https://'))
      .toList();
}

/// Round brand logos (or names) in a row that slides sideways.
class BrandsRow extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  const BrandsRow(this.items, {super.key});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final m = items[i];
          final name = '${m['name'] ?? ''}'.trim();
          final img = '${m['image'] ?? ''}'.trim();
          return Reveal(
            index: i,
            child: Pressable(
              onTap: () => openSiteLink(context, '${m['link_type'] ?? 'all'}', '${m['link_value'] ?? ''}', title: name),
              child: Container(
                width: 92,
                height: 92,
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.fromBorderSide(BorderSide(color: _hair)),
                  boxShadow: [BoxShadow(color: Color(0x12000000), blurRadius: 10, offset: Offset(0, 4))],
                ),
                child: img.startsWith('https://')
                    ? Padding(padding: const EdgeInsets.all(16), child: NetImage(img, fit: BoxFit.contain))
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, height: 1.05, color: hexColor(m['color']) ?? RColors.ink)),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- light hero

/// A white header like the website: logo, cart in an accent circle, a search field outlined in the
/// accent colour, then a slider of the "hero" colour banners (else the store's slider pictures).
class LightHero extends StatefulWidget {
  final List<Slide> slides;
  final Map<String, dynamic> cfg;
  const LightHero({super.key, required this.slides, required this.cfg});
  @override
  State<LightHero> createState() => _LightHeroState();
}

class _LightHeroState extends State<LightHero> {
  final ctrl = PageController();
  Timer? timer;
  int i = 0, count = 0;

  @override
  void dispose() {
    timer?.cancel();
    ctrl.dispose();
    super.dispose();
  }

  void _start(int n) {
    final secs = (widget.cfg['autoplay'] is num) ? (widget.cfg['autoplay'] as num).round() : (int.tryParse('${widget.cfg['autoplay']}') ?? 5);
    final key = n * 100 + secs;
    if (key == count) return;
    count = key;
    timer?.cancel();
    if (secs <= 0 || n < 2) return;
    timer = Timer.periodic(Duration(seconds: secs), (_) {
      if (!mounted || !ctrl.hasClients) return;
      ctrl.animateToPage((i + 1) % n, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
    });
  }

  void _openSlide(Slide sl) {
    final nav = Navigator.of(context);
    if (sl.productId > 0) {
      nav.push(MaterialPageRoute(builder: (_) => ProductScreen(productId: sl.productId)));
    } else if (sl.categoryId > 0) {
      nav.push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(categoryId: sl.categoryId)));
    } else {
      nav.push(MaterialPageRoute(builder: (_) => const ProductsScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final bz = context.watch<BzApp>();
    final cart = context.watch<CartState>().count;
    final top = MediaQuery.of(context).padding.top;
    final name = bz.brandName(s.ar).isNotEmpty ? bz.brandName(s.ar) : AppConfig.appName;
    final promos = promosFor('hero');
    final slides = widget.slides;
    final n = promos.isNotEmpty ? promos.length : slides.length;
    _start(n);
    final hh = '${widget.cfg['height'] ?? 'medium'}';
    final h = hh == 'short' ? 150.0 : (hh == 'tall' ? 230.0 : 182.0);
    if (i >= n && n > 0) i = 0;

    final header = Container(
      decoration: const BoxDecoration(
        color: RColors.surface,
        border: Border(bottom: BorderSide(color: _hair)),
        boxShadow: [BoxShadow(color: Color(0x0A000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      padding: EdgeInsets.fromLTRB(16, top + 10, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: GestureDetector(
                onLongPress: () => s.setLang(s.ar ? 'en' : 'ar'),
                child: bz.logo.isNotEmpty
                    ? ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170), child: SizedBox(height: 48, child: NetImage(bz.logo, fit: BoxFit.contain)))
                    : Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: RColors.ink)),
              ),
            ),
          ),
          CartTarget(
            child: Semantics(
              button: true,
              label: s.t('السلة', 'Bag'),
              child: Pressable(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(30)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.shopping_cart_outlined, size: 20, color: RColors.ink),
                    const SizedBox(width: 6),
                    Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                      alignment: Alignment.center,
                      child: Text('$cart', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: RColors.ink)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Pressable(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30), border: Border.all(color: _accent, width: 2)),
            child: Row(children: [
              const Icon(Icons.search_rounded, color: RColors.muted, size: 21),
              const SizedBox(width: 10),
              Expanded(
                child: Text(s.t('ابحث عن منتج', 'Search for a product'),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: RColors.muted)),
              ),
            ]),
          ),
        ),
      ]),
    );

    Widget page(int k) {
      if (promos.isNotEmpty) return PromoBanner(promos[k], height: h);
      final sl = slides[k];
      return Pressable(
        onTap: () => _openSlide(sl),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Tokens.r(22)),
          child: NetImage(sl.isVideo && sl.poster.isNotEmpty ? sl.poster : sl.image),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // the Booo website's own header already sits above the page
        if (!BK.live(context)) header,
        if (n > 0) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: h,
            child: PageView.builder(
              controller: ctrl,
              itemCount: n,
              onPageChanged: (v) => setState(() => i = v),
              itemBuilder: (_, k) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: page(k)),
            ),
          ),
          if (n > 1) ...[
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (int k = 0; k < n; k++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: k == i ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: k == i ? RColors.ink : const Color(0xFFD6D3D1), borderRadius: BorderRadius.circular(3)),
                ),
            ]),
          ],
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------- moving text bar

/// The website's moving text bar (e.g. "أفضل المنتجات ◆ روائح مبتكرة ◆ ..."), App Studio "marquee".
List<String> marqueeItems(bool ar) {
  final g = BzApp.instance.group('marquee');
  List<String> read(dynamic v) {
    final l = v is List ? v.map((x) => '$x') : '${v ?? ''}'.split('\n');
    return l.map((x) => x.trim()).where((x) => x.isNotEmpty && x != 'null').toList();
  }

  final a = read(g['items_ar']), e = read(g['items_en']);
  return ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
}

class MarqueeBar extends StatefulWidget {
  final List<String> items;
  final Map<String, dynamic> cfg;
  const MarqueeBar({super.key, required this.items, required this.cfg});
  @override
  State<MarqueeBar> createState() => _MarqueeBarState();
}

class _MarqueeBarState extends State<MarqueeBar> with SingleTickerProviderStateMixin {
  final ctrl = ScrollController();
  late final Ticker ticker;
  Duration last = Duration.zero;

  @override
  void initState() {
    super.initState();
    ticker = createTicker((now) {
      final dt = (now - last).inMicroseconds / 1e6;
      last = now;
      if (!ctrl.hasClients || dt <= 0 || dt > .5) return;
      final speed = (widget.cfg['speed'] is num) ? (widget.cfg['speed'] as num).toDouble() : 38.0;
      ctrl.jumpTo(ctrl.offset + speed.clamp(10, 120) * dt);
    });
    if (Motion.level != 'none') ticker.start();
  }

  @override
  void dispose() {
    ticker.dispose();
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = hexColor(widget.cfg['bg']) ?? RColors.ink;
    final fg = hexColor(widget.cfg['fg']) ?? Colors.white;
    final items = widget.items;
    return Container(
      height: 44,
      color: bg,
      child: ListView.builder(
        controller: ctrl,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemBuilder: (_, k) => Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(items[k % items.length], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
              const SizedBox(width: 28),
              Text('◆', style: TextStyle(fontSize: 9, color: fg.withValues(alpha: .7))),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- picture banners

/// Picture banners copied from the website (pictures with their own words drawn in them), App Studio "banners".
List<Map<String, dynamic>> bannerItems() {
  final l = BzApp.instance.group('banners')['items'];
  if (l is! List) return const [];
  return l.whereType<Map>().map((x) => Map<String, dynamic>.from(x)).where((m) => '${m['image'] ?? ''}'.trim().startsWith('https://')).toList();
}

/// One picture, or pictures that turn by themselves, each opening its link.
class ImageBanners extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final Map<String, dynamic> cfg;
  const ImageBanners({super.key, required this.items, required this.cfg});
  @override
  State<ImageBanners> createState() => _ImageBannersState();
}

class _ImageBannersState extends State<ImageBanners> {
  final ctrl = PageController(viewportFraction: .9);
  Timer? timer;
  int i = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant ImageBanners old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length) _start();
  }

  void _start() {
    timer?.cancel();
    final n = widget.items.length;
    if (n < 2) return;
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !ctrl.hasClients) return;
      ctrl.animateToPage((i + 1) % n, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final r = widget.cfg['ratio'];
    final ratio = (r is num ? r.toDouble() : (double.tryParse('$r') ?? 1.6)).clamp(.5, 3.0).toDouble();
    if (i >= items.length) i = 0;
    Widget card(Map<String, dynamic> m) => Pressable(
          onTap: () => openSiteLink(context, '${m['link_type'] ?? 'all'}', '${m['link_value'] ?? ''}'),
          child: ClipRRect(borderRadius: BorderRadius.circular(Tokens.r(18)), child: NetImage('${m['image']}'.trim())),
        );
    return LayoutBuilder(builder: (_, box) {
      if (items.length == 1) {
        final w = box.maxWidth - 40;
        return Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: SizedBox(width: w, height: w / ratio, child: card(items.first)));
      }
      final w = box.maxWidth * .9 - 12;
      return Column(children: [
        SizedBox(
          height: w / ratio,
          child: PageView.builder(
            controller: ctrl,
            itemCount: items.length,
            onPageChanged: (v) => setState(() => i = v),
            itemBuilder: (_, k) => Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: card(items[k])),
          ),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (int k = 0; k < items.length; k++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: k == i ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(color: k == i ? RColors.ink : const Color(0xFFD6D3D1), borderRadius: BorderRadius.circular(3)),
            ),
        ]),
      ]);
    });
  }
}
