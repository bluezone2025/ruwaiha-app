import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'cart_screen.dart';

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
      related = asList(dig(r, ['data', 'relatedProducts'])).map(Product.new).toList();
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
      final msg = await context.read<CartState>().add(prod.id, quantity: qty, colorId: colorId);
      if (!mounted) return;
      if (thenCart) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
      } else {
        toast(context, msg.isNotEmpty ? msg : s.t('تمت الإضافة إلى السلة', 'Added to cart'));
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذر الإضافة، حاول مرة أخرى', 'Could not add, try again'), error: true);
    }
    if (mounted) setState(() => adding = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final wish = context.watch<WishlistState>();
    final prod = p;
    if (prod == null) {
      return Scaffold(
        appBar: AppBar(),
        body: loading ? const Loading() : ErrorRetry(error == null || error == 'x' ? s.t('تعذر تحميل المنتج', 'Could not load the product') : error!, load),
      );
    }
    final gallery = prod.gallery;
    final fav = s.signedIn && wish.has(prod.id);
    final notes = prod.notes(s.ar);
    final colors = prod.colors;
    final w = MediaQuery.of(context).size.width;
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: w.clamp(280.0, 520.0).toDouble(),
          backgroundColor: RColors.sand,
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: CircleAvatar(
              backgroundColor: Colors.white,
              child: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: RColors.ink), onPressed: () => Navigator.of(context).maybePop()),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                backgroundColor: Colors.white,
                child: IconButton(
                  icon: Icon(fav ? Icons.favorite : Icons.favorite_border, size: 20, color: fav ? RColors.sale : RColors.ink),
                  onPressed: () => toggleWish(context, prod.id),
                ),
              ),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              color: RColors.sandSoft,
              child: Stack(children: [
                PageView.builder(
                  itemCount: gallery.isEmpty ? 1 : gallery.length,
                  onPageChanged: (v) => setState(() => img = v),
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.fromLTRB(24, 70, 24, 24),
                    child: NetImage(gallery.isEmpty ? '' : gallery[i], fit: BoxFit.contain),
                  ),
                ),
                if (gallery.length > 1)
                  Positioned(
                    bottom: 10,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(gallery.length, (k) => Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: k == img ? 18 : 7,
                            height: 7,
                            decoration: BoxDecoration(color: k == img ? RColors.brown : RColors.line, borderRadius: BorderRadius.circular(8)),
                          )),
                    ),
                  ),
              ]),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (prod.categoryTitle(s.ar).isNotEmpty)
                Text(prod.categoryTitle(s.ar), style: const TextStyle(color: RColors.brown, fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 4),
              Text(prod.title(s.ar), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: RColors.ink, height: 1.35)),
              const SizedBox(height: 10),
              PriceText(prod, size: 20),
              const SizedBox(height: 8),
              Text(
                prod.inStock ? s.t('متوفر', 'In stock') : (prod.comingSoon ? s.t('قريبًا', 'Coming soon') : s.t('نفدت الكمية', 'Sold out')),
                style: TextStyle(color: prod.inStock ? const Color(0xFF15803D) : RColors.sale, fontWeight: FontWeight.w700, fontSize: 13),
              ),
              if (colors.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(s.t('اللون', 'Colour'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: colors.map((c) {
                  final on = colorId == c['id'];
                  final out = asInt(c['quantity']) <= 0;
                  final name = '${s.ar ? c['name_ar'] : c['name_en']}';
                  return ChoiceChip(
                    selected: on,
                    onSelected: out ? null : (_) => setState(() => colorId = c['id'] as int),
                    label: Text(name.isEmpty ? '#${c['id']}' : name),
                    selectedColor: RColors.sand,
                    side: BorderSide(color: on ? RColors.brown : RColors.line),
                  );
                }).toList()),
              ],
              if (prod.inStock) ...[
                const SizedBox(height: 18),
                Row(children: [
                  Text(s.t('الكمية', 'Quantity'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const Spacer(),
                  QtyStepper(
                    value: qty,
                    onMinus: qty > 1 ? () => setState(() => qty--) : null,
                    onPlus: qty < prod.quantity ? () => setState(() => qty++) : null,
                  ),
                ]),
              ],
              if (prod.details(s.ar).isNotEmpty) ...[
                const SizedBox(height: 22),
                Text(s.t('الوصف', 'Description'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 6),
                Text(prod.details(s.ar), style: const TextStyle(fontSize: 14.5, height: 1.8, color: RColors.text)),
              ],
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(color: RColors.sandSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: RColors.line)),
                  padding: const EdgeInsets.all(14),
                  child: Column(children: notes
                      .map((e) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              SizedBox(width: 90, child: Text(e.key, style: const TextStyle(color: RColors.muted, fontWeight: FontWeight.w700))),
                              Expanded(child: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700, color: RColors.ink))),
                            ]),
                          ))
                      .toList()),
                ),
              ],
            ]),
          ),
        ),
        if (related.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionTitle(s.t('منتجات مشابهة', 'You may also like'))),
          SliverToBoxAdapter(child: ProductGrid(related.take(6).toList())),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 110)),
      ]),
      bottomNavigationBar: prod.inStock
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: RColors.line))),
                child: Row(children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: adding ? null : () => add(),
                      style: brownButton(),
                      icon: adding
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.shopping_bag_outlined),
                      label: Text(s.t('أضف للسلة', 'Add to cart')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: adding ? null : () => add(thenCart: true),
                      style: darkButton(),
                      child: Text(s.t('اشترِ الآن', 'Buy now')),
                    ),
                  ),
                ]),
              ),
            )
          : null,
    );
  }
}

class QtyStepper extends StatelessWidget {
  final int value;
  final VoidCallback? onMinus, onPlus;
  const QtyStepper({super.key, required this.value, this.onMinus, this.onPlus});
  @override
  Widget build(BuildContext context) {
    Widget b(IconData i, VoidCallback? f) => InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(10),
          child: Padding(padding: const EdgeInsets.all(8), child: Icon(i, size: 18, color: f == null ? RColors.line : RColors.ink)),
        );
    return Container(
      decoration: BoxDecoration(border: Border.all(color: RColors.line), borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        b(Icons.remove, onMinus),
        SizedBox(width: 30, child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
        b(Icons.add, onPlus),
      ]),
    );
  }
}
