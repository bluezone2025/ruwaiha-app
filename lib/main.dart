import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'screens/account_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/categories_screen.dart';
import 'screens/home_screen.dart';
import 'screens/search_screen.dart';
import 'screens/wishlist_screen.dart';
import 'state/app_state.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light));
  runApp(MultiProvider(
    providers: [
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
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: RColors.brown, primary: RColors.brown, surface: Colors.white),
      scaffoldBackgroundColor: RColors.bg,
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
        textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(bodyColor: RColors.text, displayColor: RColors.ink),
        appBarTheme: AppBarTheme(
          backgroundColor: RColors.sand,
          foregroundColor: RColors.ink,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: GoogleFonts.cairo(color: RColors.ink, fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      home: s.ready ? const Shell() : const Splash(),
    );
  }
}

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: RColors.sand,
      body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 180, height: 90, child: NetImage(AppConfig.logoUrl, fit: BoxFit.contain)),
        SizedBox(height: 24),
        SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: RColors.brown)),
      ])),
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
    final pages = const [HomeScreen(), CategoriesScreen(), SearchScreen(), WishlistScreen(), AccountScreen()];
    final items = [
      (Icons.home_outlined, Icons.home_rounded, s.t('الرئيسية', 'Home')),
      (Icons.grid_view_outlined, Icons.grid_view_rounded, s.t('الأقسام', 'Sections')),
      (Icons.search_rounded, Icons.search_rounded, s.t('بحث', 'Search')),
      (Icons.favorite_border, Icons.favorite, s.t('المفضلة', 'Favourites')),
      (Icons.person_outline, Icons.person, s.t('حسابي', 'Account')),
    ];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: RColors.line))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(children: List.generate(items.length, (i) {
              final on = i == tab;
              final it = items[i];
              return Expanded(
                child: InkWell(
                  onTap: () => setTab(i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(color: on ? RColors.sand : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                      child: Icon(on ? it.$2 : it.$1, size: 23, color: on ? RColors.ink : RColors.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(it.$3, style: TextStyle(fontSize: 11, fontWeight: on ? FontWeight.w800 : FontWeight.w500, color: on ? RColors.ink : RColors.muted)),
                  ]),
                ),
              );
            })),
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
                Text(s.ar ? 'English' : 'العربية', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ]),
            ),
            const Spacer(),
            Text(s.ar ? 'KW · د.ك' : 'KW · KWD', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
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
                  ? Text(title!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: RColors.ink))
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(height: 44, width: 130, child: NetImage(s.logoUrl, fit: BoxFit.contain)),
                    ),
            ),
            _CircleBtn(
              icon: Icons.shopping_bag_outlined,
              badge: count,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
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
            child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ),
    ]);
  }
}
