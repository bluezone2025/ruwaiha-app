// BOOO: the Booo website's «العناوين المحفوظة»: each address with its area, «الافتراضي» or
// «تعيين كافتراضي», delete, and «إضافة عنوان جديد» (name, area, block, street, building).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'kit.dart';

class BoooAddressesScreen extends StatefulWidget {
  const BoooAddressesScreen({super.key});
  @override
  State<BoooAddressesScreen> createState() => _BoooAddressesScreenState();
}

class _BoooAddressesScreenState extends State<BoooAddressesScreen> {
  List<Map<String, dynamic>> list = [];
  Map<String, dynamic> places = {};
  bool loading = true, busy = false;
  final form = GlobalKey<FormState>();
  final label = TextEditingController(), block = TextEditingController(), street = TextEditingController(), building = TextEditingController();
  String country = '';
  int? cityId, regionId;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final c in [label, block, street, building]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    try {
      final r = await ApiClient.instance.get('/booo/addresses');
      list = asList(dig(r, ['data', 'addresses']));
      final c = await ApiClient.instance.get('/booo/checkout');
      final pl = dig(c, ['data', 'places']);
      if (pl is Map && pl.isNotEmpty) {
        places = Map<String, dynamic>.from(pl);
        country = places.keys.first;
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  List<Map<String, dynamic>> get cities {
    final c = places[country];
    return c is Map ? asList(c['cities']) : const [];
  }

  List<Map<String, dynamic>> get areas => asList(cities.firstWhere((x) => asInt(x['id']) == cityId, orElse: () => {})['areas']);

  Future<void> act(Future<dynamic> Function() f, {String? done}) async {
    final s = context.read<AppState>();
    setState(() => busy = true);
    try {
      final r = await f();
      list = asList(dig(r, ['data', 'addresses']));
      final m = '${r is Map ? r['message'] ?? '' : ''}';
      if (mounted && (done ?? m).isNotEmpty && (done ?? m) != 'null') toast(context, done ?? m);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذّر الحفظ', 'Could not save'), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> add() async {
    final s = context.read<AppState>();
    if (!form.currentState!.validate()) return;
    if (regionId == null) {
      toast(context, s.t('اختر المنطقة', 'Choose the area'), error: true);
      return;
    }
    await act(() => ApiClient.instance.post('/booo/addresses', body: {
          'label': label.text.trim(),
          'region_id': regionId,
          'block': block.text.trim(),
          'street': street.text.trim(),
          'building': building.text.trim(),
        }));
    if (!mounted) return;
    form.currentState?.reset();
    for (final c in [label, block, street, building]) {
      c.clear();
    }
    setState(() {
      cityId = null;
      regionId = null;
    });
  }

  Future<void> remove(Map<String, dynamic> a) async {
    final s = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: BK.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BK.r(20))),
        content: Text(s.t('هل تريد حذف هذا العنوان؟', 'Delete this address?'), style: BK.t(BK.base, w: FontWeight.w800)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(s.t('إلغاء', 'Cancel'), style: BK.t(BK.sm, color: BK.mute))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(s.t('حذف', 'Delete'), style: BK.t(BK.sm, w: FontWeight.w900))),
        ],
      ),
    );
    if (ok == true) await act(() => ApiClient.instance.post('/booo/addresses/${a['id']}/delete'));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    Widget lbl(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w800)));
    String? need(String? v) => (v ?? '').trim().isEmpty ? s.t('مطلوب', 'Required') : null;
    Widget select<T>(T? value, String hint, List<DropdownMenuItem<T>> items, ValueChanged<T?> on) => DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          style: BK.t(BK.sm),
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(BK.r(14)),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: BK.ink),
          decoration: boooInput(hint),
          hint: Text(hint, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600)),
          items: items,
          onChanged: on,
        );
    return Scaffold(
      backgroundColor: BK.bg,
      appBar: BrandHeader(showBack: true, title: s.t('العناوين المحفوظة', 'Saved addresses')),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
          : AbsorbPointer(
              absorbing: busy,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                for (final a in list)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: a['default'] == true ? BK.main : Colors.white,
                      borderRadius: BorderRadius.circular(BK.r(16)),
                      border: Border.all(color: a['default'] == true ? BK.main : BK.line, width: 2),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.location_on_outlined, size: 18, color: BK.ink),
                        const SizedBox(width: 6),
                        Expanded(child: Text('${a['label']}', style: BK.t(BK.base, w: FontWeight.w900))),
                        if (a['default'] == true)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                            child: Text(s.t('الافتراضي', 'Default'), style: BK.t(BK.xs, w: FontWeight.w900)),
                          ),
                      ]),
                      const SizedBox(height: 6),
                      if ('${a['where'] ?? ''}'.isNotEmpty) Text('${a['where']}', style: BK.t(BK.sm, w: FontWeight.w800)),
                      Text(
                          [
                            if ('${a['block']}'.isNotEmpty) '${s.t('قطعة', 'Block')} ${a['block']}',
                            if ('${a['street']}'.isNotEmpty) '${s.t('شارع', 'Street')} ${a['street']}',
                            if ('${a['building']}'.isNotEmpty) '${s.t('مبنى', 'Building')} ${a['building']}',
                          ].join('، '),
                          style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
                      const SizedBox(height: 10),
                      Row(children: [
                        if (a['default'] != true)
                          GestureDetector(
                            onTap: () => act(() => ApiClient.instance.post('/booo/addresses/${a['id']}/default')),
                            child: Text(s.t('تعيين كافتراضي', 'Set as default'), style: BK.t(BK.xs, w: FontWeight.w900, deco: TextDecoration.underline)),
                          ),
                        const Spacer(),
                        GestureDetector(onTap: () => remove(a), child: Text(s.t('حذف', 'Delete'), style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w800))),
                      ]),
                    ]),
                  ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BK.box(),
                  child: Form(
                    key: form,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(s.t('إضافة عنوان جديد', 'Add a new address'), style: BK.t(BK.md, w: FontWeight.w900)),
                      const SizedBox(height: 14),
                      lbl(s.t('التسمية (المنزل، العمل)', 'Name (home, work)')),
                      TextFormField(controller: label, style: BK.t(BK.sm), decoration: boooInput(s.t('المنزل', 'Home')), validator: need),
                      const SizedBox(height: 12),
                      if (places.length > 1) ...[
                        lbl(s.t('الدولة', 'Country')),
                        select<String>(country, s.t('الدولة', 'Country'),
                            places.entries.map((e) => DropdownMenuItem(value: e.key, child: Text('${(e.value as Map)['flag'] ?? ''} ${(e.value as Map)['name'] ?? e.key}'))).toList(),
                            (v) => setState(() {
                                  country = v ?? country;
                                  cityId = null;
                                  regionId = null;
                                })),
                        const SizedBox(height: 12),
                      ],
                      lbl(s.t('المحافظة', 'Governorate')),
                      select<int>(cityId, s.t('اختر المحافظة', 'Choose the governorate'), cities.map((c) => DropdownMenuItem(value: asInt(c['id']), child: Text('${c['name'] ?? ''}'))).toList(),
                          (v) => setState(() {
                                cityId = v;
                                regionId = null;
                              })),
                      const SizedBox(height: 12),
                      lbl(s.t('المنطقة', 'Area')),
                      select<int>(regionId, s.t('اختر المنطقة', 'Choose the area'), areas.map((a) => DropdownMenuItem(value: asInt(a['id']), child: Text('${a['name'] ?? ''}'))).toList(),
                          (v) => setState(() => regionId = v)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: TextFormField(controller: block, style: BK.t(BK.sm), decoration: boooInput(s.t('القطعة', 'Block')), validator: need)),
                        const SizedBox(width: 8),
                        Expanded(child: TextFormField(controller: street, style: BK.t(BK.sm), decoration: boooInput(s.t('الشارع', 'Street')), validator: need)),
                      ]),
                      const SizedBox(height: 10),
                      TextFormField(controller: building, style: BK.t(BK.sm), decoration: boooInput(s.t('المبنى / القسيمة', 'Building / plot')), validator: need),
                      const SizedBox(height: 18),
                      BoooButton(
                        onTap: busy ? null : add,
                        child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: BK.ink)) : Text(s.t('حفظ العنوان', 'Save the address')),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
    );
  }
}
