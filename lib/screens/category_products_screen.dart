import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../booo/kit.dart';
import '../main.dart';
import '../state/app_state.dart';
import 'products_screen.dart';

class CategoryProductsScreen extends StatefulWidget {
  final Category? category;
  final int? categoryId;
  const CategoryProductsScreen({super.key, this.category, this.categoryId});
  @override
  State<CategoryProductsScreen> createState() => _CategoryProductsScreenState();
}

class _CategoryProductsScreenState extends State<CategoryProductsScreen> {
  String? title;

  int get id => widget.category?.id ?? widget.categoryId ?? 0;

  // the website's section page: its sub-sections as chips above the list (Booo)
  List<Map<String, dynamic>> subs = [];
  int sub = 0;
  bool asked = false;

  Future<void> loadSubs(bool ar) async {
    asked = true;
    try {
      final r = await ApiClient.instance.get('/category/$id', query: {'per_page': 1});
      final c = dig(r, ['data', 'category']);
      if (c is Map && mounted) {
        setState(() {
          subs = asList(c['sub_categories']);
          if (widget.category == null) title = '${(ar ? c['title_ar'] : c['title_en']) ?? c['title_ar'] ?? ''}';
        });
      }
    } catch (_) {}
  }

  Widget _booo(BuildContext context, AppState s, String name) {
    if (!asked) loadSubs(s.ar);
    Widget chip(int v, String t) {
      final on = sub == v;
      return GestureDetector(
        onTap: () => setState(() => sub = v),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: on ? BK.main : Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: on ? null : Border.all(color: BK.line),
            boxShadow: on ? const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))] : null,
          ),
          child: Text(t, style: BK.t(BK.sm, w: FontWeight.w800)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: PagedProducts(
        key: ValueKey('booo-cat-$id-$sub'),
        header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          BoooPageHead(name),
          if (subs.isNotEmpty)
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  chip(0, s.t('الكل', 'All')),
                  for (final x in subs) ...[const SizedBox(width: 8), chip(asInt(x['id']), '${(s.ar ? x['title_ar'] : x['title_en']) ?? x['title_ar'] ?? ''}')],
                ],
              ),
            ),
        ]),
        fetch: (page, per, sort, f) async {
          final r = await ApiClient.instance.get('/products', query: {
            'page': page,
            'per_page': per,
            'price_sort': sort,
            'category_id': id,
            if (sub > 0) 'sub_category_id': sub,
            ...f.query(),
          });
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

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final name = widget.category?.title(s.ar) ?? title ?? s.t('القسم', 'Section');
    if (BK.live(context)) return _booo(context, s, name);
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: name),
      body: PagedProducts(
        fetch: (page, per, sort, f) async {
          final r = await ApiClient.instance.get('/category/$id', query: {'page': page, 'per_page': per, 'price_sort': sort, ...f.query()});
          final c = dig(r, ['data', 'category']);
          if (title == null && c is Map && widget.category == null) {
            final t = '${(s.ar ? c['title_ar'] : c['title_en']) ?? c['title_ar'] ?? ''}';
            if (t.isNotEmpty && mounted) setState(() => title = t);
          }
          return productsFrom(r, [
            ['data', 'all_products'],
            ['data', 'products'],
          ]);
        },
      ),
    );
  }
}
