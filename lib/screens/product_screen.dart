import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../fonts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/product_styles.dart';
import 'cart_screen.dart';

/// The product page texts from App Studio («product»: a line under the price such as same-day
/// delivery, the description title, the suggestions title), copied from the website by the import.
String _pt(String k, bool ar) {
  final g = BzApp.instance.group('product');
  final a = '${g['${k}_ar'] ?? ''}'.trim(), e = '${g['${k}_en'] ?? ''}'.trim();
  final t = ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
  return t == 'null' ? '' : t;
}

String _raw(Product p, String k) {
  final v = '${p.raw[k] ?? ''}'.trim();
  return v == 'null' ? '' : v;
}

/// Most pieces of one product in one order (Booo «booo_max_per_order»), 0 = no limit.
int _maxPer(Product p) => asInt(p.raw['booo_max_per_order']);

class ProductScreen extends StatefulWidget {
  final int productId;
  final Product? preview;
  const ProductScreen({super.key, required this.productId, this.preview});
  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  Product? p;
  List<Product> related = [];
  bool loading = true;
  String? error;
  int qty = 1;
  int? colorId;
  int img = 0;
  bool adding = false;
  final galleryKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    p = widget.preview;
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await ApiClient.instance.get('/product/${widget.productId}');
      final m = dig(r, ['data', 'product']);
      if (m is Map) p = Product(Map<String, dynamic>.from(m));
      related = asList(dig(r, ['data', 'relatedProducts'])).map(Product.new).where((x) => x.id != widget.productId).toList();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'x';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> add({bool thenCart = false}) async {
    final s = context.read<AppState>();
    final prod = p!;
    if (prod.hasColor && colorId == null) {
      toast(context, s.t('اختر اللون أولًا', 'Choose a colour first'), error: true);
      return;
    }
    setState(() => adding = true);
    try {
      final from = CartFx.rectOf(galleryKey.currentContext);
      await context.read<CartState>().add(prod.id, quantity: qty, colorId: colorId);
      if (!mounted) return;
      if (thenCart) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
      } else {
        CartFx.celebrate(context, prod.image, from: from == null ? null : Rect.fromCenter(center: from.center, width: 120, height: 120));
        await Future.delayed(const Duration(milliseconds: 650));
        if (mounted) showAddedSheet(context, prod, BzApp.instance.feature('suggestions') ? related : const []);
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذر الإضافة، حاول مرة أخرى', 'Could not add, try again'), error: true);
    }
    if (mounted) setState(() => adding = false);
  }

  /// The website's detail table: SKU, age group, section.
  List<MapEntry<String, String>> _specs(Product prod, AppState s) {
    if (_pt('about', s.ar).isEmpty && _pt('note', s.ar).isEmpty) return const [];   // only for designs copied from such a site
    final age = _raw(prod, s.ar ? 'booo_age_label_ar' : 'booo_age_label_en');
    return [
      if (_raw(prod, 'sku').isNotEmpty) MapEntry(s.t('رمز المنتج', 'SKU'), _raw(prod, 'sku')),
      if (age.isNotEmpty) MapEntry(s.t('الفئة العمرية', 'Age group'), age),
      if (prod.categoryTitle(s.ar).isNotEmpty) MapEntry(s.t('الفئة', 'Category'), prod.categoryTitle(s.ar)),
    ];
  }

  /// The store's WhatsApp number (footer settings in App Studio) when the design shows it on product pages.
  String _whatsapp() {
    if (BzApp.instance.group('product')['whatsapp'] != true) return '';
    return '${BzApp.instance.group('footer')['whatsapp'] ?? ''}'.replaceAll(RegExp(r'[^0-9]'), '');
  }

  void openViewer(List<String> gallery, int index) {
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => ImageViewer(images: gallery, initial: index, productId: widget.productId),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final wish = context.watch<WishlistState>();
    final prod = p;
    if (prod == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(backgroundColor: Colors.white),
        body: loading ? const GridSkeleton(count: 2) : ErrorRetry(error == null || error == 'x' ? s.t('تعذر تحميل المنتج', 'Could not load the product') : error!, load),
      );
    }
    final gallery = prod.gallery.isEmpty ? [''] : prod.gallery;
    final fav = s.signedIn && wish.has(prod.id);
    final notes = prod.notes(s.ar);
    final colors = prod.colors;
    final w = MediaQuery.of(context).size.width;
    final imageH = (w * 1.12).clamp(320.0, 620.0).toDouble();

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          stretch: true,
          expandedHeight: imageH,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          automaticallyImplyLeading: false,
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: _Circle(icon: Icons.arrow_back_ios_new_rounded, onTap: () => Navigator.of(context).maybePop(), size: 17),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: _Circle(
                icon: fav ? Icons.favorite : Icons.favorite_border,
                color: fav ? RColors.brown : RColors.ink,
                onTap: () => toggleWish(context, prod.id),
              ),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            stretchModes: const [StretchMode.zoomBackground],
            background: Stack(key: galleryKey, fit: StackFit.expand, children: [
              PageView.builder(
                itemCount: gallery.length,
                onPageChanged: (v) => setState(() => img = v),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: gallery[i].isEmpty ? null : () => openViewer(gallery, i),
                  child: Hero(tag: i == 0 ? 'p-${prod.id}' : 'pv-${prod.id}-$i', child: NetImage(gallery[i])),
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 90,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0x33000000), Color(0x00000000)])),
                  ),
                ),
              ),
              if (gallery.length > 1)
                Positioned(
                  bottom: 40,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(gallery.length, (k) {
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: k == img ? 20 : 7,
                          height: 7,
                          decoration: BoxDecoration(color: k == img ? Colors.white : const Color(0x88FFFFFF), borderRadius: BorderRadius.circular(8)),
                        );
                      }),
                    ),
                  ),
                ),
              if (gallery.first.isNotEmpty)
                PositionedDirectional(
                  bottom: 34,
                  end: 16,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
                      child: const Icon(Icons.zoom_out_map_rounded, size: 16, color: Colors.white),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Transform.translate(
            offset: const Offset(0, -24),
            child: Container(
              decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Reveal(
                offset: 18,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (_raw(prod, s.ar ? 'booo_age_label_ar' : 'booo_age_label_en').isNotEmpty || _raw(prod, 'booo_age_label_ar').isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: const TokColor('accent', 0xFFC8A367).withValues(alpha: .35), borderRadius: BorderRadius.circular(20)),
                        child: Text(_raw(prod, s.ar ? 'booo_age_label_ar' : 'booo_age_label_en').isNotEmpty ? _raw(prod, s.ar ? 'booo_age_label_ar' : 'booo_age_label_en') : _raw(prod, 'booo_age_label_ar'),
                            textDirection: TextDirection.ltr, style: const TextStyle(color: RColors.ink, fontWeight: FontWeight.w700, fontSize: 11.5)),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (prod.categoryTitle(s.ar).isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: const Color(0x0F6B1024), borderRadius: BorderRadius.circular(20)),
                        child: Text(prod.categoryTitle(s.ar), style: const TextStyle(color: RColors.brown, fontWeight: FontWeight.w500, fontSize: 11.5)),
                      ),
                    const Spacer(),
                    _StockPill(prod),
                  ]),
                  const SizedBox(height: 12),
                  Text(prod.title(s.ar), style: TX.display.copyWith(color: RColors.ink)),
                  const SizedBox(height: 10),
                  PriceText(prod, size: 21),
                  if (_raw(prod, 'sku').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('${s.t('رمز المنتج', 'SKU')}: ${_raw(prod, 'sku')}', style: const TextStyle(color: RColors.muted, fontSize: 12)),
                  ],
                  if (prod.inStock && prod.quantity > 0 && prod.quantity <= 3) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      const Icon(Icons.local_fire_department_rounded, size: 18, color: RColors.sale),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(s.t('متبقٍ ${prod.quantity} ${prod.quantity == 1 ? 'قطعة' : 'قطع'} فقط، اطلبه الآن قبل نفاده', 'Only ${prod.quantity} left, order it now'),
                            style: const TextStyle(color: RColors.sale, fontWeight: FontWeight.w600, fontSize: 12.5)),
                      ),
                    ]),
                  ],
                  if (_pt('note', s.ar).isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(color: RColors.sandSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: RColors.line)),
                      child: Row(children: [
                        const Icon(Icons.local_shipping_outlined, size: 20, color: RColors.brown),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_pt('note', s.ar), style: const TextStyle(color: RColors.ink, fontWeight: FontWeight.w600, fontSize: 12.5))),
                      ]),
                    ),
                  ],
                  if (colors.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    _Label(s.t('اللون', 'Colour')),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: colors.map((c) {
                        final on = colorId == c['id'];
                        final out = asInt(c['quantity']) <= 0;
                        final name = '${s.ar ? c['name_ar'] : c['name_en']}';
                        return Pressable(
                          onTap: out ? null : () => setState(() => colorId = c['id'] as int),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: on ? const Color(0x0F6B1024) : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: on ? RColors.brown : RColors.line, width: on ? 1.4 : 1),
                            ),
                            child: Text(name.isEmpty ? '#${c['id']}' : name,
                                style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w500 : FontWeight.w400, color: out ? RColors.muted : (on ? RColors.brown : RColors.ink))),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  if (prod.details(s.ar).isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _Label(_pt('about', s.ar).isNotEmpty ? _pt('about', s.ar) : s.t('الوصف', 'Description')),
                    const SizedBox(height: 8),
                    Text(prod.details(s.ar), style: TX.body.copyWith(color: RColors.text)),
                  ],
                  if (_specs(prod, s).isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: RColors.line)),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Column(children: [
                        for (final (i, r) in _specs(prod, s).indexed)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(border: i == _specs(prod, s).length - 1 ? null : const Border(bottom: BorderSide(color: RColors.line))),
                            child: Row(children: [
                              Expanded(child: Text(r.key, style: const TextStyle(color: RColors.muted, fontSize: 13))),
                              Text(r.value, style: const TextStyle(fontWeight: FontWeight.w700, color: RColors.ink, fontSize: 13)),
                            ]),
                          ),
                      ]),
                    ),
                  ],
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _Label(s.t('تفاصيل العطر', 'Fragrance details')),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(color: RColors.sandSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: RColors.line)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: Column(children: [
                        for (int k = 0; k < notes.length; k++)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(border: k == notes.length - 1 ? null : const Border(bottom: BorderSide(color: RColors.line))),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              SizedBox(width: 92, child: Text(notes[k].key, style: const TextStyle(color: RColors.muted, fontSize: 13))),
                              Expanded(child: Text(notes[k].value, style: const TextStyle(fontWeight: FontWeight.w500, color: RColors.ink, fontSize: 13.5))),
                            ]),
                          ),
                      ]),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
        if (related.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(_pt('related', s.ar).isNotEmpty ? _pt('related', s.ar) : s.t('قد يعجبك أيضاً', 'You may also like'), style: TX.section.copyWith(color: RColors.ink)),
            ),
          ),
          SliverToBoxAdapter(child: ProductStrip(related.take(10).toList())),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 120)),
      ]),
      bottomNavigationBar: !prod.inStock && _pt('note', s.ar).isNotEmpty
          ? SafeArea(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: RColors.sandSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: RColors.line)),
                child: Text(prod.comingSoon ? s.t('هذا المنتج قريباً', 'Coming soon') : s.t('نفدت الكمية', 'Sold out'),
                    style: const TextStyle(color: RColors.ink, fontWeight: FontWeight.w700, fontSize: 14)),
              ),
            )
          : prod.inStock
          ? Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Color(0x143B0813), blurRadius: 24, offset: Offset(0, -6))],
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(children: [
                    QtyStepper(
                      value: qty,
                      onMinus: qty > 1 ? () => setState(() => qty--) : null,
                      onPlus: qty < prod.quantity && (_maxPer(prod) <= 0 || qty < _maxPer(prod)) ? () => setState(() => qty++) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: adding ? null : () => add(),
                        style: brownButton(),
                        icon: adding
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.shopping_bag_outlined, size: 20),
                        label: Text(_pt('about', s.ar).isNotEmpty || _pt('note', s.ar).isNotEmpty
                            ? '${s.t('أضف للسلة', 'Add to bag')} • ${money(prod.finalPrice * qty, s.ar)}'
                            : s.t('أضف للسلة', 'Add to bag')),
                      ),
                    ),
                    if (_whatsapp().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Tooltip(
                        message: s.t('اسأل عن المنتج على واتساب', 'Ask on WhatsApp'),
                        child: Material(
                          color: const Color(0xFF25D366),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => launchUrl(
                                Uri.parse('https://wa.me/${_whatsapp()}?text=${Uri.encodeComponent('${prod.title(s.ar)}\n${AppConfig.siteUrl}/${prod.id}/product')}'),
                                mode: LaunchMode.externalApplication),
                            child: const SizedBox(width: 54, height: 54, child: Icon(Icons.chat_rounded, size: 22, color: Colors.white)),
                          ),
                        ),
                      ),
                    ],
                    if (_whatsapp().isEmpty) const SizedBox(width: 8),
                    if (_whatsapp().isEmpty) Tooltip(
                      message: s.t('اشترِ الآن', 'Buy now'),
                      child: Material(
                        color: RColors.dark,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: adding ? null : () => add(thenCart: true),
                          child: const SizedBox(width: 54, height: 54, child: Icon(Icons.flash_on_rounded, size: 22, color: Colors.white)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            )
          : null,
    );
  }
}

class _Circle extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;
  const _Circle({required this.icon, required this.onTap, this.color = RColors.ink, this.size = 20});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xEBFFFFFF),
      shape: const CircleBorder(),
      elevation: 1,
      shadowColor: const Color(0x33000000),
      child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: 40, height: 40, child: Icon(icon, size: size, color: color))),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Text(text, style: TX.title.copyWith(color: RColors.ink));
}

class _StockPill extends StatelessWidget {
  final Product p;
  const _StockPill(this.p);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final ok = p.inStock;
    final c = ok ? const Color(0xFF15803D) : RColors.sale;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(ok ? s.t('متوفر', 'In stock') : (p.comingSoon ? s.t('قريبًا', 'Coming soon') : s.t('نفدت الكمية', 'Sold out')),
          style: TextStyle(color: c, fontWeight: FontWeight.w500, fontSize: 12.5)),
    ]);
  }
}

/// Horizontal row of product cards (suggestions).
class ProductStrip extends StatelessWidget {
  final List<Product> items;
  final double width;
  const ProductStrip(this.items, {super.key, this.width = 158});
  @override
  Widget build(BuildContext context) {
    final look = ProductLook.card == 'horizontal' ? 'classic' : ProductLook.card;
    return SizedBox(
      height: ProductLook.extent(width, look),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => SizedBox(width: width, child: Reveal(index: i, child: ProductCard(items[i], look: look))),
      ),
    );
  }
}

/// After adding from the product page: confirmation, the two next steps and suggestions.
Future<void> showAddedSheet(BuildContext context, Product p, List<Product> suggestions) {
  final s = context.read<AppState>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 64, height: 64, child: NetImage(p.image))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                    builder: (_, v, c) => Transform.scale(scale: v, child: c),
                    child: const Icon(Icons.check_circle_rounded, color: Color(0xFF15803D), size: 20),
                  ),
                  const SizedBox(width: 6),
                  Text(s.t('تمت الإضافة إلى سلتك', 'Added to your bag'), style: TX.title.copyWith(color: RColors.ink)),
                ]),
                const SizedBox(height: 4),
                Text(p.title(s.ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: RColors.muted, fontSize: 13)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: lineButton(),
                child: Text(s.t('متابعة التسوق', 'Keep shopping')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
                },
                style: brownButton(),
                child: Text(s.t('عرض السلة', 'View bag')),
              ),
            ),
          ]),
        ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              const Icon(Icons.auto_awesome_rounded, size: 18, color: RColors.brown),
              const SizedBox(width: 6),
              Text(s.t('اقتراحات تكمّل اختيارك', 'Picked to go with it'), style: TX.title.copyWith(color: RColors.ink)),
            ]),
          ),
          const SizedBox(height: 12),
          ProductStrip(suggestions.take(8).toList(), width: 140),
        ],
      ]),
    ),
  );
}

/// Full-screen photos: swipe between them, pinch to zoom, drag down to close.
class ImageViewer extends StatefulWidget {
  final List<String> images;
  final int initial;
  final int productId;
  const ImageViewer({super.key, required this.images, required this.initial, required this.productId});
  @override
  State<ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<ImageViewer> {
  late final PageController ctrl = PageController(initialPage: widget.initial);
  late int i = widget.initial;
  double drag = 0;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = (1 - (drag.abs() / 300)).clamp(.3, 1.0).toDouble();
    return Scaffold(
      backgroundColor: Color.fromRGBO(0, 0, 0, fade),
      body: Stack(children: [
        GestureDetector(
          onVerticalDragUpdate: (d) => setState(() => drag += d.delta.dy),
          onVerticalDragEnd: (d) {
            if (drag.abs() > 120 || d.velocity.pixelsPerSecond.dy.abs() > 900) {
              Navigator.of(context).pop();
            } else {
              setState(() => drag = 0);
            }
          },
          child: Transform.translate(
            offset: Offset(0, drag),
            child: PageView.builder(
              controller: ctrl,
              itemCount: widget.images.length,
              onPageChanged: (v) => setState(() => i = v),
              itemBuilder: (_, k) => InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: Hero(
                    tag: k == 0 ? 'p-${widget.productId}' : 'pv-${widget.productId}-$k',
                    child: NetImage(widget.images[k], fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Material(
                color: const Color(0x33FFFFFF),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).pop(),
                  child: const SizedBox(width: 42, height: 42, child: Icon(Icons.close_rounded, color: Colors.white)),
                ),
              ),
              const Spacer(),
              if (widget.images.length > 1)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(20)),
                  child: Text('${i + 1} / ${widget.images.length}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class QtyStepper extends StatelessWidget {
  final int value;
  final VoidCallback? onMinus, onPlus;
  final double height;
  const QtyStepper({super.key, required this.value, this.onMinus, this.onPlus, this.height = 54});
  @override
  Widget build(BuildContext context) {
    Widget b(IconData i, VoidCallback? f) => InkWell(
          onTap: f,
          customBorder: const CircleBorder(),
          child: Padding(padding: const EdgeInsets.all(9), child: Icon(i, size: 18, color: f == null ? const Color(0xFFCFC6BE) : RColors.ink)),
        );
    return Container(
      height: height,
      decoration: BoxDecoration(color: RColors.sandSoft, border: Border.all(color: RColors.line), borderRadius: BorderRadius.circular(16)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        b(Icons.remove_rounded, onMinus),
        SizedBox(
          width: 24,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Text('$value', key: ValueKey(value), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
          ),
        ),
        b(Icons.add_rounded, onPlus),
      ]),
    );
  }
}
