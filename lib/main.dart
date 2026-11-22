import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'app_config.dart';
import 'config.dart';
import 'fonts.dart';
import 'sim/sim_bridge.dart';
import 'screens/account_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/categories_screen.dart';
import 'screens/home_screen.dart';
import 'screens/wishlist_screen.dart';
import 'state/app_state.dart';
import 'widgets/common.dart';
import 'widgets/effects.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The studio simulator opens the web build with ?key=...&api=...&preview=1
  final q = kIsWeb ? Uri.base.queryParameters : const <String, String>{};
  await Future.wait([AppFonts.load(), BzApp.instance.init(overrideKey: q['key'], overrideApi: q['api'])]);
  if (kIsWeb && q['preview'] == '1') startSimulatorBridge();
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
      colorScheme: ColorScheme.fromSeed(seedColor: RColors.brown, primary: RColors.brown, surface: Colors.white),
      scaffoldBackgroundColor: RColors.bg,
      fontFamily: font,
      fontFamilyFallback: AppFonts.fallback(s.ar),
      // Android: our own soft slide + fade between pages. iPhone keeps its native slide with swipe-back.
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: SlideFadeTransitions(),
      }),
    );
    return MaterialApp(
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
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(1) * Tokens.scale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      // A new design from the platform rebuilds every screen with it.
      home: KeyedSubtree(key: ValueKey(bz.revision), child: s.ready ? const Shell() : const Splash()),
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
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: Offset(rtl ? -0.08 : 0.08, 0), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0.5, -0.4), radius: 1.3, colors: [TokColor.heroLight, TokColor.hero, TokColor.heroDeep], stops: [0, .5, 1]),
        ),
        child: Center(
          child: Reveal(
            offset: 14,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(AppConfig.appName, style: rf(40, weight: FontWeight.w300, color: RD.cream)),
              const SizedBox(height: 6),
              Text('RUWAIHA', style: rf(12, weight: FontWeight.w300, color: const Color(0xB3F7F3EE), spacing: 6)),
              const SizedBox(height: 34),
              const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 1.6, color: Color(0xCCF7F3EE))),
            ]),
          ),
        ),
      ),
    );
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartState>().refresh();
      if (context.read<AppState>().signedIn) context.read<WishlistState>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    // Tabs: 0 home, 1 collection (sections), 2 favourites, 3 account. Search opens from the home header.
    final pages = const [HomeScreen(), CategoriesScreen(), WishlistScreen(), AccountScreen()];
    // Home first: on the right in Arabic, on the left in English.
    final items = [
      (0, Icons.home_outlined, Icons.home_rounded, s.t('الرئيسية', 'Home')),
      (1, Icons.inventory_2_outlined, Icons.inventory_2, s.t('المجموعة', 'Collection')),
      (2, Icons.favorite_border, Icons.favorite, s.t('المفضلة', 'Favourites')),
      (3, Icons.person_outline, Icons.person, s.t('حسابي', 'Account')),
    ];
    return Scaffold(
      backgroundColor: tab == 0 ? RD.softCream : RColors.bg,
      // Only the visible tab takes part in photo transitions (the same product can sit in two tabs).
      body: IndexedStack(index: tab, children: [for (int i = 0; i < pages.length; i++) TickerMode(enabled: i == tab, child: HeroMode(enabled: i == tab, child: pages[i]))]),
      bottomNavigationBar: Container(
        color: tab == 0 ? RD.softCream : RColors.bg,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: RD.navBg,
                borderRadius: BorderRadius.circular(40),
                border: Border.all(color: const Color(0x1AFFFFFF)),
                boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 30, offset: Offset(0, 12))],
              ),
              child: Row(children: [
                for (final it in items.where((it) => (it.$1 != 1 || BzApp.instance.nav('collection')) && (it.$1 != 2 || BzApp.instance.nav('wishlist'))))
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
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: tab == it.$1 ? RD.navOn : Colors.transparent,
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: tab == it.$1 ? const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 2))] : null,
                          ),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(tab == it.$1 ? it.$3 : it.$2, size: 21, color: tab == it.$1 ? Colors.white : const Color(0x99FFFFFF)),
                            const SizedBox(height: 3),
                            Text(it.$4,
                                maxLines: 1,
                                style: rf(10.5, weight: tab == it.$1 ? FontWeight.w500 : FontWeight.w300, color: tab == it.$1 ? Colors.white : const Color(0x99FFFFFF))),
                          ]),
                        ),
                      ),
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

/// Top of every main screen: brown strip + sand header with logo and cart (like the website).
class BrandHeader extends StatelessWidget implements PreferredSizeWidget {
  final bool showBack;
  final String? title;
  const BrandHeader({super.key, this.showBack = false, this.title});

  @override
  Size get preferredSize => const Size.fromHeight(98);

  @override
  Widget build(BuildContext context) {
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
            child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
          ),
        ),
    ]);
  }
}
