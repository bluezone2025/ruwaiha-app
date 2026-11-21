import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../screens/product_screen.dart';
import '../state/app_state.dart';

class NetImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width, height;
  const NetImage(this.url, {super.key, this.fit = BoxFit.cover, this.width, this.height});

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) {
      return Container(width: width, height: height, color: RColors.sandSoft, child: const Icon(Icons.image_outlined, color: RColors.muted));
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      width: width,
      height: height,
      placeholder: (_, __) => Container(color: RColors.sandSoft),
      errorWidget: (_, __, ___) => Container(color: RColors.sandSoft, child: const Icon(Icons.image_not_supported_outlined, color: RColors.muted)),
    );
  }
}

/// Section heading like the website: small brand eyebrow, big centred title, grey subtitle.
class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.title, {super.key, this.subtitle, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 14),
      child: Column(children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.spa_outlined, size: 15, color: RColors.brown),
          const SizedBox(width: 6),
          Text(AppConfig.appName, style: const TextStyle(color: RColors.brown, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: RColors.ink)),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: RColors.muted)),
        ],
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!, style: const TextStyle(color: RColors.brown, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

class PriceText extends StatelessWidget {
  final Product p;
  final double size;
  const PriceText(this.p, {super.key, this.size = 15});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
      Text(money(p.finalPrice, ar), style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: RColors.ink)),
      if (p.hasDiscount)
        Text(money(p.price, ar),
            style: TextStyle(fontSize: size - 3, color: RColors.muted, decoration: TextDecoration.lineThrough)),
    ]);
  }
}

/// Product card as on the website: beige image box, heart, category, name, price, brown "add to cart".
class ProductCard extends StatelessWidget {
  final Product p;
  const ProductCard(this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final wish = context.watch<WishlistState>();
    final fav = s.signedIn && (wish.has(p.id) || (wish.ids.isEmpty && p.isFavourite));
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p))),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: RColors.line),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(color: RColors.sandSoft, child: NetImage(p.image, fit: BoxFit.contain)),
                ),
              ),
              PositionedDirectional(
                top: 6,
                end: 6,
                child: _RoundIcon(
                  icon: fav ? Icons.favorite : Icons.favorite_border,
                  color: fav ? RColors.sale : RColors.ink,
                  onTap: () => toggleWish(context, p.id),
                ),
              ),
              if (p.hasDiscount)
                PositionedDirectional(
                  top: 6,
                  start: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: RColors.sale, borderRadius: BorderRadius.circular(20)),
                    child: Text(s.t('خصم', 'Sale'), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          if (p.categoryTitle(s.ar).isNotEmpty)
            Text(p.categoryTitle(s.ar), style: const TextStyle(fontSize: 11.5, color: RColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(p.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: RColors.ink, height: 1.35)),
          const Spacer(),
          PriceText(p, size: 14.5),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 38,
            child: ElevatedButton.icon(
              onPressed: p.inStock ? () => quickAdd(context, p) : null,
              icon: const Icon(Icons.shopping_bag_outlined, size: 17),
              label: Text(p.inStock ? s.t('أضف للسلة', 'Add to cart') : (p.comingSoon ? s.t('قريبًا', 'Soon') : s.t('نفدت الكمية', 'Sold out')),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                backgroundColor: RColors.brown,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFE7DDD2),
                disabledForegroundColor: RColors.muted,
                elevation: 0,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _RoundIcon({required this.icon, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 1,
      child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(6), child: Icon(icon, size: 18, color: color))),
    );
  }
}

class ProductGrid extends StatelessWidget {
  final List<Product> products;
  final bool shrink;
  const ProductGrid(this.products, {super.key, this.shrink = true});
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final cols = w >= 900 ? 4 : (w >= 600 ? 3 : 2);
    return GridView.builder(
      shrinkWrap: shrink,
      physics: shrink ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      itemCount: products.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.52),
      itemBuilder: (_, i) => ProductCard(products[i]),
    );
  }
}

Future<void> quickAdd(BuildContext context, Product p) async {
  if (p.hasColor) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p)));
    return;
  }
  final s = context.read<AppState>();
  try {
    final msg = await context.read<CartState>().add(p.id);
    if (context.mounted) toast(context, msg.isNotEmpty ? msg : s.t('تمت الإضافة إلى السلة', 'Added to cart'));
  } on ApiException catch (e) {
    if (context.mounted) toast(context, e.message, error: true);
  } catch (_) {
    if (context.mounted) toast(context, s.t('تعذر الإضافة، حاول مرة أخرى', 'Could not add, try again'), error: true);
  }
}

Future<void> toggleWish(BuildContext context, int productId) async {
  final s = context.read<AppState>();
  if (!s.signedIn) {
    toast(context, s.t('سجّل الدخول لحفظ المنتجات في المفضلة', 'Sign in to save favourites'));
    return;
  }
  try {
    await context.read<WishlistState>().toggle(productId);
  } on ApiException catch (e) {
    if (context.mounted) toast(context, e.message, error: true);
  } catch (_) {}
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? RColors.sale : RColors.dark,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: RColors.brown)));
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? button;
  final VoidCallback? onTap;
  const EmptyState({super.key, required this.icon, required this.title, this.button, this.onTap});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(color: RColors.sand, shape: BoxShape.circle),
            child: Icon(icon, size: 38, color: RColors.brown),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: RColors.ink)),
          if (button != null) ...[
            const SizedBox(height: 16),
            ElevatedButton(onPressed: onTap, style: darkButton(), child: Text(button!)),
          ],
        ]),
      ),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorRetry(this.message, this.onRetry, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return EmptyState(icon: Icons.wifi_off_rounded, title: message, button: s.t('إعادة المحاولة', 'Try again'), onTap: onRetry);
  }
}

ButtonStyle darkButton() => ElevatedButton.styleFrom(
      backgroundColor: RColors.dark,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: const Size(140, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    );

ButtonStyle brownButton() => ElevatedButton.styleFrom(
      backgroundColor: RColors.brown,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: const Size(140, 50),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
    );

InputDecoration field(String label, {IconData? icon}) => InputDecoration(
      labelText: label,
      prefixIcon: icon == null ? null : Icon(icon, color: RColors.muted),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: RColors.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: RColors.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: RColors.brown, width: 1.4)),
    );
