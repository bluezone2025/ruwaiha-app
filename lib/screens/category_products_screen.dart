import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final name = widget.category?.title(s.ar) ?? title ?? s.t('القسم', 'Section');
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
