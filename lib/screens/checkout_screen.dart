import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../booo/kit.dart';
import '../booo/pages.dart';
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

  /// BOOO «بطاقات الهدايا»: the gift card code that pays part or all of the order (the store takes it again on the order)
  final gcCtl = TextEditingController();
  String gcCode = '';
  double gcBalance = 0;
  bool gcBusy = false;

  Future<void> applyGiftCard() async {
    final s = context.read<AppState>();
    final code = gcCtl.text.trim();
    if (code.isEmpty) return;
    setState(() => gcBusy = true);
    try {
      final r = await ApiClient.instance.post('/booo/gift-card/check', body: {'code': code});
      gcCode = '${dig(r, ['data', 'code']) ?? code}';
      gcBalance = asDouble(dig(r, ['data', 'balance']));
    } on ApiException catch (e) {
      gcCode = '';
      gcBalance = 0;
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذّر التحقق من البطاقة', 'Could not check the card'), error: true);
    }
    if (mounted) setState(() => gcBusy = false);
  }

  /// The website's own checkout (Booo): deliver to me / send as a gift, places with each area's
  /// delivery price, free delivery, the same-day line and the store's payment methods.
  bool site = false, giftMode = false, gifting = false;
  Map<String, dynamic> places = {};
  String country = '';
  double freeOver = 0, freeMax = 0;
  String cutoff = '';
  bool cutoffAfter = false;
  final gBlock = TextEditingController(), gStreet = TextEditingController(), gBuilding = TextEditingController();

  /// The customer's saved addresses (the website's «التوصيل إلى:»), and the one in use.
  List<Map<String, dynamic>> saved = [];
  int savedOn = 0;

  void useSaved(Map<String, dynamic> a) {
    final city = asInt(a['city_id']);
    for (final e in places.entries) {
      final cs = e.value is Map ? asList((e.value as Map)['cities']) : const <Map<String, dynamic>>[];
      if (cs.any((c) => asInt(c['id']) == city)) country = e.key;
    }
    cityId = city;
    regionId = asInt(a['region_id']);
    block.text = '${a['block'] ?? ''}';
    street.text = '${a['street'] ?? ''}';
    house.text = '${a['building'] ?? ''}';
    savedOn = asInt(a['id']);
  }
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
    for (final c in [name, phone, email, block, street, avenue, house, notes, coupon, floor, rName, rPhone, gBlock, gStreet, gBuilding, gcCtl]) {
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
          cutoffAfter = c is Map && c['after'] == true;
          freeMax = asDouble(dig(r, ['data', 'free_max']));
          saved = asList(dig(r, ['data', 'addresses']));
          if (saved.isNotEmpty) useSaved(saved.firstWhere((a) => a['default'] == true, orElse: () => saved.first));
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
    final free = c is Map && c['free'] == true && freeOver > 0 && (freeMax <= 0 || asDouble(a['fee']) <= freeMax) && subtotal - discount >= freeOver;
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
        // the store sends discount_value next to the coupon (not inside it): the discount the order will get
        final dv = r is Map && r['discount_value'] != null ? r['discount_value'] : (c is Map ? c['discount_value'] : 0);
        discount = asDouble(dv);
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
    final cartNow = context.read<CartState>();
    final cardsOnly = site && cartNow.onlyCards, cardsIn = site && cartNow.hasCards;
    if (cardsOnly) giftMode = false;
    final before = (cartNow.subtotal - discount + shipping).clamp(0, double.infinity).toDouble() + (site ? cartNow.wrapFee : 0);
    final gcFull = gcCode.isNotEmpty && gcBalance + .0005 >= before;
    if (cardsIn && !gcFull) payment = 'online';
    if (!form.currentState!.validate()) return;
    if (site && !cardsOnly && (cityId == null || regionId == null)) {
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
    final booo = site && BK.on(context);
    if (booo && giftMode && (rName.text.trim().isEmpty || rPhone.text.replaceAll(RegExp(r'[^0-9]'), '').length < 8)) {
      toast(context, s.t('أدخل اسم المستلم ورقم هاتفه', "Enter the recipient's name and phone"), error: true);
      setState(() => sending = false);
      return;
    }
    if (booo && giftMode) {
      // the website sends the gift's own address (block / street / building, or the courier calls the recipient)
      block.text = gBlock.text;
      street.text = gStreet.text;
      house.text = gBuilding.text;
      if (name.text.trim().isEmpty) name.text = rName.text.trim();
      if (phone.text.trim().isEmpty) phone.text = rPhone.text.trim();
    }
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
        if (site) 'delivery_method': giftMode ? 'gift' : 'delivery',
        if (site && giftMode) 'gift_recipient_name': rName.text.trim(),
        if (site && giftMode) 'gift_recipient_phone': rPhone.text.replaceAll(RegExp(r'[^0-9]'), ''),
        'street': street.text.trim(),
        'house': house.text.trim(),
        'address': address,
        'notes': notes.text.trim(),
        if (deliveryType != null) 'delivery_type': deliveryType,
        if (appliedCoupon != null) 'coupon_code': appliedCoupon,
        if (gcCode.isNotEmpty) 'gift_card_code': gcCode,
        'payment_method': payment,
      });
      if (!mounted) return;
      await PaymentFlow.afterOrderCreated(context, r, online: payment != 'cash' && !gcFull);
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
    if (site && BK.live(context)) return _booo(context, s, cart, total);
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
                      const Icon(Icons.local_shipping_outlined, size: 20, color: RColors.brownInk),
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
                              activeColor: RColors.brownInk,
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
                    activeColor: RColors.brownInk,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (v) => setState(() => payment = v!),
                    title: Text(site ? s.t('دفع إلكتروني', 'Online payment') : s.t('الدفع الإلكتروني (كي نت / بطاقة)', 'Online payment (KNET / card)'), style: const TextStyle(fontWeight: FontWeight.w500)),
                    subtitle: site ? const Text('KNET • VISA • Apple Pay • Google Pay • stc pay', style: TextStyle(fontSize: 11.5)) : null,
                  ),
                  if (!site || methods.contains('cash'))
                  RadioListTile<String>(
                    value: 'cash',
                    groupValue: payment,
                    activeColor: RColors.brownInk,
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

  // ------------------------------------------------------------------ Booo website checkout

  /// The Booo website's checkout (templates/booo/front/pages/checkout.blade.php).
  Widget _booo(BuildContext context, AppState s, CartState cart, double before) {
    final c = places[country];
    final cardsIn = cart.hasCards, cardsOnly = cart.onlyCards;
    if (cardsOnly) giftMode = false;
    if (cardsIn) payment = 'online';
    final gcUse = gcCode.isEmpty ? 0.0 : (gcBalance < before ? gcBalance : before);
    final gcFull = gcCode.isNotEmpty && gcBalance + .0005 >= before;
    final total = (before - gcUse).clamp(0, double.infinity).toDouble();
    final area = siteAreas.firstWhere((x) => asInt(x['id']) == regionId, orElse: () => {});
    final base = asDouble(area['fee']);
    final save = discount + (regionId != null && base > 0 && shipping == 0 ? base : 0);
    final online = methods.isEmpty || methods.contains('myfatoorah');
    final cash = !cardsIn && (methods.isEmpty || methods.contains('cash'));
    Widget note(String t, {double size = BK.sm}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: const Color(0xFFF3FAEA), borderRadius: BorderRadius.circular(BK.r(16))),
          child: Row(children: [
            const Icon(Icons.card_giftcard_rounded, size: 18, color: BK.ink),
            const SizedBox(width: 8),
            Expanded(child: Text(t, style: BK.t(size, w: FontWeight.w800))),
          ]),
        );

    Widget label(String t, {bool req = false, bool opt = false, String extra = ''}) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text.rich(TextSpan(style: BK.t(BK.xs, w: FontWeight.w800), children: [
            TextSpan(text: t),
            if (req) const TextSpan(text: ' *'),
            if (opt) TextSpan(text: ' (${s.t('اختياري', 'optional')})', style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
            if (extra.isNotEmpty) TextSpan(text: ' · $extra', style: BK.t(BK.xs, w: FontWeight.w600)),
          ])),
        );
    Widget input(TextEditingController ctl, String hint, {TextInputType? type, bool ltr = false, String? Function(String?)? check}) => TextFormField(
          controller: ctl,
          keyboardType: type,
          textDirection: ltr ? TextDirection.ltr : null,
          style: BK.t(BK.sm),
          validator: check,
          decoration: boooInput(hint),
        );
    Widget head(int n, String t, {Color dot = BK.main, Widget? trailing}) => Row(children: [
          Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: dot, shape: BoxShape.circle), child: Text('$n', style: BK.t(BK.xs, w: FontWeight.w900))),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: BK.t(BK.md, w: FontWeight.w900))),
          if (trailing != null) trailing,
        ]);
    Widget select<T>(T? value, String hint, List<DropdownMenuItem<T>> items, ValueChanged<T?> on) => DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: BK.ink),
          style: BK.t(BK.sm),
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(BK.r(14)),
          decoration: boooInput(hint),
          hint: Text(hint, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600)),
          items: items,
          onChanged: on,
        );
    String? need(String? v) => (v ?? '').trim().isEmpty ? s.t('مطلوب', 'Required') : null;
    String? phoneOk(String? v) => (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length < 8 ? s.t('أدخل رقم هاتف صحيح', 'Enter a valid phone number') : null;

    // country · governorate · area
    final place = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (places.length > 1) ...[
        label(s.t('الدولة', 'Country')),
        select<String>(country, s.t('الدولة', 'Country'),
            places.entries.map((e) => DropdownMenuItem(value: e.key, child: Text('${(e.value as Map)['flag'] ?? ''} ${(e.value as Map)['name'] ?? e.key}'))).toList(),
            (v) => setState(() {
                  country = v ?? country;
                  cityId = null;
                  regionId = null;
                })),
        const SizedBox(height: 12),
      ],
      label(s.t('المحافظة', 'Governorate'), req: true),
      select<int>(cityId, s.t('اختر المحافظة', 'Choose the governorate'), siteCities.map((x) => DropdownMenuItem(value: asInt(x['id']), child: Text('${x['name'] ?? ''}'))).toList(),
          (v) => setState(() {
                cityId = v;
                regionId = null;
              })),
      const SizedBox(height: 12),
      label(s.t('المنطقة', 'Area'), req: true),
      select<int>(
          regionId,
          s.t('اختر المنطقة', 'Choose the area'),
          siteAreas
              .map((a) => DropdownMenuItem(
                  value: asInt(a['id']),
                  child: Text('${a['name'] ?? ''} — ${asDouble(a['fee']) > 0 ? BK.kwd(asDouble(a['fee']), s.ar) : s.t('مجاناً', 'Free')}', overflow: TextOverflow.ellipsis)))
              .toList(),
          (v) => setState(() => regionId = v)),
    ]);

    final self = Container(
      padding: const EdgeInsets.all(20),
      decoration: BK.box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head(1, s.t('بياناتك', 'Your details')),
        const SizedBox(height: 14),
        label(s.t('الاسم', 'Name'), req: true),
        input(name, s.t('الاسم الكامل', 'Full name'), check: need),
        const SizedBox(height: 12),
        label(s.t('رقم الهاتف', 'Phone number'), req: true),
        input(phone, '5XXXXXXX', type: TextInputType.phone, ltr: true, check: phoneOk),
        const SizedBox(height: 12),
        label(s.t('البريد الإلكتروني', 'Email'), opt: true),
        input(email, 'name@example.com', type: TextInputType.emailAddress, ltr: true),
        const SizedBox(height: 20),
        if (cardsOnly)
          note(s.t('طلبك بطاقات هدايا فقط: لا يحتاج عنوان توصيل، وترسلها على واتساب بعد الدفع.', 'Your order is gift cards only: no delivery address needed — you send them on WhatsApp after paying.'))
        else
        Container(
          padding: const EdgeInsets.only(top: 20),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            head(2, s.t('عنوان التوصيل', 'Delivery address')),
            const SizedBox(height: 14),
            place,
            const SizedBox(height: 12),
            label(s.t('تفاصيل العنوان', 'Address details'), opt: true),
            Row(children: [
              Expanded(child: input(block, s.t('القطعة', 'Block'))),
              const SizedBox(width: 10),
              Expanded(child: input(street, s.t('الشارع', 'Street'))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: input(house, s.t('المنزل / المبنى', 'House / building'))),
              const SizedBox(width: 10),
              Expanded(child: input(floor, s.t('الدور / الشقة', 'Floor / apt'))),
            ]),
          ]),
        ),
      ]),
    );

    final gift = Container(
      padding: const EdgeInsets.all(20),
      decoration: BK.box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head(1, s.t('مستلم الهدية', 'Gift recipient'), dot: BK.yellow),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 38, top: 4),
          child: Text(s.t('لا نضع أي أسعار داخل صندوق الهدية', 'We never put prices inside the gift box'), style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
        ),
        const SizedBox(height: 14),
        label(s.t('اسم المستلم', 'Recipient name'), req: true),
        input(rName, s.t('مثال: جود خالد', 'e.g. Jood Khaled')),
        const SizedBox(height: 12),
        label(s.t('رقم هاتف المستلم', 'Recipient phone'), req: true),
        input(rPhone, '5XXXXXXX', type: TextInputType.phone, ltr: true),
        const SizedBox(height: 12),
        place,
        const SizedBox(height: 12),
        label(s.t('تفاصيل العنوان', 'Address details'), opt: true, extra: s.t('أو يتصل المندوب بالمستلم', 'or the courier calls the recipient')),
        Row(children: [
          Expanded(child: input(gBlock, s.t('القطعة', 'Block'))),
          const SizedBox(width: 8),
          Expanded(child: input(gStreet, s.t('الشارع', 'Street'))),
          const SizedBox(width: 8),
          Expanded(child: input(gBuilding, s.t('المبنى', 'Building'))),
        ]),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.only(top: 20),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            head(2, s.t('بيانات المُهدي', 'From'), dot: BK.yellow),
            const SizedBox(height: 14),
            label(s.t('اسمك على البطاقة', 'Your name on the card'), opt: true),
            input(name, s.t('من: ...', 'From: ...')),
            const SizedBox(height: 12),
            label(s.t('رقم هاتفك', 'Your phone'), opt: true),
            input(phone, '5XXXXXXX', type: TextInputType.phone, ltr: true),
          ]),
        ),
      ]),
    );

    Widget seg(bool g, IconData icon, String t) {
      final on = giftMode == g;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => giftMode = g),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 46,
            decoration: BoxDecoration(color: on ? (g ? BK.yellow : BK.main) : Colors.white, borderRadius: BorderRadius.circular(BK.r(14))),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: on ? BK.ink : BK.mute),
              const SizedBox(width: 8),
              Text(t, style: BK.t(BK.sm, w: FontWeight.w800, color: on ? BK.ink : BK.mute)),
            ]),
          ),
        ),
      );
    }

    Widget sumRow(String a, String b, {Color color = BK.mute}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [Expanded(child: Text(a, style: BK.t(BK.sm, color: color))), Text(b, style: BK.t(BK.sm))]),
        );

    Widget payRow(String value, String title, List<String> marks, {bool last = false}) {
      final on = payment == value;
      return GestureDetector(
        onTap: () => setState(() => payment = value),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: on ? BK.main : Colors.white, border: last ? null : const Border(bottom: BorderSide(color: BK.line))),
          child: Row(children: [
            Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 18, color: BK.ink),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: BK.t(BK.sm, w: FontWeight.w800))),
            Wrap(spacing: 4, children: [
              for (final m in marks)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(6)), border: Border.all(color: BK.line)),
                  child: Text(m, style: BK.t(10, w: FontWeight.w900)),
                ),
            ]),
          ]),
        ),
      );
    }

    final summary = Container(
      padding: const EdgeInsets.all(20),
      decoration: BK.box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.only(bottom: 12),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: BK.line))),
          child: Text(s.t('ملخص الطلب', 'Order summary'), style: BK.t(BK.lg, w: FontWeight.w900)),
        ),
        const SizedBox(height: 16),
        for (final it in cart.items) ...[_boooItem(s, cart, it), const SizedBox(height: 14)],
        Container(
          padding: const EdgeInsets.only(top: 10),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
          child: Row(children: [
            Expanded(child: TextField(controller: coupon, textCapitalization: TextCapitalization.characters, style: BK.t(BK.sm), decoration: boooInput(s.t('رمز الخصم', 'Discount code')))),
            const SizedBox(width: 8),
            SizedBox(
              height: 44,
              child: Material(
                color: BK.main,
                borderRadius: BorderRadius.circular(BK.r(16)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(BK.r(16)),
                  onTap: applyCoupon,
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Center(child: Text(s.t('تطبيق', 'Apply'), style: BK.t(BK.xs, w: FontWeight.w800)))),
                ),
              ),
            ),
          ]),
        ),
        if (cart.giftCards) ...[
          const SizedBox(height: 10),
          gcCode.isNotEmpty
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xFFF3FAEA), borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: const Color(0xFF9CCB6B), width: 1.5)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          const Icon(Icons.card_giftcard_rounded, size: 16, color: BK.ink),
                          const SizedBox(width: 4),
                          Text('${s.t('بطاقة هدية', 'Gift card')} ', style: BK.t(BK.xs, w: FontWeight.w800)),
                          Text(gcCode, textDirection: TextDirection.ltr, style: BK.t(BK.xs, w: FontWeight.w900)),
                        ]),
                        Text('${s.t('الرصيد', 'Balance')} ${BK.kwd(gcBalance, s.ar)}', style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w800)),
                      ]),
                    ),
                    GestureDetector(
                      onTap: () => setState(() {
                        gcCode = '';
                        gcBalance = 0;
                        gcCtl.clear();
                      }),
                      child: Text(s.t('إزالة', 'Remove'), style: BK.t(BK.xs, w: FontWeight.w900, deco: TextDecoration.underline)),
                    ),
                  ]),
                )
              : Row(children: [
                  Expanded(
                    child: TextField(
                      controller: gcCtl,
                      textCapitalization: TextCapitalization.characters,
                      textDirection: TextDirection.ltr,
                      style: BK.t(BK.sm),
                      decoration: boooInput(s.t('رمز بطاقة الهدية BOOO-XXXX-XXXX', 'Gift card code BOOO-XXXX-XXXX')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 44,
                    child: Material(
                      color: const Color(0xFF1F1F1F),
                      borderRadius: BorderRadius.circular(BK.r(16)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(BK.r(16)),
                        onTap: gcBusy ? null : applyGiftCard,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            gcBusy
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.card_giftcard_rounded, size: 16, color: Colors.white),
                            const SizedBox(width: 6),
                            Text(s.t('استخدم', 'Use'), style: BK.t(BK.xs, w: FontWeight.w800, color: Colors.white)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ]),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.only(top: 10),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            sumRow('${s.t('المجموع الفرعي', 'Subtotal')} (${cart.count} ${s.t('قطع', 'pieces')})', BK.kwd(cart.subtotal, s.ar)),
            if (!cardsOnly)
            sumRow(
              '${s.t('التوصيل', 'Delivery')} (${area.isEmpty ? s.t('اختر المنطقة', 'choose the area') : '${area['name']}'})',
              area.isEmpty ? '—' : (shipping == 0 ? s.t('مجاناً', 'Free') : BK.kwd(shipping, s.ar)),
            ),
            if (cart.wrapFee > 0) sumRow(s.t('التغليف', 'Wrapping'), BK.kwd(cart.wrapFee, s.ar), color: BK.ink),
            if (discount > 0) sumRow('${s.t('خصم الرمز', 'Code discount')} (${appliedCoupon ?? ''})', '-${BK.kwd(discount, s.ar)}', color: BK.ink),
            if (gcUse > 0) sumRow('🎁 ${s.t('بطاقة الهدية', 'Gift card')}', '-${BK.kwd(gcUse, s.ar)}', color: BK.ink),
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
              child: Row(children: [
                Expanded(child: Text(s.t('الإجمالي', 'Total'), style: BK.t(BK.lg, w: FontWeight.w900))),
                Text(BK.kwd(total, s.ar), style: BK.t(BK.xl, w: FontWeight.w900)),
              ]),
            ),
            if (save > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(BK.r(12))),
                child: Row(children: [
                  Expanded(child: Text(s.t('وفّرت', 'You save'), style: BK.t(BK.xs, w: FontWeight.w800))),
                  Text(BK.kwd(save, s.ar), style: BK.t(BK.xs, w: FontWeight.w800)),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );

    final pay = Container(
      padding: const EdgeInsets.all(20),
      decoration: BK.box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.only(bottom: 12),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: BK.line))),
          child: Text(s.t('طريقة الدفع', 'Payment'), style: BK.t(BK.lg, w: FontWeight.w900)),
        ),
        const SizedBox(height: 14),
        if (cardsIn && !gcFull) ...[note(s.t('في سلتك بطاقة هدية، لذلك الدفع إلكتروني فقط.', 'Your cart has a gift card, so payment is online only.'), size: BK.xs), const SizedBox(height: 10)],
        if (gcFull)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: const Color(0xFFF3FAEA), borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: const Color(0xFFCFE6B4))),
            child: Row(children: [
              const Icon(Icons.card_giftcard_rounded, size: 16, color: BK.ink),
              const SizedBox(width: 8),
              Expanded(child: Text(s.t('المبلغ مدفوع بالكامل من بطاقة الهدية — لا حاجة للدفع', 'Fully paid by the gift card — nothing to pay'), style: BK.t(BK.sm, w: FontWeight.w800))),
            ]),
          )
        else
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
          child: Column(children: [
            if (online) payRow('online', s.t('دفع إلكتروني', 'Pay online'), const ['KNET', 'VISA'], last: !cash),
            if (cash) payRow('cash', s.t('الدفع عند الاستلام', 'Cash on delivery'), const ['COD'], last: true),
          ]),
        ),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
          for (final l in [('privacy', s.t('سياسة الخصوصية', 'Privacy policy')), ('terms', s.t('الشروط والأحكام', 'Terms')), ('delivery', s.t('سياسة التوصيل', 'Delivery policy'))])
            GestureDetector(
              onTap: () async {
                final pages = await BoooPages.load(s.lang);
                final p = pages.where((x) => x['slug'] == l.$1).toList();
                if (p.isNotEmpty && mounted) Navigator.of(this.context).push(MaterialPageRoute(builder: (_) => BoooPageScreen(p.first)));
              },
              child: Text(l.$2, style: BK.t(BK.xs, color: BK.mute, deco: TextDecoration.underline)),
            ),
        ]),
      ]),
    );

    return Scaffold(
      backgroundColor: BK.bg,
      body: SafeArea(
        bottom: false,
        child: loading
            ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
            : Form(
                key: form,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
                  Row(children: [
                    BoooCircle(onTap: () => Navigator.of(context).maybePop(), child: Text(s.ar ? '›' : '‹', style: BK.t(18, w: FontWeight.w900))),
                    const SizedBox(width: 12),
                    Expanded(child: Text(s.t('إتمام الطلب', 'Checkout'), style: BK.t(BK.xl, w: FontWeight.w900))),
                    const Icon(Icons.shield_outlined, size: 16, color: BK.ink),
                    const SizedBox(width: 6),
                    Text(s.t('دفع آمن ومشفّر', 'Secure payment'), style: BK.t(BK.xs, w: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 20),
                  if (gifting && !cardsOnly) ...[
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
                      child: Row(children: [
                        seg(false, Icons.local_shipping_outlined, s.t('التوصيل إليّ', 'Deliver to me')),
                        const SizedBox(width: 6),
                        seg(true, Icons.card_giftcard_rounded, s.t('إرسال كهدية', 'Send as a gift')),
                      ]),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (saved.isNotEmpty && !cardsOnly && !(giftMode && gifting)) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
                      child: Row(children: [
                        const Icon(Icons.location_on_outlined, size: 16, color: BK.ink),
                        const SizedBox(width: 4),
                        Text(s.t('التوصيل إلى:', 'Deliver to:'), style: BK.t(BK.xs, w: FontWeight.w900)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(children: [
                              for (final a in saved)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(end: 6),
                                  child: GestureDetector(
                                    onTap: () => setState(() => useSaved(a)),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: savedOn == asInt(a['id']) ? BK.main : Colors.white,
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(color: savedOn == asInt(a['id']) ? BK.main : BK.line),
                                      ),
                                      child: Text.rich(TextSpan(children: [
                                        TextSpan(text: '${a['label']}', style: BK.t(BK.xs, w: FontWeight.w800)),
                                        TextSpan(text: '  ${'${a['where'] ?? ''}'.split(' — ').last}', style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
                                      ])),
                                    ),
                                  ),
                                ),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 16),
                  ],
                  giftMode && gifting ? gift : self,
                  if (cutoff.isNotEmpty && !cardsOnly) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(color: cutoffAfter ? BK.yellow : Colors.white, borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: cutoffAfter ? BK.yellow : BK.line)),
                      child: Row(children: [
                        Container(width: 36, height: 36, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(12))), child: const Icon(Icons.local_shipping_outlined, size: 18, color: BK.ink)),
                        const SizedBox(width: 12),
                        Expanded(child: Text(cutoff, style: BK.t(BK.sm, w: FontWeight.w800))),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 16),
                  summary,
                  const SizedBox(height: 16),
                  pay,
                ]),
              ),
      ),
      bottomNavigationBar: loading || c == null
          ? null
          : Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: BK.line)),
                boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, -8), spreadRadius: -12)],
              ),
              padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
              child: BoooButton(
                onTap: sending ? null : placeOrder,
                child: sending
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: BK.ink))
                    : Text('${s.t('تأكيد الطلب', 'Place order')}  •  ${BK.kwd(total, s.ar)}'),
              ),
            ),
    );
  }

  /// One line of the summary: picture with the quantity, title, brand, price, then each piece's wrapping / gift.
  Widget _boooItem(AppState s, CartState cart, Map<String, dynamic> it) {
    final p = Product(it['product'] is Map ? Map<String, dynamic>.from(it['product']) : <String, dynamic>{});
    final qty = asInt(it['quantity']);
    final ps = asList(it['pieces']);
    final showPieces = ps.isNotEmpty && (cart.wraps.length > 1 || cart.gifting) && ps.any((x) => asInt(x['wrap_id']) > 0 || x['gift'] == true);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
            child: NetImage(p.image),
          ),
          PositionedDirectional(
            top: -4,
            start: -4,
            child: Container(width: 20, height: 20, alignment: Alignment.center, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: Text('$qty', style: BK.t(11, w: FontWeight.w900))),
          ),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: BK.t(BK.sm, w: FontWeight.w800)),
            if ('${it['brand'] ?? ''}'.isNotEmpty) Text('${it['brand']}', style: BK.t(BK.xs, color: BK.mute)),
            if ('${it['variant'] ?? ''}'.isNotEmpty && '${it['variant']}' != 'null') Text('${it['variant']}', style: BK.t(BK.xs, color: BK.mute)),
          ]),
        ),
        const SizedBox(width: 8),
        Text(BK.kwd(asDouble(it['price']) * qty, s.ar), style: BK.t(BK.sm, w: FontWeight.w900)),
      ]),
      if (showPieces) ...[
        const SizedBox(height: 10),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
          child: Column(children: [
            for (final (k, pc) in ps.indexed)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(border: k > 0 ? const Border(top: BorderSide(color: BK.line)) : null),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 24, height: 24, alignment: Alignment.center, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: Text('${k + 1}', style: BK.t(11, w: FontWeight.w900))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        _chip(asInt(pc['wrap_id']) > 0 ? '🎀 ${pc['wrap'] ?? ''}' : s.t('بدون تغليف', 'No wrapping'), asInt(pc['wrap_id']) > 0 ? BK.main : Colors.white),
                        if (pc['gift'] == true) _chip('💌 ${s.t('هدية', 'Gift')}', BK.pink),
                      ]),
                      if (pc['gift'] == true && ('${pc['msg'] ?? ''}'.isNotEmpty || '${pc['img'] ?? ''}'.startsWith('http'))) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(BK.r(12)), border: Border.all(color: BK.line)),
                          child: Row(children: [
                            Expanded(child: Text('${pc['msg'] ?? ''}'.isNotEmpty ? '“${pc['msg']}”' : s.t('بدون نص', 'No text'), style: BK.t(BK.xs, w: FontWeight.w600, height: 1.6))),
                            if ('${pc['img'] ?? ''}'.startsWith('http'))
                              ClipRRect(borderRadius: BorderRadius.circular(BK.r(8)), child: SizedBox(width: 40, height: 40, child: NetImage('${pc['img']}'))),
                          ]),
                        ),
                      ],
                    ]),
                  ),
                  const SizedBox(width: 6),
                  Text(asDouble(pc['price']) > 0 ? '+${BK.kwd(asDouble(pc['price']), s.ar)}' : s.t('مجاناً', 'Free'), style: BK.t(BK.xs, w: FontWeight.w900)),
                ]),
              ),
            GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: const BoxDecoration(color: BK.main, border: Border(top: BorderSide(color: BK.line))),
                child: Text(s.t('تعديل التغليف والإهداء من السلة', 'Edit wrapping & gifting in the cart'), textAlign: TextAlign.center, style: BK.t(BK.xs, w: FontWeight.w900)),
              ),
            ),
          ]),
        ),
      ],
    ]);
  }

  Widget _chip(String t, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: bg == Colors.white ? Border.all(color: BK.line) : null),
        child: Text(t, style: BK.t(BK.xs, w: FontWeight.w800)),
      );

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
