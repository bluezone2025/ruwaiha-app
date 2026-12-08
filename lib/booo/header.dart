// BOOO: the Booo website's header (menu, logo, English, bell, cart pill and the search field),
// its side menu, and the top bar of the inner pages, in the site's own look.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../main.dart';
import '../screens/cart_screen.dart';
import '../screens/product_screen.dart';
import '../screens/category_products_screen.dart';
import '../screens/products_screen.dart';
import '../screens/search_screen.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import 'kit.dart';

void _go(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

/// A list of the website (وصل حديثاً، الأكثر مبيعاً، ألعاب المفاجآت، العروض).
Widget boooList(String title, Map<String, String> q, {String? type}) => ProductsScreen(title: title, type: type, filter: ProductFilter()..extra = q);

String boooWhatsapp() => '${BzApp.instance.group('footer')['whatsapp'] ?? ''}'.replaceAll(RegExp(r'[^0-9]'), '');

class _Round extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final String label;
  const _Round({required this.child, required this.onTap, required this.label});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Pressable(
          onTap: onTap,
          child: Container(width: 40, height: 40, alignment: Alignment.center, decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle), child: child),
        ),
      );
}

/// The cart pill: cart icon and the count in a white bubble.
class BoooCartPill extends StatelessWidget {
  const BoooCartPill({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final n = context.watch<CartState>().count;
    return CartTarget(
      child: Pressable(
        onTap: () => _go(context, const CartScreen()),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(99), boxShadow: BK.pill),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.shopping_cart_outlined, size: 20, color: BK.ink),
            const SizedBox(width: 6),
            Text(s.t('السلة', 'Cart'), style: BK.t(BK.sm, w: FontWeight.w800)),
            const SizedBox(width: 6),
            Container(
              constraints: const BoxConstraints(minWidth: 22),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
              child: Text('$n', textAlign: TextAlign.center, style: BK.t(BK.xs, w: FontWeight.w900)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The site's header row: ☰ (or back) · logo ········ EN · cart.
class BoooTopRow extends StatelessWidget {
  final bool back;
  const BoooTopRow({super.key, this.back = false});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final logo = context.watch<BzApp>().logo.isNotEmpty ? BzApp.instance.logo : s.logoUrl;
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          if (back) ...[
            BoooCircle(onTap: () => Navigator.of(context).maybePop(), child: Text(s.ar ? '›' : '‹', style: BK.t(18, w: FontWeight.w900))),
            const SizedBox(width: 12),
          ],
          GestureDetector(
            onTap: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              Shell.goTab(context, 0);
            },
            child: SizedBox(height: 36, width: 96, child: logo.isEmpty ? Text(AppConfig.appName, style: BK.t(BK.lg, w: FontWeight.w900)) : NetImage(logo, fit: BoxFit.contain)),
          ),
          const Spacer(),
          const BoooBell(),
          _Round(
            label: s.ar ? 'English' : 'العربية',
            onTap: () => s.setLang(s.ar ? 'en' : 'ar'),
            child: Text(s.ar ? 'EN' : 'ع', style: BK.t(BK.xs, w: FontWeight.w900)),
          ),
          const SizedBox(width: 8),
          const BoooCartPill(),
        ]),
      ),
    );
  }
}

/// The site's search field under the header (rounded, 2px green border).
class BoooSearchField extends StatelessWidget {
  const BoooSearchField({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GestureDetector(
        onTap: () => _go(context, const SearchScreen()),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: BK.main, width: 2)),
          child: Row(children: [
            const Icon(Icons.search_rounded, size: 18, color: BK.ink),
            const SizedBox(width: 8),
            Expanded(child: Text(s.t('ابحث عن ألعاب، ماركات، أعمار...', 'Search toys, brands, ages...'), overflow: TextOverflow.ellipsis, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600))),
          ]),
        ),
      ),
    );
  }
}

/// The whole sticky header of the home page.
class BoooHeader extends StatelessWidget {
  const BoooHeader({super.key});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: BK.line)),
          boxShadow: [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))],
        ),
        child: SafeArea(bottom: false, child: Column(mainAxisSize: MainAxisSize.min, children: const [BoooTopRow(), BoooSearchField()])),
      );
}

/// The top bar of an inner page (account, favourites, search...): the header row, then the page title.
class BoooBar extends StatelessWidget {
  final String? title;
  final bool back;
  const BoooBar({super.key, this.title, this.back = false});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: BK.line))),
        child: SafeArea(
          bottom: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            BoooTopRow(back: back),
            if (title != null)
              SizedBox(
                height: 34,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(alignment: AlignmentDirectional.centerStart, child: Text(title!, style: BK.t(BK.xl, w: FontWeight.w900))),
                ),
              ),
          ]),
        ),
      );
}


/// The notifications bell (the website's partials/booo/bell): the unread number in a yellow bubble;
/// opens the list. Hidden when the store's notifications are off. What was seen is kept on the device.
class BoooBell extends StatefulWidget {
  const BoooBell({super.key});
  @override
  State<BoooBell> createState() => _BoooBellState();
}

class BoooNotes {
  static List<Map<String, dynamic>> items = [];
  static bool on = false;
  static int seen = 0;
  static DateTime? _at;
  static final changed = ValueNotifier(0);

  static Future<void> load({bool force = false}) async {
    if (!force && _at != null && DateTime.now().difference(_at!) < const Duration(minutes: 5)) return;
    _at = DateTime.now();
    try {
      final p = await SharedPreferences.getInstance();
      seen = p.getInt('booo_nseen') ?? 0;
      final r = await ApiClient.instance.get('/booo/notifications');
      on = dig(r, ['data', 'on']) == true;
      items = asList(dig(r, ['data', 'items']));
    } catch (_) {}
    changed.value++;
  }

  static int get unread => items.where((n) => asInt(n['at']) > seen).length;

  static Future<void> markSeen() async {
    seen = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    try {
      (await SharedPreferences.getInstance()).setInt('booo_nseen', seen);
    } catch (_) {}
    changed.value++;
  }
}

class _BoooBellState extends State<BoooBell> {
  @override
  void initState() {
    super.initState();
    BoooNotes.load();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return ValueListenableBuilder<int>(
      valueListenable: BoooNotes.changed,
      builder: (_, __, ___) {
        if (!BoooNotes.on) return const SizedBox.shrink();
        final n = BoooNotes.unread;
        return Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Stack(clipBehavior: Clip.none, children: [
            _Round(
              label: s.t('الإشعارات', 'Notifications'),
              onTap: () => _go(context, const BoooNotificationsScreen()),
              child: const Icon(Icons.notifications_none_rounded, size: 21, color: BK.ink),
            ),
            if (n > 0)
              PositionedDirectional(
                top: -4,
                end: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: BK.yellow, borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 2)),
                  child: Text(n > 99 ? '99' : '$n', style: BK.t(10, w: FontWeight.w900)),
                ),
              ),
          ]),
        );
      },
    );
  }
}

/// The bell's list: picture (or 🔔), title, text and how long ago; a tap opens the product or section.
class BoooNotificationsScreen extends StatefulWidget {
  const BoooNotificationsScreen({super.key});
  @override
  State<BoooNotificationsScreen> createState() => _BoooNotificationsScreenState();
}

class _BoooNotificationsScreenState extends State<BoooNotificationsScreen> {
  bool loading = true;

  @override
  void initState() {
    super.initState();
    () async {
      await BoooNotes.load(force: true);
      await BoooNotes.markSeen();
      if (mounted) setState(() => loading = false);
    }();
  }

  String ago(AppState s, int t) {
    final d = DateTime.now().millisecondsSinceEpoch ~/ 1000 - t;
    if (d < 3600) return s.t('منذ ${(d / 60).floor().clamp(1, 59)} د', '${(d / 60).floor().clamp(1, 59)}m ago');
    if (d < 86400) return s.t('منذ ${(d / 3600).floor()} س', '${(d / 3600).floor()}h ago');
    return s.t('منذ ${(d / 86400).floor()} يوم', '${(d / 86400).floor()}d ago');
  }

  void open(Map<String, dynamic> n) {
    final pid = asInt(n['product_id']), cid = asInt(n['category_id']);
    switch ('${n['link_type']}') {
      case 'product':
        if (pid > 0) _go(context, ProductScreen(productId: pid));
        return;
      case 'category':
        if (cid > 0) _go(context, CategoryProductsScreen(categoryId: cid));
        return;
      case 'url':
        final u = '${n['link'] ?? ''}';
        if (u.startsWith('http')) launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final items = BoooNotes.items;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: BrandHeader(showBack: true, title: s.t('الإشعارات', 'Notifications')),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
          : RefreshIndicator(
              color: BK.ink,
              onRefresh: () async {
                await BoooNotes.load(force: true);
                await BoooNotes.markSeen();
                if (mounted) setState(() {});
              },
              child: ListView(padding: const EdgeInsets.all(16), physics: const AlwaysScrollableScrollPhysics(), children: [
                if (items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BK.box(),
                    child: Column(children: [
                      const Text('🔔', style: TextStyle(fontSize: 44)),
                      const SizedBox(height: 10),
                      Text(s.t('لا توجد إشعارات حالياً', 'No notifications yet'), style: BK.t(BK.md, w: FontWeight.w900)),
                    ]),
                  )
                else
                  Container(
                    decoration: BK.box(),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      for (int i = 0; i < items.length; i++)
                        InkWell(
                          onTap: () => open(items[i]),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(border: i < items.length - 1 ? const Border(bottom: BorderSide(color: BK.line)) : null),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Container(
                                width: 48,
                                height: 48,
                                clipBehavior: Clip.antiAlias,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: BK.yellow, borderRadius: BorderRadius.circular(12)),
                                child: '${items[i]['image'] ?? ''}'.startsWith('http') ? NetImage('${items[i]['image']}') : const Text('🔔', style: TextStyle(fontSize: 18)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('${items[i]['title'] ?? ''}', style: BK.t(BK.sm, w: FontWeight.w900)),
                                  if ('${items[i]['body'] ?? ''}'.isNotEmpty) Text('${items[i]['body']}', style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600, height: 1.6)),
                                  const SizedBox(height: 4),
                                  Text(ago(s, asInt(items[i]['at'])), style: BK.t(11, color: BK.mute)),
                                ]),
                              ),
                            ]),
                          ),
                        ),
                    ]),
                  ),
              ]),
            ),
    );
  }
}
