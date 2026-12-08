import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'payment_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), phone = TextEditingController(), email = TextEditingController();
  final block = TextEditingController(), street = TextEditingController(), avenue = TextEditingController(), house = TextEditingController(), notes = TextEditingController();
  final coupon = TextEditingController();

  /// The website's own checkout (Booo): deliver to me / send as a gift, places with each area's
  /// delivery price, free delivery, the same-day line and the store's payment methods.
  bool site = false, giftMode = false, gifting = false;
  Map<String, dynamic> places = {};
  String country = '';
  double freeOver = 0;
  String cutoff = '';
  List<String> methods = [];
  double _sub = 0;   // the bag's subtotal, for the delivery price (free over the store's amount)
  final floor = TextEditingController(), rName = TextEditingController(), rPhone = TextEditingController();

  List<Map<String, dynamic>> cities = [];
  List<Map<String, dynamic>> regions = [];
  List<Map<String, dynamic>> deliveryTypes = [];
  int? cityId, regionId;
  String? deliveryType;
  double regionShipping = 0;
  bool useDeliveryTypes = false;
  double discount = 0;
  String? appliedCoupon;
  String payment = AppConfig.onlinePayment ? 'online' : 'cash';
  bool loading = true, sending = false;

  @override
  void initState() {
    super.initState();
    final u = context.read<AppState>().user ?? {};
    name.text = '${u['name'] ?? ''}';
    phone.text = '${u['phone'] ?? ''}';
    email.text = '${u['email'] ?? ''}';
    load();
    // the discount code typed in the cart (website's cart) carries on here
    final code = context.read<CartState>().coupon;
    if (code.isNotEmpty) {
      coupon.text = code;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) applyCoupon();
      });
    }
  }

  @override
  void dispose() {
    for (final c in [name, phone, email, block, street, avenue, house, notes, coupon, floor, rName, rPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    final api = ApiClient.instance;
    try {
      final p = await SharedPreferences.getInstance();
      if (name.text.isEmpty) name.text = p.getString('co_name') ?? '';
      if (phone.text.isEmpty) phone.text = p.getString('co_phone') ?? '';
      block.text = p.getString('co_block') ?? '';
      street.text = p.getString('co_street') ?? '';
      avenue.text = p.getString('co_avenue') ?? '';
      house.text = p.getString('co_house') ?? '';
    } catch (_) {}
    if (context.read<CartState>().site == true) {
      try {
        final r = await api.get('/booo/checkout');
        final pl = dig(r, ['data', 'places']);
        if (pl is Map && pl.isNotEmpty) {
          places = Map<String, dynamic>.from(pl);
          country = places.keys.first;
          site = true;
          freeOver = asDouble(dig(r, ['data', 'free_over']));
          final c = dig(r, ['data', 'cutoff']);
          cutoff = c is Map ? '${c['text'] ?? ''}' : '';
          final pm = dig(r, ['data', 'payment_methods']);
          methods = pm is List ? pm.map((e) => '$e').toList() : <String>[];
          gifting = dig(r, ['data', 'gifting']) == true;
          if (methods.isNotEmpty && !methods.contains(payment == 'online' ? 'myfatoorah' : 'cash')) payment = methods.contains('myfatoorah') ? 'online' : 'cash';
        }
      } catch (_) {}
    }
    if (!site) {
      try {
        final r = await api.get('/shipping/cities');
        cities = asList(dig(r, ['data', 'cities']));
      } catch (_) {}
    }
    try {
      final r = await api.get('/deliver/types');
      deliveryTypes = asList(dig(r, ['data', 'deliveryTypes']));
      final dt = dig(r, ['data', 'delivery_type']);
      if (dt is String && dt.isNotEmpty) deliveryType = dt;
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  String cityName(Map<String, dynamic> c, bool ar) =>
      '${(ar ? (c['city_ar'] ?? c['name_ar'] ?? c['title_ar']) : (c['city_en'] ?? c['name_en'] ?? c['title_en'])) ?? c['city'] ?? c['name'] ?? ''}';

  Future<void> pickCity(int? id) async {
    setState(() {
      cityId = id;
      regionId = null;
      regions = [];
      regionShipping = 0;
    });
    if (id == null) return;
    try {
      final r = await ApiClient.instance.get('/regions/$id');
      regions = asList(dig(r, ['data', 'regions']));
      final sc = dig(r, ['data', 'shipping_cost']);
      regionShipping = sc is Map ? (sc.values.isEmpty ? 0 : asDouble(sc.values.first)) : asDouble(sc);
      useDeliveryTypes = dig(r, ['data', 'use_delivery_types']) == true || dig(r, ['data', 'use_delivery_types']) == 1;
    } catch (_) {}
    if (mounted) setState(() {});
  }

  List<Map<String, dynamic>> get siteCities {
    final c = places[country];
    return c is Map ? asList(c['cities']) : const [];
  }

  List<Map<String, dynamic>> get siteAreas {
    final c = siteCities.firstWhere((x) => asInt(x['id']) == cityId, orElse: () => {});
    return asList(c['areas']);
  }

  double siteFee(double subtotal) {
    final a = siteAreas.firstWhere((x) => asInt(x['id']) == regionId, orElse: () => {});
    if (a.isEmpty) return 0;
    final c = places[country];
    final free = c is Map && c['free'] == true && freeOver > 0 && subtotal - discount >= freeOver;
    return free ? 0 : asDouble(a['fee']);
  }

  double get shipping {
    if (site) return siteFee(_sub);
    if (useDeliveryTypes && deliveryType != null) {
      final t = deliveryTypes.firstWhere((e) => '${e['value']}' == deliveryType, orElse: () => {});
      if (t.isNotEmpty) return asDouble(t['cost']);
    }
    final reg = regions.firstWhere((e) => asInt(e['id']) == regionId, orElse: () => {});
    final rc = asDouble(reg['shipping_cost'] ?? reg['cost'] ?? reg['price']);
    return rc > 0 ? rc : regionShipping;
  }

  Future<void> applyCoupon() async {
    final s = context.read<AppState>();
    final code = coupon.text.trim();
    if (code.isEmpty) return;
    try {
      final r = await ApiClient.instance.post('/apply/coupon', body: {'coupon_code': code});
      final c = r is Map ? r['coupon'] : null;
      setState(() {
        discount = asDouble(c is Map ? c['discount_value'] : 0);
        appliedCoupon = code;
      });
      if (mounted) toast(context, '${r is Map ? r['message'] ?? '' : ''}'.isEmpty ? s.t('تم تطبيق الكوبون', 'Coupon applied') : '${r['message']}');
    } on ApiException catch (e) {
      setState(() {
        discount = 0;
        appliedCoupon = null;
      });
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> placeOrder() async {
    final s = context.read<AppState>();
    if (!form.currentState!.validate()) return;
    if (site && (cityId == null || regionId == null)) {
      toast(context, cityId == null ? s.t('اختر المحافظة', 'Choose the governorate') : s.t('اختر المنطقة', 'Choose the area'), error: true);
      return;
    }
    if (site && giftMode && (rName.text.trim().isEmpty || rPhone.text.replaceAll(RegExp(r'[^0-9]'), '').length < 8)) {
      toast(context, s.t('اكتب اسم المُهدى إليه ورقم هاتفه', 'Enter the recipient\'s name and phone'), error: true);
      return;
    }
    if (cities.isNotEmpty && cityId == null) {
      toast(context, s.t('اختر المحافظة', 'Choose the governorate'), error: true);
      return;
    }
    if (regions.isNotEmpty && regionId == null) {
      toast(context, s.t('اختر المنطقة', 'Choose the area'), error: true);
      return;
    }
    setState(() => sending = true);
    final reg = site
        ? siteAreas.firstWhere((e) => asInt(e['id']) == regionId, orElse: () => {})
        : regions.firstWhere((e) => asInt(e['id']) == regionId, orElse: () => {});
    final address = [
      if (block.text.trim().isNotEmpty) '${s.t('قطعة', 'Block')} ${block.text.trim()}',
      if (street.text.trim().isNotEmpty) '${s.t('شارع', 'Street')} ${street.text.trim()}',
      if (avenue.text.trim().isNotEmpty) '${s.t('جادة', 'Avenue')} ${avenue.text.trim()}',
      if (house.text.trim().isNotEmpty) '${s.t('منزل', 'House')} ${house.text.trim()}',
      if (floor.text.trim().isNotEmpty) '${s.t('الدور / الشقة', 'Floor / flat')} ${floor.text.trim()}',
      if (notes.text.trim().isNotEmpty) notes.text.trim(),
    ].join(' - ');
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('co_name', name.text.trim());
      await p.setString('co_phone', phone.text.trim());
      await p.setString('co_block', block.text.trim());
      await p.setString('co_street', street.text.trim());
      await p.setString('co_avenue', avenue.text.trim());
      await p.setString('co_house', house.text.trim());
    } catch (_) {}
    try {
      final r = await ApiClient.instance.post('/create/order', body: {
        'name': name.text.trim(),
        'phone': phone.text.trim(),
        if (email.text.trim().isNotEmpty) 'email': email.text.trim(),
        'shipping_city': cityId,
        'region_id': regionId,
        'region': site ? block.text.trim() : '${(s.ar ? reg['title_ar'] ?? reg['name_ar'] : reg['title_en'] ?? reg['name_en']) ?? reg['name'] ?? ''}',
        if (site) 'delivery_method': giftMode ? 'gift' : 'deliver',
        if (site && giftMode) 'gift_recipient_name': rName.text.trim(),
        if (site && giftMode) 'gift_recipient_phone': rPhone.text.replaceAll(RegExp(r'[^0-9]'), ''),
        'street': street.text.trim(),
        'house': house.text.trim(),
        'address': address,
        'notes': notes.text.trim(),
        if (deliveryType != null) 'delivery_type': deliveryType,
        if (appliedCoupon != null) 'coupon_code': appliedCoupon,
        'payment_method': payment,
      });
      if (!mounted) return;
      await PaymentFlow.afterOrderCreated(context, r, online: payment != 'cash');
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذر إرسال الطلب، حاول مرة أخرى', 'Could not place the order, try again'), error: true);
    }
    if (mounted) setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cart = context.watch<CartState>();
    _sub = cart.subtotal;
    final total = (cart.subtotal - discount + shipping).clamp(0, double.infinity).toDouble() + (site ? cart.wrapFee : 0);
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: s.t('إتمام الطلب', 'Checkout')),
      body: loading
          ? const Loading()
          : Form(
              key: form,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (site && gifting)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(value: false, label: Text(s.t('التوصيل إليّ', 'Deliver to me')), icon: const Icon(Icons.home_outlined)),
                        ButtonSegment(value: true, label: Text(s.t('إرسال كهدية', 'Send as a gift')), icon: const Icon(Icons.card_giftcard_outlined)),
                      ],
                      selected: {giftMode},
                      onSelectionChanged: (v) => setState(() => giftMode = v.first),
                    ),
                  ),
                if (site && cutoff.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: RColors.sandSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: RColors.line)),
                    child: Row(children: [
                      const Icon(Icons.local_shipping_outlined, size: 20, color: RColors.brown),
                      const SizedBox(width: 8),
                      Expanded(child: Text(cutoff, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5))),
                    ]),
                  ),
                if (site && giftMode)
                  _Box(title: s.t('المُهدى إليه', 'Recipient'), children: [
                    TextFormField(controller: rName, decoration: field(s.t('اسم المُهدى إليه', 'Recipient name'), icon: Icons.card_giftcard_outlined)),
                    const SizedBox(height: 10),
                    TextFormField(controller: rPhone, keyboardType: TextInputType.phone, decoration: field(s.t('رقم هاتف المُهدى إليه', 'Recipient phone'), icon: Icons.phone_outlined)),
                  ]),
                _Box(title: site ? s.t('بياناتك', 'Your details') : s.t('بيانات التواصل', 'Contact'), children: [
                  TextFormField(controller: name, decoration: field(s.t('الاسم', 'Name'), icon: Icons.person_outline), validator: (v) => (v ?? '').trim().isEmpty ? s.t('مطلوب', 'Required') : null),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: field(s.t('رقم الهاتف', 'Phone'), icon: Icons.phone_outlined),
                    validator: (v) => (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length < 8 ? s.t('أدخل رقم هاتف صحيح', 'Enter a valid phone number') : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(controller: email, keyboardType: TextInputType.emailAddress, decoration: field(s.t('البريد الإلكتروني (اختياري)', 'Email (optional)'), icon: Icons.mail_outline)),
                ]),
                _Box(title: site && giftMode ? s.t('عنوان المُهدى إليه', 'Recipient address') : s.t('عنوان التوصيل', 'Delivery address'), children: [
                  if (site && places.length > 1) ...[
                    DropdownButtonFormField<String>(
                      value: country,
                      isExpanded: true,
                      decoration: field(s.t('الدولة', 'Country')),
                      items: places.entries.map((e) => DropdownMenuItem(value: e.key, child: Text('${(e.value as Map)['flag'] ?? ''} ${(e.value as Map)['name'] ?? e.key}'))).toList(),
                      onChanged: (v) => setState(() {
                        country = v ?? country;
                        cityId = null;
                        regionId = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (site) ...[
                    DropdownButtonFormField<int>(
                      value: cityId,
                      isExpanded: true,
                      decoration: field(s.t('المحافظة', 'Governorate')),
                      items: siteCities.map((c) => DropdownMenuItem(value: asInt(c['id']), child: Text('${c['name'] ?? ''}'))).toList(),
                      onChanged: (v) => setState(() {
                        cityId = v;
                        regionId = null;
                      }),
                    ),
                    if (cityId != null) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: regionId,
                        isExpanded: true,
                        decoration: field(s.t('المنطقة', 'Area')),
                        items: siteAreas
                            .map((a) => DropdownMenuItem(value: asInt(a['id']), child: Text('${a['name'] ?? ''} (${money(asDouble(a['fee']), s.ar)})')))
                            .toList(),
                        onChanged: (v) => setState(() => regionId = v),
                      ),
                    ],
                  ],
                  if (!site && cities.isNotEmpty)
                    DropdownButtonFormField<int>(
                      value: cityId,
                      isExpanded: true,
                      decoration: field(s.t('المحافظة', 'Governorate')),
                      items: cities.map((c) => DropdownMenuItem(value: asInt(c['id']), child: Text(cityName(c, s.ar)))).toList(),
                      onChanged: pickCity,
                    ),
                  if (regions.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      value: regionId,
                      isExpanded: true,
                      decoration: field(s.t('المنطقة', 'Area')),
                      items: regions
                          .map((r) => DropdownMenuItem(
                                value: asInt(r['id']),
                                child: Text('${(s.ar ? r['title_ar'] ?? r['name_ar'] : r['title_en'] ?? r['name_en']) ?? r['name'] ?? ''}'),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => regionId = v),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: TextFormField(controller: block, decoration: field(s.t('القطعة', 'Block')), validator: (v) => (v ?? '').trim().isEmpty ? s.t('مطلوب', 'Required') : null)),
                    const SizedBox(width: 10),
                    Expanded(child: TextFormField(controller: street, decoration: field(s.t('الشارع', 'Street')), validator: (v) => (v ?? '').trim().isEmpty ? s.t('مطلوب', 'Required') : null)),
                  ]),
                  const SizedBox(height: 10),
                  if (site) ...[
                    TextFormField(controller: floor, decoration: field(s.t('الدور / الشقة (اختياري)', 'Floor / flat (optional)'))),
                    const SizedBox(height: 10),
                  ],
                  Row(children: [
                    Expanded(child: TextFormField(controller: avenue, decoration: field(s.t('الجادة (اختياري)', 'Avenue (optional)')))),
                    const SizedBox(width: 10),
                    Expanded(child: TextFormField(controller: house, decoration: field(s.t('المنزل', 'House')), validator: (v) => (v ?? '').trim().isEmpty ? s.t('مطلوب', 'Required') : null)),
                  ]),
                  const SizedBox(height: 10),
                  TextFormField(controller: notes, maxLines: 2, decoration: field(s.t('ملاحظات للتوصيل (اختياري)', 'Delivery notes (optional)'))),
                ]),
                if (useDeliveryTypes && deliveryTypes.isNotEmpty)
                  _Box(
                    title: s.t('طريقة التوصيل', 'Delivery method'),
                    children: deliveryTypes
                        .map((t) => RadioListTile<String>(
                              value: '${t['value']}',
                              groupValue: deliveryType,
                              activeColor: RColors.brown,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (v) => setState(() => deliveryType = v),
                              title: Text('${(s.ar ? t['description_ar'] : t['description_en']) ?? t['description'] ?? t['value']}', style: const TextStyle(fontWeight: FontWeight.w500)),
                              subtitle: Text(money(asDouble(t['cost']), s.ar)),
                            ))
                        .toList(),
                  ),
                _Box(title: s.t('طريقة الدفع', 'Payment method'), children: [
                  if (site ? methods.contains('myfatoorah') : AppConfig.onlinePayment)
                  RadioListTile<String>(
                    value: 'online',
                    groupValue: payment,
                    activeColor: RColors.brown,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (v) => setState(() => payment = v!),
                    title: Text(site ? s.t('دفع إلكتروني', 'Online payment') : s.t('الدفع الإلكتروني (كي نت / بطاقة)', 'Online payment (KNET / card)'), style: const TextStyle(fontWeight: FontWeight.w500)),
                    subtitle: site ? const Text('KNET • VISA • Apple Pay • Google Pay • stc pay', style: TextStyle(fontSize: 11.5)) : null,
                  ),
                  if (!site || methods.contains('cash'))
                  RadioListTile<String>(
                    value: 'cash',
                    groupValue: payment,
                    activeColor: RColors.brown,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (v) => setState(() => payment = v!),
                    title: Text(s.t('الدفع عند الاستلام', 'Cash on delivery'), style: const TextStyle(fontWeight: FontWeight.w500)),
                  ),
                ]),
                _Box(title: s.t('كوبون الخصم', 'Coupon'), children: [
                  Row(children: [
                    Expanded(child: TextField(controller: coupon, decoration: field(s.t('أدخل الكود', 'Enter the code')))),
                    const SizedBox(width: 10),
                    ElevatedButton(onPressed: applyCoupon, style: ElevatedButton.styleFrom(backgroundColor: RColors.dark, foregroundColor: Colors.white, elevation: 0, minimumSize: const Size(90, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: Text(s.t('تطبيق', 'Apply'))),
                  ]),
                ]),
                _Box(title: s.t('ملخص الطلب', 'Order summary'), children: [
                  _sum(site ? s.t('المجموع الفرعي (${cart.count} قطع)', 'Subtotal (${cart.count} pieces)') : s.t('المجموع الفرعي', 'Subtotal'), money(cart.subtotal, s.ar)),
                  if (site && cart.wrapFee > 0) _sum(s.t('التغليف', 'Wrapping'), money(cart.wrapFee, s.ar)),
                  if (discount > 0) _sum(s.t('الخصم', 'Discount'), '- ${money(discount, s.ar)}'),
                  _sum(s.t('التوصيل', 'Delivery'),
                      site && regionId != null && shipping == 0 ? s.t('مجاني', 'Free') : (site && regionId == null ? s.t('اختر المنطقة', 'Choose the area') : money(shipping, s.ar))),
                  const Divider(),
                  _sum(s.t('الإجمالي', 'Total'), money(total, s.ar), bold: true),
                  Text(s.t('المبلغ النهائي يُحسب من المتجر عند تأكيد الطلب.', 'The final amount is calculated by the store when the order is confirmed.'),
                      style: const TextStyle(color: RColors.muted, fontSize: 12)),
                ]),
                const SizedBox(height: 90),
              ]),
            ),
      bottomNavigationBar: loading
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: ElevatedButton(
                  onPressed: sending ? null : placeOrder,
                  style: brownButton(),
                  child: sending
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text('${s.t('تأكيد الطلب', 'Place order')} · ${money(total, s.ar)}'),
                ),
              ),
            ),
    );
  }

  Widget _sum(String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(a, style: TextStyle(color: bold ? RColors.ink : RColors.muted, fontWeight: bold ? FontWeight.w500 : FontWeight.w400)),
          const Spacer(),
          Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w600 : FontWeight.w500, fontSize: bold ? 17 : 14)),
        ]),
      );
}

class _Box extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Box({required this.title, required this.children});
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: RColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15.5, color: RColors.ink)),
        const SizedBox(height: 12),
        ...children,
      ]),
    );
  }
}
