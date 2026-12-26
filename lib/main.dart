import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'app_config.dart';
import 'booo/header.dart';
import 'booo/kit.dart';
import 'config.dart';
import 'fonts.dart';
import 'sim/sim_bridge.dart';
import 'screens/account_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/categories_screen.dart';
import 'links.dart';
import 'push.dart';
import 'screens/home_screen.dart';
import 'screens/products_screen.dart';
import 'screens/wishlist_screen.dart';
import 'state/app_state.dart';
import 'widgets/common.dart';
import 'widgets/effects.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The studio simulator opens the web build with ?key=...&api=...&preview=1
  final q = kIsWeb ? Uri.base.queryParameters : const <String, String>{};
  await Future.wait([AppFonts.load(), BzApp.instance.init(overrideKey: q['key'], overrideApi: q['api'])]);
  if (kIsWeb && q['preview'] == '1') {
    startSimulatorBridge();
  } else if (BzApp.instance.active && BzApp.instance.opt('splash', 'style', 'fade') != 'none') {
    // App Studio sets how long the start screen stays (a moving GIF needs time to play), 1 to 8 seconds
    final sec = (double.tryParse(BzApp.instance.opt('splash', 'seconds', '1.5')) ?? 1.5).clamp(1.0, 8.0);
    BzApp.instance.showSplash(Duration(milliseconds: (sec * 1000).round()));
  }
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light));
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider<BzApp>.value(value: BzApp.instance),
      ChangeNotifierProvider(create: (_) => AppState()..init()),
      ChangeNotifierProvider(create: (_) => CartState()),
      ChangeNotifierProvider(create: (_) => WishlistState()),
    ],
    child: const RuwaihaApp(),
  ));
  unawaited(BzFirebase.init());
  StoreLinks.start(); // BZ_APP_LINKS
}

class RuwaihaApp extends StatelessWidget {
  const RuwaihaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final bz = context.watch<BzApp>();
    AppFonts.ar = s.ar;
    final font = AppFonts.family(s.ar);
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: RColors.brown, primary: RColors.brown, onPrimary: RColors.onBrown, surface: Colors.white),
      scaffoldBackgroundColor: RColors.bg,
      fontFamily: font,
      fontFamilyFallback: AppFonts.fallback(s.ar),
      // Android: our own soft slide + fade between pages. iPhone keeps its native slide with swipe-back.
      // App Studio apps use it on every platform but iPhone, so the studio simulator shows it too.
      pageTransitionsTheme: bz.active
          ? const PageTransitionsTheme(builders: {
              TargetPlatform.android: SlideFadeTransitions(),
              TargetPlatform.windows: SlideFadeTransitions(),
              TargetPlatform.macOS: SlideFadeTransitions(),
              TargetPlatform.linux: SlideFadeTransitions(),
              TargetPlatform.fuchsia: SlideFadeTransitions(),
            })
          : const PageTransitionsTheme(builders: {
              TargetPlatform.android: SlideFadeTransitions(),
            }),
    );
    return MaterialApp(
      navigatorKey: bzNavigator,
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      locale: Locale(s.lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: base.copyWith(
        textTheme: base.textTheme.apply(bodyColor: RColors.text, displayColor: RColors.ink),
        appBarTheme: AppBarTheme(
          backgroundColor: RColors.sand,
          foregroundColor: RColors.ink,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(fontFamily: font, fontFamilyFallback: AppFonts.fallback(s.ar), color: RColors.ink, fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ),
      // Text size from the platform design, on top of the phone's own setting.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        Tokens.text = mq.textScaler.scale(1) * Tokens.scale;
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(Tokens.text)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      // A new design from the platform rebuilds every screen with it.
      home: KeyedSubtree(key: ValueKey(bz.revision), child: s.ready && !bz.splashing ? const Shell() : const Splash()),
    );
  }
}

/// Page change: the new page slides in a little from the reading side while fading in.
class SlideFadeTransitions extends PageTransitionsBuilder {
  const SlideFadeTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    if (Motion.level == 'none') return child;
    switch (Motion.page) {
      case 'fade':
        return FadeTransition(opacity: curved, child: child);
      case 'zoom':
        return FadeTransition(opacity: curved, child: ScaleTransition(scale: Tween<double>(begin: .94, end: 1).animate(curved), child: child));
      case 'up':
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, .06), end: Offset.zero).animate(curved), child: child),
        );
    }
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: Offset(rtl ? -0.08 : 0.08, 0), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

/// The start screen. App Studio "شاشة البداية": fade | zoom | image | type (none = only while loading).
class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext context) {
    final bz = BzApp.instance;
    final ar = AppFonts.ar;
    final style = bz.active ? bz.opt('splash', 'style', 'fade') : 'classic';
    final name = bz.brandName(ar).isNotEmpty ? bz.brandName(ar) : AppConfig.appName;
    final sub = bz.active ? bz.brandName(!ar) : 'RUWAIHA';
    final image = bz.opt('splash', 'image', '');
    final logo = bz.logo;

    // a logo sits on a light plate so a dark logo still shows on the dark background
    Widget mark({double size = 40}) => logo.isNotEmpty
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            decoration: BoxDecoration(color: const Color(0xF2FFFFFF), borderRadius: BorderRadius.circular(Tokens.r(22))),
            child: SizedBox(height: size * 1.5, width: size * 4, child: NetImage(logo, fit: BoxFit.contain)),
          )
        : Text(name, textAlign: TextAlign.center, style: rf(size, weight: FontWeight.w300, color: RD.cream));
    const loader = SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 1.6, color: Color(0xCCF7F3EE)));
    Widget subLine() => sub.isEmpty || sub == name
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(top: 6), child: Text(sub.toUpperCase(), style: rf(12, weight: FontWeight.w300, color: const Color(0xB3F7F3EE), spacing: 6)));

    Widget content;
    switch (style) {
      case 'zoom':
        content = TweenAnimationBuilder<double>(
          tween: Tween(begin: .55, end: 1),
          duration: const Duration(milliseconds: 1100),
          curve: Curves.elasticOut,
          builder: (_, v, c) => Transform.scale(scale: v, child: Opacity(opacity: ((v - .55) / .45).clamp(0, 1).toDouble(), child: c)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [mark(size: 44), subLine()]),
        );
        break;
      case 'type':
        content = TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: 180 + 90 * name.characters.length),
          builder: (_, v, __) {
            final n = (name.characters.length * v).round();
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(name.characters.take(n).toString(), style: rf(38, weight: FontWeight.w300, color: RD.cream)),
                Opacity(opacity: v < 1 ? 1 : 0, child: Container(width: 2, height: 36, margin: const EdgeInsetsDirectional.only(start: 4), color: RD.gold)),
              ]),
              Opacity(opacity: v, child: subLine()),
            ]);
          },
        );
        break;
      default:
        content = Reveal(offset: 14, child: Column(mainAxisSize: MainAxisSize.min, children: [mark(), subLine(), const SizedBox(height: 34), loader]));
    }

    // «صورة»: the start screen uploaded in App Studio, shown as it is (it is the whole design: no veil, no logo on it)
    final bg = style == 'image' && image.isNotEmpty
        ? ColoredBox(color: Colors.white, child: SizedBox.expand(child: NetImage(image, fit: BoxFit.cover)))
        : Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(center: Alignment(0.5, -0.4), radius: 1.3, colors: [TokColor.heroLight, TokColor.hero, TokColor.heroDeep], stops: [0, .5, 1]),
            ),
            child: Center(child: content),
          );
    return Scaffold(body: bg);
  }
}

/// Bottom bar like the website: home, sections, search, favourites, account.
class Shell extends StatefulWidget {
  const Shell({super.key});
  static void goTab(BuildContext context, int i) => context.findAncestorStateOfType<_ShellState>()?.setTab(i);
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  void setTab(int i) => setState(() => tab = i);

  @override
  void initState() {
    super.initState();
    BzApp.instance.openScreen.addListener(_onOpen);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartState>().refresh();
      if (context.read<AppState>().signedIn) context.read<WishlistState>().refresh();
    });
  }

  @override
  void dispose() {
    BzApp.instance.openScreen.removeListener(_onOpen);
    super.dispose();
  }

  /// A screen opened from the studio (simulator only).
  void _onOpen() {
    final v = BzApp.instance.openScreen.value;
    if (v.isEmpty || !mounted) return;
    final nav = Navigator.of(context);
    nav.popUntil((r) => r.isFirst);
    switch (v) {
      case 'products':
        setTab(0);
        nav.push(MaterialPageRoute(builder: (_) => const ProductsScreen()));
        break;
      case 'categories':
        setTab(BzApp.instance.nav('collection') ? 1 : 0);
        break;
      default:
        setTab(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    // Tabs: 0 home, 1 collection (sections), 2 favourites, 3 account. Search opens from the home header.
    context.watch<BzApp>();   // the tab names can come from the design (App Studio nav collection_ar)
    // Booo: the cart is a tab of its own (4), between the sections and the favourites, like an app.
    final booo = BK.live(context);
    final pages = booo
        ? const [HomeScreen(), CategoriesScreen(), WishlistScreen(), AccountScreen(), CartScreen(tab: true)]
        : const [HomeScreen(), CategoriesScreen(), WishlistScreen(), AccountScreen()];
    if (tab >= pages.length) tab = 0;
    // Home first: on the right in Arabic, on the left in English.
    final items = [
      (0, Icons.home_outlined, Icons.home_rounded, s.t('الرئيسية', 'Home')),
      (1, booo ? Icons.grid_view_outlined : Icons.inventory_2_outlined, booo ? Icons.grid_view_rounded : Icons.inventory_2, collectionLabel(s.ar)),
      if (booo) (4, Icons.shopping_bag_outlined, Icons.shopping_bag, s.t('السلة', 'Cart')),
      (2, Icons.favorite_border, Icons.favorite, s.t('المفضلة', 'Favourites')),
      (3, Icons.person_outline, Icons.person, s.t('حسابي', 'Account')),
    ];
    return Scaffold(
      backgroundColor: BK.live(context) ? BK.bg : (tab == 0 ? RD.softCream : RColors.bg),
      // Only the visible tab takes part in photo transitions (the same product can sit in two tabs).
      body: IndexedStack(index: tab, children: [for (int i = 0; i < pages.length; i++) TickerMode(enabled: i == tab, child: HeroMode(enabled: i == tab, child: pages[i]))]),
      bottomNavigationBar: _nav(context, items.where((it) => (it.$1 != 1 || BzApp.instance.nav('collection')) && (it.$1 != 2 || BzApp.instance.nav('wishlist'))).toList()),
    );
  }

  /// The bottom bar in the Booo website's look: white, a thin line, the open tab in a green pill.
  Widget _boooNav(List<(int, IconData, IconData, String)> items) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: BK.line)),
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, -8), spreadRadius: -12)],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(children: [
            for (final it in items)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: tab == it.$1,
                  label: it.$4,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setTab(it.$1),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Stack(clipBehavior: Clip.none, children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 56,
                          height: 30,
                          decoration: BoxDecoration(color: tab == it.$1 ? BK.main : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                          child: it.$1 == 4
                              ? CartTarget(child: Icon(tab == it.$1 ? it.$3 : it.$2, size: 21, color: tab == it.$1 ? BK.ink : BK.mute))
                              : Icon(tab == it.$1 ? it.$3 : it.$2, size: 21, color: tab == it.$1 ? BK.ink : BK.mute),
                        ),
                        if (it.$1 == 4) const PositionedDirectional(top: -4, end: 6, child: _CartCount()),
                      ]),
                      const SizedBox(height: 4),
                      Text(it.$4, maxLines: 1, style: BK.t(11.5, w: tab == it.$1 ? FontWeight.w900 : FontWeight.w700, color: tab == it.$1 ? BK.ink : BK.mute)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  /// The bottom bar in the shape chosen in App Studio: floating | docked | icons | center.
  Widget _nav(BuildContext context, List<(int, IconData, IconData, String)> items) {
    // Booo: App Studio's «شريط ثابت أسفل الشاشة» is the app's white tab bar (names under the icons, the cart
    // with its count); the other shapes are drawn as App Studio shows them
    if (BK.live(context) && (!BzApp.instance.active || BzApp.instance.opt('navbar', 'style', 'floating') == 'docked')) return _boooNav(items);
    final style = BzApp.instance.active ? BzApp.instance.opt('navbar', 'style', 'floating') : 'floating';
    final bg = tab == 0 ? RD.softCream : RColors.bg;
    if (style == 'docked' || style == 'center') {
      // «اللون الأساسي» paints the round cart and the chosen tab; a light one gets dark writing on it,
      // and the chosen tab is written in the text colour so it can be read on the white bar
      final light = RColors.brown.computeLuminance() > .5;
      final onColor = light ? RColors.ink : RColors.brown;
      final cartIcon = light ? RColors.ink : Colors.white;
      Widget item((int, IconData, IconData, String) it) {
        final on = tab == it.$1;
        return Expanded(
          child: Semantics(
            button: true,
            selected: on,
            label: it.$4,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setTab(it.$1),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(on ? it.$3 : it.$2, size: 23, color: on ? onColor : RColors.muted),
                  const SizedBox(height: 3),
                  Text(it.$4, maxLines: 1, style: rf(10.5, weight: on ? FontWeight.w600 : FontWeight.w400, color: on ? onColor : RColors.muted)),
                  const SizedBox(height: 3),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: on ? 16 : 0,
                    height: 3,
                    decoration: BoxDecoration(color: onColor, borderRadius: BorderRadius.circular(3)),
                  ),
                ]),
              ),
            ),
          ),
        );
      }

      // «زر السلة في المنتصف»: the round middle button is the cart, so the cart tab is not shown again
      final row = <Widget>[for (final it in items) if (style != 'center' || it.$1 != 4) item(it)];
      if (style == 'center') {
        final count = context.watch<CartState>().count;
        row.insert(
          (row.length / 2).ceil(),
          Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Transform.translate(
                offset: const Offset(0, -18),
                child: CartTarget(
                  child: Pressable(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: RColors.brown,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 6))],
                        ),
                        child: Icon(Icons.shopping_bag_outlined, color: cartIcon, size: 24),
                      ),
                      if (count > 0)
                        PositionedDirectional(
                          top: -2,
                          end: -2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(color: RD.gold, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.5)),
                            child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        );
      }
      return Container(
        decoration: const BoxDecoration(
          color: RColors.surface,
          border: Border(top: BorderSide(color: Color(0x14000000))),
          boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, -4))],
        ),
        child: SafeArea(top: false, child: SizedBox(height: 66, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: row))),
      );
    }
    final iconsOnly = style == 'icons';
    return Container(
      color: bg,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: EdgeInsets.fromLTRB(iconsOnly ? 40 : 16, 6, iconsOnly ? 40 : 16, 4),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: RD.navBg,
              borderRadius: BorderRadius.circular(40),
              border: Border.all(color: const Color(0x1AFFFFFF)),
              boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 30, offset: Offset(0, 12))],
            ),
            child: Row(children: [
              for (final it in items)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: tab == it.$1,
                    label: it.$4,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setTab(it.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: EdgeInsets.symmetric(vertical: iconsOnly ? 10 : 6),
                        decoration: BoxDecoration(
                          color: tab == it.$1 ? RD.navOn : Colors.transparent,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: tab == it.$1 ? const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 2))] : null,
                        ),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(tab == it.$1 ? it.$3 : it.$2, size: iconsOnly ? 23 : 21, color: tab == it.$1 ? Colors.white : const Color(0x99FFFFFF)),
                          if (!iconsOnly) ...[
                            const SizedBox(height: 3),
                            Text(it.$4,
                                maxLines: 1,
                                style: rf(10.5, weight: tab == it.$1 ? FontWeight.w500 : FontWeight.w300, color: tab == it.$1 ? Colors.white : const Color(0x99FFFFFF))),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Top of every main screen: brown strip + sand header with logo and cart (like the website).
/// The number of pieces in the cart, on the Booo cart tab (hidden when the cart is empty).
class _CartCount extends StatelessWidget {
  const _CartCount();
  @override
  Widget build(BuildContext context) {
    final n = context.watch<CartState>().count;
    if (n <= 0) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: BK.ink, borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 1.5)),
      child: Text(n > 99 ? '99' : '$n', style: BK.t(10, w: FontWeight.w900, color: Colors.white)),
    );
  }
}

class BrandHeader extends StatelessWidget implements PreferredSizeWidget {
  final bool showBack;
  final String? title;
  const BrandHeader({super.key, this.showBack = false, this.title});

  @override
  Size get preferredSize => const Size.fromHeight(98);

  @override
  Widget build(BuildContext context) {
    if (BK.live(context)) return BoooBar(title: title, back: showBack);
    final s = context.watch<AppState>();
    final count = context.watch<CartState>().count;
    final top = MediaQuery.of(context).padding.top;
    return Container(
      color: RColors.sand,
      child: Column(children: [
        Container(
          color: RColors.brown,
          padding: EdgeInsets.only(top: top),
          height: top + 32,
          child: Row(children: [
            const SizedBox(width: 14),
            InkWell(
              onTap: () => s.setLang(s.ar ? 'en' : 'ar'),
              child: Row(children: [
                const Icon(Icons.language, size: 15, color: Colors.white),
                const SizedBox(width: 5),
                Text(s.ar ? 'English' : 'العربية', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500)),
              ]),
            ),
            const Spacer(),
            Text(s.ar ? 'KW · د.ك' : 'KW · KWD', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500)),
            const SizedBox(width: 14),
          ]),
        ),
        SizedBox(
          height: 66,
          child: Row(children: [
            const SizedBox(width: 8),
            if (showBack)
              IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20))
            else
              const SizedBox(width: 6),
            Expanded(
              child: title != null
                  ? Text(title!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: RColors.ink))
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(height: 44, width: 130, child: NetImage(s.logoUrl, fit: BoxFit.contain)),
                    ),
            ),
            CartTarget(
              child: _CircleBtn(
                icon: Icons.shopping_bag_outlined,
                badge: count,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
              ),
            ),
            const SizedBox(width: 14),
          ]),
        ),
      ]),
    );
  }
}

class _CircleBtn extends StatelessWidget {
  final IconData icon;
  final int badge;
  final VoidCallback onTap;
  const _CircleBtn({required this.icon, required this.onTap, this.badge = 0});
  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      Material(
        color: const Color(0xA6FFFFFF),
        shape: const CircleBorder(side: BorderSide(color: Color(0x33997654))),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(10), child: Icon(icon, color: RColors.ink, size: 22))),
      ),
      if (badge > 0)
        PositionedDirectional(
          top: -2,
          end: -2,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: RColors.brown, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.5)),
            child: Text('$badge', style: const TextStyle(color: RColors.onBrown, fontSize: 11, fontWeight: FontWeight.w600)),
          ),
        ),
    ]);
  }
}
