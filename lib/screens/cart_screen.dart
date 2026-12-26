import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../booo/gift_cards.dart';
import '../booo/kit.dart';
import '../config.dart';
import '../fonts.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import 'checkout_screen.dart';
import 'product_screen.dart';

class CartScreen extends StatefulWidget {
  /// Booo: the cart opened as a tab of the bottom bar (no back button; «تصفح الألعاب» opens the home tab).
  final bool tab;
  const CartScreen({super.key, this.tab = false});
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
                child: const Icon(Icons.shopping_bag_outlined, color: RColors.brownInk, size: 32),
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
                    const Icon(Icons.auto_awesome_rounded, size: 18, color: RColors.brownInk),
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

  // ------------------------------------------------------------------ Booo website cart

  final couponCtl = TextEditingController();
  String? couponMsg;
  bool couponBusy = false;

  Future<void> applyCoupon(CartState cart, AppState s) async {
    final code = couponCtl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() => couponBusy = true);
    try {
      final r = await ApiClient.instance.post('/apply/coupon', body: {'coupon_code': code});
      cart.coupon = code;
      final c = r is Map ? r['coupon'] : null;
      cart.couponOff = asDouble(r is Map && r['discount_value'] != null ? r['discount_value'] : (c is Map ? c['discount_value'] : 0)); // sent next to the coupon
      couponMsg = '${r is Map ? r['message'] ?? '' : ''}';
      if (couponMsg!.isEmpty) couponMsg = s.t('تم تطبيق الكود، يظهر الخصم في صفحة إتمام الطلب', 'Code applied, the discount shows at checkout');
    } on ApiException catch (e) {
      cart.coupon = '';
      cart.couponOff = 0;
      couponMsg = e.message;
    } catch (_) {
      couponMsg = s.t('تعذّر التحقق من الكود', 'Could not check the code');
    }
    if (mounted) setState(() => couponBusy = false);
  }

  /// The Booo website's cart page (templates/booo/front/pages/cart.blade.php).
  Widget _booo(BuildContext context, AppState s, CartState cart, bool ask) {
    if (couponCtl.text.isEmpty && cart.coupon.isNotEmpty) couponCtl.text = cart.coupon;
    final off = cart.coupon.isNotEmpty ? cart.couponOff.clamp(0, cart.subtotal).toDouble() : 0.0;
    final sub = cart.subtotal - off;
    final free = cart.freeOver;
    final remaining = free > 0 ? (free - sub).clamp(0, free).toDouble() : 0.0;
    final pct = free > 0 ? (sub / free).clamp(0, 1).toDouble() : 1.0;
    final freeNow = free > 0 && sub >= free;
    final total = sub + cart.wrapFee;
    void checkout() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen()));

    Widget sumRow(String a, Widget b, {Color color = BK.mute}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [Expanded(child: Text(a, style: BK.t(BK.sm, color: color))), b]),
        );

    final body = cart.items.isEmpty
        ? (cart.loading
            ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
            : ListView(padding: const EdgeInsets.all(16), children: [
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
                  decoration: BK.box(),
                  child: Column(children: [
                    const Icon(Icons.shopping_cart_outlined, size: 64, color: BK.ink),
                    const SizedBox(height: 16),
                    Text(s.t('سلة التسوق فارغة حالياً', 'Your cart is empty'), textAlign: TextAlign.center, style: BK.t(BK.xl, w: FontWeight.w900)),
                    const SizedBox(height: 12),
                    Text(s.t('اكتشف ألعاب بووو الممتعة وأضف ما يحبه طفلك إلى السلة!', "Discover booo's fun toys and add what your child loves to the cart!"),
                        textAlign: TextAlign.center, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600)),
                    const SizedBox(height: 18),
                    BoooButton(onTap: () => widget.tab ? Shell.goTab(context, 0) : Navigator.of(context).popUntil((r) => r.isFirst), child: Text(s.t('تصفح الألعاب', 'Browse toys'))),
                  ]),
                ),
              ]))
        : RefreshIndicator(
            color: BK.ink,
            onRefresh: cart.refresh,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              // 🚚 add X for free delivery, with the teddy on the bar
              if (free > 0) ...[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(20)), border: Border.all(color: BK.line)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    remaining > 0
                        ? Text.rich(TextSpan(style: BK.t(BK.base, w: FontWeight.w800), children: [
                            TextSpan(text: '🚚 ${s.t('أضف', 'Add')} '),
                            TextSpan(text: BK.kwd(remaining, s.ar), style: BK.t(BK.base, w: FontWeight.w900)),
                            TextSpan(text: ' ${s.t('ليصبح التوصيل مجانياً', 'for free delivery')}'),
                          ]))
                        : Text('✅ ${s.t('تم فتح التوصيل المجاني!', 'Free delivery unlocked!')}', style: BK.t(BK.base, w: FontWeight.w800)),
                    const SizedBox(height: 16),
                    LayoutBuilder(builder: (_, c) {
                      return SizedBox(
                        height: 40,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Positioned.fill(
                            top: 24,
                            child: Container(
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: BK.main.withValues(alpha: .6))),
                              alignment: AlignmentDirectional.centerStart,
                              child: AnimatedFractionallySizedBox(
                                duration: const Duration(milliseconds: 500),
                                widthFactor: pct,
                                child: Container(decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(99))),
                              ),
                            ),
                          ),
                          AnimatedPositionedDirectional(
                            duration: const Duration(milliseconds: 500),
                            top: -4,
                            start: (c.maxWidth * pct - 18).clamp(0, c.maxWidth - 30).toDouble(),
                            child: Text(remaining > 0 ? '🧸' : '🥳', style: const TextStyle(fontSize: 24)),
                          ),
                        ]),
                      );
                    }),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: Text('${s.t('المجموع الفرعي:', 'Subtotal:')} ${BK.kwd(cart.subtotal, s.ar)}', style: BK.t(BK.xs, color: BK.mute))),
                      Text('${s.t('التوصيل مجاني من', 'Free from')} ${BK.kwd(free, s.ar)}', style: BK.t(BK.xs, color: BK.mute)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 16),
              ],
              for (final it in cart.items) ...[_boooLine(context, s, cart, it), const SizedBox(height: 12)],
              const SizedBox(height: 4),
              // discount code
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BK.box(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: couponCtl,
                        textCapitalization: TextCapitalization.characters,
                        style: BK.t(BK.sm),
                        decoration: boooInput(s.t('رمز الخصم', 'Discount code')),
                        onSubmitted: (_) => applyCoupon(cart, s),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 44,
                      child: Material(
                        color: BK.main,
                        borderRadius: BorderRadius.circular(BK.r(16)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(BK.r(16)),
                          onTap: couponBusy ? null : () => applyCoupon(cart, s),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Center(
                              child: couponBusy
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: BK.ink))
                                  : Text(s.t('تطبيق', 'Apply'), style: BK.t(BK.sm, w: FontWeight.w800)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                  if ((couponMsg ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(couponMsg!, style: BK.t(BK.xs, color: cart.coupon.isNotEmpty ? BK.ink : BK.mute)),
                  ],
                ]),
              ),
              const SizedBox(height: 16),
              // the summary
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BK.box(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  sumRow(s.t('المجموع الفرعي', 'Subtotal'), Text(BK.kwd(cart.subtotal, s.ar), style: BK.t(BK.sm))),
                  if (off > 0) sumRow('${s.t('الخصم', 'Discount')} (${cart.coupon})', Text('-${BK.kwd(off, s.ar)}', style: BK.t(BK.sm)), color: BK.ink),
                  if (cart.wrapFee > 0) sumRow(s.t('التغليف', 'Wrapping'), Text('+${BK.kwd(cart.wrapFee, s.ar)}', style: BK.t(BK.sm))),
                  sumRow(
                    s.t('التوصيل', 'Delivery'),
                    Text(freeNow ? s.t('مجاناً', 'Free') : s.t('يُحدَّد حسب منطقتك', 'Set by your area'), style: BK.t(BK.sm, w: freeNow ? FontWeight.w900 : FontWeight.w700)),
                  ),
                  Container(
                    padding: const EdgeInsets.only(top: 12),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.t('الإجمالي', 'Total'), style: BK.t(BK.lg, w: FontWeight.w900)),
                          if (!freeNow) Text(s.t('قبل التوصيل', 'before delivery'), style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
                        ]),
                      ),
                      Text(BK.kwd(total, s.ar), style: BK.t(BK.lg, w: FontWeight.w900)),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Text(
                      cart.gifting
                          ? s.t('يمكنك إرسال الطلب كهدية في الخطوة التالية 🎁', 'You can send the order as a gift in the next step 🎁')
                          : s.t('يمكنك اختيار إرسال الطلب كهدية مع الدفع 🎁', 'You can choose to send the order as a gift at checkout 🎁'),
                      style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
                ]),
              ),
            ]),
          );

    return PopScope(
      canPop: !ask,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) remind();
      },
      child: Scaffold(
        backgroundColor: BK.bg,
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            // ‹  السلة  N عنصر ............ حذف الكل
            Padding(
              padding: EdgeInsets.fromLTRB(16, widget.tab ? 12 : 16, 16, 16),
              child: Row(children: [
                if (!widget.tab) ...[
                  BoooCircle(onTap: () => Navigator.of(context).maybePop(), child: Text(s.ar ? '›' : '‹', style: BK.t(18, w: FontWeight.w900))),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: s.t('السلة', 'Cart'), style: BK.t(widget.tab ? 28 : BK.x2, w: FontWeight.w900)),
                    TextSpan(text: '  ${cart.count} ${s.t('عنصر', 'items')}', style: BK.t(BK.sm, color: BK.mute)),
                  ])),
                ),
                if (cart.items.isNotEmpty)
                  GestureDetector(
                    onTap: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          backgroundColor: BK.bg,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BK.r(20))),
                          content: Text(s.t('حذف كل المنتجات من السلة؟', 'Remove everything from the cart?'), style: BK.t(BK.base, w: FontWeight.w800)),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(s.t('إلغاء', 'Cancel'), style: BK.t(BK.sm, color: BK.mute))),
                            TextButton(onPressed: () => Navigator.pop(d, true), child: Text(s.t('حذف الكل', 'Remove all'), style: BK.t(BK.sm, w: FontWeight.w900))),
                          ],
                        ),
                      );
                      if (ok == true) await run(-1, cart.removeAll);
                    },
                    child: Text(s.t('حذف الكل', 'Remove all'), style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w800, deco: TextDecoration.underline)),
                  ),
              ]),
            ),
            Expanded(child: body),
          ]),
        ),
        bottomNavigationBar: cart.items.isEmpty
            ? null
            : Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: BK.line)),
                  boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, -8), spreadRadius: -12)],
                ),
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
                child: BoooButton(
                  onTap: checkout,
                  child: Row(children: [
                    Expanded(child: Text(s.t('المتابعة لإتمام الطلب', 'Continue to checkout'), overflow: TextOverflow.ellipsis)),
                    Text('${BK.kwd(total, s.ar)} ${s.ar ? '←' : '→'}'),
                  ]),
                ),
              ),
      ),
    );
  }

  /// One cart line of the website: picture, brand, title, price, ✕ and the green − n + pill,
  /// then the wrapping / gift card of each piece with «تعديل التغليف والإهداء».
  Widget _boooLine(BuildContext context, AppState s, CartState cart, Map<String, dynamic> it) {
    final id = asInt(it['id']);
    final p = Product(it['product'] is Map ? Map<String, dynamic>.from(it['product']) : <String, dynamic>{});
    final qty = asInt(it['quantity']);
    final unit = asDouble(it['price']);
    final old = asDouble(it['old']);
    final disc = asInt(it['disc']);
    final brand = '${it['brand'] ?? ''}';
    final variant = '${it['variant'] ?? ''}';
    final ps = asList(it['pieces']);
    final off = busy.contains(id) || busy.contains(-1);
    final gc = it['card'] is Map ? Map<String, dynamic>.from(it['card']) : null; // «بطاقات الهدايا»: a gift card line
    Future<void> editCard() async {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => BoooGiftCardsScreen(editId: id)));
      await cart.refresh();
    }

    void open() => gc != null ? editCard() : (p.id > 0 ? Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p))) : null);
    Widget pill(String t, VoidCallback? f) => GestureDetector(
          onTap: f,
          child: Opacity(
            opacity: f == null ? .45 : 1,
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))]),
              child: Text(t, style: BK.t(15, w: FontWeight.w900, height: 1)),
            ),
          ),
        );
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: off ? .5 : 1,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BK.box(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            GestureDetector(
              onTap: open,
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(BK.r(16)),
                  child: SizedBox(width: 80, height: 80, child: NetImage(p.image, fit: gc != null ? BoxFit.contain : BoxFit.cover))),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (brand.isNotEmpty) Text(brand, style: BK.t(11, w: FontWeight.w900)),
                GestureDetector(onTap: open, child: Text(p.title(s.ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(BK.base, w: FontWeight.w800))),
                if (variant.isNotEmpty && variant != 'null') Text(variant, style: BK.t(BK.xs, color: BK.mute)),
                const SizedBox(height: 4),
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                  Text(BK.kwd(unit, s.ar), style: BK.t(BK.md, w: FontWeight.w900)),
                  if (old > 0) Text(old.toStringAsFixed(3), style: BK.t(BK.xs, color: BK.mute, deco: TextDecoration.lineThrough)),
                  if (disc > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: BK.yellow, borderRadius: BorderRadius.circular(99)),
                      child: Text('-$disc%', style: BK.t(10, w: FontWeight.w900)),
                    ),
                ]),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              GestureDetector(
                onTap: off ? null : () => run(id, () => cart.remove(id)),
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle),
                  child: Text('✕', style: BK.t(BK.xs, w: FontWeight.w900)),
                ),
              ),
              if (gc == null) const SizedBox(height: 8),
              if (gc == null)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  pill('+', off || (asInt(it['max']) > 0 && qty >= asInt(it['max'])) ? null : () => run(id, () => cart.change(id, true))),
                  SizedBox(width: 24, child: Text('$qty', textAlign: TextAlign.center, style: BK.t(BK.sm, w: FontWeight.w900))),
                  pill('−', off ? null : () => run(id, () => qty <= 1 ? cart.remove(id) : cart.change(id, false))),
                ]),
              ),
            ]),
          ]),
          if (gc != null) ...[
            // where the card goes, with «تعديل» back to the card page (the website's cart)
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: const Color(0xFFF3FAEA), borderRadius: BorderRadius.circular(BK.r(16))),
              child: Row(children: [
                Container(width: 36, height: 36, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.card_giftcard_rounded, size: 18, color: BK.ink)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${'${gc['mode']}' == 'self' ? s.t('لك', 'For you') : '${s.t('إلى ', 'To ')}${gc['to'] ?? ''}'} · \u2066+965 ${giftPhone('${gc['phone'] ?? ''}')}\u2069',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(BK.sm, w: FontWeight.w900)),
                    Text(s.t('ترسلها على واتساب بعد الدفع مباشرة', 'You send it on WhatsApp right after paying'), style: BK.t(BK.xs, color: BK.mute)),
                  ]),
                ),
                const SizedBox(width: 8),
                GestureDetector(onTap: off ? null : editCard, child: Text(s.t('تعديل', 'Edit'), style: BK.t(BK.sm, w: FontWeight.w900, deco: TextDecoration.underline))),
              ]),
            ),
          ],
          if (gc == null && ps.isNotEmpty && (cart.wraps.length > 1 || cart.gifting)) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final (k, pc) in ps.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [
                      Container(width: 20, height: 20, alignment: Alignment.center, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: Text('${k + 1}', style: BK.t(11, w: FontWeight.w900))),
                      _tag(asInt(pc['wrap_id']) > 0 ? '🎀 ${pc['wrap'] ?? ''}' : s.t('بدون تغليف', 'No wrapping'), asInt(pc['wrap_id']) > 0 ? BK.main : const Color(0xFFF5F5F5)),
                      if (pc['gift'] == true) _tag('💌 ${s.t('هدية', 'Gift')}', BK.yellow),
                      if (pc['gift'] == true && '${pc['msg'] ?? ''}'.isNotEmpty)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 200),
                          child: Text('“${pc['msg']}”', maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
                        ),
                      if (asDouble(pc['price']) > 0) Text('+${BK.kwd(asDouble(pc['price']), s.ar)}', style: BK.t(BK.xs, w: FontWeight.w900)),
                    ]),
                  ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: off ? null : () => editPieces(it),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: BK.line, width: 1.5)),
                    child: Text(s.t('تعديل التغليف والإهداء', 'Edit wrapping & gifting'), style: BK.t(BK.xs, w: FontWeight.w800)),
                  ),
                ),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _tag(String t, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: BK.t(BK.xs, w: FontWeight.w800)),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cart = context.watch<CartState>();
    final ask = !widget.tab && !reminded && !leaving && cart.items.isNotEmpty && BzApp.instance.feature('cart_reminder');
    if (cart.site == true) return _booo(context, s, cart, ask);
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
                                          style: const TextStyle(color: RColors.brownInk, fontWeight: FontWeight.w700, fontSize: 12.5, decoration: TextDecoration.underline)),
                                    ),
                                  ),
                              ],
                              const SizedBox(height: 10),
                              Row(children: [
                                Expanded(child: Text(money(line, s.ar), style: TX.price.copyWith(color: RColors.brownInk, fontSize: 14.5))),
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
