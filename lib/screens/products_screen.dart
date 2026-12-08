import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../fonts.dart';
import '../widgets/common.dart';
import 'home_screen.dart';
import '../widgets/effects.dart';
import '../widgets/product_styles.dart';

typedef PageFetcher = Future<List<Product>> Function(int page, int perPage, String? sort, ProductFilter f);

/// What the shopper narrowed the list to. Price and section go to the store; "on sale" goes to the
/// store when it can ([serverSale]) and "in stock" is applied to the loaded products.
class ProductFilter {
  double? min, max;
  bool sale = false, stock = false;
  int cat = 0;

  /// Products of one brand only (a brand circle on the home page). Applied to the loaded products.
  int brand = 0;

  /// Products whose field [attrKey] equals [attrVal] (e.g. booo_audience = girls, from a home tile).
  String attrKey = '', attrVal = '';

  /// The website's own list (e.g. tag=best, audience=girls, section=2), sent to the store as it is.
  Map<String, String> extra = {};

  /// Age group like the website's filter (0-3, 3-5, 5-7, 7+).
  String age = '';

  /// Filters applied to the loaded products only (the store cannot do them).
  bool get local => brand > 0 || attrKey.isNotEmpty;

  bool get priced => min != null || max != null;
  int get count => (priced ? 1 : 0) + (sale ? 1 : 0) + (stock ? 1 : 0) + (cat > 0 ? 1 : 0) + (age.isNotEmpty ? 1 : 0);
  bool get active => count > 0;

  ProductFilter copy() => ProductFilter()
    ..min = min
    ..max = max
    ..sale = sale
    ..stock = stock
    ..cat = cat
    ..brand = brand
    ..attrKey = attrKey
    ..attrVal = attrVal
    ..extra = Map<String, String>.from(extra)
    ..age = age;

  /// Query parameters the store understands.
  Map<String, dynamic> query() => {
        if (min != null) 'min_price': min!.floor(),
        if (max != null) 'max_price': max!.ceil(),
        if (brand > 0) 'brand_id': brand,
        ...extra,
        if (age.isNotEmpty) 'age': age,
      };

  /// "a=1&b=2" -> {a: 1, b: 2} (a website list from App Studio).
  static Map<String, String> parse(String q) {
    final out = <String, String>{};
    for (final part in q.split('&')) {
      final i = part.indexOf('=');
      if (i > 0 && i < part.length - 1) out[part.substring(0, i).trim()] = part.substring(i + 1).trim();
    }
    return out;
  }
}

/// Filter choices from App Studio ("الفلاتر"): style sheet | chips | bar | off, and which filters show.
class FilterLook {
  static String get style => BzApp.instance.opt('filters', 'style', BzApp.instance.active ? 'sheet' : 'off');
  static bool on(String k) => BzApp.instance.group('filters')[k] != false;
}

/// The store understands the website's own lists (age groups, deals first...): seen in its answers.
class SiteLists {
  static bool on = false;
  static void seen(dynamic r) {
    if (r is Map && r['filters'] is Map && '${(r['filters'] as Map)['site_filters']}' == '1') on = true;
  }

  static const ages = [('0-3', '0 - 3'), ('3-5', '3 - 5'), ('5-7', '5 - 7'), ('7+', '7+')];
}

/// Endless product grid with sort and filters (used by "all products" and the sections).
class PagedProducts extends StatefulWidget {
  final PageFetcher fetch;
  final Widget? header;

  /// Offer the store sections as a filter (all products only).
  final bool sectionFilter;

  /// The store filters "on sale" itself; otherwise it is applied to the loaded products.
  final bool serverSale;

  /// Filter the list opens with (a home banner can open "under 10 KD" or one brand).
  final ProductFilter? initial;
  const PagedProducts({super.key, required this.fetch, this.header, this.sectionFilter = false, this.serverSale = false, this.initial});
  @override
  State<PagedProducts> createState() => _PagedProductsState();
}

class _PagedProductsState extends State<PagedProducts> {
  static const per = 20;
  final items = <Product>[];
  int page = 0, gen = 0;
  bool more = true, busy = false;
  String? sort, error;
  ProductFilter filter = ProductFilter();
  double top = 0;
  List<Category> cats = [];
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) filter = widget.initial!.copy();
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 600) next();
    });
    next();
    if (widget.sectionFilter && FilterLook.style != 'off' && FilterLook.on('cats')) _loadCats();
  }

  Future<void> _loadCats() async {
    try {
      final r = await ApiClient.instance.get('/categories');
      final got = asList(dig(r, ['data', 'categories']) ?? r['data']).map(Category.new).toList();
      if (mounted) setState(() => cats = got);
    } catch (_) {}
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  bool _shows(Product p) {
    if (filter.stock && !p.inStock) return false;
    if (filter.brand > 0 && asInt(p.raw['brand_id']) != filter.brand) return false;
    if (filter.attrKey.isNotEmpty && '${p.raw[filter.attrKey] ?? ''}' != filter.attrVal) return false;
    if (filter.sale && !widget.serverSale && !p.hasDiscount) return false;
    return true;
  }

  List<Product> get shown => items.where(_shows).toList();

  Future<void> reset() async {
    gen++;
    setState(() {
      items.clear();
      page = 0;
      more = true;
      busy = false;
      error = null;
    });
    await next();
  }

  Future<void> next() async {
    if (busy || !more) return;
    final g = gen;
    setState(() => busy = true);
    try {
      var rounds = 0;
      do {
        final f = sort == 'discount' ? (filter.copy()..extra['sort'] = 'discount') : filter;
        final got = await widget.fetch(page + 1, per, sort == 'discount' ? null : sort, f);
        if (g != gen) return;
        page++;
        final known = items.map((e) => e.id).toSet();
        items.addAll(got.where((p) => !known.contains(p.id)));
        more = got.length >= per;
        if (!filter.priced && got.isNotEmpty) {
          final m = got.map((p) => p.finalPrice).reduce(math.max);
          if (m > top) top = m;
        }
        rounds++;
      } while (more && rounds < (filter.local ? 6 : 4) && (filter.stock || filter.local || (filter.sale && !widget.serverSale)) && shown.length < 8);
    } on ApiException catch (e) {
      if (g != gen) return;
      error = e.message;
      more = false;
    } catch (_) {
      if (g != gen) return;
      error = 'x';
      more = false;
    }
    if (mounted && g == gen) setState(() => busy = false);
  }

  void apply(ProductFilter f) {
    filter = f;
    reset();
  }

  /// Highest price for the price slider: the dearest product seen, rounded up.
  double get ceiling {
    final m = top <= 0 ? 100.0 : top;
    final step = m > 200 ? 50.0 : (m > 50 ? 10.0 : 5.0);
    return (m / step).ceil() * step;
  }

  String sortLabel(AppState s) {
    switch (sort) {
      case 'min_max':
        return s.t('السعر: من الأقل', 'Price: low to high');
      case 'max_min':
        return s.t('السعر: من الأعلى', 'Price: high to low');
      case 'discount':
        return s.t('الأكثر خصماً', 'Biggest discount');
      default:
        return s.t('ترتيب', 'Sort');
    }
  }

  /// Sort options in a sheet that slides up from the bottom.
  Future<void> pickSort(BuildContext context) async {
    final s = context.read<AppState>();
    final current = sort ?? '';
    final opts = [
      ('', s.t('الأحدث', 'Newest'), Icons.schedule_rounded),
      ('min_max', s.t('السعر: من الأقل إلى الأعلى', 'Price: low to high'), Icons.trending_up_rounded),
      ('max_min', s.t('السعر: من الأعلى إلى الأقل', 'Price: high to low'), Icons.trending_down_rounded),
      if (SiteLists.on) ('discount', s.t('الأكثر خصماً', 'Biggest discount'), Icons.local_offer_outlined),
    ];
    final v = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.t('ترتيب حسب', 'Sort by'), style: rf(TX.section.fontSize!, weight: TX.section.fontWeight!)),
          const SizedBox(height: 16),
          for (final o in opts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () => Navigator.of(ctx).pop(o.$1),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 58,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: o.$1 == current ? const Color(0x0A6B1024) : Colors.white,
                    border: Border.all(color: o.$1 == current ? RD.ruby : RD.stone200, width: o.$1 == current ? 1.4 : 1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(children: [
                    Icon(o.$3, size: 20, color: o.$1 == current ? RD.ruby : RD.stone500),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(o.$2,
                          style: rf(14.5, weight: o.$1 == current ? FontWeight.w500 : FontWeight.w400, color: o.$1 == current ? RD.ruby : RD.charcoal)),
                    ),
                    Icon(o.$1 == current ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                        size: 22, color: o.$1 == current ? RD.ruby : RD.stone300),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
    if (v != null && v != current) {
      sort = v.isEmpty ? null : v;
      reset();
    }
  }

  /// All the filters in one sheet ([only] = 'price' or 'cats' shows just that part).
  Future<void> pickFilters(BuildContext context, {String? only}) async {
    final s = context.read<AppState>();
    final f = filter.copy();
    final hi = ceiling;
    var range = RangeValues((f.min ?? 0).clamp(0, hi).toDouble(), (f.max ?? hi).clamp(0, hi).toDouble());
    final done = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(only == 'price' ? s.t('السعر', 'Price') : (only == 'cats' ? s.t('القسم', 'Section') : s.t('تصفية المنتجات', 'Filter products')),
                style: rf(TX.section.fontSize!, weight: TX.section.fontWeight!)),
            const SizedBox(height: 14),
            if ((only == null || only == 'price') && FilterLook.on('price')) ...[
              Row(children: [
                Text(s.t('السعر', 'Price'), style: rf(14, weight: FontWeight.w500)),
                const Spacer(),
                Text('${money(range.start, s.ar)} - ${money(range.end, s.ar)}', style: rf(12.5, color: RD.stone500)),
              ]),
              RangeSlider(
                values: range,
                min: 0,
                max: hi,
                divisions: 20,
                activeColor: RColors.brown,
                inactiveColor: RD.stone200,
                onChanged: (v) => setSheet(() => range = v),
              ),
              const SizedBox(height: 8),
            ],
            if (only == null && FilterLook.on('sale'))
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeColor: RColors.brown,
                title: Text(s.t('العروض فقط', 'On sale only'), style: rf(14)),
                value: f.sale,
                onChanged: (v) => setSheet(() => f.sale = v),
              ),
            if (only == null && FilterLook.on('stock'))
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeColor: RColors.brown,
                title: Text(s.t('المتوفر فقط', 'In stock only'), style: rf(14)),
                value: f.stock,
                onChanged: (v) => setSheet(() => f.stock = v),
              ),
            if (only == null && SiteLists.on && items.any((p) => '${p.raw['booo_age'] ?? ''}'.isNotEmpty)) ...[
              const SizedBox(height: 8),
              Text(s.t('الفئة العمرية', 'Age group'), style: rf(14, weight: FontWeight.w500)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _Chip(label: s.t('الكل', 'All'), on: f.age.isEmpty, onTap: () => setSheet(() => f.age = '')),
                for (final a in SiteLists.ages)
                  _Chip(label: s.t('${a.$2} سنوات', '${a.$2} years'), on: f.age == a.$1, onTap: () => setSheet(() => f.age = a.$1)),
              ]),
            ],
            if ((only == null || only == 'cats') && cats.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(s.t('القسم', 'Section'), style: rf(14, weight: FontWeight.w500)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _Chip(label: s.t('الكل', 'All'), on: f.cat == 0, onTap: () => setSheet(() => f.cat = 0)),
                for (final c in cats) _Chip(label: c.title(s.ar), on: f.cat == c.id, onTap: () => setSheet(() => f.cat = c.id)),
              ]),
            ],
            const SizedBox(height: 22),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: lineButton(),
                  onPressed: () {
                    final clear = ProductFilter()..extra = Map<String, String>.from(filter.extra);
                    if (only == 'price') {
                      clear
                        ..sale = filter.sale
                        ..stock = filter.stock
                        ..cat = filter.cat;
                    } else if (only == 'cats') {
                      clear
                        ..min = filter.min
                        ..max = filter.max
                        ..sale = filter.sale
                        ..stock = filter.stock;
                    }
                    Navigator.of(ctx).pop(false);
                    apply(clear);
                  },
                  child: Text(s.t('مسح', 'Clear')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  style: brownButton(),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(s.t('عرض النتائج', 'Show results')),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
    if (done == true) {
      if (only == null || only == 'price') {
        f.min = range.start > 0 ? range.start : null;
        f.max = range.end < hi ? range.end : null;
      }
      apply(f);
    }
  }

  /// Four price bands from the dearest product, for the chips style.
  List<(double?, double?, String)> bands(AppState s) {
    final hi = ceiling;
    final q = (hi / 4).roundToDouble();
    if (q <= 0) return [];
    String m(double v) => money(v, s.ar).replaceAll('.000', '');
    return [
      (null, q, s.t('أقل من ${m(q)}', 'Under ${m(q)}')),
      (q, q * 2, '${m(q)} - ${m(q * 2)}'),
      (q * 2, q * 3, '${m(q * 2)} - ${m(q * 3)}'),
      (q * 3, null, s.t('أكثر من ${m(q * 3)}', 'Over ${m(q * 3)}')),
    ];
  }

  Widget _pill(String label, IconData? icon, VoidCallback onTap, {bool on = false, int badge = 0}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: on ? RColors.brown : RD.stone200),
          borderRadius: BorderRadius.circular(20),
          color: on ? const Color(0x0F6B1024) : Colors.white,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 17, color: on ? RColors.brown : RD.charcoal), const SizedBox(width: 6)],
          Text(label, style: rf(12.5, weight: FontWeight.w500, color: on ? RColors.brown : RD.charcoal)),
          if (badge > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: RColors.brown, borderRadius: BorderRadius.circular(10)),
              child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
            ),
          ],
        ]),
      ),
    );
  }

  /// The row above the products: count, filters (in the chosen style) and sort.
  Widget _tools(BuildContext context, AppState s) {
    final style = FilterLook.style;
    final count = Text(s.t('${shown.length} منتج', '${shown.length} products'), style: const TextStyle(color: RColors.muted, fontSize: 13));
    final sortBtn = _pill(sortLabel(s), Icons.swap_vert_rounded, () => pickSort(context), on: sort != null);
    if (style == 'off') {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(children: [count, const Spacer(), _pill(sortLabel(s), Icons.tune_rounded, () => pickSort(context))]),
      );
    }
    if (style == 'chips' || style == 'bar') {
      final chips = <Widget>[];
      if (style == 'bar') {
        if (FilterLook.on('price')) chips.add(_pill(s.t('السعر', 'Price'), Icons.payments_outlined, () => pickFilters(context, only: 'price'), on: filter.priced));
        if (cats.isNotEmpty) chips.add(_pill(s.t('القسم', 'Section'), Icons.category_outlined, () => pickFilters(context, only: 'cats'), on: filter.cat > 0));
      }
      if (FilterLook.on('sale')) chips.add(_pill(s.t('العروض', 'On sale'), Icons.local_offer_outlined, () => apply(filter.copy()..sale = !filter.sale), on: filter.sale));
      if (FilterLook.on('stock')) chips.add(_pill(s.t('المتوفر', 'In stock'), Icons.inventory_2_outlined, () => apply(filter.copy()..stock = !filter.stock), on: filter.stock));
      if (style == 'chips') {
        if (FilterLook.on('price')) {
          for (final b in bands(s)) {
            final on = filter.min == b.$1 && filter.max == b.$2;
            chips.add(_pill(b.$3, null, () => apply(filter.copy()
              ..min = on ? null : b.$1
              ..max = on ? null : b.$2), on: on));
          }
        }
        for (final c in cats) {
          chips.add(_pill(c.title(s.ar), null, () => apply(filter.copy()..cat = filter.cat == c.id ? 0 : c.id), on: filter.cat == c.id));
        }
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 54,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            itemCount: chips.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => i == 0 ? sortBtn : chips[i - 1],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            count,
            const Spacer(),
            if (filter.active)
              InkWell(
                onTap: () => apply(ProductFilter()),
                child: Text(s.t('مسح الفلاتر', 'Clear filters'), style: rf(12.5, weight: FontWeight.w500, color: RColors.brown)),
              ),
          ]),
        ),
      ]);
    }
    // sheet: one "filter" button that opens everything, next to sort
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(children: [
        count,
        const Spacer(),
        _pill(s.t('تصفية', 'Filter'), Icons.tune_rounded, () => pickFilters(context), on: filter.active, badge: filter.count),
        const SizedBox(width: 8),
        sortBtn,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    context.watch<BzApp>();
    final list = shown;
    if (items.isEmpty && busy) return const GridSkeleton();
    if (items.isEmpty && error != null) return ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, reset);
    if (items.isEmpty && !filter.active) return EmptyState(icon: Icons.inventory_2_outlined, title: s.t('لا توجد منتجات هنا حاليًا', 'No products here yet'));
    return RefreshIndicator(
      color: RColors.brown,
      onRefresh: reset,
      child: CustomScrollView(controller: scroll, physics: const AlwaysScrollableScrollPhysics(), slivers: [
        if (widget.header != null) SliverToBoxAdapter(child: widget.header!),
        SliverToBoxAdapter(child: _tools(context, s)),
        if (list.isEmpty && !busy)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.filter_alt_off_outlined,
              title: s.t('لا توجد منتجات تطابق الفلاتر', 'No products match the filters'),
              button: s.t('مسح الفلاتر', 'Clear filters'),
              onTap: () => apply(ProductFilter()),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate((_, i) => Reveal(index: i % 6, child: ProductCard(list[i])), childCount: list.length),
            gridDelegate: ProductLook.delegate(MediaQuery.of(context).size.width),
          ),
        ),
        SliverToBoxAdapter(child: busy ? const Loading() : const SizedBox(height: 24)),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? RColors.brown : Colors.white,
          border: Border.all(color: on ? RColors.brown : RD.stone200),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: rf(12.5, weight: FontWeight.w500, color: on ? Colors.white : RD.charcoal)),
      ),
    );
  }
}

/// Reads a product list out of the different answer shapes the API uses.
List<Product> productsFrom(dynamic r, List<List<String>> paths) {
  for (final p in paths) {
    final v = dig(r, p);
    final l = asList(v);
    if (l.isNotEmpty || v is List) return l.map(Product.new).toList();
  }
  return [];
}

class ProductsScreen extends StatelessWidget {
  final String? type; // new | sale
  final String? title;
  final ProductFilter? filter;
  const ProductsScreen({super.key, this.type, this.title, this.filter});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: title ?? s.t('كل المنتجات', 'All products')),
      body: PagedProducts(
        sectionFilter: true,
        serverSale: type != 'new',
        initial: filter,
        fetch: (page, per, sort, f) async {
          if (f.cat > 0 && !SiteLists.on) {
            final r = await ApiClient.instance.get('/category/${f.cat}', query: {'page': page, 'per_page': per, 'price_sort': sort, ...f.query()});
            return productsFrom(r, [
              ['data', 'all_products'],
              ['data', 'products'],
            ]);
          }
          final kind = f.sale && type != 'new' ? 'sale' : type;
          final r = await ApiClient.instance.get('/products',
              query: {'page': page, 'per_page': per, 'price_sort': sort, 'type': kind, if (f.cat > 0) 'category_id': f.cat, ...f.query()});
          SiteLists.seen(r);
          return productsFrom(r, [
            ['data', 'products'],
            ['data', 'data'],
            ['data'],
          ]);
        },
      ),
    );
  }
}
