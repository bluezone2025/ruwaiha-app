import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../booo/kit.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'auth_screens.dart';

class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final wish = context.watch<WishlistState>();
    final items = wish.products;
    if (BK.live(context)) return _booo(context, s, wish, items);
    return Scaffold(
      appBar: BrandHeader(title: s.t('المفضلة', 'Favourites')),
      body: !s.signedIn
          ? EmptyState(
              icon: Icons.favorite_border,
              title: s.t('سجّل الدخول لحفظ منتجاتك المفضلة', 'Sign in to keep your favourite products'),
              button: s.t('تسجيل الدخول', 'Sign in'),
              onTap: () => ensureSignedIn(context),
            )
          : RefreshIndicator(
              color: RColors.brown,
              onRefresh: wish.refresh,
              child: items.isEmpty
                  ? ListView(children: [
                      const SizedBox(height: 60),
                      EmptyState(icon: Icons.favorite_border, title: s.t('لا توجد منتجات في المفضلة', 'No favourites yet')),
                    ])
                  : SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: ProductGrid(items),
                    ),
            ),
    );
  }

  /// The website's wishlist page: «قائمة المفضلة ❤️», a line under it, the count pill and the cards.
  Widget _booo(BuildContext context, AppState s, WishlistState wish, List items) {
    final w = MediaQuery.of(context).size.width;
    final empty = !s.signedIn || items.isEmpty;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const BrandHeader(),
      body: RefreshIndicator(
        color: BK.ink,
        onRefresh: wish.refresh,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 24, 16, 24), physics: const AlwaysScrollableScrollPhysics(), children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('قائمة المفضلة ❤️', 'My wishlist ❤️'), style: BK.t(BK.x2, w: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(s.t('الألعاب التي أعجبتك محفوظة هنا للعودة إليها بسهولة', 'The toys you loved are saved here for later'), style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600)),
              ]),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(99)),
              child: Text('${s.signedIn ? items.length : 0} ${s.t('منتج', 'items')}', style: BK.t(BK.xs, w: FontWeight.w900)),
            ),
          ]),
          const SizedBox(height: 24),
          if (empty)
            Container(
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
              decoration: BK.box(),
              child: Column(children: [
                const Text('🤍', style: TextStyle(fontSize: 56)),
                const SizedBox(height: 12),
                Text(s.t('قائمة المفضلة فارغة حالياً', 'Your wishlist is empty'), textAlign: TextAlign.center, style: BK.t(BK.xl, w: FontWeight.w900)),
                const SizedBox(height: 10),
                Text(
                  s.signedIn
                      ? s.t('اضغط على أيقونة القلب بجانب أي لعبة لإضافتها إلى مفضلتك', 'Tap the heart on any toy to add it to your wishlist')
                      : s.t('سجّل الدخول ثم اضغط على أيقونة القلب بجانب أي لعبة لحفظها هنا', 'Sign in, then tap the heart on any toy to keep it here'),
                  textAlign: TextAlign.center,
                  style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600),
                ),
                const SizedBox(height: 18),
                BoooButton(
                  onTap: () => s.signedIn ? Shell.goTab(context, 0) : ensureSignedIn(context),
                  child: Text(s.signedIn ? s.t('استكشف الألعاب', 'Explore toys') : s.t('تسجيل الدخول', 'Sign in')),
                ),
              ]),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 16, mainAxisSpacing: 16, mainAxisExtent: (w - 48) / 2 + 118),
              itemBuilder: (_, i) => BoooCard(items[i]),
            ),
        ]),
      ),
    );
  }
}
