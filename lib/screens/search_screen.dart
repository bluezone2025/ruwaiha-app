import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../booo/kit.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'products_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  Timer? debounce;
  List<Product> results = [];
  bool busy = false;
  String last = '';

  @override
  void dispose() {
    debounce?.cancel();
    ctrl.dispose();
    super.dispose();
  }

  void onChanged(String v) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 450), () => run(v.trim()));
  }

  Future<void> run(String q) async {
    if (q == last) return;
    last = q;
    if (q.length < 2) {
      setState(() => results = []);
      return;
    }
    setState(() => busy = true);
    try {
      final r = await ApiClient.instance.get('/products/search', query: {'search': q, 'per_page': 50});
      if (q == last) {
        results = productsFrom(r, [
          ['data'],
          ['data', 'products'],
        ]);
      }
    } catch (_) {
      results = [];
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (BK.live(context)) {
      // the Booo website's search is its collection page with the words typed
      return Scaffold(
        backgroundColor: Colors.white,
        body: PagedProducts(
          focus: true,
          header: BoooPageHead(s.t('البحث', 'Search')),
          fetch: (page, per, sort, f) async {
            final r = await ApiClient.instance.get('/products', query: {'page': page, 'per_page': per, 'price_sort': sort, ...f.query()});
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
    return Scaffold(
      appBar: BrandHeader(title: s.t('بحث', 'Search'), showBack: Navigator.of(context).canPop()),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: TextField(
            controller: ctrl,
            onChanged: onChanged,
            onSubmitted: (v) => run(v.trim()),
            textInputAction: TextInputAction.search,
            decoration: field(s.t('ابحث عن عطر أو منتج', 'Search for a perfume or product'), icon: Icons.search_rounded),
          ),
        ),
        Expanded(
          child: busy
              ? const Loading()
              : results.isEmpty
                  ? EmptyState(
                      icon: Icons.search_rounded,
                      title: last.length < 2 ? s.t('اكتب اسم العطر الذي تبحث عنه', 'Type the name of what you are looking for') : s.t('لا توجد نتائج مطابقة', 'No matching results'))
                  : SingleChildScrollView(padding: const EdgeInsets.only(bottom: 24), child: ProductGrid(results)),
        ),
      ]),
    );
  }
}
