import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../app_config.dart';
import '../booo/gift_cards.dart';
import '../booo/kit.dart';
import 'category_products_screen.dart';
import 'search_screen.dart';
import '../widgets/product_styles.dart';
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
      cats = Category.shown(asList(dig(r, ['data', 'categories']) ?? r['data']));
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'x';
    }
    if (mounted) setState(() => loading = false);
  }

  /// The sections in the shape chosen in App Studio (two or three in a row, rows, or large banners).
  Widget _body() {
    final Widget list;
    switch (CategoryLook.page) {
      case 'grid3':
        list = CategoryCards(cats, cols: 3, ratio: .78);
      case 'list':
        list = CategoryList(cats);
      case 'large':
        list = CategoryCards(cats, cols: 1, ratio: 2.3);
      default:
        list = CategoryCards(cats, cols: 2, ratio: .8);
    }
    // BOOO «بطاقات الهدايا»: after the sections, as the website's categories page (every App Studio shape)
    if (!BK.on(context) || !context.read<CartState>().giftCards) return list;
    final s = context.read<AppState>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      list,
      const SizedBox(height: 14),
      Pressable(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BoooGiftCardsScreen())),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BK.box(),
          child: Row(children: [
            Container(
              width: 96,
              height: 72,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFFF3FAEA), borderRadius: BorderRadius.circular(BK.r(16))),
              child: NetImage('${AppConfig.siteUrl}/templates/booo/img/booo-gift-card.png', fit: BoxFit.contain),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('🎁 ${s.t('بطاقات الهدايا', 'Gift cards')}', style: BK.t(BK.base, w: FontWeight.w900)),
                const SizedBox(height: 2),
                Text(s.t('خلّهم يختارون اللعبة اللي يحبونها', 'Let them pick the toy they love'), style: BK.t(BK.xs, color: BK.mute)),
              ]),
            ),
            Icon(s.ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: BK.ink),
          ]),
        ),
      ),
    ]);
  }

  /// The website's «الفئات» page: title, a line under it and white cards with a 4:3 picture and the name.
  /// The rail's pick: 0 = every section, then one section.
  int rail = 0;

  /// The app design: the big title, the search, the sections on a rail at the side, and on the
  /// other side every section (first entry) or the picked one with its toys.
  Widget _booo(BuildContext context, AppState s) {
    final title = collectionLabel(s.ar) == (s.ar ? 'المجموعة' : 'Collection') ? s.t('الفئات', 'Categories') : collectionLabel(s.ar);
    final pick = rail.clamp(0, cats.length);
    final cur = pick == 0 ? null : cats[pick - 1];
    void open(Category c) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(category: c)));

    Widget railItem(int i, String name) {
      final on = i == pick;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => rail = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 58),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? BK.bg : Colors.transparent,
              border: BorderDirectional(start: BorderSide(color: on ? BK.ink : Colors.transparent, width: 3)),
            ),
            child: Text(name, textAlign: TextAlign.center, maxLines: 3, style: BK.t(12.5, w: on ? FontWeight.w900 : FontWeight.w600, height: 1.35)),
          ),
        ),
      );
    }

    final giftCards = context.select<CartState, bool>((c) => c.giftCards);
    Widget allSections() => GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cats.length + (giftCards ? 1 : 0),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 12, childAspectRatio: .78),
          itemBuilder: (_, i) {
            if (i == cats.length) {
              // «بطاقات الهدايا», last among the categories (the website's categories page)
              return Pressable(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BoooGiftCardsScreen())),
                child: Column(children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFFF3FAEA), borderRadius: BorderRadius.circular(BK.r(18))),
                      child: NetImage('${AppConfig.siteUrl}/templates/booo/img/booo-gift-card.png', fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text('🎁 ${s.t('بطاقات الهدايا', 'Gift cards')}', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: BK.t(12.5, w: FontWeight.w700, height: 1.3)),
                ]),
              );
            }
            final c = cats[i];
            return Pressable(
              onTap: () => open(c),
              child: Column(children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: BK.yellow, borderRadius: BorderRadius.circular(BK.r(18))),
                    child: NetImage(c.image),
                  ),
                ),
                const SizedBox(height: 7),
                Text(c.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: BK.t(12.5, w: FontWeight.w700, height: 1.3)),
              ]),
            );
          },
        );

    Widget oneSection(Category c) {
      final toys = c.previewProducts;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Pressable(
          onTap: () => open(c),
          child: Container(
            height: 132,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: BK.ink, borderRadius: BorderRadius.circular(BK.r(20))),
            child: Stack(fit: StackFit.expand, children: [
              NetImage(c.image),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x001F1F1F), Color(0xCC1F1F1F)]))),
              PositionedDirectional(
                start: 14,
                end: 14,
                bottom: 12,
                child: Row(children: [
                  Expanded(child: Text(c.title(s.ar), maxLines: 2, style: BK.t(BK.md, w: FontWeight.w900, color: Colors.white))),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(99)),
                    child: Text(s.t('عرض الكل', 'View all'), style: BK.t(BK.xs, w: FontWeight.w800)),
                  ),
                ]),
              ),
            ]),
          ),
        ),
        if (toys.isNotEmpty) ...[
          const SizedBox(height: 16),
          LayoutBuilder(builder: (_, box) {
            final w = (box.maxWidth - 10) / 2;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final p in toys.take(6)) SizedBox(width: w, height: ProductLook.extent(w, ProductLook.side), child: ProductCard(p, look: ProductLook.side)),
            ]);
          }),
        ],
      ]);
    }

    return Scaffold(
      backgroundColor: BK.bg,
      body: SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                if (widget.back) ...[
                  BoooCircle(size: 36, onTap: () => Navigator.of(context).maybePop(), child: Text(s.ar ? '›' : '‹', style: BK.t(18, w: FontWeight.w900))),
                  const SizedBox(width: 10),
                ],
                Expanded(child: Text(title, style: BK.t(28, w: FontWeight.w900))),
              ]),
              const SizedBox(height: 12),
              Pressable(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(14)), border: Border.all(color: BK.line)),
                  child: Row(children: [
                    const Icon(Icons.search_rounded, size: 20, color: BK.ink),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s.t('ابحث عن ألعاب، ماركات، أعمار...', 'Search toys, brands, ages...'), maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(BK.sm, w: FontWeight.w500, color: BK.mute))),
                  ]),
                ),
              ),
            ]),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
                : error != null
                    ? ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load)
                    : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Container(
                          width: 104,
                          decoration: BoxDecoration(color: const Color(0xFFF5F5F5), borderRadius: BorderRadiusDirectional.only(topEnd: Radius.circular(BK.r(22)))),
                          child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
                            railItem(0, s.t('كل الفئات', 'All categories')),
                            for (int i = 0; i < cats.length; i++) railItem(i + 1, cats[i].title(s.ar)),
                          ]),
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            color: BK.ink,
                            onRefresh: load,
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                              children: [AnimatedSwitcher(duration: const Duration(milliseconds: 200), child: KeyedSubtree(key: ValueKey(pick), child: cur == null ? allSections() : oneSection(cur)))],
                            ),
                          ),
                        ),
                      ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    context.watch<BzApp>();
    context.select<CartState, bool>((c) => c.giftCards);
    // Booo: App Studio's «قائمة» is the app's side rail of sections; the other shapes as App Studio shows them
    if (BK.live(context) && (!BzApp.instance.active || BzApp.instance.opt('categories', 'page', 'grid2') == 'list')) return _booo(context, s);
    return Scaffold(
      appBar: BrandHeader(showBack: widget.back, title: '${BzApp.instance.group('nav')['collection_ar'] ?? ''}'.trim().isNotEmpty ? collectionLabel(s.ar) : s.t('الأقسام', 'Sections')),
      body: loading
          ? const GridSkeleton()
          : error != null
              ? ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load)
              : RefreshIndicator(
                  color: RColors.brownInk,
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
