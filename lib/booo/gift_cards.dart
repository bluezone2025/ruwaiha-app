// BOOO «بطاقات الهدايا»: the website's card page (templates/booo/front/pages/gift_cards.blade.php) in the app: the design,
// the amount (or «قيمة أخرى»), for someone / for me, the WhatsApp number, then into the cart like a toy. The same
// rules and messages as the website; the store checks them again (POST /api/booo/gift-cards).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../config.dart';
import '../main.dart';
import '../screens/cart_screen.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'kit.dart';

/// One design of the card: its name and the two colours of its gradient.
class GiftDesign {
  final String key, ar, en;
  final Color from, to, ink;
  const GiftDesign(this.key, this.ar, this.en, this.from, this.to, this.ink);

  static Color _hex(dynamic v, Color fb) {
    final h = '${v ?? ''}'.replaceAll('#', '');
    final n = int.tryParse(h, radix: 16);
    return h.length == 6 && n != null ? Color(0xFF000000 | n) : fb;
  }

  factory GiftDesign.from(Map<String, dynamic> m) => GiftDesign('${m['key']}', '${m['ar'] ?? ''}', '${m['en'] ?? ''}', _hex(m['from'], const Color(0xFFDCEDC8)),
      _hex(m['to'], const Color(0xFFB9DD95)), _hex(m['ink'], const Color(0xFF1F1F1F)));

  /// The website's four, until the store answered.
  static const builtIn = [
    GiftDesign('bear', 'دبدوب بووو', 'booo bear', Color(0xFFDCEDC8), Color(0xFFB9DD95), Color(0xFF1F1F1F)),
    GiftDesign('party', 'حفلة', 'Party', Color(0xFFFFD1DC), Color(0xFFF8A6B8), Color(0xFF1F1F1F)),
    GiftDesign('sky', 'سماء', 'Sky', Color(0xFFCFE6FF), Color(0xFF9CC7F5), Color(0xFF1F1F1F)),
    GiftDesign('sun', 'شمس', 'Sunshine', Color(0xFFFFF1B8), Color(0xFFFFD966), Color(0xFF1F1F1F)),
  ];

  static GiftDesign of(List<GiftDesign> list, String key) => list.firstWhere((d) => d.key == key, orElse: () => list.isEmpty ? builtIn.first : list.first);
}

/// «10» / «12.5»: the amount without its trailing zeros (as the website's card).
String giftShort(double v) {
  var t = v.toStringAsFixed(3);
  if (t.contains('.')) t = t.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  return t;
}

/// «9724 4282»
String giftPhone(String d) => d.length > 4 ? '${d.substring(0, 4)} ${d.substring(4)}' : d;

/// One card as a picture (partials/booo/gift_card.blade.php): its colours, the ribbon and bow, the logo, «بطاقة هدية»,
/// the amount and «إلى · من». Sizes follow the card's width, as the website's (cqw).
class BoooGiftCardArt extends StatelessWidget {
  final GiftDesign design;
  final double amount;
  final String to, from;
  final String? code;
  const BoooGiftCardArt({super.key, required this.design, required this.amount, this.to = '', this.from = '', this.code});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return LayoutBuilder(builder: (_, c) {
      final w = c.maxWidth.isFinite ? c.maxWidth : 320.0;
      final h = w / 1.6;
      final q = w / 100; // 1cqw
      final ink = design.ink;
      TextStyle t(double size, FontWeight wt, {double o = 1}) => TextStyle(fontFamily: BK.font, fontSize: size, fontWeight: wt, color: ink.withValues(alpha: o), height: 1.25);
      return AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        width: w,
        height: h,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [design.from, design.to]),
          boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 44, offset: Offset(0, 22), spreadRadius: -22)],
        ),
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          PositionedDirectional(start: -.18 * w, top: -.30 * h, child: Container(width: .62 * w, height: .62 * w, decoration: const BoxDecoration(color: Color(0x47FFFFFF), shape: BoxShape.circle))),
          PositionedDirectional(end: .22 * w, top: 0, bottom: 0, width: .09 * w, child: const ColoredBox(color: Color(0xBFFFFFFF))),
          Positioned(left: 0, right: 0, top: .40 * h, height: .12 * h, child: const ColoredBox(color: Color(0xBFFFFFFF))),
          PositionedDirectional(
            end: (.22 + .045) * w - 9 * q,
            top: .46 * h - 9 * q,
            child: Text('🎀', style: TextStyle(fontSize: 18 * q, height: 1, shadows: const [Shadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 6))])),
          ),
          PositionedDirectional(
            start: .06 * w,
            top: .06 * h,
            width: .20 * w,
            height: .14 * h,
            child: NetImage('${AppConfig.siteUrl}/templates/booo/img/booo-logo.png', fit: BoxFit.contain),
          ),
          PositionedDirectional(
            start: .06 * w,
            top: .31 * h,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 2.6 * q, vertical: .6 * q),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.card_giftcard_rounded, size: 3.4 * q * 1.15, color: ink),
                SizedBox(width: q),
                Text(s.t('بطاقة هدية', 'Gift card'), style: t(3.4 * q, FontWeight.w900)),
              ]),
            ),
          ),
          if ((code ?? '').isNotEmpty)
            PositionedDirectional(
              start: .06 * w,
              top: .31 * h + 8 * q,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 2 * q, vertical: .4 * q),
                decoration: BoxDecoration(color: const Color(0xE6FFFFFF), borderRadius: BorderRadius.circular(2 * q)),
                child: Text(code!, textDirection: TextDirection.ltr, style: t(3.4 * q, FontWeight.w800).copyWith(fontFamily: 'monospace', letterSpacing: .3 * q)),
              ),
            ),
          PositionedDirectional(
            start: .06 * w,
            bottom: .22 * h,
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(giftShort(amount), style: t(13 * q, FontWeight.w900).copyWith(height: 1, letterSpacing: -.5)),
              SizedBox(width: 1.4 * q),
              Text(s.t('دينار كويتي', 'Kuwaiti dinar'), style: t(3.6 * q, FontWeight.w800, o: .75)),
            ]),
          ),
          PositionedDirectional(
            start: .06 * w,
            end: .36 * w,
            bottom: .07 * h,
            child: Text.rich(
              TextSpan(style: t(3.4 * q, FontWeight.w800), children: [
                TextSpan(text: '${s.t('إلى:', 'To:')} ', style: t(3.4 * q, FontWeight.w700, o: .7)),
                TextSpan(text: to.isEmpty ? s.t('اسم المُهدى إليه', 'Recipient') : to),
                const TextSpan(text: ' · '),
                TextSpan(text: '${s.t('من:', 'From:')} ', style: t(3.4 * q, FontWeight.w700, o: .7)),
                TextSpan(text: from.isEmpty ? s.t('اسمك', 'You') : from),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ]),
      );
    });
  }
}

/// Up to 8 digits, written «9724 4282» (the website's phone field).
class _PhoneFormat extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D+'), '');
    if (d.length > 8) d = d.substring(0, 8);
    final t = giftPhone(d);
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

/// The card page. [editId] opens a card already in the cart (the cart's «تعديل»).
class BoooGiftCardsScreen extends StatefulWidget {
  final int? editId;
  const BoooGiftCardsScreen({super.key, this.editId});
  @override
  State<BoooGiftCardsScreen> createState() => _BoooGiftCardsScreenState();
}

class _BoooGiftCardsScreenState extends State<BoooGiftCardsScreen> {
  static const _dark = Color(0xFF1F1F1F), _box = Color(0xFFF6FAF1), _boxLine = Color(0xFFE3EFD6), _focus = Color(0xFF9CCB6B);

  bool loading = true, sending = false, on = true;
  String? error;
  List<double> amounts = const [10, 15, 20, 25, 30, 40, 50, 75, 100];
  bool customOn = true;
  double min = 5, max = 250;
  int months = 12;
  List<GiftDesign> designs = GiftDesign.builtIn;

  /// The website's card pictures (one per amount), the blank one, and «مبلغ آخر»'s picture once drawn.
  Map<double, String> pics = {};
  String blank = '';
  String? customPic;
  Timer? _picT;
  String validAr = '', validEn = '';
  int? cartId;

  String mode = 'gift', design = 'bear';
  double amount = 10;
  bool custom = false;
  int faq = 0;
  final customCtl = TextEditingController(), toCtl = TextEditingController(), fromCtl = TextEditingController(), msgCtl = TextEditingController();
  final giftPhoneCtl = TextEditingController(), giftEmailCtl = TextEditingController(), selfPhoneCtl = TextEditingController(), selfEmailCtl = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final c in [toCtl, fromCtl, msgCtl]) {
      c.addListener(() => setState(() {}));
    }
    load();
  }

  @override
  void dispose() {
    _picT?.cancel();
    for (final c in [customCtl, toCtl, fromCtl, msgCtl, giftPhoneCtl, giftEmailCtl, selfPhoneCtl, selfEmailCtl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    final u = context.read<AppState>().user ?? {};
    try {
      final r = await ApiClient.instance.get('/booo/gift-cards${widget.editId != null ? '?edit=${widget.editId}' : ''}');
      final d = dig(r, ['data']);
      if (d is Map) {
        on = d['on'] != false;
        final a = d['amounts'];
        if (a is List && a.isNotEmpty) amounts = a.map((x) => asDouble(x)).where((x) => x > 0).toList();
        customOn = d['custom'] == true;
        min = asDouble(d['min']);
        max = asDouble(d['max']);
        months = asInt(d['months']) > 0 ? asInt(d['months']) : 12;
        for (final p in asList(d['pictures'])) {
          if ('${p['image'] ?? ''}'.startsWith('http')) pics[asDouble(p['amount'])] = '${p['image']}';
        }
        blank = '${d['blank'] ?? ''}';
        validAr = '${d['validity_ar'] ?? ''}';
        validEn = '${d['validity_en'] ?? ''}';
        final ds = asList(d['designs']);
        if (ds.isNotEmpty) designs = ds.map(GiftDesign.from).toList();
        amount = amounts.isNotEmpty ? amounts.first : min;
        fromCtl.text = '${d['name'] ?? u['name'] ?? ''}'.replaceAll('null', '');
        final line = d['line'];
        if (line is Map) {
          cartId = asInt(line['cart_id']);
          mode = '${line['mode']}' == 'self' ? 'self' : 'gift';
          design = '${line['design'] ?? 'bear'}';
          amount = asDouble(line['amount']);
          custom = customOn && !amounts.any((x) => (x - amount).abs() < .001);
          if (custom) {
            customCtl.text = giftShort(amount);
            _picFor(amount);
          }
          String v(String k) => '${line[k] ?? ''}' == 'null' ? '' : '${line[k] ?? ''}';
          if (mode == 'gift') {
            toCtl.text = v('to');
            giftPhoneCtl.text = giftPhone(v('phone'));
            giftEmailCtl.text = v('email');
            fromCtl.text = v('from');
            msgCtl.text = v('msg');
          } else {
            selfPhoneCtl.text = giftPhone(v('phone'));
            selfEmailCtl.text = v('email');
          }
        }
      }
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = '';
    }
    if (selfPhoneCtl.text.isEmpty) {
      final p = '${u['phone'] ?? ''}'.replaceAll(RegExp(r'\D+'), '');
      selfPhoneCtl.text = giftPhone(p.length > 8 ? p.substring(p.length - 8) : p);
    }
    if (selfEmailCtl.text.isEmpty) selfEmailCtl.text = '${u['email'] ?? ''}'.replaceAll('null', '');
    if (mounted) setState(() => loading = false);
  }

  /// «مبلغ آخر»: the store draws the card with that amount (halves only), as the website.
  void _picFor(double v) {
    _picT?.cancel();
    customPic = null;
    if (!(v >= min && v <= max) || (v * 2) % 1 != 0) return;
    _picT = Timer(const Duration(milliseconds: 450), () async {
      try {
        final r = await ApiClient.instance.get('/booo/gift-cards/picture', query: {'amount': giftShort(v)});
        final u = '${dig(r, ['data', 'image']) ?? ''}';
        if (mounted && u.startsWith('http') && (value - v).abs() < .001) setState(() => customPic = u);
      } catch (_) {}
    });
  }

  String get picture {
    if (custom) return customPic ?? blank;
    for (final e in pics.entries) {
      if ((e.key - amount).abs() < .001) return e.value;
    }
    return blank;
  }

  double get value => custom ? (double.tryParse(customCtl.text.trim().replaceAll(',', '.')) ?? 0) : amount;

  Future<void> submit() async {
    final s = context.read<AppState>();
    void bad(String m) => toast(context, m, error: true);
    final v = value;
    if (!(v >= min && v <= max)) return bad(s.t('القيمة من ${giftShort(min)} إلى ${giftShort(max)} د.ك', 'Value from ${giftShort(min)} to ${giftShort(max)} KWD'));
    final gift = mode == 'gift';
    if (gift && toCtl.text.trim().isEmpty) return bad(s.t('اكتب اسم من ستهديه', "Enter the recipient's name"));
    final d = (gift ? giftPhoneCtl : selfPhoneCtl).text.replaceAll(RegExp(r'\D+'), '');
    if (!RegExp(r'^[124569]\d{7}$').hasMatch(d)) return bad(s.t('اكتب رقم واتساب كويتي صحيح من 8 أرقام', 'Enter a valid 8-digit Kuwaiti WhatsApp number'));
    if (gift && fromCtl.text.trim().isEmpty) return bad(s.t('اكتب اسمك', 'Enter your name'));

    // «نرسل بطاقة الهدية إلى … على واتساب؟» (the number cannot change after paying)
    final yes = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x731F1F1F),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.chat_bubble_outline_rounded, color: BK.ink, size: 24),
            ),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(style: BK.t(19, w: FontWeight.w900, height: 1.5), children: [
                TextSpan(text: s.t('نرسل بطاقة الهدية إلى ', 'Send the gift card to ')),
                TextSpan(text: '\u2066+965 ${giftPhone(d)}\u2069'),
                TextSpan(text: s.t(' على واتساب؟', ' on WhatsApp?')),
              ]),
            ),
            const SizedBox(height: 6),
            Text(s.t('ما يمكن تغيير الرقم بعد الدفع.', 'The number cannot be changed after paying.'), style: BK.t(13, color: BK.mute)),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: BoooButton(onTap: () => Navigator.of(ctx).pop(true), child: Text(s.t('نعم، أرسلها هنا', 'Yes, send it here')))),
              const SizedBox(width: 10),
              Expanded(
                child: BoooButton(color: Colors.white, onTap: () => Navigator.of(ctx).pop(false), child: Text(s.t('تعديل', 'Edit'))),
              ),
            ]),
          ]),
        ),
      ),
    );
    if (yes != true || !mounted) return;

    setState(() => sending = true);
    try {
      final r = await ApiClient.instance.post('/booo/gift-cards', body: {
        'mode': mode,
        'amount': v,
        'recipient_phone': d,
        if (gift) 'recipient_name': toCtl.text.trim(),
        if (gift) 'sender_name': fromCtl.text.trim(),
        if (gift && msgCtl.text.trim().isNotEmpty) 'message': msgCtl.text.trim(),
        if ((gift ? giftEmailCtl : selfEmailCtl).text.trim().isNotEmpty) 'recipient_email': (gift ? giftEmailCtl : selfEmailCtl).text.trim(),
        if (cartId != null && cartId! > 0) 'cart_id': cartId,
      });
      if (!mounted) return;
      final cart = context.read<CartState>();
      await cart.refresh();
      if (!mounted) return;
      final msg = '${r is Map ? r['message'] ?? '' : ''}';
      if (msg.isNotEmpty) toast(context, msg, icon: Icons.card_giftcard_rounded);
      // as the website: on to the cart (back to it when the card was opened from there)
      if (cartId != null) {
        Navigator.of(context).pop(true);
      } else {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const CartScreen()));
      }
      return;
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذّرت الإضافة، حاول مرة أخرى', 'Could not add, try again'), error: true);
    }
    if (mounted) setState(() => sending = false);
  }

  InputDecoration _in(String hint, {Color fill = Colors.white, Color line = Colors.transparent}) => InputDecoration(
        hintText: hint,
        hintStyle: BK.t(14.5, w: FontWeight.w600, color: BK.mute),
        filled: true,
        fillColor: fill,
        isDense: true,
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: line, width: 1.5)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: _focus, width: 1.5)),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cur = s.t('د.ك', 'KWD');
    final gift = mode == 'gift';
    final v = value;

    Widget lbl(String t, {String? opt}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Expanded(child: Text(t, style: BK.t(15, w: FontWeight.w900))),
            if (opt != null) Text(opt, style: BK.t(12, w: FontWeight.w700, color: const Color(0xFF8A8A8A))),
          ]),
        );
    Widget hint(IconData i, String t) => Padding(
          padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
          child: Row(children: [Icon(i, size: 16, color: BK.mute), const SizedBox(width: 6), Expanded(child: Text(t, style: BK.t(12, color: BK.mute)))]),
        );
    Widget tel(TextEditingController c) => Container(
          height: 50,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: const BoxDecoration(border: Border(right: BorderSide(color: BK.line))),
                child: Text('+965', style: BK.t(14.5, w: FontWeight.w900)),
              ),
              Expanded(
                child: TextField(
                  controller: c,
                  keyboardType: TextInputType.number,
                  inputFormatters: [_PhoneFormat()],
                  style: BK.t(15, w: FontWeight.w800).copyWith(letterSpacing: .5),
                  decoration: InputDecoration(
                    hintText: '9876 4321',
                    hintStyle: BK.t(15, w: FontWeight.w600, color: BK.mute),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                ),
              ),
            ]),
          ),
        );
    Widget field(TextEditingController c, String h, {TextInputType? type, bool ltr = false, int maxLen = 60}) => TextField(
          controller: c,
          keyboardType: type,
          maxLength: maxLen,
          textDirection: ltr ? TextDirection.ltr : null,
          style: BK.t(14.5),
          decoration: _in(h),
        );

    Widget body() {
      if (!on || error != null) {
        return Padding(
          padding: const EdgeInsets.all(32),
          child: Text(error?.isNotEmpty == true ? error! : s.t('بطاقات الهدايا غير متاحة حالياً', 'Gift cards are not available now'), textAlign: TextAlign.center, style: BK.t(BK.base, color: BK.mute)),
        );
      }
      final validity = s.ar
          ? (validAr.isNotEmpty ? validAr : (months == 12 ? 'سنة' : '$months أشهر'))
          : (validEn.isNotEmpty ? validEn : (months == 12 ? 'a year' : '$months months'));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('بطاقة هدايا بووو', 'booo gift card'), style: BK.t(23, w: FontWeight.w900, height: 1.3)),
        const SizedBox(height: 6),
        Text(s.t('خلّهم يختارون اللعبة اللي يحبونها. توصلهم على واتساب، وصالحة لمدة $validity.', 'Let them pick the toy they love. Sent on WhatsApp, valid for $validity.'),
            style: BK.t(14, color: BK.mute)),
        const SizedBox(height: 16),
        // the store's card pictures, one per amount, and «مبلغ آخر» (the website's choices)
        LayoutBuilder(builder: (_, c) {
          final w = (c.maxWidth - 10) / 2;
          Widget tile(bool sel, Widget child, VoidCallback onTap) => GestureDetector(
                onTap: onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: w,
                  height: w / 1.6,
                  clipBehavior: Clip.antiAlias,
                  transform: Matrix4.translationValues(0, sel ? -2 : 0, 0),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6FAF1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: sel ? _dark : const Color(0xFFE6EEF7), width: sel ? 3 : 1.5),
                    boxShadow: sel ? const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -8)] : null,
                  ),
                  child: Stack(fit: StackFit.expand, children: [
                    child,
                    if (sel)
                      PositionedDirectional(
                        top: 6,
                        end: 6,
                        child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: _dark, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, size: 14, color: Colors.white)),
                      ),
                  ]),
                ),
              );
          return Wrap(spacing: 10, runSpacing: 10, children: [
            for (final a in amounts)
              tile(
                  !custom && (a - amount).abs() < .001,
                  pics[a] != null
                      ? NetImage(pics[a]!, fit: BoxFit.cover)
                      : Center(child: Text('${giftShort(a)} $cur', style: BK.t(18, w: FontWeight.w900))),
                  () => setState(() {
                        custom = false;
                        amount = a;
                      })),
            if (customOn)
              tile(
                  custom,
                  Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(width: 30, height: 30, decoration: BoxDecoration(color: BK.main, shape: BoxShape.circle), child: const Icon(Icons.add_rounded, size: 18, color: BK.ink)),
                    const SizedBox(height: 6),
                    Text(s.t('مبلغ آخر', 'Other amount'), style: BK.t(14, w: FontWeight.w900)),
                    Text(s.t('من ${giftShort(min)} إلى ${giftShort(max)} د.ك', 'From ${giftShort(min)} to ${giftShort(max)} KWD'), style: BK.t(11, w: FontWeight.w700, color: BK.mute)),
                  ]),
                  () => setState(() {
                        custom = true;
                        _picFor(value);
                      })),
          ]);
        }),
        if (custom) ...[
          const SizedBox(height: 10),
          TextField(
            controller: customCtl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: BK.t(14.5),
            onChanged: (_) => setState(() => _picFor(value)),
            decoration: _in(s.t('اكتب المبلغ بالدينار', 'Type the amount in KWD'), line: BK.line),
          ),
        ],
        const SizedBox(height: 10),
        Text(s.t('بالدينار الكويتي. تقدر تستخدم جزءاً منها وتحتفظ بالباقي.', 'In Kuwaiti dinar. Use part of it and keep the rest.'), style: BK.t(12.5, color: BK.mute)),
        const SizedBox(height: 18),
        Text.rich(TextSpan(children: [
          TextSpan(text: v.toStringAsFixed(3), style: BK.t(30, w: FontWeight.w900)),
          TextSpan(text: ' $cur', style: BK.t(15, w: FontWeight.w800)),
        ])),
        const SizedBox(height: 12),
        // the chosen card, and who it is for (the website's picture beside the form)
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: AspectRatio(
            aspectRatio: 1.6,
            child: picture.isNotEmpty
                ? NetImage(picture, fit: BoxFit.cover)
                : BoooGiftCardArt(design: GiftDesign.of(designs, design), amount: v, to: gift ? toCtl.text.trim() : '', from: gift ? fromCtl.text.trim() : ''),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          gift
              ? [
                  if (toCtl.text.trim().isNotEmpty) '${s.t('إلى ', 'To ')}${toCtl.text.trim()}',
                  if (fromCtl.text.trim().isNotEmpty) '${s.t('من ', 'From ')}${fromCtl.text.trim()}',
                ].join(' · ')
              : s.t('لك', 'For you'),
          textAlign: TextAlign.center,
          style: BK.t(13.5, w: FontWeight.w800, color: const Color(0xFF444444)),
        ),
        const SizedBox(height: 20),
        lbl(s.t('لمن الهدية؟', 'Who is the gift for?')),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: BK.line)),
          child: Row(children: [
            for (final (k, icon, t) in [('gift', Icons.card_giftcard_rounded, s.t('أرسلها كهدية', 'Send as a gift')), ('self', null, s.t('لي أنا', 'For me'))]) ...[
              if (k == 'self') const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => mode = k),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 44,
                    decoration: BoxDecoration(color: mode == k ? BK.main : Colors.transparent, borderRadius: BorderRadius.circular(13)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (icon != null) ...[Icon(icon, size: 18, color: mode == k ? _dark : BK.mute), const SizedBox(width: 6)],
                      Text(t, style: BK.t(14, w: FontWeight.w900, color: mode == k ? _dark : BK.mute)),
                    ]),
                  ),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: _box, borderRadius: BorderRadius.circular(22), border: Border.all(color: _boxLine)),
          child: gift
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(s.t('إلى', 'To'), style: BK.t(16, w: FontWeight.w900)),
                  const SizedBox(height: 10),
                  field(toCtl, s.t('اسمه', 'Their name')),
                  const SizedBox(height: 10),
                  tel(giftPhoneCtl),
                  hint(Icons.chat_bubble_outline_rounded, s.t('رقم الواتساب في الكويت. راح نرسل البطاقة عليه.', 'A Kuwaiti WhatsApp number. The card is sent to it.')),
                  const SizedBox(height: 10),
                  field(giftEmailCtl, s.t('إيميله (اختياري)', 'Their e-mail (optional)'), type: TextInputType.emailAddress, ltr: true, maxLen: 120),
                  Container(margin: const EdgeInsets.symmetric(vertical: 16), height: 1, color: const Color(0xFFD6E6C4)),
                  Text(s.t('من', 'From'), style: BK.t(16, w: FontWeight.w900)),
                  const SizedBox(height: 10),
                  field(fromCtl, s.t('اسمك', 'Your name')),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: Text(s.t('رسالتك', 'Your message'), style: BK.t(16, w: FontWeight.w900))),
                    Text(s.t('اختياري', 'optional'), style: BK.t(12, color: const Color(0xFF8A8A8A))),
                  ]),
                  const SizedBox(height: 10),
                  Stack(children: [
                    TextField(
                      controller: msgCtl,
                      maxLength: 200,
                      minLines: 4,
                      maxLines: 6,
                      style: BK.t(14),
                      decoration: _in(s.t('اكتب كلمة حلوة', 'Write something sweet')).copyWith(contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 26)),
                    ),
                    PositionedDirectional(end: 14, bottom: 8, child: Text('${msgCtl.text.length} / 200', style: BK.t(11, w: FontWeight.w800, color: const Color(0xFF9A9A9A)))),
                  ]),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(s.t('واتسابك', 'Your WhatsApp'), style: BK.t(16, w: FontWeight.w900)),
                  const SizedBox(height: 10),
                  tel(selfPhoneCtl),
                  hint(Icons.chat_bubble_outline_rounded, s.t('راح نرسل بطاقة الهدية على واتسابك.', 'We send the gift card to your WhatsApp.')),
                  const SizedBox(height: 10),
                  field(selfEmailCtl, s.t('إيميلك (اختياري)', 'Your e-mail (optional)'), type: TextInputType.emailAddress, ltr: true, maxLen: 120),
                ]),
        ),
        const SizedBox(height: 16),
        Material(
          color: _dark,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: sending ? null : submit,
            child: Container(
              height: 56,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 26, offset: Offset(0, 12), spreadRadius: -14)]),
              child: sending
                  ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.shopping_cart_outlined, size: 20, color: Colors.white),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${cartId != null ? s.t('حفظ التعديل', 'Save changes') : (gift ? s.t('أضف الهدية', 'Add the gift') : s.t('أضف إلى السلة', 'Add to cart'))} · ${v.toStringAsFixed(3)} $cur',
                          style: BK.t(16, w: FontWeight.w900, color: Colors.white),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ]),
            ),
          ),
        ),
        const SizedBox(height: 30),
        Container(height: 1, color: BK.line),
        const SizedBox(height: 20),
        Text(s.t('معلومات مهمة', 'Good to know'), style: BK.t(15, w: FontWeight.w900)),
        const SizedBox(height: 8),
        for (final t in [
          s.t('تُستخدم على كل ألعاب بووو. تقدر تستخدم جزءاً منها الآن وتحتفظ بالباقي.', 'Works on every booo toy. Use part of it now and keep the rest.'),
          s.t('صالحة لمدة $validity، ولا تُستبدل نقداً.', 'Valid for $validity and not exchangeable for cash.'),
          s.t('بعد الدفع تضغط «أرسل على واتساب» في صفحة الطلب، فتوصل البطاقة برمزها فوراً.', 'After paying, tap «Send on WhatsApp» on the order page and the card arrives with its code at once.'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 7, height: 7, margin: const EdgeInsets.only(top: 8), decoration: const BoxDecoration(color: _focus, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(child: Text(t, style: BK.t(13.5, color: const Color(0xFF444444), height: 1.6))),
            ]),
          ),
        const SizedBox(height: 16),
        Container(height: 1, color: BK.line),
        const SizedBox(height: 18),
        Text(s.t('أسئلة شائعة', 'FAQ'), style: BK.t(15, w: FontWeight.w900)),
        for (final (i, q) in [
          (s.t('كيف يستخدم المُهدى إليه البطاقة؟', 'How is the card used?'),
              s.t('يفتح رابط البطاقة ويختار ألعابه، وفي صفحة إتمام الطلب يكتب رمز البطاقة في خانة «بطاقة هدية» فيُخصم المبلغ من طلبه.',
                  'They open the card link, pick their toys, and at checkout type the card code in «Gift card»: the amount comes off the order.')),
          (s.t('إذا كان طلبه أقل من قيمة البطاقة؟', 'What if the order costs less than the card?'),
              s.t('يبقى الباقي في البطاقة لطلب قادم حتى تنتهي صلاحيتها. وإذا كان طلبه أكثر يدفع الفرق بأي طريقة دفع.',
                  'The rest stays on the card for another order. If the order costs more, the difference is paid with any payment method.')),
          (s.t('هل يمكن استرداد قيمتها نقداً؟', 'Can it be exchanged for cash?'),
              s.t('لا، البطاقة تُستخدم للشراء من بووو فقط ولا تُستبدل نقداً.', 'No, the card is for shopping at booo and cannot be exchanged for cash.')),
        ].indexed)
          Container(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: BK.line))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => faq = faq == i ? -1 : i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(children: [
                    Icon(faq == i ? Icons.arrow_drop_down_rounded : (s.ar ? Icons.arrow_left_rounded : Icons.arrow_right_rounded), size: 20, color: BK.ink),
                    Expanded(child: Text(q.$1, style: BK.t(14, w: FontWeight.w900))),
                  ]),
                ),
              ),
              if (faq == i) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(q.$2, style: BK.t(13, color: BK.mute, w: FontWeight.w600, height: 1.8))),
            ]),
          ),
      ]);
    }

    return Scaffold(
      backgroundColor: BK.bg,
      appBar: const BrandHeader(showBack: true),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 22, 16, 40), children: [body()]),
    );
  }
}

/// The cards an order bought (the website's invoice: «بطاقات الهدايا في طلبك»): send each one on WhatsApp, or open it.
class BoooOrderGiftCards extends StatelessWidget {
  final List<Map<String, dynamic>> cards;
  final Future<void> Function(String url) open;
  const BoooOrderGiftCards({super.key, required this.cards, required this.open});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BK.box(border: const Color(0xFFCFE6B4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.card_giftcard_rounded, size: 20, color: BK.ink),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('بطاقات الهدايا في طلبك', 'Gift cards in your order'), style: BK.t(BK.lg, w: FontWeight.w900))),
        ]),
        const SizedBox(height: 12),
        for (final c in cards)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: const Color(0xFFF7FBF2), borderRadius: BorderRadius.circular(BK.r(16))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if ('${c['image'] ?? ''}'.startsWith('http')) ...[
                ClipRRect(borderRadius: BorderRadius.circular(12), child: AspectRatio(aspectRatio: 1.6, child: NetImage('${c['image']}', fit: BoxFit.cover))),
                const SizedBox(height: 10),
              ],
              Text.rich(TextSpan(style: BK.t(BK.sm, w: FontWeight.w900), children: [
                TextSpan(text: '${BK.kwd(asDouble(c['amount']), s.ar)} · '),
                TextSpan(text: '${c['mode']}' == 'self' ? s.t('لك', 'For you') : '${s.t('إلى ', 'To ')}${c['to'] ?? ''}'),
                TextSpan(text: ' · \u2066+965 ${giftPhone('${c['phone'] ?? ''}')}\u2069'),
              ])),
              const SizedBox(height: 2),
              Text(
                '${c['link'] ?? ''}'.isNotEmpty ? s.t('جاهزة — اضغط «أرسل على واتساب» لتصل', 'Ready — tap «Send on WhatsApp» to deliver it') : s.t('تُفعّل بعد إتمام الدفع', 'Activates once the payment is complete'),
                style: BK.t(BK.xs, color: BK.mute),
              ),
              if ('${c['link'] ?? ''}'.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: BoooButton(
                      color: const Color(0xFF25D366),
                      onTap: () => open('${c['whatsapp']}'),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.chat_rounded, size: 18, color: Colors.white),
                        const SizedBox(width: 6),
                        Flexible(child: Text(s.t('أرسل على واتساب', 'Send on WhatsApp'), style: BK.t(BK.sm, w: FontWeight.w800, color: Colors.white))),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: BoooButton(color: Colors.white, onTap: () => open('${c['link']}'), child: Text(s.t('عرض البطاقة', 'View card')))),
                ]),
              ],
            ]),
          ),
      ]),
    );
  }
}
