import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../booo/kit.dart';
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

/// Who the toy is for, as the website names it (Booo «booo_audience»: girls / boys / baby / unisex).
String _audience(Product p, bool ar) {
  const m = {'girls': ('بنات', 'Girls'), 'boys': ('أولاد', 'Boys'), 'baby': ('بيبي', 'Baby'), 'unisex': ('للجنسين', 'Unisex')};
  final v = m[_raw(p, 'booo_audience').toLowerCase()];
  return v == null ? '' : (ar ? v.$1 : v.$2);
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

  /// The page has scrolled past the picture: a white strip under the phone's clock and battery.
  bool _cover = false;

  /// «+» at the end of what can be bought: say why it does not go up.
  void _qtyLimit(AppState s, Product prod) {
    final max = _maxPer(prod);
    final stock = stockOf(prod);
    if (max > 0 && (stock <= 0 || max < stock)) {
      toast(context, s.t('الحد الأقصى $max ${max == 1 ? 'قطعة' : 'قطع'} لكل طلب', 'Up to $max per order'));
    } else {
      toast(context, s.t(stock == 1 ? 'المتوفر قطعة واحدة فقط' : 'المتوفر $stock قطع فقط', stock == 1 ? 'Only 1 piece available' : 'Only $stock available'));
    }
  }

  /// The website's choices for this product: options (e.g. colour) and their combinations with each
  /// one's price and stock; the wrapping list and gift cards (Booo).
  List<Map<String, dynamic>> options = [], variants = [], wraps = [];
  bool gifting = false;
  final Map<int, int> picked = {};
  final List<int> wrapIds = [];
  final List<bool> gifts = [];
  final List<TextEditingController> msgs = [];

  /// The picture printed with each piece's gift card (optional): bytes and file name.
  final List<(List<int>, String)?> gImgs = [];

  Future<void> pickGiftImage(int i) async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 82);
      if (f == null || !mounted) return;
      final bytes = await f.readAsBytes();
      if (mounted && i < gImgs.length) setState(() => gImgs[i] = (bytes, f.name.isEmpty ? 'gift.jpg' : f.name));
    } catch (_) {}
  }

  Map<String, dynamic>? get variant {
    if (options.isEmpty || picked.length < options.length) return null;
    final want = picked.values.toSet();
    for (final v in variants) {
      final ids = v['values'] is List ? (v['values'] as List).map(asInt).toSet() : <int>{};
      if (ids.length == want.length && ids.containsAll(want)) return v;
    }
    return null;
  }

  double unitPrice(Product prod) => variant != null ? asDouble(variant!['payable']) : prod.finalPrice;
  int stockOf(Product prod) => variant != null ? asInt(variant!['quantity']) : prod.quantity;
  double get wrapsTotal {
    double t = 0;
    for (final id in wrapIds) {
      final w = wraps.firstWhere((x) => asInt(x['id']) == id, orElse: () => {});
      t += asDouble(w['price']);
    }
    return t;
  }

  /// One wrapping / gift choice per piece, as many as the quantity.
  void syncPieces() {
    while (wrapIds.length < qty) {
      wrapIds.add(0);
      gifts.add(false);
      msgs.add(TextEditingController());
      gImgs.add(null);
    }
    while (wrapIds.length > qty) {
      wrapIds.removeLast();
      gifts.removeLast();
      msgs.removeLast().dispose();
      gImgs.removeLast();
    }
  }

  @override
  void dispose() {
    for (final c in msgs) {
      c.dispose();
    }
    super.dispose();
  }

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
      options = asList(dig(r, ['data', 'options']));
      variants = asList(dig(r, ['data', 'variants']));
      wraps = asList(dig(r, ['data', 'wraps']));
      gifting = dig(r, ['data', 'gifting']) == true;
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
    if (options.isNotEmpty && variant == null) {
      final miss = options.firstWhere((o) => !picked.containsKey(asInt(o['id'])), orElse: () => options.first);
      toast(context, s.t('اختر ${miss['name_ar']}', 'Choose the ${miss['name_en']}'), error: true);
      return;
    }
    if (variant != null && asInt(variant!['quantity']) < qty) {
      toast(context, s.t('متبقٍ ${asInt(variant!['quantity'])} فقط من هذا الاختيار', 'Only ${asInt(variant!['quantity'])} left of this choice'), error: true);
      return;
    }
    syncPieces();
    final pieces = wraps.isNotEmpty || gifting
        ? [for (int i = 0; i < qty; i++) {'wrap_id': wrapIds[i], 'is_gift': gifts[i] ? 1 : 0, if (gifts[i]) 'gift_message': msgs[i].text.trim()}]
        : null;
    setState(() => adding = true);
    try {
      final from = CartFx.rectOf(galleryKey.currentContext);
      final images = {for (int i = 0; i < qty; i++) if (gifts[i] && gImgs[i] != null) i: gImgs[i]!};
      await context.read<CartState>().add(prod.id, quantity: qty, colorId: colorId, variantId: variant == null ? null : asInt(variant!['id']), pieces: pieces, images: images);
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

  // ------------------------------------------------------------------ Booo website product page

  /// The Booo website's product page (templates/booo/front/pages/product.blade.php), piece by piece.
  Widget _booo(BuildContext context, Product prod, AppState s) {
    final wish = context.watch<WishlistState>();
    final fav = s.signedIn && wish.has(prod.id);
    final gallery = prod.gallery.isEmpty ? [''] : prod.gallery;
    final v = variant;
    final price = unitPrice(prod);
    final old = v != null ? (asDouble(v['payable']) < asDouble(v['price']) ? asDouble(v['price']) : 0.0) : (prod.hasDiscount ? prod.price : 0.0);
    final disc = old > 0 ? ((1 - price / old) * 100).round() : 0;
    final age = _raw(prod, s.ar ? 'booo_age_label_ar' : 'booo_age_label_en').isNotEmpty ? _raw(prod, s.ar ? 'booo_age_label_ar' : 'booo_age_label_en') : _raw(prod, 'booo_age_label_ar');
    final aud = _audience(prod, s.ar);
    final crumb = aud.isNotEmpty ? aud : prod.categoryTitle(s.ar);
    final out = v != null ? asInt(v['quantity']) <= 0 : !prod.inStock;
    final sku = v != null && '${v['sku'] ?? ''}'.isNotEmpty ? '${v['sku']}' : _raw(prod, 'sku');
    final highlights = _raw(prod, s.ar ? 'booo_highlights_ar' : 'booo_highlights_en').split(RegExp(r'\r?\n')).map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    final pics = v != null && '${v['image'] ?? ''}'.startsWith('http') ? ['${v['image']}'] : gallery;
    final rows = <MapEntry<String, String>>[
      if (sku.isNotEmpty) MapEntry(s.t('رمز المنتج', 'SKU'), sku),
      if (age.isNotEmpty) MapEntry(s.t('الفئة العمرية', 'Age group'), age),
      if (crumb.isNotEmpty) MapEntry(s.t('الفئة', 'Category'), crumb),
    ];
    final site = '${AppConfig.siteUrl}/${prod.id}/product';

    Widget gap(double h) => SizedBox(height: h);
    Widget divided(Widget c) => Container(
          padding: const EdgeInsets.only(top: 12),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
          child: c,
        );

    final top = MediaQuery.of(context).padding.top;
    final picH = MediaQuery.of(context).size.width + 24;
    return Scaffold(
      backgroundColor: BK.bg,
      body: Stack(children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            final c = n.metrics.axis == Axis.vertical && n.metrics.pixels > picH - top - 40;
            if (c != _cover) setState(() => _cover = c);
            return false;
          },
          child: ListView(padding: const EdgeInsets.only(bottom: 120), physics: const BouncingScrollPhysics(), children: [
        // the app design: the picture across the whole screen (swipe for the others), round buttons on it
        SizedBox(
          key: galleryKey,
          height: MediaQuery.of(context).size.width + 24,
          child: Stack(children: [
            Positioned.fill(
              child: PageView.builder(
                itemCount: pics.length,
                onPageChanged: (i) => setState(() => img = i),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: pics[i].isEmpty ? null : () => openViewer(pics, i),
                  child: Container(color: Colors.white, child: i == 0 ? Hero(tag: 'p-${prod.id}', child: NetImage(pics[i], fit: BoxFit.contain)) : NetImage(pics[i], fit: BoxFit.contain)),
                ),
              ),
            ),
            PositionedDirectional(
              top: MediaQuery.of(context).padding.top + 8,
              start: 16,
              end: 16,
              child: Row(children: [
                BoooCircle(size: 42, onTap: () => Navigator.of(context).maybePop(), child: Icon(s.ar ? Icons.arrow_forward_ios_rounded : Icons.arrow_back_ios_new_rounded, size: 17, color: BK.ink)),
                const Spacer(),
                BoooCircle(
                  size: 42,
                  onTap: () => launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent('${prod.title(s.ar)}\n$site')}'), mode: LaunchMode.externalApplication),
                  child: const Icon(Icons.ios_share_rounded, size: 19, color: BK.ink),
                ),
                const SizedBox(width: 10),
                BoooCircle(
                  size: 42,
                  onTap: () => toggleWish(context, prod.id),
                  child: Icon(fav ? Icons.favorite : Icons.favorite_border, size: 20, color: fav ? const Color(0xFFE5484D) : BK.ink),
                ),
              ]),
            ),
            if (pics.length > 1)
              Positioned(
                bottom: 40,
                left: 0,
                right: 0,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (int i = 0; i < pics.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == img ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(color: i == img ? BK.ink : const Color(0x401F1F1F), borderRadius: BorderRadius.circular(6)),
                    ),
                ]),
              ),
          ]),
        ),
        // the details on a sheet that rides over the picture
        Transform.translate(
          offset: const Offset(0, -24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
            decoration: BoxDecoration(
              color: BK.bg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(BK.r(26))),
              boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, -6), spreadRadius: -8)],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // badges, title, price, stock
          if (age.isNotEmpty) Wrap(spacing: 8, children: [BoooPill(age)]),
          if (age.isNotEmpty) gap(14),
          Text(prod.title(s.ar), style: BK.t(BK.x2, w: FontWeight.w900, height: 1.3)),
          gap(14),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
            Text(BK.kwd(price, s.ar), style: BK.t(BK.x2, w: FontWeight.w900)),
            if (old > 0) Text(BK.kwd(old, s.ar), style: BK.t(BK.md, color: BK.mute, deco: TextDecoration.lineThrough)),
            if (disc > 0) BoooPill('-$disc%', color: BK.yellow),
          ]),
          gap(14),
          Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: out ? BK.yellow : BK.main, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(out ? (prod.comingSoon ? s.t('هذا المنتج قريباً', 'Coming soon') : s.t('نفدت الكمية', 'Sold out')) : s.t('متوفر', 'In stock'), style: BK.t(BK.sm)),
            if (sku.isNotEmpty) ...[
              Text('  •  ', style: BK.t(BK.sm, color: BK.mute)),
              Flexible(child: Text('${s.t('رمز المنتج:', 'SKU:')} $sku', style: BK.t(BK.sm, color: BK.mute), overflow: TextOverflow.ellipsis)),
            ],
          ]),
          if (!out && prod.quantity > 0 && prod.quantity <= 3 && v == null) ...[
            gap(10),
            Text(s.t('متبقٍ ${prod.quantity} ${prod.quantity == 1 ? 'قطعة' : 'قطع'} فقط، اطلبه الآن قبل نفاده', 'Only ${prod.quantity} left, order it now'), style: BK.t(BK.sm, w: FontWeight.w800)),
          ],
          gap(20),
          // 🚚 same day
          if (_pt('note', s.ar).isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(16))),
              child: Row(children: [
                Container(width: 40, height: 40, alignment: Alignment.center, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: const Text('🚚', style: TextStyle(fontSize: 18))),
                const SizedBox(width: 12),
                Expanded(child: Text(_pt('note', s.ar), style: BK.t(BK.sm, w: FontWeight.w800))),
              ]),
            ),
          // options (e.g. colour)
          for (final o in options) ...[
            gap(16),
            Text('${s.ar ? o['name_ar'] : o['name_en']}:', style: BK.t(BK.sm, w: FontWeight.w800)),
            gap(8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final val in asList(o['values']))
                Builder(builder: (_) {
                  final oid = asInt(o['id']), vid = asInt(val['id']);
                  final on = picked[oid] == vid;
                  final hex = '${val['hex'] ?? ''}'.replaceAll('#', '');
                  return GestureDetector(
                    onTap: () => setState(() => on ? picked.remove(oid) : picked[oid] = vid),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(color: on ? BK.main : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? BK.ink : BK.line, width: on ? 1.5 : 1)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (o['color'] == true && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) ...[
                          Container(width: 16, height: 16, decoration: BoxDecoration(color: Color(int.parse('FF$hex', radix: 16)), shape: BoxShape.circle, border: Border.all(color: BK.line))),
                          const SizedBox(width: 6),
                        ],
                        Text('${s.ar ? val['value_ar'] : val['value_en']}', style: BK.t(BK.sm, w: FontWeight.w800)),
                      ]),
                    ),
                  );
                }),
            ]),
            if (!picked.containsKey(asInt(o['id']))) ...[
              gap(6),
              Text(s.t('اختر ${o['name_ar']}', 'Choose the ${o['name_en']}'), style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
            ],
          ],
          if (_maxPer(prod) > 0) ...[
            gap(12),
            Text(s.t('الحد الأقصى ${_maxPer(prod)} قطع لكل طلب', 'Up to ${_maxPer(prod)} pieces per order'), style: BK.t(BK.xs, w: FontWeight.w700)),
          ],
          if (highlights.isNotEmpty) ...[
            gap(20),
            divided(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('أبرز المميزات', 'Highlights'), style: BK.t(BK.md, w: FontWeight.w900)),
              gap(12),
              for (final h in highlights)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Container(width: 20, height: 20, alignment: Alignment.center, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: Text('✓', style: BK.t(BK.xs, w: FontWeight.w900))),
                    const SizedBox(width: 8),
                    Expanded(child: Text(h, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600))),
                  ]),
                ),
            ])),
          ],
          if (prod.details(s.ar).isNotEmpty) ...[
            gap(20),
            divided(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('عن هذه اللعبة', 'About this toy'), style: BK.t(BK.md, w: FontWeight.w900)),
              gap(8),
              Text(prod.details(s.ar), style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600, height: 1.55)),
            ])),
          ],
          if (!out && (wraps.length > 1 || gifting)) ...[
            gap(20),
            divided(Column(children: [
              if (wraps.length > 1) _boooWrap(s),
              if (wraps.length > 1 && gifting) gap(12),
              if (gifting) _boooGift(s),
            ])),
          ],
          if (rows.isNotEmpty) ...[
            gap(20),
            Container(
              decoration: BK.box(),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (int i = 0; i < rows.length; i++)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(border: i < rows.length - 1 ? const Border(bottom: BorderSide(color: BK.line)) : null),
                    child: Row(children: [
                      Expanded(child: Text(rows[i].key, style: BK.t(BK.sm, color: BK.mute))),
                      Expanded(child: Text(rows[i].value, textAlign: TextAlign.end, style: BK.t(BK.sm, w: FontWeight.w800))),
                    ]),
                  ),
              ]),
            ),
          ],
          if (related.isNotEmpty) ...[
            gap(48),
            Text(s.t('ألعاب قد تعجبك أيضاً 🧸', 'You may also like 🧸'), style: BK.t(BK.xl, w: FontWeight.w900)),
            gap(20),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: related.take(4).length,
              gridDelegate: BK.grid(MediaQuery.of(context).size.width),
              itemBuilder: (_, i) => Reveal(index: i, child: ProductCard(related[i])),
            ),
          ],
            ]),
          ),
        ),
      ]),
        ),
        // under the clock and battery once the picture has gone up: the page's own colour, not the words
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _cover ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: Container(height: top, decoration: const BoxDecoration(color: BK.bg, boxShadow: [BoxShadow(color: Color(0x12000000), blurRadius: 8, offset: Offset(0, 2))])),
            ),
          ),
        ),
      ]),
      // the bar fixed at the bottom: quantity, then the add button with the price; WhatsApp only when
      // App Studio's «زر واتساب في صفحة المنتج» is on and the store has a number
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Color(0x1A000000), blurRadius: 24, offset: Offset(0, -6), spreadRadius: -10)],
        ),
        padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom > 12 ? MediaQuery.of(context).padding.bottom : 12),
        child: Row(children: [
          Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: const Color(0xFFF4F4F4), borderRadius: BorderRadius.circular(BK.r(16))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _qtyBtn('+', out ? null : (qty >= stockOf(prod) || (_maxPer(prod) > 0 && qty >= _maxPer(prod)) ? () => _qtyLimit(s, prod) : () => setState(() => qty++)), dim: out || qty >= stockOf(prod) || (_maxPer(prod) > 0 && qty >= _maxPer(prod))),
              SizedBox(width: 34, child: Text('$qty', textAlign: TextAlign.center, style: BK.t(BK.md, w: FontWeight.w900))),
              _qtyBtn('−', qty > 1 ? () => setState(() => qty--) : null),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Opacity(
              opacity: out ? .55 : 1,
              child: Material(
                color: BK.ink,
                borderRadius: BorderRadius.circular(BK.r(16)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(BK.r(16)),
                  onTap: out || adding ? null : () => add(),
                  child: SizedBox(
                    height: 52,
                    child: Center(
                      child: adding
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  if (!out) const Icon(Icons.shopping_bag_outlined, size: 20, color: Colors.white),
                                  if (!out) const SizedBox(width: 8),
                                  Text(
                                    out ? (prod.comingSoon ? s.t('قريباً', 'Soon') : s.t('نفدت الكمية', 'Sold out')) : s.t('أضف للسلة', 'Add to cart'),
                                    style: BK.t(BK.base, w: FontWeight.w900, color: Colors.white),
                                  ),
                                  if (!out) ...[
                                    Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 10), color: const Color(0x55FFFFFF)),
                                    Text(BK.kwd(price * qty + wrapsTotal, s.ar), style: BK.t(BK.base, w: FontWeight.w800, color: BK.main)),
                                  ],
                                ]),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_whatsapp().isNotEmpty) ...[
            const SizedBox(width: 10),
            BoooCircle(
              size: 52,
              radius: 16,
              color: const Color(0xFFE9F7EE),
              border: const Color(0xFFE9F7EE),
              onTap: () => launchUrl(Uri.parse('https://wa.me/${_whatsapp()}?text=${Uri.encodeComponent('${prod.title(s.ar)}\n$site')}'), mode: LaunchMode.externalApplication),
              child: const Icon(Icons.chat_rounded, size: 22, color: Color(0xFF25A244)),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _qtyBtn(String t, VoidCallback? onTap, {bool? dim}) => GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: (dim ?? onTap == null) ? .45 : 1,
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(12)), boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))]),
            child: Text(t, style: BK.t(18, w: FontWeight.w900, height: 1)),
          ),
        ),
      );

  /// One folding box of the site (.bg-acc): a green icon square, title, line, a chip and the arrow.
  Widget _boooAcc({required String icon, required String title, required String sub, String chip = '', required Widget body}) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(20)), border: Border.all(color: BK.line)),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent, splashColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          leading: Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(BK.r(14))), child: Text(icon, style: const TextStyle(fontSize: 22))),
          title: Text(title, style: BK.t(16, w: FontWeight.w900)),
          subtitle: Text(sub, style: BK.t(12.5, color: BK.mute, w: FontWeight.w600)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (chip.isNotEmpty)
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(99)), child: Text(chip, style: BK.t(12, w: FontWeight.w800))),
            const SizedBox(width: 6),
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: BK.line)),
              child: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: BK.ink),
            ),
          ]),
          children: [body],
        ),
      ),
    );
  }

  Widget _pieceHead(int i, String right) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Container(width: 24, height: 24, alignment: Alignment.center, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: Text('${i + 1}', style: BK.t(12, w: FontWeight.w900))),
          const SizedBox(width: 8),
          Expanded(child: Text(right, style: BK.t(13.5, w: FontWeight.w900))),
        ]),
      );

  Widget _boooWrap(AppState s) {
    const sw = {'pink': BK.pink, 'peri': BK.peri, 'yellow': BK.yellow, 'main': BK.main};
    final chosen = wrapIds.where((x) => x > 0).length;
    return _boooAcc(
      icon: '🎀',
      title: s.t('التغليف', 'Wrapping'),
      sub: s.t('اختر تغليفاً خاصاً لكل قطعة — اختياري', 'A special wrapping for each piece — optional'),
      chip: chosen > 0 ? '$chosen/${wrapIds.length}' : '',
      body: Column(children: [
        for (int i = 0; i < wrapIds.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _pieceHead(i, wrapIds.length > 1 ? s.t('القطعة ${i + 1}', 'Piece ${i + 1}') : s.t('قطعتك', 'Your piece')),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final w in wraps)
                    SizedBox(width: 86, child: GestureDetector(
                      onTap: () => setState(() => wrapIds[i] = asInt(w['id'])),
                      child: Stack(clipBehavior: Clip.none, children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: wrapIds[i] == asInt(w['id']) ? BK.main : Colors.white,
                            borderRadius: BorderRadius.circular(BK.r(14)),
                            border: Border.all(color: wrapIds[i] == asInt(w['id']) ? BK.ink : BK.line, width: 1.5),
                          ),
                          child: Column(children: [
                            Container(
                              height: 46,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: sw['${w['cls']}'] ?? Colors.white,
                                borderRadius: BorderRadius.circular(BK.r(10)),
                                border: '${w['cls']}' == 'none' ? Border.all(color: BK.line) : null,
                              ),
                              alignment: Alignment.center,
                              child: '${w['image'] ?? ''}'.startsWith('http')
                                  ? NetImage('${w['image']}')
                                  : ('${w['cls']}' == 'none' ? Text('⊘', style: BK.t(20, color: BK.mute)) : const SizedBox()),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(height: 30, child: Center(child: Text('${w['name']}', maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: BK.t(11, w: FontWeight.w800, height: 1.3)))),
                            Text(asDouble(w['price']) > 0 ? '+${asDouble(w['price']).toStringAsFixed(3)}' : s.t('مجاناً', 'Free'), style: BK.t(10.5, color: BK.mute)),
                          ]),
                        ),
                        if (wrapIds[i] == asInt(w['id']))
                          PositionedDirectional(
                            top: -7,
                            start: -7,
                            child: Container(
                              width: 20,
                              height: 20,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(color: BK.ink, shape: BoxShape.circle),
                              child: const Text('✓', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                            ),
                          ),
                      ]),
                    )),
                ],
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _boooGift(AppState s) {
    final chosen = gifts.where((x) => x).length;
    return _boooAcc(
      icon: '💌',
      title: s.t('الإهداء', 'Gifting'),
      sub: s.t('بطاقة إهداء بنصك وصورتك لكل قطعة — اختياري', 'A gift card with your words for each piece — optional'),
      chip: chosen > 0 ? '$chosen/${gifts.length}' : '',
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (int i = 0; i < gifts.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _pieceHead(i, gifts.length > 1 ? s.t('القطعة ${i + 1}', 'Piece ${i + 1}') : s.t('قطعتك', 'Your piece')),
              GestureDetector(
                onTap: () => setState(() => gifts[i] = !gifts[i]),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  decoration: BoxDecoration(
                    color: gifts[i] ? BK.main : const Color(0xFFF7F7F5),
                    borderRadius: BorderRadius.circular(BK.r(16)),
                    border: Border.all(color: gifts[i] ? BK.ink : BK.line, width: gifts[i] ? 1.5 : 1),
                  ),
                  child: Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: const Text('🎁', style: TextStyle(fontSize: 20)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.t('أرسلها كهدية', 'Send it as a gift'), style: BK.t(14, w: FontWeight.w900)),
                        const SizedBox(height: 2),
                        Text(s.t('نطبع رسالتك على بطاقة مع اللعبة', 'We print your words on a card with the toy'), style: BK.t(11.5, color: BK.mute, w: FontWeight.w600)),
                      ]),
                    ),
                    Switch.adaptive(
                      value: gifts[i],
                      activeColor: Colors.white,
                      activeTrackColor: BK.ink,
                      onChanged: (v) => setState(() => gifts[i] = v),
                    ),
                  ]),
                ),
              ),
              if (gifts[i]) ...[
                const SizedBox(height: 12),
                Text(s.t('رسالة البطاقة', 'The card\'s words'), style: BK.t(12.5, w: FontWeight.w800)),
                const SizedBox(height: 6),
                TextField(
                  controller: msgs[i],
                  maxLength: 200,
                  maxLines: 3,
                  style: BK.t(BK.sm),
                  decoration: boooInput(s.t('اكتب الرسالة التي ستُطبع على بطاقة الإهداء…', 'The words printed on the gift card…')),
                ),
                const SizedBox(height: 4),
                gImgs[i] == null
                    ? GestureDetector(
                        onTap: () => pickGiftImage(i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(BK.r(12)), border: Border.all(color: BK.line, width: 1.5)),
                          child: Row(children: [
                            const Icon(Icons.add_photo_alternate_outlined, size: 19, color: BK.ink),
                            const SizedBox(width: 8),
                            Expanded(child: Text(s.t('أضف صورة تُطبع مع البطاقة (اختياري)', 'Add a picture printed with the card (optional)'), style: BK.t(BK.xs, w: FontWeight.w800))),
                          ]),
                        ),
                      )
                    : Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(BK.r(10)),
                          child: Image.memory(gImgs[i]!.$1 is Uint8List ? gImgs[i]!.$1 as Uint8List : Uint8List.fromList(gImgs[i]!.$1), width: 52, height: 52, fit: BoxFit.cover),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(s.t('صورة مطبوعة مرفقة مع البطاقة', 'A printed picture with the card'), style: BK.t(BK.xs, w: FontWeight.w800))),
                        GestureDetector(
                          onTap: () => setState(() => gImgs[i] = null),
                          child: Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle),
                            child: Text('✕', style: BK.t(BK.xs, w: FontWeight.w900)),
                          ),
                        ),
                      ]),
              ],
            ]),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ℹ️ ', style: TextStyle(fontSize: 12)),
          Expanded(child: Text(s.t('تُكمل اسم المُهدى إليه ورقمه وعنوان التوصيل في صفحة إتمام الطلب كما هي.', 'You fill in the recipient\'s name, phone and address at checkout.'), style: BK.t(12, color: BK.mute, w: FontWeight.w600))),
        ]),
      ]),
    );
  }

  /// A folding box like the website's «التغليف» / «الإهداء».
  Widget _choiceBox({required String icon, required String title, required String sub, required Widget child}) {
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: RColors.line)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          leading: Text(icon, style: const TextStyle(fontSize: 22)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: RColors.ink)),
          subtitle: Text(sub, style: const TextStyle(color: RColors.muted, fontSize: 11.5)),
          children: [child],
        ),
      ),
    );
  }

  /// The website's detail table: SKU, age group, section.
  List<MapEntry<String, String>> _specs(Product prod, AppState s) {
    if (_pt('about', s.ar).isEmpty && _pt('note', s.ar).isEmpty) return const [];   // only for designs copied from such a site
    final age = _raw(prod, s.ar ? 'booo_age_label_ar' : 'booo_age_label_en');
    return [
      if (_raw(prod, 'sku').isNotEmpty) MapEntry(s.t('رمز المنتج', 'SKU'), _raw(prod, 'sku')),
      if (age.isNotEmpty) MapEntry(s.t('الفئة العمرية', 'Age group'), age),
      if (_audience(prod, s.ar).isNotEmpty)
        MapEntry(s.t('الفئة', 'Category'), _audience(prod, s.ar))
      else if (prod.categoryTitle(s.ar).isNotEmpty)
        MapEntry(s.t('الفئة', 'Category'), prod.categoryTitle(s.ar)),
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
    syncPieces();
    if (BK.live(context)) return _booo(context, prod, s);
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
                color: fav ? RColors.brownInk : RColors.ink,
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
                    if (_audience(prod, s.ar).isNotEmpty || prod.categoryTitle(s.ar).isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: const Color(0x0F6B1024), borderRadius: BorderRadius.circular(20)),
                        child: Text(_audience(prod, s.ar).isNotEmpty ? _audience(prod, s.ar) : prod.categoryTitle(s.ar),
                            style: const TextStyle(color: RColors.brownInk, fontWeight: FontWeight.w500, fontSize: 11.5)),
                      ),
                    const Spacer(),
                    _StockPill(prod),
                  ]),
                  const SizedBox(height: 12),
                  Text(prod.title(s.ar), style: TX.display.copyWith(color: RColors.ink)),
                  const SizedBox(height: 10),
                  if (variant == null)
                    PriceText(prod, size: 21)
                  else
                    Row(children: [
                      Text(money(asDouble(variant!['payable']), s.ar), style: TX.price.copyWith(fontSize: 21, color: RColors.ink)),
                      if (asDouble(variant!['payable']) < asDouble(variant!['price'])) ...[
                        const SizedBox(width: 8),
                        Text(money(asDouble(variant!['price']), s.ar), style: const TextStyle(color: RColors.muted, fontSize: 14, decoration: TextDecoration.lineThrough)),
                      ],
                    ]),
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
                        const Icon(Icons.local_shipping_outlined, size: 20, color: RColors.brownInk),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_pt('note', s.ar), style: const TextStyle(color: RColors.ink, fontWeight: FontWeight.w600, fontSize: 12.5))),
                      ]),
                    ),
                  ],
                  for (final o in options) ...[
                    const SizedBox(height: 20),
                    _Label('${s.ar ? o['name_ar'] : o['name_en']}:'),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final v in asList(o['values']))
                        Builder(builder: (_) {
                          final oid = asInt(o['id']), vid = asInt(v['id']);
                          final on = picked[oid] == vid;
                          final hex = '${v['hex'] ?? ''}'.replaceAll('#', '');
                          return Pressable(
                            onTap: () => setState(() => on ? picked.remove(oid) : picked[oid] = vid),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: on ? const Color(0x0F6B1024) : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: on ? RColors.brownInk : RColors.line, width: on ? 1.4 : 1),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                if (o['color'] == true && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) ...[
                                  Container(width: 14, height: 14, decoration: BoxDecoration(color: Color(int.parse('FF$hex', radix: 16)), shape: BoxShape.circle, border: Border.all(color: RColors.line))),
                                  const SizedBox(width: 6),
                                ],
                                Text('${s.ar ? v['value_ar'] : v['value_en']}', style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w600 : FontWeight.w400, color: on ? RColors.brownInk : RColors.ink)),
                              ]),
                            ),
                          );
                        }),
                    ]),
                    if (!picked.containsKey(asInt(o['id']))) ...[
                      const SizedBox(height: 6),
                      Text(s.t('اختر ${o['name_ar']}', 'Choose the ${o['name_en']}'), style: const TextStyle(color: RColors.muted, fontSize: 11.5)),
                    ],
                  ],
                  if (variant != null && asInt(variant!['quantity']) <= 0) ...[
                    const SizedBox(height: 8),
                    Text(s.t('هذا الاختيار غير متوفر حالياً', 'This choice is out of stock'), style: const TextStyle(color: RColors.sale, fontWeight: FontWeight.w600, fontSize: 12.5)),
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
                              border: Border.all(color: on ? RColors.brownInk : RColors.line, width: on ? 1.4 : 1),
                            ),
                            child: Text(name.isEmpty ? '#${c['id']}' : name,
                                style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w500 : FontWeight.w400, color: out ? RColors.muted : (on ? RColors.brownInk : RColors.ink))),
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
                  if (wraps.length > 1) ...[
                    const SizedBox(height: 18),
                    _choiceBox(
                      icon: '🎀',
                      title: s.t('التغليف', 'Wrapping'),
                      sub: s.t('اختر تغليفاً خاصاً لكل قطعة — اختياري', 'Pick a wrapping for each piece — optional'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (int i = 0; i < qty && i < wrapIds.length; i++) ...[
                          if (qty > 1) Padding(padding: const EdgeInsets.only(top: 6, bottom: 4), child: Text(s.t('القطعة ${i + 1}', 'Piece ${i + 1}'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final w in wraps)
                              ChoiceChip(
                                selected: wrapIds[i] == asInt(w['id']),
                                onSelected: (_) => setState(() => wrapIds[i] = asInt(w['id'])),
                                label: Text('${w['name']}  ${asDouble(w['price']) > 0 ? '+${money(asDouble(w['price']), s.ar)}' : s.t('مجاناً', 'Free')}', style: const TextStyle(fontSize: 12.5)),
                              ),
                          ]),
                        ],
                      ]),
                    ),
                  ],
                  if (gifting) ...[
                    const SizedBox(height: 10),
                    _choiceBox(
                      icon: '💌',
                      title: s.t('الإهداء', 'Gift card'),
                      sub: s.t('بطاقة إهداء بنصك لكل قطعة — اختياري', 'A gift card with your words for each piece — optional'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (int i = 0; i < qty && i < gifts.length; i++) ...[
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: gifts[i],
                            onChanged: (v) => setState(() => gifts[i] = v == true),
                            title: Text(qty > 1 ? s.t('أرسل القطعة ${i + 1} كهدية', 'Send piece ${i + 1} as a gift') : s.t('أرسل هذه اللعبة كهدية', 'Send this as a gift'),
                                style: const TextStyle(fontSize: 13)),
                          ),
                          if (gifts[i])
                            TextField(
                              controller: msgs[i],
                              maxLength: 200,
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: s.t('اكتب الرسالة التي ستُطبع على بطاقة الإهداء…', 'The words printed on the gift card…'),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                isDense: true,
                              ),
                            ),
                        ],
                        Text(s.t('تُكمل اسم المُهدى إليه ورقمه وعنوان التوصيل في صفحة إتمام الطلب.', 'The recipient\'s name, phone and address are filled in at checkout.'),
                            style: const TextStyle(color: RColors.muted, fontSize: 11.5)),
                      ]),
                    ),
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
                      onPlus: qty < stockOf(prod) && (_maxPer(prod) <= 0 || qty < _maxPer(prod)) ? () => setState(() => qty++) : null,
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
                            ? '${s.t('أضف للسلة', 'Add to bag')} • ${money(unitPrice(prod) * qty + wrapsTotal, s.ar)}'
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
              const Icon(Icons.auto_awesome_rounded, size: 18, color: RColors.brownInk),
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
                  child: Text('${i + 1} / ${widget.images.length}', textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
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
