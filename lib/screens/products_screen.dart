import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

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

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (items.isEmpty && busy) return const Loading();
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
              PopupMenuButton<String>(
                initialValue: sort ?? '',
                onSelected: (v) {
                  sort = v.isEmpty ? null : v;
                  reset();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: '', child: Text(s.t('الأحدث', 'Newest'))),
                  PopupMenuItem(value: 'min_max', child: Text(s.t('السعر: من الأقل', 'Price: low to high'))),
                  PopupMenuItem(value: 'max_min', child: Text(s.t('السعر: من الأعلى', 'Price: high to low'))),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(border: Border.all(color: RColors.line), borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    const Icon(Icons.swap_vert_rounded, size: 18, color: RColors.ink),
                    const SizedBox(width: 4),
                    Text(s.t('ترتيب', 'Sort'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate((_, i) => ProductCard(items[i]), childCount: items.length),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.of(context).size.width >= 600 ? 3 : 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.52,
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
