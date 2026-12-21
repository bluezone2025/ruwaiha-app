// BOOO: the Booo website's order invoice (partials/order-invoice.blade.php): received, number, date,
// status and payment, the customer, delivery and gift recipient, the toys and the totals.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'gift_cards.dart';
import 'kit.dart';

/// Loads an order and shows it as the website's invoice.
class BoooInvoiceScreen extends StatefulWidget {
  final int orderId;

  /// Opened right after placing the order (no back arrow, «متابعة التسوق» goes home).
  final bool done;
  final bool failed;
  const BoooInvoiceScreen({super.key, required this.orderId, this.done = false, this.failed = false});
  @override
  State<BoooInvoiceScreen> createState() => _BoooInvoiceScreenState();
}

class _BoooInvoiceScreenState extends State<BoooInvoiceScreen> {
  Map<String, dynamic>? order;
  List<Map<String, dynamic>> cards = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await ApiClient.instance.get('/order/${widget.orderId}');
      final o = dig(r, ['data', 'order']);
      if (o is Map) order = Map<String, dynamic>.from(o);
      cards = asList(dig(r, ['data', 'gift_cards']));
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final o = order;
    void home() => Navigator.of(context).popUntil((r) => r.isFirst);
    return PopScope(
      canPop: !widget.done,
      onPopInvokedWithResult: (did, _) {
        if (!did) home();
      },
      child: Scaffold(
        backgroundColor: BK.bg,
        appBar: BrandHeader(showBack: !widget.done, title: widget.done ? null : '${s.t('فاتورة الطلب', 'Order invoice')} #${widget.orderId}'),
        body: loading
            ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
            : ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 32), children: [
                if (widget.failed) _failed(s) else if (o == null) _simple(s) else ..._invoice(s, o),
                const SizedBox(height: 20),
                BoooButton(onTap: home, child: Text(s.t('متابعة التسوق', 'Continue shopping'))),
              ]),
      ),
    );
  }

  Widget _failed(AppState s) => Container(
        padding: const EdgeInsets.all(28),
        decoration: BK.box(),
        child: Column(children: [
          Container(width: 72, height: 72, decoration: const BoxDecoration(color: BK.yellow, shape: BoxShape.circle), child: const Icon(Icons.error_outline_rounded, size: 40, color: BK.ink)),
          const SizedBox(height: 16),
          Text(s.t('لم تكتمل عملية الدفع', 'The payment was not completed'), textAlign: TextAlign.center, style: BK.t(BK.xl, w: FontWeight.w900)),
          const SizedBox(height: 8),
          if (widget.orderId > 0) Text('${s.t('رقم الطلب', 'Order number')} #${widget.orderId}', style: BK.t(BK.sm, color: BK.mute)),
          const SizedBox(height: 6),
          Text(s.t('يمكنك المحاولة مرة أخرى أو التواصل معنا.', 'You can try again or contact us.'), textAlign: TextAlign.center, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600)),
        ]),
      );

  Widget _simple(AppState s) => Container(
        padding: const EdgeInsets.all(28),
        decoration: BK.box(),
        child: Column(children: [
          Container(width: 72, height: 72, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, size: 42, color: BK.ink)),
          const SizedBox(height: 16),
          Text(s.t('تم استلام طلبك', 'Your order is received'), textAlign: TextAlign.center, style: BK.t(BK.xl, w: FontWeight.w900)),
          const SizedBox(height: 8),
          if (widget.orderId > 0) Text('${s.t('رقم الطلب', 'Order number')} #${widget.orderId}', style: BK.t(BK.sm, color: BK.mute)),
        ]),
      );

  List<Widget> _invoice(AppState s, Map<String, dynamic> o) {
    const st = {
      'pending': ['قيد الانتظار', 'Pending', 'y'],
      'in_process': ['قيد التجهيز', 'Being prepared', 'g'],
      'shipped': ['قيد التوصيل', 'Out for delivery', 'g'],
      'delivered': ['تم التوصيل', 'Delivered', 'w'],
      'cancelled': ['ملغي', 'Cancelled', 'g'],
    };
    final m = st['${o['status'] ?? ''}'];
    final status = m == null ? '${o['status_in_language'] ?? o['status'] ?? ''}' : (s.ar ? m[0] : m[1]);
    final paid = '${o['payment_status'] ?? ''}' == 'paid';
    final cash = '${o['payment_method'] ?? ''}'.contains('cash');
    final payState = paid ? s.t('مدفوع', 'Paid') : (cash ? s.t('الدفع عند الاستلام', 'Cash on delivery') : s.t('بانتظار الدفع', 'Awaiting payment'));
    final gift = o['gift_send'] == true || o['gift_send'] == 1 || '${o['gift_send']}' == '1';
    final when = '${o['created_at'] ?? ''}'.replaceAll('T', ' ');
    final items = asList(o['items']);
    final ship = asDouble(o['shipping_cost']);
    final wrap = asDouble(o['gift_wrap_price']);
    final disc = asDouble(o['discount']);
    final loyalty = asDouble(o['loyalty_discount']);
    final gcPaid = asDouble(o['gift_card_amount']);
    final sub = asDouble(o['subtotal']) > 0 ? asDouble(o['subtotal']) : items.fold<double>(0, (a, it) => a + asDouble(it['price']) * asInt(it['quantity']));

    Widget pill(String t, Color bg) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: bg == Colors.white ? Border.all(color: BK.line) : null),
          child: Text(t, style: BK.t(BK.xs, w: FontWeight.w900)),
        );
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600)),
            const SizedBox(width: 12),
            Expanded(child: Text(v, textAlign: TextAlign.end, style: BK.t(BK.sm, w: FontWeight.w800))),
          ]),
        );
    Widget card(String title, List<Widget> children, {Color? tint}) => Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(20),
          decoration: BK.box(color: tint ?? Colors.white),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: BK.t(BK.md, w: FontWeight.w900)),
            const SizedBox(height: 14),
            ...children,
          ]),
        );

    return [
      // ✓ received
      Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(24),
        decoration: BK.box(),
        child: Column(children: [
          Container(width: 64, height: 64, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, size: 38, color: BK.ink)),
          const SizedBox(height: 14),
          Text(s.t('تم استلام طلبك', 'Your order is received'), style: BK.t(BK.xl, w: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('${s.t('رقم الطلب', 'Order number')} #${o['id']}', style: BK.t(BK.base, w: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(when.length > 16 ? when.substring(0, 16) : when, style: BK.t(BK.xs, color: BK.mute)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
            pill(status, m == null || m[2] == 'w' ? Colors.white : (m[2] == 'y' ? BK.yellow : BK.main)),
            pill(payState, paid ? BK.main : BK.yellow),
            pill(gift ? '🎁 ${s.t('طلب هدية', 'Gift order')}' : s.t('طلب شخصي', 'Personal order'), Colors.white),
          ]),
        ]),
      ),
      if (cards.isNotEmpty) BoooOrderGiftCards(cards: cards, open: (u) async {
        if (u.startsWith('http')) await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
      }),
      card(s.t('العميل', 'Customer'), [
        if ('${o['name'] ?? ''}'.isNotEmpty) row(s.t('الاسم', 'Name'), '${o['name']}'),
        if ('${o['phone'] ?? ''}'.isNotEmpty) row(s.t('الهاتف', 'Phone'), '${o['phone']}'),
        if ('${o['email'] ?? ''}'.isNotEmpty && '${o['email']}' != 'null') row(s.t('البريد', 'Email'), '${o['email']}'),
        if (!gift && '${o['address'] ?? ''}'.isNotEmpty) row(s.t('العنوان', 'Address'), '${o['address']}'),
        row(s.t('الدفع', 'Payment'), '${o['payment_method_in_language'] ?? o['payment_method'] ?? ''}'),
      ]),
      if (gift)
        card('🎁 ${s.t('تفاصيل مستلم الهدية', 'Gift recipient')}', [
          row(s.t('المستلم', 'Recipient'), '${o['gift_recipient_name'] ?? ''}'),
          row(s.t('هاتف المستلم', 'Recipient phone'), '${o['gift_recipient_phone'] ?? ''}'),
          if ('${o['address'] ?? ''}'.isNotEmpty) row(s.t('العنوان', 'Address'), '${o['address']}'),
          if ('${o['gift_message'] ?? ''}'.isNotEmpty && '${o['gift_message']}' != 'null') row(s.t('نص البطاقة:', 'Card words:'), '${o['gift_message']}'),
        ]),
      card(s.t('المنتجات', 'Products'), [
        for (final it in items)
          Builder(builder: (_) {
            final p = Product(it['product'] is Map ? Map<String, dynamic>.from(it['product']) : <String, dynamic>{});
            final q = asInt(it['quantity']);
            final price = asDouble(it['price']);
            final v = '${it['variant_label'] ?? ''}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                Container(width: 56, height: 56, clipBehavior: Clip.antiAlias, decoration: BoxDecoration(borderRadius: BorderRadius.circular(BK.r(14)), border: Border.all(color: BK.line)), child: NetImage(p.image)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: BK.t(BK.sm, w: FontWeight.w800)),
                    if (v.isNotEmpty && v != 'null') Text(v, style: BK.t(BK.xs, color: BK.mute)),
                    Text('$q × ${BK.kwd(price, s.ar)}', style: BK.t(BK.xs, color: BK.mute)),
                  ]),
                ),
                Text(BK.kwd(price * q, s.ar), style: BK.t(BK.sm, w: FontWeight.w900)),
              ]),
            );
          }),
        Container(
          padding: const EdgeInsets.only(top: 12),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
          child: Column(children: [
            row(s.t('المجموع الفرعي', 'Subtotal'), BK.kwd(sub, s.ar)),
            row(s.t('التوصيل', 'Delivery'), ship > 0 ? BK.kwd(ship, s.ar) : s.t('مجاناً', 'Free')),
            if (wrap > 0) row(s.t('التغليف', 'Wrapping'), BK.kwd(wrap, s.ar)),
            if (disc > 0) row('${s.t('الخصم', 'Discount')}${'${o['coupon_code'] ?? ''}'.isNotEmpty && '${o['coupon_code']}' != 'null' ? ' (${o['coupon_code']})' : ''}', '-${BK.kwd(disc, s.ar)}'),
            if (loyalty > 0) row(s.t('خصم النقاط', 'Points discount'), '-${BK.kwd(loyalty, s.ar)}'),
            if (gcPaid > 0) row('${s.t('بطاقة الهدية', 'Gift card')} (${o['gift_card_code'] ?? ''})', '-${BK.kwd(gcPaid, s.ar)}'),
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
              child: Row(children: [
                Expanded(child: Text(s.t('الإجمالي', 'Total'), style: BK.t(BK.lg, w: FontWeight.w900))),
                Text(BK.kwd(asDouble(o['total']), s.ar), style: BK.t(BK.xl, w: FontWeight.w900)),
              ]),
            ),
          ]),
        ),
      ]),
      Text(s.t('شكراً لتسوقك من بووو، نتمنى لأطفالكم وقتاً سعيداً', 'Thank you for shopping at booo, have a happy time'), textAlign: TextAlign.center, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w700)),
    ];
  }
}
