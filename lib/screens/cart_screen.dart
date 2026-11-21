import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';
import 'product_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final busy = <int>{};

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

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cart = context.watch<CartState>();
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: s.t('سلة التسوق', 'Shopping bag')),
      body: cart.items.isEmpty
          ? (cart.loading
              ? const Loading()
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
                return Opacity(
                  opacity: busy.contains(id) ? .5 : 1,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: RColors.line)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      InkWell(
                        onTap: p.id > 0 ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p))) : null,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(color: RColors.sandSoft, width: 86, height: 86, child: NetImage(p.image, fit: BoxFit.contain)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: RColors.ink)),
                          if (color != null)
                            Text('${s.t('اللون', 'Colour')}: ${(s.ar ? color['title_ar'] : color['title_en']) ?? color['name'] ?? ''}',
                                style: const TextStyle(color: RColors.muted, fontSize: 12.5)),
                          const SizedBox(height: 6),
                          Text(money(line, s.ar), style: const TextStyle(fontWeight: FontWeight.w800, color: RColors.brown)),
                          const SizedBox(height: 6),
                          Row(children: [
                            QtyStepper(
                              value: qty,
                              onMinus: qty > 1 && !busy.contains(id) ? () => run(id, () => cart.change(id, false)) : null,
                              onPlus: !busy.contains(id) ? () => run(id, () => cart.change(id, true)) : null,
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: busy.contains(id) ? null : () => run(id, () => cart.remove(id)),
                              icon: const Icon(Icons.delete_outline_rounded, color: RColors.sale),
                              tooltip: s.t('حذف', 'Remove'),
                            ),
                          ]),
                        ]),
                      ),
                    ]),
                  ),
                );
              },
            ),
      bottomNavigationBar: cart.items.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: RColors.line))),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Text(s.t('المجموع', 'Subtotal'), style: const TextStyle(fontWeight: FontWeight.w700, color: RColors.muted)),
                    const Spacer(),
                    Text(money(cart.subtotal, s.ar), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: RColors.ink)),
                  ]),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                      style: brownButton(),
                      child: Text(s.t('إتمام الطلب', 'Checkout')),
                    ),
                  ),
                ]),
              ),
            ),
    );
  }
}
