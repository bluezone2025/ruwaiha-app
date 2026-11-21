import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
}
