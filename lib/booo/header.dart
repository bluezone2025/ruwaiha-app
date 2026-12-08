// BOOO: the Booo website's header (menu, logo, English, bell, cart pill and the search field),
// its side menu, and the top bar of the inner pages, in the site's own look.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../main.dart';
import '../screens/account_screen.dart';
import '../screens/auth_screens.dart';
import '../screens/cart_screen.dart';
import '../screens/categories_screen.dart';
import '../screens/category_products_screen.dart';
import '../screens/products_screen.dart';
import '../screens/search_screen.dart';
import '../screens/wishlist_screen.dart';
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
          back
              ? BoooCircle(onTap: () => Navigator.of(context).maybePop(), child: Text(s.ar ? '›' : '‹', style: BK.t(18, w: FontWeight.w900)))
              : _Round(label: s.t('القائمة', 'Menu'), onTap: () => openBoooMenu(context), child: const Icon(Icons.menu_rounded, size: 21, color: BK.ink)),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              Shell.goTab(context, 0);
            },
            child: SizedBox(height: 36, width: 96, child: logo.isEmpty ? Text(AppConfig.appName, style: BK.t(BK.lg, w: FontWeight.w900)) : NetImage(logo, fit: BoxFit.contain)),
          ),
          const Spacer(),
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

/// The site's side menu (partials/booo/mobile_menu.blade.php).
Future<void> openBoooMenu(BuildContext context) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'menu',
    barrierColor: const Color(0x661F1F1F),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, __) => const _BoooMenu(),
    transitionBuilder: (ctx, a, _, child) {
      final ar = Directionality.of(ctx) == TextDirection.rtl;
      return SlideTransition(position: Tween(begin: Offset(ar ? 1 : -1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child);
    },
  );
}

class _BoooMenu extends StatefulWidget {
  const _BoooMenu();
  @override
  State<_BoooMenu> createState() => _BoooMenuState();
}

class _BoooMenuState extends State<_BoooMenu> {
  List<Category> cats = [];

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final r = await ApiClient.instance.get('/categories');
        final got = asList(dig(r, ['data', 'categories']) ?? r['data']).map(Category.new).toList();
        if (mounted) setState(() => cats = got);
      } catch (_) {}
    }();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final u = s.user ?? {};
    final first = '${u['name'] ?? ''}'.trim().split(' ').first;
    final nav = Navigator.of(context);
    void open(Widget page) {
      nav.pop();
      _go(nav.context, page);
    }

    Widget row(IconData icon, String t, VoidCallback onTap) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(children: [
              Icon(icon, size: 19, color: BK.ink),
              const SizedBox(width: 12),
              Expanded(child: Text(t, style: BK.t(BK.base, w: FontWeight.w800))),
              Icon(s.ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, size: 18, color: BK.mute),
            ]),
          ),
        );
    Widget label(String t) => Padding(padding: const EdgeInsets.fromLTRB(12, 18, 12, 6), child: Text(t, style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w800)));

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Material(
        color: Colors.white,
        child: SizedBox(
          width: MediaQuery.of(context).size.width * .86,
          height: double.infinity,
          child: SafeArea(
            child: Column(children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: BK.line))),
                child: Row(children: [
                  Expanded(child: Text(s.t('القائمة', 'Menu'), style: BK.t(BK.lg, w: FontWeight.w900))),
                  BoooCircle(size: 36, onTap: () => nav.pop(), child: Text('✕', style: BK.t(BK.sm, w: FontWeight.w800))),
                ]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.all(12), children: [
                  // sign in / hello
                  GestureDetector(
                    onTap: () {
                      if (!s.signedIn) return open(const LoginScreen());
                      nav.pop();
                      Shell.goTab(nav.context, 3);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(20)),
                      child: Row(children: [
                        Container(width: 44, height: 44, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.person_outline_rounded, color: BK.ink)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.signedIn ? '${s.t('أهلاً، ', 'Hi, ')}$first' : s.t('تسجيل الدخول', 'Sign in'), style: BK.t(BK.base, w: FontWeight.w900)),
                            Text(s.signedIn ? s.t('طلباتك وعناوينك ومفضلتك', 'Your orders, addresses and wishlist') : s.t('أو أنشئ حساباً جديداً', 'or create a new account'),
                                style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w600)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  row(Icons.home_outlined, s.t('الرئيسية', 'Home'), () {
                    nav.pop();
                    nav.popUntil((r) => r.isFirst);
                    Shell.goTab(nav.context, 0);
                  }),
                  row(Icons.grid_view_rounded, s.t('كل الفئات', 'All categories'), () => open(const CategoriesScreen(back: true))),
                  row(Icons.local_offer_outlined, s.t('العروض', 'Offers'), () => open(boooList(s.t('العروض', 'Offers'), {'discount': '1'}))),
                  row(Icons.auto_awesome_outlined, s.t('وصل حديثاً', 'New arrivals'), () => open(boooList(s.t('وصل حديثاً', 'New arrivals'), {'tag': 'new'}, type: 'new'))),
                  row(Icons.local_fire_department_outlined, s.t('الأكثر مبيعاً', 'Best sellers'), () => open(boooList(s.t('الأكثر مبيعاً', 'Best sellers'), {'tag': 'best'}))),
                  row(Icons.card_giftcard_rounded, s.t('ألعاب المفاجآت', 'Surprise toys'), () => open(boooList(s.t('ألعاب المفاجآت', 'Surprise toys'), {'tag': 'surprise'}))),
                  if (cats.isNotEmpty) ...[
                    label(s.t('تسوق بالفئة', 'Shop by category')),
                    for (final c in cats) row(Icons.toys_outlined, c.title(s.ar), () => open(CategoryProductsScreen(category: c))),
                  ],
                  label(s.t('حسابي', 'My account')),
                  if (s.signedIn) row(Icons.receipt_long_outlined, s.t('طلباتي', 'My orders'), () => open(const OrdersScreen())),
                  row(Icons.favorite_border_rounded, s.t('المفضلة', 'Wishlist'), () => open(const WishlistScreen())),
                  if (s.signedIn)
                    row(Icons.logout_rounded, s.t('تسجيل الخروج', 'Sign out'), () async {
                      nav.pop();
                      await s.logout();
                    }),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          nav.pop();
                          s.setLang(s.ar ? 'en' : 'ar');
                        },
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: BK.line, width: 1.5)),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            const Icon(Icons.language_rounded, size: 18, color: BK.ink),
                            const SizedBox(width: 6),
                            Text(s.ar ? 'English' : 'العربية', style: BK.t(BK.sm, w: FontWeight.w800)),
                          ]),
                        ),
                      ),
                    ),
                    if (boooWhatsapp().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => launchUrl(Uri.parse('https://api.whatsapp.com/send?phone=${boooWhatsapp()}'), mode: LaunchMode.externalApplication),
                          child: Container(
                            height: 46,
                            decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(14)),
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Icon(Icons.chat_rounded, size: 18, color: BK.ink),
                              const SizedBox(width: 6),
                              Text(s.t('واتساب', 'WhatsApp'), style: BK.t(BK.sm, w: FontWeight.w800)),
                            ]),
                          ),
                        ),
                      ),
                    ],
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
