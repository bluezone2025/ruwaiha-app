import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../app_config.dart';
import '../booo/kit.dart';
import 'category_products_screen.dart';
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

  /// The website's «الفئات» page: title, a line under it and white cards with a 4:3 picture and the name.
  Widget _booo(BuildContext context, AppState s) {
    final w = MediaQuery.of(context).size.width;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: loading
            ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
            : RefreshIndicator(
                color: BK.ink,
                onRefresh: load,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 24, 16, 24), physics: const AlwaysScrollableScrollPhysics(), children: [
                  Row(children: [
                    if (widget.back) ...[
                      BoooCircle(size: 36, onTap: () => Navigator.of(context).maybePop(), child: Text(s.ar ? '›' : '‹', style: BK.t(18, w: FontWeight.w900))),
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: Text(collectionLabel(s.ar) == (s.ar ? 'المجموعة' : 'Collection') ? s.t('الفئات', 'Categories') : collectionLabel(s.ar), style: BK.t(BK.x2, w: FontWeight.w900))),
                  ]),
                  const SizedBox(height: 4),
                  Text(s.t('اختر القسم المناسب لعمر واهتمام طفلك', "Pick the section that suits your child's age and interests"), style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600)),
                  const SizedBox(height: 24),
                  if (error != null) ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: cats.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 16, mainAxisSpacing: 16, mainAxisExtent: ((w - 48) / 2 - 24) * .75 + 70),
                    itemBuilder: (_, i) {
                      final c = cats[i];
                      return GestureDetector(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(category: c))),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BK.box(),
                          child: Column(children: [
                            AspectRatio(aspectRatio: 4 / 3, child: ClipRRect(borderRadius: BorderRadius.circular(16), child: NetImage(c.image))),
                            const SizedBox(height: 12),
                            Text(c.title(s.ar), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: BK.t(BK.base, w: FontWeight.w800)),
                          ]),
                        ),
                      );
                    },
                  ),
                ]),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    context.watch<BzApp>();
    if (BK.live(context)) return _booo(context, s);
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
