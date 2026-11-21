import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'category_products_screen.dart';
import 'product_screen.dart';
import 'products_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Slide> slides = [];
  List<Category> cats = [];
  List<Product> fresh = [];
  List<Product> sale = [];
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
      final r = await ApiClient.instance.get('/home');
      final d = r['data'] ?? {};
      slides = asList(d['sliders']).map(Slide.new).where((x) => x.image.isNotEmpty || x.poster.isNotEmpty).toList();
      cats = asList(d['categories']).map(Category.new).toList();
      fresh = asList(d['new_products']).map(Product.new).toList();
      sale = asList(d['sale_products']).map(Product.new).toList();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      if (mounted) error = context.read<AppState>().t('تعذر تحميل الصفحة', 'Could not load the page');
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: const BrandHeader(),
      body: loading
          ? const Loading()
          : error != null
              ? ErrorRetry(error!, load)
              : RefreshIndicator(
                  color: RColors.brown,
                  onRefresh: load,
                  child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                    if (slides.isNotEmpty) HeroSlider(slides),
                    if (s.announcements.isNotEmpty) AnnouncementBar(s.announcements),
                    if (cats.isNotEmpty) ...[
                      SectionTitle(s.t('تسوّق حسب القسم', 'Shop by section'), subtitle: s.t('اكتشف مجموعتنا المختارة من العطور الفاخرة', 'Discover our selection of fine perfumes')),
                      SizedBox(
                        height: 132,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: cats.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 14),
                          itemBuilder: (_, i) => _CategoryCircle(cats[i]),
                        ),
                      ),
                    ],
                    if (fresh.isNotEmpty) ...[
                      SectionTitle(s.t('اختيارات رويحه', 'Ruwaiha picks'), subtitle: s.t('وصل حديثًا إلى المتجر', 'New in store')),
                      ProductGrid(fresh.take(8).toList()),
                    ],
                    if (sale.isNotEmpty) ...[
                      SectionTitle(s.t('العروض', 'Offers')),
                      ProductGrid(sale.take(8).toList()),
                    ],
                    const SizedBox(height: 18),
                    Center(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProductsScreen())),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: RColors.ink,
                          side: const BorderSide(color: RColors.ink),
                          minimumSize: const Size(180, 46),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text(s.t('عرض كل المنتجات', 'View all products'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ]),
                ),
    );
  }
}

class _CategoryCircle extends StatelessWidget {
  final Category c;
  const _CategoryCircle(this.c);
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return InkWell(
      borderRadius: BorderRadius.circular(60),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(category: c))),
      child: SizedBox(
        width: 92,
        child: Column(children: [
          Container(
            width: 88,
            height: 88,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: RColors.line, width: 1.5), color: RColors.sandSoft),
            child: ClipOval(child: NetImage(c.image)),
          ),
          const SizedBox(height: 8),
          Text(c.title(ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: RColors.ink)),
        ]),
      ),
    );
  }
}

/// The banners the store sets in its dashboard, with the same "discover now" button as the website.
class HeroSlider extends StatefulWidget {
  final List<Slide> slides;
  const HeroSlider(this.slides, {super.key});
  @override
  State<HeroSlider> createState() => _HeroSliderState();
}

class _HeroSliderState extends State<HeroSlider> {
  final ctrl = PageController();
  int i = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    if (widget.slides.length > 1) {
      timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!ctrl.hasClients) return;
        final next = (i + 1) % widget.slides.length;
        ctrl.animateToPage(next, duration: const Duration(milliseconds: 500), curve: Curves.easeOut);
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    ctrl.dispose();
    super.dispose();
  }

  void open(Slide sl) {
    if (sl.productId > 0) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: sl.productId)));
    } else if (sl.categoryId > 0) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(categoryId: sl.categoryId)));
    } else {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProductsScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final h = MediaQuery.of(context).size.width * 1.05;
    return SizedBox(
      height: h.clamp(320.0, 560.0).toDouble(),
      child: Stack(children: [
        PageView.builder(
          controller: ctrl,
          itemCount: widget.slides.length,
          onPageChanged: (v) => setState(() => i = v),
          itemBuilder: (_, k) {
            final sl = widget.slides[k];
            return GestureDetector(
              onTap: () => open(sl),
              child: Stack(fit: StackFit.expand, children: [
                NetImage(sl.isVideo && sl.poster.isNotEmpty ? sl.poster : sl.image),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x99000000)], stops: [.45, 1]),
                  ),
                ),
                PositionedDirectional(
                  start: 18,
                  end: 18,
                  bottom: 34,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (sl.title(s.ar).isNotEmpty)
                      Text(sl.title(s.ar), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.3)),
                    if (sl.details(s.ar).isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(sl.details(s.ar), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.6)),
                    ],
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: () => open(sl),
                      style: darkButton(),
                      icon: Icon(s.ar ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded, size: 18),
                      label: Text(s.t('اكتشف الآن', 'Discover now')),
                    ),
                  ]),
                ),
              ]),
            );
          },
        ),
        if (widget.slides.length > 1)
          Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.slides.length, (k) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: k == i ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(color: k == i ? Colors.white : Colors.white54, borderRadius: BorderRadius.circular(8)),
                );
              }),
            ),
          ),
      ]),
    );
  }
}

/// The brown moving bar under the banners; its text comes from the dashboard.
class AnnouncementBar extends StatefulWidget {
  final List<String> items;
  const AnnouncementBar(this.items, {super.key});
  @override
  State<AnnouncementBar> createState() => _AnnouncementBarState();
}

class _AnnouncementBarState extends State<AnnouncementBar> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl;

  @override
  void initState() {
    super.initState();
    ctrl = AnimationController(vsync: this, duration: Duration(seconds: 8 + widget.items.join().length ~/ 6))..repeat();
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final t in widget.items) ...[
          Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: Text('•', style: TextStyle(color: Color(0xCCFFFFFF)))),
        ],
      ],
    );
    return Container(
      height: 42,
      color: RColors.brown,
      child: ClipRect(
        child: LayoutBuilder(builder: (context, box) {
          return AnimatedBuilder(
            animation: ctrl,
            builder: (_, child) {
              return OverflowBox(
                maxWidth: double.infinity,
                alignment: AlignmentDirectional.centerStart,
                child: FractionalTranslation(
                  translation: Offset((Directionality.of(context) == TextDirection.rtl ? 1 : -1) * ctrl.value * .5, 0),
                  child: child,
                ),
              );
            },
            child: Row(mainAxisSize: MainAxisSize.min, children: [text, text, text, text]),
          );
        }),
      ),
    );
  }
}
