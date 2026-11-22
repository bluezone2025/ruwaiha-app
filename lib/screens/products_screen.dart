import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../fonts.dart';
import '../widgets/common.dart';
import 'home_screen.dart';
import '../widgets/effects.dart';

typedef PageFetcher = Future<List<Product>> Function(int page, int perPage, String? sort);

/// Endless product grid with a price sort (used by "all products" and the sections).
class PagedProducts extends StatefulWidget {
  final PageFetcher fetch;
  final Widget? header;
  const PagedProducts({super.key, required this.fetch, this.header});
  @override
  State<PagedProducts> createState() => _PagedProductsState();
}

class _PagedProductsState extends State<PagedProducts> {
  static const per = 20;
  final items = <Product>[];
  int page = 0;
  bool more = true, busy = false;
  String? sort, error;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 600) next();
    });
    next();
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> reset() async {
    setState(() {
      items.clear();
      page = 0;
      more = true;
      error = null;
    });
    await next();
  }

  Future<void> next() async {
    if (busy || !more) return;
    setState(() => busy = true);
    try {
      final got = await widget.fetch(page + 1, per, sort);
      page++;
      final known = items.map((e) => e.id).toSet();
      items.addAll(got.where((p) => !known.contains(p.id)));
      more = got.length >= per;
    } on ApiException catch (e) {
      error = e.message;
      more = false;
    } catch (_) {
      error = 'x';
      more = false;
    }
    if (mounted) setState(() => busy = false);
  }

  String sortLabel(AppState s) {
    switch (sort) {
      case 'min_max':
        return s.t('السعر: من الأقل', 'Price: low to high');
      case 'max_min':
        return s.t('السعر: من الأعلى', 'Price: high to low');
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

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (items.isEmpty && busy) return const GridSkeleton();
    if (items.isEmpty && error != null) return ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, reset);
    if (items.isEmpty) return EmptyState(icon: Icons.inventory_2_outlined, title: s.t('لا توجد منتجات هنا حاليًا', 'No products here yet'));
    return RefreshIndicator(
      color: RColors.brown,
      onRefresh: reset,
      child: CustomScrollView(controller: scroll, slivers: [
        if (widget.header != null) SliverToBoxAdapter(child: widget.header!),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(children: [
              Text(s.t('${items.length} منتج', '${items.length} products'), style: const TextStyle(color: RColors.muted, fontSize: 13)),
              const Spacer(),
              InkWell(
                onTap: () => pickSort(context),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(border: Border.all(color: RD.stone200), borderRadius: BorderRadius.circular(20), color: Colors.white),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.tune_rounded, size: 17, color: RD.charcoal),
                    const SizedBox(width: 6),
                    Text(sortLabel(s), style: rf(12.5, weight: FontWeight.w500)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate((_, i) => Reveal(index: i % 6, child: ProductCard(items[i])), childCount: items.length),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.of(context).size.width >= 600 ? 3 : 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.6,
            ),
          ),
        ),
        SliverToBoxAdapter(child: busy ? const Loading() : const SizedBox(height: 24)),
      ]),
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
  const ProductsScreen({super.key, this.type, this.title});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: title ?? s.t('كل المنتجات', 'All products')),
      body: PagedProducts(
        fetch: (page, per, sort) async {
          final r = await ApiClient.instance.get('/products', query: {'page': page, 'per_page': per, 'price_sort': sort, 'type': type});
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
