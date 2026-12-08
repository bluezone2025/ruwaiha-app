import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../app_config.dart';
import '../widgets/category_styles.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';

/// Name of the sections tab and page: from App Studio (nav collection_ar / _en, e.g. «الفئات» like the
/// website), else «المجموعة».
String collectionLabel(bool ar) {
  final g = BzApp.instance.group('nav');
  final a = '${g['collection_ar'] ?? ''}'.trim(), e = '${g['collection_en'] ?? ''}'.trim();
  final t = ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
  return t.isEmpty || t == 'null' ? (ar ? 'المجموعة' : 'Collection') : t;
}

class CategoriesScreen extends StatefulWidget {
  /// Opened from a link (not the tab): shows a back arrow.
  final bool back;
  const CategoriesScreen({super.key, this.back = false});
  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<Category> cats = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await ApiClient.instance.get('/categories');
      cats = asList(dig(r, ['data', 'categories']) ?? r['data']).map(Category.new).toList();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'x';
    }
    if (mounted) setState(() => loading = false);
  }

  /// The sections in the shape chosen in App Studio (two or three in a row, rows, or large banners).
  Widget _body() {
    switch (CategoryLook.page) {
      case 'grid3':
        return CategoryCards(cats, cols: 3, ratio: .78);
      case 'list':
        return CategoryList(cats);
      case 'large':
        return CategoryCards(cats, cols: 1, ratio: 2.3);
    }
    return CategoryCards(cats, cols: 2, ratio: .8);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    context.watch<BzApp>();
    return Scaffold(
      appBar: BrandHeader(showBack: widget.back, title: '${BzApp.instance.group('nav')['collection_ar'] ?? ''}'.trim().isNotEmpty ? collectionLabel(s.ar) : s.t('الأقسام', 'Sections')),
      body: loading
          ? const GridSkeleton()
          : error != null
              ? ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load)
              : RefreshIndicator(
                  color: RColors.brown,
                  onRefresh: load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [_body()],
                  ),
                ),
    );
  }
}
