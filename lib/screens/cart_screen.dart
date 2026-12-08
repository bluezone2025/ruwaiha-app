import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../fonts.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import 'checkout_screen.dart';
import 'product_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  /// The "your bag is waiting" sheet shows once per app session, so it never nags.
  static bool reminded = false;
  final busy = <int>{};
  bool leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<CartState>().refresh());
  }

  Future<void> run(int id, Future<void> Function() f) async {
    setState(() => busy.add(id));
    try {
      await f();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {}
    if (mounted) setState(() => busy.remove(id));
  }

  /// Suggestions for the reminder: related products of the first item in the bag, minus what is already there.
  Future<List<Product>> suggestions(CartState cart) async {
    final inBag = cart.items.map((it) => asInt(it['product_id'] ?? dig(it, ['product', 'id']))).toSet();
    final first = inBag.firstWhere((x) => x > 0, orElse: () => 0);
    if (first == 0) return [];
    try {
      final r = await ApiClient.instance.get('/product/$first');
      return asList(dig(r, ['data', 'relatedProducts'])).map(Product.new).where((p) => !inBag.contains(p.id) && p.inStock).take(8).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> remind() async {
    reminded = true;
    final s = context.read<AppState>();
    final cart = context.read<CartState>();
    final picks = BzApp.instance.feature('suggestions') ? suggestions(cart) : Future.value(const <Product>[]);
    final go = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, c) => Transform.scale(scale: v, child: c),
              child: Container(
                width: 68,
                height: 68,
                decoration: const BoxDecoration(color: Color(0x146B1024), shape: BoxShape.circle),
                child: const Icon(Icons.shopping_bag_outlined, color: RColors.brown, size: 32),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(s.t('لا تغادر الآن، سلتك بانتظارك', 'Leaving already? Your bag is waiting'),
              textAlign: TextAlign.center, style: TX.headline.copyWith(color: RColors.ink)),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Text(
              s.t('لديك ${cart.count} ${cart.count == 1 ? 'منتج' : 'منتجات'} بقيمة ${money(cart.subtotal, true)}، أكمل طلبك بخطوات بسيطة.',
                  'You have ${cart.count} item${cart.count == 1 ? '' : 's'} worth ${money(cart.subtotal, false)}. Checkout takes a minute.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: RColors.muted, fontSize: 13.5, height: 1.6),
            ),
          ),
          FutureBuilder<List<Product>>(
            future: picks,
            builder: (_, snap) {
              final list = snap.data ?? const <Product>[];
              if (list.isEmpty) return const SizedBox(height: 4);
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(children: [
                    const Icon(Icons.auto_awesome_rounded, size: 18, color: RColors.brown),
                    const SizedBox(width: 6),
                    Text(s.t('قد يعجبك مع طلبك', 'Goes well with your order'), style: TX.title.copyWith(color: RColors.ink)),
                  ]),
                ),
                const SizedBox(height: 12),
                ProductStrip(list, width: 140),
              ]);
            },
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  style: lineButton(),
                  child: Text(s.t('لاحقاً', 'Later')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: brownButton(),
                  child: Text(s.t('إتمام الطلب', 'Checkout')),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
    if (!mounted) return;
    if (go == true) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen()));
    } else if (go == false) {
      setState(() => leaving = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Text(a, style: const TextStyle(color: RColors.muted, fontSize: 13)),
          const Spacer(),
          Text(b, style: const TextStyle(color: RColors.ink, fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
      );

  /// The wrapping and gift card of each piece of a line, as the website lists them.
  List<String> _pieceLines(Map<String, dynamic> it, AppState s) {
    final ps = asList(it['pieces']);
    if (ps.isEmpty || ps.every((p) => asInt(p['wrap_id']) == 0 && p['gift'] != true)) return [s.t('بدون تغليف', 'No wrapping')];
    return [
      for (final (i, p) in ps.indexed)
        [
          if (ps.length > 1) s.t('القطعة ${i + 1}:', 'Piece ${i + 1}:'),
          asInt(p['wrap_id']) > 0 ? '🎀 ${p['wrap'] ?? ''} (${money(asDouble(p['price']), s.ar)})' : s.t('بدون تغليف', 'No wrapping'),
          if (p['gift'] == true) '• 💌 ${s.t('هدية', 'Gift')}${'${p['msg'] ?? ''}'.isNotEmpty ? ': ${p['msg']}' : ''}',
        ].join(' '),
    ];
  }

  /// Edits the wrapping and gift card of each piece of one line (as the website's cart).
  Future<void> editPieces(Map<String, dynamic> it) async {
    final s = context.read<AppState>();
    final cart = context.read<CartState>();
    final id = asInt(it['id']);
    final ps = asList(it['pieces']);
    final qty = asInt(it['quantity']);
    final wrapIds = [for (int i = 0; i < qty; i++) i < ps.length ? asInt(ps[i]['wrap_id']) : 0];
    final gifts = [for (int i = 0; i < qty; i++) i < ps.length && ps[i]['gift'] == true];
    final msgs = [for (int i = 0; i < qty; i++) TextEditingController(text: i < ps.length ? '${ps[i]['msg'] ?? ''}' : '')];
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(s.t('التغليف والإهداء', 'Wrapping and gifting'), style: TX.title.copyWith(color: RColors.ink)),
              for (int i = 0; i < qty; i++) ...[
                const SizedBox(height: 12),
                if (qty > 1) Text(s.t('القطعة ${i + 1}', 'Piece ${i + 1}'), style: const TextStyle(fontWeight: FontWeight.w800)),
                if (cart.wraps.length > 1)
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final w in cart.wraps)
                      ChoiceChip(
                        selected: wrapIds[i] == asInt(w['id']),
                        onSelected: (_) => set(() => wrapIds[i] = asInt(w['id'])),
                        label: Text('${w['name']}  ${asDouble(w['price']) > 0 ? '+${money(asDouble(w['price']), s.ar)}' : s.t('مجاناً', 'Free')}', style: const TextStyle(fontSize: 12.5)),
                      ),
                  ]),
                if (cart.gifting) ...[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: gifts[i],
                    onChanged: (v) => set(() => gifts[i] = v == true),
                    title: Text(s.t('أرسل هذه القطعة كهدية', 'Send this piece as a gift'), style: const TextStyle(fontSize: 13)),
                  ),
                  if (gifts[i])
                    TextField(
                      controller: msgs[i],
                      maxLength: 200,
                      maxLines: 3,
                      decoration: InputDecoration(hintText: s.t('نص بطاقة الإهداء…', 'Gift card words…'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), isDense: true),
                    ),
                ],
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), style: brownButton(), child: Text(s.t('حفظ', 'Save'))),
              ),
            ]),
          ),
        ),
      ),
    );
    if (ok == true) {
      await run(id, () => cart.savePieces(id, [
            for (int i = 0; i < qty; i++) {'wrap_id': wrapIds[i], 'is_gift': gifts[i] ? 1 : 0, if (gifts[i]) 'gift_message': msgs[i].text.trim(), 'keep_image': 1},
          ]));
    }
    for (final c in msgs) {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cart = context.watch<CartState>();
    final ask = !reminded && !leaving && cart.items.isNotEmpty && BzApp.instance.feature('cart_reminder');
    return PopScope(
      canPop: !ask,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) remind();
      },
      child: Scaffold(
        appBar: BrandHeader(showBack: true, title: s.t('سلة التسوق', 'Shopping bag')),
        body: cart.items.isEmpty
            ? (cart.loading
                ? const GridSkeleton(count: 2)
                : EmptyState(
                    icon: Icons.shopping_bag_outlined,
                    title: s.t('سلتك فارغة', 'Your bag is empty'),
                    button: s.t('ابدأ التسوق', 'Start shopping'),
                    onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
                  ))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: cart.items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final it = cart.items[i];
                  final id = asInt(it['id']);
                  final p = Product(it['product'] is Map ? Map<String, dynamic>.from(it['product']) : <String, dynamic>{});
                  final color = it['color'] is Map ? it['color'] as Map : null;
                  final qty = asInt(it['quantity']);
                  final line = asDouble(it['producttotal']) > 0 ? asDouble(it['producttotal']) : asDouble(it['price']) * qty;
                  return Reveal(
                    index: i,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: busy.contains(id) ? .5 : 1,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: const [BoxShadow(color: Color(0x0F3B0813), blurRadius: 16, offset: Offset(0, 6))],
                        ),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          GestureDetector(
                            onTap: p.id > 0 ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p))) : null,
                            child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 92, height: 108, child: NetImage(p.image))),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Expanded(
                                  child: Text(p.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: TX.cardTitle.copyWith(fontSize: 13.5, color: RColors.ink)),
                                ),
                                InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: busy.contains(id) ? null : () => run(id, () => cart.remove(id)),
                                  child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 18, color: RColors.muted)),
                                ),
                              ]),
                              if (color != null)
                                Text('${s.t('اللون', 'Colour')}: ${(s.ar ? color['title_ar'] : color['title_en']) ?? color['name'] ?? ''}',
                                    style: const TextStyle(color: RColors.muted, fontSize: 12.5)),
                              if ('${it['variant'] ?? ''}'.isNotEmpty && '${it['variant']}' != 'null')
                                Text('${it['variant']}', style: const TextStyle(color: RColors.muted, fontSize: 12.5)),
                              if (cart.site == true) ...[
                                const SizedBox(height: 4),
                                for (final line in _pieceLines(it, s)) Text(line, style: const TextStyle(color: RColors.text, fontSize: 12)),
                                if (cart.wraps.length > 1 || cart.gifting)
                                  InkWell(
                                    onTap: busy.contains(id) ? null : () => editPieces(it),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      child: Text(s.t('تعديل التغليف والإهداء', 'Edit wrapping and gifting'),
                                          style: const TextStyle(color: RColors.brown, fontWeight: FontWeight.w700, fontSize: 12.5, decoration: TextDecoration.underline)),
                                    ),
                                  ),
                              ],
                              const SizedBox(height: 10),
                              Row(children: [
                                Expanded(child: Text(money(line, s.ar), style: TX.price.copyWith(color: RColors.brown, fontSize: 14.5))),
                                QtyStepper(
                                  height: 40,
                                  value: qty,
                                  onMinus: qty > 1 && !busy.contains(id) ? () => run(id, () => cart.change(id, false)) : null,
                                  onPlus: !busy.contains(id) ? () => run(id, () => cart.change(id, true)) : null,
                                ),
                              ]),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
        bottomNavigationBar: cart.items.isEmpty
            ? null
            : Container(
                decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x143B0813), blurRadius: 24, offset: Offset(0, -6))]),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      if (cart.site == true) ...[
                        _row(s.t('المجموع الفرعي', 'Subtotal'), money(cart.subtotal, s.ar)),
                        if (cart.wrapFee > 0) _row(s.t('التغليف', 'Wrapping'), money(cart.wrapFee, s.ar)),
                        _row(s.t('التوصيل', 'Delivery'), s.t('يُحدَّد حسب منطقتك', 'Set by your area')),
                        const Divider(height: 18),
                        if (cart.gifting)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(s.t('يمكنك إرسال الطلب كهدية في الخطوة التالية 🎁', 'You can send the order as a gift in the next step 🎁'),
                                style: const TextStyle(color: RColors.muted, fontSize: 12)),
                          ),
                      ],
                      Row(children: [
                        Text(cart.site == true ? s.t('الإجمالي قبل التوصيل', 'Total before delivery') : s.t('المجموع', 'Subtotal'),
                            style: const TextStyle(fontWeight: FontWeight.w500, color: RColors.muted)),
                        const Spacer(),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .4), end: Offset.zero).animate(a), child: c)),
                          child: Text(money(cart.subtotal + cart.wrapFee, s.ar),
                              key: ValueKey(cart.subtotal + cart.wrapFee), style: TX.price.copyWith(fontSize: 18, color: RColors.ink)),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                          style: brownButton(),
                          child: Text(cart.site == true
                              ? '${s.t('المتابعة لإتمام الطلب', 'Continue to checkout')} • ${money(cart.subtotal + cart.wrapFee, s.ar)}'
                              : s.t('إتمام الطلب', 'Checkout')),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
      ),
    );
  }
}
