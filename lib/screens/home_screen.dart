import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../fonts.dart';
import '../booo/header.dart';
import '../booo/home.dart';
import '../booo/kit.dart';
import '../state/app_state.dart';
import '../widgets/category_styles.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/footer.dart';
import '../widgets/product_styles.dart';
import '../widgets/app_popup.dart';
import '../widgets/site_blocks.dart';
import 'cart_screen.dart';
import 'categories_screen.dart';
import 'category_products_screen.dart';
import 'product_screen.dart';
import 'products_screen.dart';
import 'search_screen.dart';

/// Colours of the new home design (Ruwaiha Haute Parfumerie).
class RD {
  static const Color burgundy = TokColor('hero', 0xFF3B0813);
  static const Color garnet = TokColor.garnet;
  static const Color ruby = TokColor('primary', 0xFF6B1024);
  static const Color cream = Color(0xFFF7F3EE);
  static const Color softCream = TokColor('background', 0xFFFAF7F2);
  static const Color charcoal = TokColor('text', 0xFF1A1817);
  static const Color gold = TokColor('accent', 0xFFC8A367);
  static const Color pill = Color(0xFFF8EFEA);
  static const Color navBg = TokColor('heroDark', 0xFF1F060C);
  static const Color navOn = TokColor('navOn', 0xFF4D0C19);
  static const Color stone100 = Color(0xFFF5F5F4);
  static const Color stone200 = Color(0xFFE7E5E4);
  static const Color stone300 = Color(0xFFD6D3D1);
  static const Color stone400 = Color(0xFFA8A29E);
  static const Color stone500 = Color(0xFF78716C);
  static const Color stone900 = Color(0xFF1C1917);
}

/// Text style in the app font (FF Shamel Sans One for Arabic, Jost for English, set in the theme).
TextStyle rf(double size, {FontWeight weight = FontWeight.w400, Color color = RD.charcoal, double? height, double? spacing}) =>
    TextStyle(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: spacing);

void _openProduct(BuildContext context, Product p) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p)));
}

void _openCategory(BuildContext context, Category c) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(category: c)));
}

/// "View all" of a home row: its own website list when App Studio set one, else all products.
void _openList(BuildContext context, String key, String? title) {
  final q = LiveBanners.query(key);
  if (q.isEmpty) return _openAll(context);
  openSiteLink(context, 'query', q, title: title ?? '');
}

void _openAll(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProductsScreen()));
}

String _ar(Category c) => '${c.raw['title_ar'] ?? ''}'.trim();
String _en(Category c) => '${c.raw['title_en'] ?? ''}'.trim().toLowerCase();
bool _isOffers(Category c) => _ar(c) == 'عروض' || _en(c).contains('offer');
bool _isGifts(Category c) => _ar(c).contains('هدايا') || _ar(c).contains('هدية') || _en(c).contains('gift');

/// The title of the sections block set in App Studio (e.g. copied from the website), if any.
String? _catTitle(BzApp bz, bool ar) {
  final g = bz.group('categories');
  final a = '${g['title_ar'] ?? ''}'.trim(), e = '${g['title_en'] ?? ''}'.trim();
  final t = ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
  return t.isEmpty || t == 'null' ? null : t;
}

/// Another text of the sections block (e.g. the line under its title), if set.
String? _catText(BzApp bz, String key, bool ar) {
  final g = bz.group('categories');
  final a = '${g['${key}_ar'] ?? ''}'.trim(), e = '${g['${key}_en'] ?? ''}'.trim();
  final t = ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
  return t.isEmpty || t == 'null' ? null : t;
}

String _size(Product p) => '${p.raw['fragrance_size'] ?? ''}'.trim();

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Category> cats = [];
  List<Product> fresh = [];

  /// More of the store's products, loaded only when it has few new ones and the top of the page does
  /// not show products itself, so the product rows ("new arrivals", "selections") are not empty.
  List<Product> more = [];
  List<Slide> ads = [];

  /// Rows that show one of the website's own lists (App Studio sections new_query / best_query / more_query).
  Map<String, List<Product>> lists = {};
  List<Slide> heroSlides = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
    // BZ_APP_POPUP: the store's popup, once the home is there
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppPopup.maybeShow(context);
    });
  }

  /// What the loaded rows depend on in App Studio (the website lists of the rows and the top's shape).
  String _wantSig() {
    final g = BzApp.instance.group('sections');
    // BZ_APP_LIVE_HOME: switching «الرئيسية من لوحة تحكم المتجر» reloads the home (the studio's phone too)
    return [for (final k in const ['new', 'best', 'more', 'row1', 'row2', 'row3']) '${g['${k}_query'] ?? ''}', BzApp.instance.heroStyle, '${BzApp.instance.group('live')['home']}'].join('|');
  }

  String _loadedSig = '';

  Future<void> load() async {
    _loadedSig = _wantSig();
    setState(() {
      loading = true;
      error = null;
    });
    try {
      // BOOO: the website's slides and banners, live (other stores have no /booo/home: App Studio's banners stay);
      // asked at the same time as the home (not one after the other)
      final both = await Future.wait<dynamic>([LiveBanners.load(), ApiClient.instance.get('/home')]);
      final r = both[1];
      final d = r['data'] ?? {};
      cats = Category.shown(asList(d['categories']));
      fresh = asList(d['new_products']).map(Product.new).toList();
      // Featured banners the store sets in the dashboard outside the top slider (e.g. "after products").
      final extra = asList(d['sliders']).map(Slide.new).where((x) => '${x.raw['placement'] ?? ''}' != 'hero' && (x.image.isNotEmpty || x.poster.isNotEmpty)).toList();
      extra.sort((a, b) => ('${a.raw['display_device']}' == 'mobile' ? 0 : 1).compareTo('${b.raw['display_device']}' == 'mobile' ? 0 : 1));
      ads = extra;
      // Pictures of the banner / collage heroes: the store's top-slider pictures, else all its sliders.
      final all = asList(d['sliders']).map(Slide.new).where((x) => x.image.isNotEmpty || x.poster.isNotEmpty).toList();
      final top = all.where((x) => '${x.raw['placement'] ?? ''}' == 'hero').toList();
      heroSlides = top.isNotEmpty ? top : all;
      // BOOO: every hero shape shows the website's own slides
      final lh = LiveBanners.hero;
      if (lh != null) {
        heroSlides = [
          for (final m in lh)
            if ('${m['image'] ?? ''}'.startsWith('http'))
              Slide({
                'image_url': m['image'],
                'title_ar': m['title_ar'],
                'title_en': m['title_en'],
                if ('${m['link_type']}' == 'product') 'product_id': m['link_value'],
                if ('${m['link_type']}' == 'category') 'main_category_id': m['link_value'],
              }),
        ];
      }
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      if (mounted) error = context.read<AppState>().t('تعذر تحميل الصفحة', 'Could not load the page');
    }
    // the page shows now; the product rows come in as they arrive, all asked at the same time
    if (mounted) setState(() => loading = false);
    if (error != null || !mounted) return;

    final got = <String, List<Product>>{};
    var more2 = <Product>[];
    Future<void> moreRow() async {
      if (fresh.length >= 16 || BzApp.instance.heroStyle == 'products') return;
      try {
        final m = await ApiClient.instance.get('/products', query: {'page': 1, 'per_page': 20});
        final known = fresh.map((p) => p.id).toSet();
        more2 = productsFrom(m, [
          ['data', 'products'],
          ['data', 'data'],
          ['data'],
        ]).where((p) => !known.contains(p.id)).toList();
      } catch (_) {}
    }

    // the rows that follow the website's lists (e.g. «الأكثر مبيعاً» = tag=best)
    Future<void> row(String k) async {
      final q = LiveBanners.query(k);
      if (q.isEmpty) return;
      try {
        final m = await ApiClient.instance.get('/products', query: {'page': 1, 'per_page': 12, ...ProductFilter.parse(q)});
        SiteLists.seen(m);
        got[k] = productsFrom(m, [
          ['data', 'products'],
          ['data', 'data'],
          ['data'],
        ]);
      } catch (_) {}
    }

    final rowsN = LiveBanners.sections != null ? LiveBanners.sections!.length : 3;
    await Future.wait([moreRow(), for (final k in ['new', 'best', 'more', for (var i = 1; i <= rowsN; i++) 'row$i']) row(k)]);
    if (!mounted) return;
    setState(() {
      more = more2;
      lists = got;
    });
  }

  /// Bukhoor for the tall tile, then perfumes and oud oil, like the design; any other sections fill the gaps.
  List<Category> _bento() {
    final pool = cats.where((c) => !_isOffers(c) && !_isGifts(c)).toList();
    final out = <Category>[];
    for (final name in const ['بخور', 'عطور', 'دهن عود']) {
      for (final c in pool) {
        if (_ar(c) == name && !out.contains(c)) {
          out.add(c);
          break;
        }
      }
    }
    for (final c in pool) {
      if (out.length >= 3) break;
      if (!out.contains(c)) out.add(c);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    context.watch<BzApp>();
    // the studio changed a row's website list (or the top): load the rows again
    if (!loading && _loadedSig.isNotEmpty && _wantSig() != _loadedSig) {
      _loadedSig = _wantSig();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) load();
      });
    }
    if (loading) {
      // the dark placeholder belongs to the dark top with products only; every other top loads on white
      final light = BK.live(context) || BzApp.instance.heroStyle != 'products';
      return Scaffold(backgroundColor: light ? Colors.white : RD.softCream, body: _HomeSkeleton(light: light));
    }
    if (error != null) return Scaffold(backgroundColor: RD.softCream, body: SafeArea(child: ErrorRetry(error!, load)));

    final hero = fresh.take(4).toList();
    final bz0 = context.read<BzApp>();
    final bzHero = bz0.heroStyle;
    // The "products" hero shows the first four new products; other tops leave them to the rows below.
    final rows = bzHero == 'products' ? fresh.skip(4).toList() : [...fresh, ...more];
    final arrivals = lists['new'] ?? rows.take(4).toList();
    // A small store (few products) still fills every row, like its website does: a row that has no
    // products of its own shows the store's products from the other end.
    final back = rows.reversed.toList();
    final curated = lists['best'] ?? (rows.length > 4 ? rows.skip(4).take(4).toList() : back.take(4).toList());
    final extra = lists['more'] ?? (rows.length > 8 ? rows.skip(8).take(6).toList() : back.take(6).toList());
    final slider = bz0.opt('sections', 'rows', 'grid') == 'slider';
    String? sec(String k) {
      // BOOO: the titles of the store's own home rows, live
      if (k.endsWith('_title')) {
        final live = LiveBanners.title(k.substring(0, k.length - 6), s.ar);
        if (live != null) return live;
      }
      final g = bz0.group('sections');
      final a = '${g['${k}_ar'] ?? ''}'.trim(), e = '${g['${k}_en'] ?? ''}'.trim();
      final t = s.ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
      return t.isEmpty || t == 'null' ? null : t;
    }

    Widget rowOf(List<Product> items, {String? badge}) => slider ? _Slider(items, badge: badge) : _Grid(items, badge: badge);
    final bento = _bento();
    final offers = cats.where(_isOffers).toList();
    final gifts = cats.where(_isGifts).toList();

    final bz = context.watch<BzApp>();
    final brand = bz.brandName(s.ar).isNotEmpty ? bz.brandName(s.ar) : AppConfig.appName;

    // The home page is built from the blocks set in the platform's App Studio (order + on/off).
    // Without a design from the platform every block shows, in the built-in order.
    Widget pad(List<Widget> children) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        );
    final blocks = <Widget>[];
    Widget? footer;
    // Booo (the app design) follows App Studio's list exactly (order, on/off); a block is drawn in the Booo
    // look when its App Studio shape is the Booo one: «صورة كاملة مع نص وزر» = the rounded picture card,
    // «دوائر مثل القصص» = the round stories, «شريط يتحرك جانبيًا» with rows next to each other = one row
    // switched by chips. Every other choice is drawn as App Studio shows it.
    final booo = BK.live(context);
    const rowTypes = {'new_arrivals', 'curated', 'more_products', 'row_1', 'row_2', 'row_3'};
    (String, List<Product>, VoidCallback)? rowTab(String type) {
      switch (type) {
        case 'new_arrivals':
          return arrivals.isEmpty ? null : (sec('new_title') ?? s.t('وصل حديثاً', 'New arrivals'), arrivals, () => _openList(context, 'new', sec('new_title')));
        case 'curated':
          return curated.isEmpty ? null : (sec('best_title') ?? s.t('الأكثر مبيعاً', 'Best sellers'), curated, () => _openList(context, 'best', sec('best_title')));
        case 'more_products':
          return extra.isEmpty ? null : (sec('more_title') ?? s.t('اكتشف المزيد', 'Discover more'), extra, () => _openList(context, 'more', sec('more_title')));
        default:
          final k = 'row${type.substring(4)}';
          final items = lists[k] ?? const <Product>[];
          return items.isEmpty ? null : (sec('${k}_title') ?? s.t('منتجات مختارة', 'Picked for you'), items, () => _openList(context, k, sec('${k}_title')));
      }
    }

    // BZ_APP_HOME_CANVAS: a store drawn by the BlueZone Builder: its own order, App Studio's footer at the end
    final liveOrder = LiveBanners.blocks;
    final on = liveOrder != null
        ? [...liveOrder, ...bz.home.where((b) => b['on'] != false && '${b['type']}' == 'footer')]
        : bz.home.where((b) => b['on'] != false).toList();
    for (int bi = 0; bi < on.length; bi++) {
      final b = on[bi];
      if (booo) {
        final type = '${b['type']}';
        if (type == 'hero' && bz.heroStyle == 'image') {
          final img = '${bz.hero['image'] ?? ''}'.trim();
          blocks.add(Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: BoooHeroCard(image: img.startsWith('http') ? img : (heroSlides.isNotEmpty ? heroSlides.first.image : ''), hero: bz.hero),
          ));
          continue;
        }
        if (type == 'categories' && CategoryLook.home == 'circles') {
          var tiles = categoryTiles();
          if (tiles.isEmpty) {
            tiles = [
              for (final c in cats.where((c) => !_isOffers(c) && !_isGifts(c)).take(12))
                {'name_ar': c.title(true), 'name_en': c.title(false), 'image': c.image, 'link_type': 'category', 'link_value': '${c.id}'},
            ];
          }
          if (tiles.isNotEmpty) {
            final title = _catTitle(bz, s.ar);
            blocks.add(Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: _Head(title,
                        sub: _catText(bz, 'sub', s.ar),
                        link: bz.group('categories')['all'] == true ? s.t('عرض كل الأقسام', 'All sections') : null,
                        onLink: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen(back: true)))),
                  ),
                BoooStories(tiles),
              ]),
            ));
          }
          continue;
        }
        if (rowTypes.contains(type) && slider) {
          // rows next to each other in App Studio's list become one row switched by chips
          final tabs = <(String, List<Product>, VoidCallback)>[];
          var j = bi;
          while (j < on.length && rowTypes.contains('${on[j]['type']}')) {
            final t = rowTab('${on[j]['type']}');
            if (t != null) tabs.add(t);
            j++;
          }
          if (tabs.length >= 2) {
            blocks.add(Padding(padding: const EdgeInsets.only(bottom: 22), child: BoooTabbedRow(tabs)));
            bi = j - 1;
            continue;
          }
        }
      }
      switch ('${b['type']}') {
        case 'hero': {
          final h = bz.hero;
          switch (bz.heroStyle) {
            case 'banner':
              // a store with no website slides shows App Studio's own top picture, not an empty black box
              final img = '${h['image'] ?? ''}';
              blocks.add(_BannerHero(slides: heroSlides.isNotEmpty || !img.startsWith('http') ? heroSlides : [Slide({'image_url': img})], cfg: h));
              break;
            case 'image':
              blocks.add(_ImageHero(cfg: h, fallback: heroSlides.isNotEmpty ? heroSlides.first.image : ''));
              break;
            case 'minimal':
              blocks.add(_MinimalHero(cats: cats.where((c) => !_isGifts(c)).toList()));
              break;
            case 'collage':
              blocks.add(_CollageHero(slides: heroSlides, cats: bento.isNotEmpty ? bento : cats, cfg: h));
              break;
            case 'light':
              blocks.add(LightHero(slides: heroSlides, cfg: h));
              blocks.add(const SizedBox(height: 4));
              break;
            case 'cover':
              blocks.add(_CoverHero(slides: heroSlides, cfg: h));
              break;
            default:
              blocks.add(_Hero(items: hero));
          }
          // a moving text bar sits right under a full-picture top, like on the website
          final next = bi + 1 < on.length ? '${on[bi + 1]['type']}' : '';
          if (!(bz.heroStyle == 'cover' && next == 'marquee')) blocks.add(const SizedBox(height: 28));
          break;
        }
        case 'marquee': {
          final m = bz.group('marquee');
          final items = marqueeItems(s.ar);
          if (items.isNotEmpty) blocks.add(Padding(padding: const EdgeInsets.only(bottom: 28), child: MarqueeBar(items: items, cfg: m)));
          break;
        }
        case 'banners': {
          final items = bannerItems();
          if (items.isNotEmpty) blocks.add(Padding(padding: const EdgeInsets.only(bottom: 28), child: ImageBanners(items: items, cfg: bz.group('banners'))));
          break;
        }
        case 'categories': {
          final look = CategoryLook.home;
          final pool = cats.where((c) => !_isOffers(c) && !_isGifts(c)).toList();
          Widget? body;
          final tiles = categoryTiles();
          // App Studio's own tiles (name, picture, link) are drawn in the chosen shape too; «بنتو» keeps the tile grid
          final from = tiles.isNotEmpty ? tiles.map(tileCategory).toList() : pool;
          if (tiles.isNotEmpty && (look == 'bento' || look.isEmpty)) {
            body = CategoryTiles(tiles);
          } else {
            final pool = from;
            switch (look) {
              case 'circles':
                if (pool.isNotEmpty) body = CategoryCircles(pool.take(12).toList());
                break;
              case 'squares':
                if (pool.isNotEmpty) body = CategorySquares(pool.take(8).toList());
                break;
              case 'cards':
                if (pool.isNotEmpty) body = CategoryCards(pool.take(6).toList());
                break;
              case 'strip':
                if (pool.isNotEmpty) body = CategoryStrip(pool.take(10).toList());
                break;
              case 'list':
                if (pool.isNotEmpty) body = CategoryList(pool.take(6).toList());
                break;
              case 'pill':
                if (pool.isNotEmpty) body = CategoryPills(pool.take(6).toList());
                break;
              default:
                if (bento.isNotEmpty) body = _Bento(bento);
            }
          }
          if (body != null) {
            blocks.add(pad([
              Reveal(
                child: _Head(
                  _catTitle(bz, s.ar) ?? s.t('تسوّق حسب المجموعة', 'Shop by collection'),
                  sub: _catText(bz, 'sub', s.ar),
                  link: bz.group('categories')['all'] == true ? s.t('عرض كل الأقسام', 'All sections') : null,
                  onLink: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen(back: true))),
                ),
              ),
              const SizedBox(height: 16),
              Reveal(index: 1, child: body),
            ]));
          }
          break;
        }
        case 'new_arrivals':
          if (arrivals.isNotEmpty) {
            blocks.add(pad([
              _Head(sec('new_title') ?? s.t('وصل حديثاً', 'New arrivals'),
                  tag: sec('new_tag'),
                  link: slider ? s.t('عرض الكل', 'View all') : s.t('مشاهدة المزيد', 'See more'), onLink: () => _openList(context, 'new', sec('new_title'))),
              const SizedBox(height: 12),
              rowOf(arrivals, badge: s.t('جديد', 'New')),
            ]));
          }
          break;
        case 'offers':
          if (offers.isNotEmpty) blocks.add(pad([Reveal(child: _OffersBanner(offers.first))]));
          break;
        case 'curated':
          if (curated.isNotEmpty) {
            blocks.add(pad([
              _Head(
                sec('best_title') ?? s.t('مختارات $brand', '$brand selections'),
                tag: sec('best_tag'),
                sub: sec('best_title') != null ? null : s.t('توليفات استثنائية صُممت لأصحاب الذوق الرفيع', 'Exceptional blends for refined taste'),
                link: s.t('عرض الكل', 'View all'),
                onLink: () => _openList(context, 'best', sec('best_title')),
                strongLink: true,
              ),
              const SizedBox(height: 12),
              rowOf(curated),
            ]));
          }
          break;
        case 'featured_ad':
          if (ads.isNotEmpty) blocks.add(pad([Reveal(child: _FeaturedAd(ads.first))]));
          break;
        case 'more_products':
          if (extra.isNotEmpty) {
            blocks.add(pad([
              _Head(sec('more_title') ?? s.t('اكتشف المزيد', 'Discover more'), tag: sec('more_tag'), link: s.t('عرض الكل', 'View all'), onLink: () => _openList(context, 'more', sec('more_title')), strongLink: true),
              const SizedBox(height: 12),
              rowOf(extra),
            ]));
          }
          break;
        case 'row_1':
        case 'row_2':
        case 'row_3':
        case 'row_4':
        case 'row_5':
        case 'row_6':
        case 'row_7':
        case 'row_8': {
          // more rows of the website's own lists (e.g. «هدايا هلا فبراير» = section=2)
          final n = int.parse('${b['type']}'.substring(4));
          // after App Studio's last row, the store's other «أقسام الرئيسية» rows (4, 5 …)
          final last = on.lastIndexWhere((x) => '${x['type']}'.startsWith('row_')) == bi;
          for (var r = n; r == n || (last && lists.containsKey('row$r')); r++) {
            final k = 'row$r';
            final items = lists[k] ?? const <Product>[];
            if (items.isEmpty) continue;
            blocks.add(pad([
              _Head(sec('${k}_title') ?? s.t('منتجات مختارة', 'Picked for you'), tag: sec('${k}_tag'), link: s.t('عرض الكل', 'View all'), onLink: () => _openList(context, k, sec('${k}_title')), strongLink: true),
              const SizedBox(height: 12),
              rowOf(items),
            ]));
          }
          break;
        }
        case 'footer':
          footer = const HomeFooter();
          break;
        case 'promos_1':
        case 'promos_2':
        case 'promos_3':
        case 'promos_4':
        case 'promos_5':
        case 'promos_6':
        case 'promos_7':
        case 'promos_8': {
          final list = promosFor('${b['type']}'.substring(7));
          if (list.isNotEmpty) blocks.add(pad([Reveal(child: PromoGroup(list))]));
          break;
        }
        case 'brands': {
          final items = brandItems();
          if (items.isNotEmpty) {
            final g = bz.group('brands');
            final t = '${(s.ar ? g['title_ar'] : g['title_en']) ?? ''}'.trim();
            blocks.add(Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  // the Booo website: «كل العلامات» next to «ماركات تحبها!»
                  child: _Head(t.isNotEmpty && t != 'null' ? t : s.t('الماركات', 'Brands'),
                      link: BK.live(context) ? s.t('كل العلامات', 'All brands') : null, onLink: BK.live(context) ? () => _openAll(context) : null),
                ),
                const SizedBox(height: 4),
                BrandsRow(items),
              ]),
            ));
          }
          break;
        }
        case 'all_products':
          blocks.add(pad([
            Center(
              child: Pressable(
                onTap: () => _openAll(context),
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), border: Border.all(color: RD.charcoal)),
                  alignment: Alignment.center,
                  child: Text(s.t('عرض كل المنتجات', 'View all products'), style: rf(14, weight: TX.medium)),
                ),
              ),
            ),
          ]));
          break;
      }
    }
    if (!booo && (blocks.isEmpty || bz.home.first['type'] != 'hero' || bz.home.first['on'] == false)) {
      blocks.insert(0, SizedBox(height: MediaQuery.of(context).padding.top + 16));
    }
    if (gifts.isNotEmpty) blocks.add(pad([_GiftBanner(gifts.first)]));
    if (booo) {
      // «توصيل في نفس اليوم» shows while App Studio's «صفحة المنتج: سطر تحت السعر» has words
      final note = '${(s.ar ? bz.group('product')['note_ar'] : bz.group('product')['note_en']) ?? bz.group('product')['note_ar'] ?? ''}'.trim();
      if (note.isNotEmpty && note != 'null') blocks.addAll([const BoooDeliveryCard(), const SizedBox(height: 26)]);
    }
    if (footer != null) blocks.add(footer);

    if (BK.live(context)) {
      // the website: its white header stays on top, the page scrolls under it (the «فاتح» top has its own)
      final header = bz.heroStyle != 'light';
      return Scaffold(
        backgroundColor: BK.bg,
        body: Column(children: [
          if (header) const BoooAppHeader(),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: header,
              child: RefreshIndicator(
                color: BK.ink,
                onRefresh: load,
                child: ListView(padding: const EdgeInsets.only(top: 6, bottom: 16), physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()), children: blocks),
              ),
            ),
          ),
        ]),
      );
    }
    return Scaffold(
      backgroundColor: RD.softCream,
      body: RefreshIndicator(
        color: RD.burgundy,
        onRefresh: load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          children: blocks,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- hero

class _Hero extends StatefulWidget {
  final List<Product> items;
  const _Hero({required this.items});
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  final ctrl = PageController();
  int i = 0;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void go(int k) {
    final n = widget.items.length;
    if (n == 0 || !ctrl.hasClients) return;
    ctrl.animateToPage((k % n + n) % n, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
  }

  String _word(Product p) {
    final en = '${p.raw['title_en'] ?? ''}'.replaceAll(RegExp(r'^[0-9\s]+'), '').trim();
    if (en.isEmpty) return 'Ruwaiha';
    return en[0].toUpperCase() + en.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final count = context.watch<CartState>().count;
    final top = MediaQuery.of(context).padding.top;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final items = widget.items;
    final p = items.isEmpty ? null : items[i.clamp(0, items.length - 1)];

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.5, -0.4),
            radius: 1.25,
            colors: [TokColor.heroLight, TokColor.hero, TokColor.heroDeep],
            stops: [0, .5, 1],
          ),
        ),
        child: Stack(children: [
          // light caustic and rings
          const Positioned(
            top: -64,
            left: -48,
            child: IgnorePointer(
              child: SizedBox(
                width: 320,
                height: 320,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(colors: [Color(0x40DC2626), Color(0x0D8B0000), Color(0x00000000)], stops: [0, .5, .8]),
                  ),
                ),
              ),
            ),
          ),
          _ring(top: top + 100, right: -64, size: 384, opacity: .4),
          _ring(top: top + 36, right: -32, size: 288, opacity: .25),
          // editorial watermark word
          if (p != null)
            Positioned(
              top: top + 92,
              left: -16,
              child: IgnorePointer(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: Text(
                    _word(p),
                    key: ValueKey(p.id),
                    softWrap: false,
                    textDirection: TextDirection.ltr,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 136,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w400,
                      height: .85,
                      letterSpacing: -5,
                      color: const Color(0x12FFF0EB),
                    ),
                  ),
                ),
              ),
            ),
          Column(children: [
            SizedBox(height: top + 6),
            // header: bag, brand, search
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                _IconBtn(
                  label: s.t('بحث', 'Search'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
                  icon: Icons.search_rounded,
                ),
                Expanded(
                  child: GestureDetector(
                    onLongPress: () => s.setLang(s.ar ? 'en' : 'ar'),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(context.watch<BzApp>().brandName(s.ar).isNotEmpty ? context.watch<BzApp>().brandName(s.ar) : AppConfig.appName, style: rf(12, weight: FontWeight.w300, color: const Color(0xCCF7F3EE), spacing: 1.5)),
                      const SizedBox(width: 8),
                      const _Monogram(size: 24, color: RD.cream),
                      const SizedBox(width: 8),
                      Text((context.watch<BzApp>().brandName(false).isNotEmpty ? context.watch<BzApp>().brandName(false) : 'RUWAIHA').toUpperCase(), style: rf(10, weight: FontWeight.w300, color: const Color(0xB3F7F3EE), spacing: 1.2)),
                    ]),
                  ),
                ),
                CartTarget(
                  child: _IconBtn(
                    label: s.t('السلة', 'Bag'),
                    badge: count,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
                    icon: Icons.shopping_bag_outlined,
                  ),
                ),
              ]),
            ),
            if (items.isNotEmpty) ...[
              // bottle showcase
              SizedBox(
                height: 300,
                child: PageView.builder(
                  controller: ctrl,
                  itemCount: items.length,
                  onPageChanged: (v) => setState(() => i = v),
                  itemBuilder: (_, k) => Center(
                    child: GestureDetector(
                      onTap: () => _openProduct(context, items[k]),
                      child: Transform.rotate(
                        angle: -12 * math.pi / 180,
                        child: Container(
                          width: 160,
                          height: 256,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: const [BoxShadow(color: Color(0xD9000000), blurRadius: 35, offset: Offset(0, 25))],
                          ),
                          child: ClipRRect(borderRadius: BorderRadius.circular(24), child: NetImage(items[k].image)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              // mini carousel selector
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (items.length > 1)
                  _Chevron(icon: rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded, label: s.t('السابق', 'Previous'), onTap: () => go(i - 1)),
                for (int k = 0; k < items.length; k++)
                  GestureDetector(
                    onTap: () => go(k),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      width: k == i ? 60 : 52,
                      height: k == i ? 60 : 52,
                      padding: EdgeInsets.all(k == i ? 3 : 5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: k == i ? const Color(0x99000000) : const Color(0x66000000),
                        border: Border.all(color: k == i ? const Color(0xE6FFFFFF) : const Color(0x33FFFFFF), width: k == i ? 2 : 1),
                        boxShadow: k == i ? const [BoxShadow(color: Color(0x994C0519), blurRadius: 14, offset: Offset(0, 6))] : null,
                      ),
                      child: ClipOval(child: NetImage(items[k].image)),
                    ),
                  ),
                if (items.length > 1)
                  _Chevron(icon: rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, label: s.t('التالي', 'Next'), onTap: () => go(i + 1)),
              ]),
              const SizedBox(height: 16),
              // add to cart + name and price
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _HeroInfo(key: ValueKey(i), p: items[i.clamp(0, items.length - 1)]),
                ),
              ),
              const SizedBox(height: 32),
            ] else
              const SizedBox(height: 40),
          ]),
        ]),
      ),
    );
  }

  Widget _ring({required double top, required double right, required double size, required double opacity}) {
    return Positioned(
      top: top,
      right: right,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity,
          child: Transform.rotate(
            angle: -25 * math.pi / 180,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x26FF788C), width: 1.5)),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroInfo extends StatelessWidget {
  final Product p;
  const _HeroInfo({super.key, required this.p});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.title(s.ar),
                            maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.start, style: rf(18, weight: TX.regular, color: Colors.white, height: 1.4)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          if (_size(p).isNotEmpty) Text(_size(p), style: rf(12, weight: FontWeight.w300, color: RD.stone300)),
                          if (p.hasDiscount)
                            Text(p.price.toStringAsFixed(3),
                                style: rf(12, color: RD.stone400).copyWith(decoration: TextDecoration.lineThrough, decorationColor: RD.stone400)),
                          Text.rich(TextSpan(children: [
                            TextSpan(text: p.finalPrice.toStringAsFixed(3), style: rf(17, weight: TX.strong, color: Colors.white, spacing: .3)),
                            TextSpan(text: ' ${s.ar ? AppConfig.currencyAr : AppConfig.currencyEn}', style: rf(12, color: RD.stone300)),
                          ])),
                        ]),
                      ]),
                    ),
                    Container(width: 1, height: 40, margin: const EdgeInsets.symmetric(horizontal: 12), color: const Color(0x33FFFFFF)),
                    _AddPill(p),
                  ]);
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  const _IconBtn({required this.icon, required this.label, required this.onTap, this.badge = 0});
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            Icon(icon, color: const Color(0xE6FFFFFF), size: 25),
            if (badge > 0)
              PositionedDirectional(
                top: 4,
                end: 2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 17),
                  height: 17,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: RD.pill, borderRadius: BorderRadius.circular(9)),
                  alignment: Alignment.center,
                  child: Text('$badge', style: rf(10, weight: FontWeight.w500, color: RD.burgundy)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Chevron extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Chevron({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: Padding(padding: const EdgeInsets.all(6), child: Icon(icon, color: const Color(0x66FFFFFF), size: 20)),
      ),
    );
  }
}

class _AddPill extends StatelessWidget {
  final Product p;
  const _AddPill(this.p);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final ok = p.inStock;
    final label = ok ? s.t('أضف للسلة', 'Add to bag') : (p.comingSoon ? s.t('قريبًا', 'Soon') : s.t('نفدت الكمية', 'Sold out'));
    return Material(
      color: ok ? RD.pill : const Color(0x33F8EFEA),
      shape: const StadiumBorder(),
      elevation: ok ? 3 : 0,
      shadowColor: const Color(0x66000000),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: ok ? () => quickAdd(context, p) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.shopping_bag_outlined, size: 19, color: ok ? RD.burgundy : const Color(0x99FFFFFF)),
            const SizedBox(width: 8),
            Text(label, style: rf(13.5, weight: TX.medium, color: ok ? RD.burgundy : const Color(0x99FFFFFF), spacing: .3)),
          ]),
        ),
      ),
    );
  }
}

/// The Ruwaiha monogram from the design (a framed bottle with two pillars).
class _Monogram extends StatelessWidget {
  final double size;
  final Color color;
  const _Monogram({required this.size, required this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _MonogramPainter(color));
}

class _MonogramPainter extends CustomPainter {
  final Color color;
  _MonogramPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 32;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * k
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(7 * k, 5 * k, 18 * k, 22 * k), Radius.circular(3 * k)), paint);
    canvas.drawLine(Offset(12 * k, 5 * k), Offset(12 * k, 22 * k), paint);
    canvas.drawLine(Offset(20 * k, 5 * k), Offset(20 * k, 22 * k), paint);
    canvas.drawLine(Offset(12 * k, 14 * k), Offset(20 * k, 14 * k), paint);
    canvas.drawLine(Offset(12 * k, 9 * k), Offset(20 * k, 9 * k), paint);
  }

  @override
  bool shouldRepaint(covariant _MonogramPainter old) => old.color != color;
}

// ---------------------------------------------------------------- sections

class _Head extends StatelessWidget {
  final String title;

  /// A small line over the title (e.g. "وصل حديثاً" over "اختياراتنا لك"), copied from the website.
  final String? tag;
  final String? sub;
  final String? link;
  final VoidCallback? onLink;
  final bool strongLink;
  const _Head(this.title, {this.tag, this.sub, this.link, this.onLink, this.strongLink = false});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    if (BzApp.instance.opt('sections', 'head', 'plain') == 'bar') {
      // like the website: a bold title over a short accent bar, the link in an accent pill
      return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (tag != null) ...[
              Text(tag!, style: rf(11.5, weight: FontWeight.w500, color: RD.stone500)),
              const SizedBox(height: 3),
            ],
            Text(title, style: rf(19, weight: FontWeight.w800)),
            const SizedBox(height: 5),
            Container(width: 46, height: 4, decoration: BoxDecoration(color: RD.gold, borderRadius: BorderRadius.circular(4))),
          ]),
        ),
        if (link != null)
          Pressable(
            onTap: onLink,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: RD.gold, borderRadius: BorderRadius.circular(30)),
              child: Text(link!, style: rf(12, weight: FontWeight.w800)),
            ),
          ),
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (tag != null) ...[
            Text(tag!, style: rf(11.5, weight: FontWeight.w500, color: RD.stone500)),
            const SizedBox(height: 3),
          ],
          Text(title, style: rf(TX.section.fontSize!, weight: TX.section.fontWeight!)),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(sub!, style: rf(11.5, weight: FontWeight.w300, color: RD.stone500)),
          ],
        ]),
      ),
      if (link != null)
        InkWell(
          onTap: onLink,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Text('$link ${ar ? '←' : '→'}',
                style: rf(12, weight: strongLink ? FontWeight.w500 : FontWeight.w500, color: strongLink ? RD.burgundy : RD.stone500)),
          ),
        ),
    ]);
  }
}

/// Two stacked tiles and one tall tile; the section pictures fill the tiles.
class _Bento extends StatelessWidget {
  final List<Category> c;
  const _Bento(this.c);
  @override
  Widget build(BuildContext context) {
    if (c.length == 1) return SizedBox(height: 200, child: _Tile(c[0]));
    if (c.length == 2) {
      return SizedBox(height: 220, child: Row(children: [Expanded(child: _Tile(c[0])), const SizedBox(width: 14), Expanded(child: _Tile(c[1]))]));
    }
    return SizedBox(
      height: 340,
      child: Row(children: [
        Expanded(child: _Tile(c[0])),
        const SizedBox(width: 14),
        Expanded(
          child: Column(children: [
            Expanded(child: _Tile(c[1])),
            const SizedBox(height: 14),
            Expanded(child: _Tile(c[2])),
          ]),
        ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final Category c;
  const _Tile(this.c);
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return GestureDetector(
      onTap: () => _openCategory(context, c),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Tokens.r(16)),
        child: Stack(fit: StackFit.expand, children: [
          Container(color: const Color(0xFF2C1D11), child: NetImage(c.image)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Color(0xCC000000), Color(0x33000000), Color(0x00000000)],
                stops: [0, .5, 1],
              ),
            ),
          ),
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 16,
            child: Row(children: [
              Flexible(child: Text(c.title(ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: rf(13.5, weight: TX.medium, color: Colors.white))),
              const SizedBox(width: 8),
              Text(ar ? '←' : '→', style: rf(12, color: Colors.white)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final List<Product> items;
  final String? badge;
  const _Grid(this.items, {this.badge});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final c = ProductLook.cols(MediaQuery.of(context).size.width);
      final w = (box.maxWidth - 12 * (c - 1)) / c;
      final h = ProductLook.extent(w);
      return Wrap(spacing: 12, runSpacing: 14, children: [
        for (int k = 0; k < items.length; k++)
          SizedBox(width: w, height: h, child: Reveal(index: k, child: ProductCard(items[k], badge: badge))),
      ]);
    });
  }
}

/// Product cards in a row that slides sideways (App Studio "صفوف المنتجات: شريط متحرك").
class _Slider extends StatelessWidget {
  final List<Product> items;
  final String? badge;
  const _Slider(this.items, {this.badge});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 12) / 2.15;
      final look = ProductLook.side;
      final h = ProductLook.extent(w, look);
      return SizedBox(
        height: h,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, k) => SizedBox(width: w, height: h, child: Reveal(index: k, child: ProductCard(items[k], badge: badge, look: look))),
        ),
      );
    });
  }
}

/// Opens what a slider points to (product, section, external link or video), else all products.
Future<void> _openSlide(BuildContext context, Slide ad) async {
    final type = '${ad.raw['type'] ?? ''}';
    final link = ad.link.trim();
    final video = '${ad.raw['video_url'] ?? ''}'.trim();
    if (ad.productId > 0) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: ad.productId)));
    } else if (ad.categoryId > 0) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(categoryId: ad.categoryId)));
    } else if (link.startsWith('http') && type == 'external_link') {
      await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    } else if (ad.isVideo && video.startsWith('http')) {
      await launchUrl(Uri.parse(video), mode: LaunchMode.externalApplication);
    } else {
      _openAll(context);
    }
}

/// Featured banner from the dashboard (sliders placed outside the top hero), shown near the end of the home page.
class _FeaturedAd extends StatelessWidget {
  final Slide ad;
  const _FeaturedAd(this.ad);

  Future<void> _open(BuildContext context) => _openSlide(context, ad);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final title = ad.title(s.ar);
    final details = ad.details(s.ar);
    return Pressable(
      onTap: () => _open(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Tokens.r(22)),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: Stack(fit: StackFit.expand, children: [
            NetImage(ad.isVideo && ad.poster.isNotEmpty ? ad.poster : ad.image),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xE624040B), Color(0x6624040B), Color(0x0024040B)],
                  stops: [0, .45, 1],
                ),
              ),
            ),
            PositionedDirectional(
              top: 14,
              start: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0x55FFFFFF))),
                child: Text(s.t('مميز', 'Featured'), style: rf(10.5, weight: FontWeight.w500, color: Colors.white)),
              ),
            ),
            if (ad.isVideo)
              Center(
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33FFFFFF), border: Border.all(color: const Color(0xAAFFFFFF), width: 1.5)),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
                ),
              ),
            PositionedDirectional(
              start: 18,
              end: 18,
              bottom: 18,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (title.isNotEmpty) Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: rf(TX.headline.fontSize!, weight: TX.regular, color: Colors.white, height: 1.4)),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(details, maxLines: 2, overflow: TextOverflow.ellipsis, style: rf(12.5, weight: FontWeight.w300, color: const Color(0xDDFFFFFF), height: 1.5)),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(color: RD.pill, borderRadius: BorderRadius.circular(20)),
                  child: Text('${s.t('اكتشف الآن', 'Discover now')} ${s.ar ? '←' : '→'}', style: rf(12.5, weight: FontWeight.w500, color: RD.burgundy)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Placeholder while the home page loads.
class _HomeSkeleton extends StatelessWidget {
  final bool light;
  const _HomeSkeleton({this.light = false});
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    if (light && BzApp.instance.heroStyle != 'light') {
      // the Booo look: logo and bell, the search field, the top picture, the sections and a row of cards
      return Shimmer(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, top + 12, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: const [
            Row(children: [SkeletonBox(width: 96, height: 36, radius: 10), Spacer(), SkeletonBox(width: 40, height: 40, radius: 20)]),
            SizedBox(height: 14),
            Row(children: [Expanded(child: SkeletonBox(height: 46, radius: 23)), SizedBox(width: 8), SkeletonBox(width: 46, height: 46, radius: 14)]),
            SizedBox(height: 16),
            SkeletonBox(height: 170, radius: 22),
            SizedBox(height: 24),
            SkeletonBox(width: 130, height: 18, radius: 8),
            SizedBox(height: 14),
            Row(children: [
              Expanded(child: SkeletonBox(height: 110, radius: 18)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 110, radius: 18)),
            ]),
            SizedBox(height: 24),
            SkeletonBox(width: 150, height: 18, radius: 8),
            SizedBox(height: 14),
            Row(children: [Expanded(child: SkeletonBox(height: 200, radius: 18)), SizedBox(width: 12), Expanded(child: SkeletonBox(height: 200, radius: 18))]),
          ]),
        ),
      );
    }
    if (BzApp.instance.heroStyle == 'light') {
      // the light top: white header, search field and a banner, all as soft placeholders
      return Shimmer(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, top + 12, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: const [
            Row(children: [SkeletonBox(width: 90, height: 34, radius: 10), Spacer(), SkeletonBox(width: 42, height: 42, radius: 21)]),
            SizedBox(height: 12),
            SkeletonBox(height: 46, radius: 23),
            SizedBox(height: 16),
            SkeletonBox(height: 182, radius: 22),
            SizedBox(height: 24),
            SkeletonBox(width: 140, height: 18, radius: 8),
            SizedBox(height: 14),
            Row(children: [Expanded(child: SkeletonBox(height: 170, radius: 20)), SizedBox(width: 12), Expanded(child: SkeletonBox(height: 170, radius: 20))]),
          ]),
        ),
      );
    }
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: top + 520,
          decoration: const BoxDecoration(
            gradient: RadialGradient(center: Alignment(0.5, -0.4), radius: 1.25, colors: [TokColor.heroLight, TokColor.hero, TokColor.heroDeep], stops: [0, .5, 1]),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
          ),
          child: Center(
            child: Shimmer(
              child: Container(width: 160, height: 256, decoration: BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(24))),
            ),
          ),
        ),
        Shimmer(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SkeletonBox(width: 180, height: 18, radius: 8),
              const SizedBox(height: 16),
              Row(children: const [
                Expanded(child: SkeletonBox(height: 200, radius: 16)),
                SizedBox(width: 14),
                Expanded(child: SkeletonBox(height: 200, radius: 16)),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _OffersBanner extends StatelessWidget {
  final Category c;
  const _OffersBanner(this.c);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return GestureDetector(
      onTap: () => _openCategory(context, c),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Tokens.r(16)),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [RD.garnet, RD.burgundy, TokColor.heroDeep]),
            border: Border.all(color: const Color(0x66881337)),
            borderRadius: BorderRadius.circular(Tokens.r(16)),
          ),
          child: Stack(children: [
            const Positioned(
              top: -64,
              left: -64,
              child: SizedBox(
                width: 176,
                height: 176,
                child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0x336B1024), Color(0x006B1024)]))),
              ),
            ),
            const Positioned(
              bottom: -64,
              right: -64,
              child: SizedBox(
                width: 176,
                height: 176,
                child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0x1AD97706), Color(0x00D97706)]))),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0x33FBBF24),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0x4DFBBF24)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFFBBF24), shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(s.t('عروض رويحه', 'Ruwaiha offers'), style: rf(10, weight: FontWeight.w500, color: const Color(0xFFFDE68A))),
                  ]),
                ),
                const SizedBox(height: 16),
                Text(c.title(s.ar), style: rf(17, weight: TX.medium, color: Colors.white, height: 1.4)),
                const SizedBox(height: 4),
                Text(s.t('تصفّح العروض المتاحة الآن في المتجر.', 'Browse the offers available in the store now.'),
                    style: rf(12, weight: FontWeight.w300, color: const Color(0xCCF7F3EE), height: 1.6)),
                const SizedBox(height: 16),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: RD.pill,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 3))],
                    ),
                    child: Text('${s.t('اكتشف العرض', 'Discover')} ${s.ar ? '←' : '→'}', style: rf(12, weight: FontWeight.w500, color: RD.burgundy)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Shown only when the store has a gifts section.
class _GiftBanner extends StatelessWidget {
  final Category c;
  const _GiftBanner(this.c);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return GestureDetector(
      onTap: () => _openCategory(context, c),
      child: Container(
        height: 110,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Tokens.r(16)),
          border: Border.all(color: RD.stone200),
          gradient: const LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: [Color(0xFFDED5CB), Color(0xFFEFE9E1)]),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 20),
              child: Text('${s.t('اكتشف الهدايا', 'Discover gifts')} ${s.ar ? '←' : '→'}', style: rf(14.5, weight: TX.medium, color: RD.burgundy)),
            ),
          ),
          SizedBox(width: 130, height: double.infinity, child: NetImage(c.image)),
        ]),
      ),
    );
  }
}


// ---------------------------------------------------------------- other hero shapes (App Studio)

double _heroH(Map<String, dynamic> cfg, double short, double medium, double tall) {
  switch ('${cfg['height'] ?? 'medium'}') {
    case 'short':
      return short;
    case 'tall':
      return tall;
  }
  return medium;
}

double _num(dynamic v, double d) => v is num ? v.toDouble() : (double.tryParse('$v') ?? d);

String _pick(Map<String, dynamic> cfg, String key, bool ar) {
  final a = '${cfg['${key}_ar'] ?? ''}'.trim(), e = '${cfg['${key}_en'] ?? ''}'.trim();
  return ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
}

/// Search, the store name (or its logo) and the bag: the top row of every hero shape.
class _TopBar extends StatelessWidget {
  const _TopBar();
  @override
  Widget build(BuildContext context) {
    if (BK.live(context)) return const SizedBox(height: 0);   // the website's header sits above the page
    final s = context.watch<AppState>();
    final bz = context.watch<BzApp>();
    final count = context.watch<CartState>().count;
    final name = bz.brandName(s.ar).isNotEmpty ? bz.brandName(s.ar) : AppConfig.appName;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        _IconBtn(
          label: s.t('بحث', 'Search'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
          icon: Icons.search_rounded,
        ),
        Expanded(
          child: GestureDetector(
            onLongPress: () => s.setLang(s.ar ? 'en' : 'ar'),
            child: Center(
              child: bz.logo.isNotEmpty
                  ? SizedBox(height: 30, child: NetImage(bz.logo, fit: BoxFit.contain))
                  : Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: rf(14, weight: TX.medium, color: RD.cream, spacing: .5)),
            ),
          ),
        ),
        CartTarget(
          child: _IconBtn(
            label: s.t('السلة', 'Bag'),
            badge: count,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
            icon: Icons.shopping_bag_outlined,
          ),
        ),
      ]),
    );
  }
}

/// The dark rounded background the hero shapes sit on.
class _HeroBox extends StatelessWidget {
  final Widget child;
  const _HeroBox({required this.child});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(Tokens.r(36))),
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0.5, -0.4), radius: 1.25, colors: [TokColor.heroLight, TokColor.hero, TokColor.heroDeep], stops: [0, .5, 1]),
        ),
        child: child,
      ),
    );
  }
}

/// Banner: the store's slider pictures, full width, turning by themselves.
class _BannerHero extends StatefulWidget {
  final List<Slide> slides;
  final Map<String, dynamic> cfg;
  const _BannerHero({required this.slides, required this.cfg});
  @override
  State<_BannerHero> createState() => _BannerHeroState();
}

class _BannerHeroState extends State<_BannerHero> {
  final ctrl = PageController();
  Timer? timer;
  int i = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant _BannerHero old) {
    super.didUpdateWidget(old);
    if ('${old.cfg['autoplay']}' != '${widget.cfg['autoplay']}' || old.slides.length != widget.slides.length) _start();
  }

  void _start() {
    timer?.cancel();
    final secs = _num(widget.cfg['autoplay'], 5).round();
    if (secs <= 0 || widget.slides.length < 2) return;
    timer = Timer.periodic(Duration(seconds: secs), (_) {
      if (!mounted || !ctrl.hasClients) return;
      ctrl.animateToPage((i + 1) % widget.slides.length, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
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
    final s = context.watch<AppState>();
    final top = MediaQuery.of(context).padding.top;
    final h = _heroH(widget.cfg, 170, 220, 290);
    final dim = _num(widget.cfg['overlay'], .35).clamp(0.0, .85).toDouble();
    final slides = widget.slides;
    return _HeroBox(
      child: Column(children: [
        SizedBox(height: top + 6),
        const _TopBar(),
        const SizedBox(height: 6),
        if (slides.isEmpty)
          SizedBox(height: h * .5)
        else ...[
          SizedBox(
            height: h,
            child: PageView.builder(
              controller: ctrl,
              itemCount: slides.length,
              onPageChanged: (v) => setState(() => i = v),
              itemBuilder: (_, k) {
                final sl = slides[k];
                final title = sl.title(s.ar);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Pressable(
                    onTap: () => _openSlide(context, sl),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Tokens.r(20)),
                      child: Stack(fit: StackFit.expand, children: [
                        NetImage(sl.isVideo && sl.poster.isNotEmpty ? sl.poster : sl.image),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Colors.black.withValues(alpha: dim), Colors.black.withValues(alpha: dim * .2), Colors.transparent],
                              stops: const [0, .55, 1],
                            ),
                          ),
                        ),
                        if (title.isNotEmpty)
                          PositionedDirectional(
                            start: 16,
                            end: 16,
                            bottom: 14,
                            child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: rf(16, weight: TX.medium, color: Colors.white, height: 1.4)),
                          ),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (slides.length > 1)
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (int k = 0; k < slides.length; k++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: k == i ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: k == i ? RD.cream : const Color(0x55FFFFFF), borderRadius: BorderRadius.circular(3)),
                ),
            ]),
        ],
        const SizedBox(height: 20),
      ]),
    );
  }
}

/// Cover: the website's full-picture top slider, as wide and tall as on the phone site, with the
/// search, logo and bag on top and each slide's own title, line and button (App Studio "غلاف بصور").
/// Slides come from the studio ("hero" banners copied from the site), else the store's slider pictures.
class _CoverHero extends StatefulWidget {
  final List<Slide> slides;
  final Map<String, dynamic> cfg;
  const _CoverHero({required this.slides, required this.cfg});
  @override
  State<_CoverHero> createState() => _CoverHeroState();
}

class _CoverHeroState extends State<_CoverHero> {
  final ctrl = PageController();
  Timer? timer;
  int i = 0, key = -1;

  @override
  void dispose() {
    timer?.cancel();
    ctrl.dispose();
    super.dispose();
  }

  void _start(int n) {
    final secs = _num(widget.cfg['autoplay'], 5).round();
    final k = n * 100 + secs;
    if (k == key) return;
    key = k;
    timer?.cancel();
    if (secs <= 0 || n < 2) return;
    timer = Timer.periodic(Duration(seconds: secs), (_) {
      if (!mounted || !ctrl.hasClients) return;
      ctrl.animateToPage((i + 1) % n, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final size = MediaQuery.of(context).size;
    final top = MediaQuery.of(context).padding.top;
    final ratio = _heroH(widget.cfg, 1.2, 1.5, 1.75);
    final h = math.min(size.width * ratio, size.height * .82);
    final dim = _num(widget.cfg['overlay'], .35).clamp(0.0, .85).toDouble();
    final promos = promosFor('hero').where((p) => p.image.isNotEmpty).toList();
    final api = [...widget.slides]..sort((a, b) => ('${a.raw['display_device']}' == 'mobile' ? 0 : 1).compareTo('${b.raw['display_device']}' == 'mobile' ? 0 : 1));
    final n = promos.isNotEmpty ? promos.length : api.length;
    _start(n);
    if (i >= n && n > 0) i = 0;

    Widget slide(int k) {
      String img, title, sub, btn;
      Color btnBg = RD.pill, btnFg = RD.burgundy;
      VoidCallback go;
      if (promos.isNotEmpty) {
        final p = promos[k];
        img = p.image;
        title = p.text('title', s.ar);
        sub = p.text('sub', s.ar);
        btn = p.text('btn', s.ar);
        if (hexColor(p.m['btn_bg']) != null) btnBg = p.btnBg;
        if (hexColor(p.m['btn_fg']) != null) btnFg = p.btnFg;
        go = () => openSiteLink(context, p.linkType, p.linkValue, title: title);
      } else {
        final sl = api[k];
        img = sl.isVideo && sl.poster.isNotEmpty ? sl.poster : sl.image;
        title = sl.title(s.ar);
        sub = '';
        btn = '';
        go = () => _openSlide(context, sl);
      }
      final words = title.isNotEmpty || sub.isNotEmpty || btn.isNotEmpty;
      return Pressable(
        onTap: go,
        child: Stack(fit: StackFit.expand, children: [
          NetImage(img),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: words
                    ? [Colors.black.withValues(alpha: math.min(.85, dim + .2)), Colors.black.withValues(alpha: dim * .25), Colors.black.withValues(alpha: .25)]
                    : [Colors.transparent, Colors.transparent, Colors.black.withValues(alpha: .25)],
                stops: const [0, .55, 1],
              ),
            ),
          ),
          if (words)
            PositionedDirectional(
              start: 22,
              end: 22,
              bottom: n > 1 ? 44 : 30,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (title.isNotEmpty) Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: rf(26, weight: TX.medium, color: Colors.white, height: 1.3)),
                if (sub.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: rf(14, weight: FontWeight.w300, color: const Color(0xE6FFFFFF), height: 1.6)),
                ],
                if (btn.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                    decoration: BoxDecoration(color: btnBg, borderRadius: BorderRadius.circular(Tokens.r(12))),
                    child: Text('$btn ${s.ar ? '←' : '→'}', style: rf(14, weight: TX.medium, color: btnFg)),
                  ),
                ],
              ]),
            ),
        ]),
      );
    }

    return SizedBox(
      height: h,
      child: Stack(children: [
        Positioned.fill(
          child: n == 0
              ? const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(center: Alignment(0.5, -0.4), radius: 1.25, colors: [TokColor.heroLight, TokColor.hero, TokColor.heroDeep], stops: [0, .5, 1]),
                  ),
                )
              : PageView.builder(controller: ctrl, itemCount: n, onPageChanged: (v) => setState(() => i = v), itemBuilder: (_, k) => slide(k)),
        ),
        Positioned(top: top + 6, left: 0, right: 0, child: const _TopBar()),
        if (n > 1)
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (int k = 0; k < n; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: k == i ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(color: k == i ? Colors.white : const Color(0x77FFFFFF), borderRadius: BorderRadius.circular(3)),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// One full picture with a title, a line of text and a button (all set in App Studio).
class _ImageHero extends StatelessWidget {
  final Map<String, dynamic> cfg;
  final String fallback;
  const _ImageHero({required this.cfg, required this.fallback});

  Future<void> _go(BuildContext context) async {
    final type = '${cfg['link_type'] ?? 'all'}';
    final v = '${cfg['link_value'] ?? ''}'.trim();
    final id = int.tryParse(v) ?? 0;
    if (type == 'product' && id > 0) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: id)));
    } else if (type == 'category' && id > 0) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(categoryId: id)));
    } else if (type == 'url' && v.startsWith('https://')) {
      await launchUrl(Uri.parse(v), mode: LaunchMode.externalApplication);
    } else {
      _openAll(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final top = MediaQuery.of(context).padding.top;
    final h = _heroH(cfg, 340, 440, 560) + top;
    final img = '${cfg['image'] ?? ''}'.trim().isNotEmpty ? '${cfg['image']}'.trim() : fallback;
    final dim = _num(cfg['overlay'], .35).clamp(0.0, .85).toDouble();
    final title = _pick(cfg, 'title', s.ar);
    final sub = _pick(cfg, 'sub', s.ar);
    final btn = _pick(cfg, 'btn', s.ar).isNotEmpty ? _pick(cfg, 'btn', s.ar) : s.t('تسوّق الآن', 'Shop now');
    final align = '${cfg['align'] ?? 'start'}';
    final cross = align == 'center' ? CrossAxisAlignment.center : (align == 'end' ? CrossAxisAlignment.end : CrossAxisAlignment.start);
    final textAlign = align == 'center' ? TextAlign.center : (align == 'end' ? TextAlign.end : TextAlign.start);
    return ClipRRect(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(Tokens.r(36))),
      child: SizedBox(
        height: h,
        child: Stack(fit: StackFit.expand, children: [
          if (img.isNotEmpty)
            NetImage(img)
          else
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: Alignment(0.5, -0.4), radius: 1.25, colors: [TokColor.heroLight, TokColor.hero, TokColor.heroDeep], stops: [0, .5, 1]),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black.withValues(alpha: math.min(.9, dim + .25)), Colors.black.withValues(alpha: dim * .5), Colors.black.withValues(alpha: dim * .6)],
                stops: const [0, .6, 1],
              ),
            ),
          ),
          Column(children: [
            SizedBox(height: top + 6),
            const _TopBar(),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 34),
              child: Column(crossAxisAlignment: cross, children: [
                if (title.isNotEmpty) Text(title, textAlign: textAlign, style: rf(26, weight: TX.medium, color: Colors.white, height: 1.35)),
                if (sub.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(sub, textAlign: textAlign, style: rf(14, weight: FontWeight.w300, color: const Color(0xE6FFFFFF), height: 1.6)),
                ],
                const SizedBox(height: 18),
                Pressable(
                  onTap: () => _go(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    decoration: BoxDecoration(color: RD.pill, borderRadius: BorderRadius.circular(26)),
                    child: Text('$btn ${s.ar ? '←' : '→'}', style: rf(14, weight: TX.medium, color: RD.burgundy)),
                  ),
                ),
              ]),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Simple: the store name or logo, a big search bar and the sections in circles.
class _MinimalHero extends StatelessWidget {
  final List<Category> cats;
  const _MinimalHero({required this.cats});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final top = MediaQuery.of(context).padding.top;
    return _HeroBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: top + 6),
        const _TopBar(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Pressable(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(Tokens.r(25)), border: Border.all(color: const Color(0x33FFFFFF))),
              child: Row(children: [
                const Icon(Icons.search_rounded, color: Color(0xCCFFFFFF), size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(s.t('ابحث عن منتج', 'Search for a product'), style: rf(14, weight: FontWeight.w300, color: const Color(0xB3FFFFFF)))),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (cats.isNotEmpty)
          SizedBox(
            height: 104,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: cats.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (_, k) {
                final c = cats[k];
                return GestureDetector(
                  onTap: () => _openCategory(context, c),
                  child: SizedBox(
                    width: 72,
                    child: Column(children: [
                      Container(
                        width: 66,
                        height: 66,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: RD.gold, width: 1.5)),
                        child: ClipOval(child: NetImage(c.image)),
                      ),
                      const SizedBox(height: 6),
                      Text(c.title(s.ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: rf(11.5, weight: TX.medium, color: RD.cream)),
                    ]),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 18),
      ]),
    );
  }
}

/// Collage: one big picture and two small ones (sliders first, then sections).
class _CollageHero extends StatelessWidget {
  final List<Slide> slides;
  final List<Category> cats;
  final Map<String, dynamic> cfg;
  const _CollageHero({required this.slides, required this.cats, required this.cfg});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final top = MediaQuery.of(context).padding.top;
    final h = _heroH(cfg, 200, 260, 330);
    final tiles = <(String, String, VoidCallback)>[];
    for (final sl in slides) {
      if (tiles.length >= 3) break;
      tiles.add((sl.isVideo && sl.poster.isNotEmpty ? sl.poster : sl.image, sl.title(s.ar), () => _openSlide(context, sl)));
    }
    for (final c in cats) {
      if (tiles.length >= 3) break;
      tiles.add((c.image, c.title(s.ar), () => _openCategory(context, c)));
    }
    Widget tile((String, String, VoidCallback) t) => Pressable(
          onTap: t.$3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Tokens.r(18)),
            child: Stack(fit: StackFit.expand, children: [
              NetImage(t.$1),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xB3000000), Color(0x00000000)], stops: [0, .6]),
                ),
              ),
              if (t.$2.isNotEmpty)
                PositionedDirectional(
                  start: 12,
                  end: 12,
                  bottom: 10,
                  child: Text(t.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: rf(13, weight: TX.medium, color: Colors.white)),
                ),
            ]),
          ),
        );
    return _HeroBox(
      child: Column(children: [
        SizedBox(height: top + 6),
        const _TopBar(),
        const SizedBox(height: 6),
        if (tiles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              height: h,
              child: tiles.length < 3
                  ? Row(children: [
                      for (int k = 0; k < tiles.length; k++) ...[
                        if (k > 0) const SizedBox(width: 10),
                        Expanded(child: tile(tiles[k])),
                      ],
                    ])
                  : Row(children: [
                      Expanded(flex: 3, child: tile(tiles[0])),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: Column(children: [
                          Expanded(child: tile(tiles[1])),
                          const SizedBox(height: 10),
                          Expanded(child: tile(tiles[2])),
                        ]),
                      ),
                    ]),
            ),
          ),
        const SizedBox(height: 22),
      ]),
    );
  }
}
