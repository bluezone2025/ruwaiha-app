import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../booo/kit.dart';
import '../app_config.dart';
import '../config.dart';
import '../fonts.dart';
import '../screens/product_screen.dart';
import '../state/app_state.dart';
import 'effects.dart';
import 'product_styles.dart';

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
    if (kIsWeb) {
      // Web build (studio simulator): store photos come from another domain, so let the browser draw
      // them itself when the store sends no CORS headers.
      return Image.network(
        url,
        fit: fit,
        width: width,
        height: height,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        errorBuilder: (_, __, ___) => Container(color: RColors.sandSoft, child: const Icon(Icons.image_not_supported_outlined, color: RColors.muted)),
      );
    }
    // decoded no bigger than it can be drawn (the given size, else the screen's width): a 3000px store photo
    // no longer fills the memory and slows the scroll; the photo itself is downloaded once and kept on the phone
    final mq = MediaQuery.maybeOf(context);
    final dpr = mq?.devicePixelRatio ?? 2.0;
    final box = width != null && height != null ? (width! > height! ? width : height) : (width ?? (height != null && fit != BoxFit.cover ? null : mq?.size.width));
    final mw = box != null && box.isFinite && box > 0 ? (box * dpr).round() : null;
    final mh = mw == null && height != null && height!.isFinite && height! > 0 ? (height! * dpr).round() : null;
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: mw,
      memCacheHeight: mh,
      fadeInDuration: const Duration(milliseconds: 200),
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
          const Icon(Icons.spa_outlined, size: 15, color: RColors.brownInk),
          const SizedBox(width: 6),
          Text(AppConfig.appName, style: const TextStyle(color: RColors.brownInk, fontSize: 12.5, fontWeight: FontWeight.w500)),
        ]),
        const SizedBox(height: 4),
        Text(title, textAlign: TextAlign.center, style: TX.section.copyWith(color: RColors.ink)),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: RColors.muted)),
        ],
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!, style: const TextStyle(color: RColors.brownInk, fontWeight: FontWeight.w500))),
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
      Text(money(p.finalPrice, ar), style: TX.price.copyWith(fontSize: size, color: RColors.ink)),
      if (p.hasDiscount)
        Text(money(p.price, ar),
            style: TextStyle(fontSize: size - 3, color: RColors.muted, decoration: TextDecoration.lineThrough)),
    ]);
  }
}

/// Product card: the photo fills the top of the card edge to edge (no frame behind it),
/// heart on the photo, name, price and a round bag button.
/// The shape comes from App Studio ([ProductLook.card]); [look] forces one (e.g. in a sideways strip).
class ProductCard extends StatelessWidget {
  final Product p;
  final String? badge;
  final String? look;
  const ProductCard(this.p, {super.key, this.badge, this.look});

  @override
  Widget build(BuildContext context) {
    // the Booo website's own card, unless another card shape is chosen in App Studio
    if (BK.live(context)) return BoooCard(p, look: look);
    switch (look ?? ProductLook.card) {
      case 'overlay':
        return OverlayProductCard(p, badge: badge);
      case 'minimal':
        return MinimalProductCard(p, badge: badge);
      case 'horizontal':
        return HorizontalProductCard(p, badge: badge);
      case 'luxe':
        return LuxeProductCard(p, badge: badge);
    }
    final bar = ProductLook.add == 'bar';
    final noAdd = ProductLook.add == 'none';
    final small = ProductLook.compact;
    final s = context.watch<AppState>();
    final wish = context.watch<WishlistState>();
    final fav = s.signedIn && (wish.has(p.id) || (wish.ids.isEmpty && p.isFavourite));
    final label = p.hasDiscount ? s.t('خصم', 'Sale') : badge;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Tokens.r(18)),
        boxShadow: const [BoxShadow(color: Color(0x0F3B0813), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Material(
        color: RColors.surface,
        borderRadius: BorderRadius.circular(Tokens.r(18)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                Hero(tag: 'p-${p.id}', child: NetImage(p.image)),
                if (!p.inStock) const ColoredBox(color: Color(0x66FFFFFF)),
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: _RoundIcon(
                    icon: fav ? Icons.favorite : Icons.favorite_border,
                    color: fav ? RColors.brownInk : RColors.ink,
                    onTap: () => toggleWish(context, p.id),
                  ),
                ),
                if (label != null)
                  PositionedDirectional(
                    top: 11,
                    end: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: p.hasDiscount ? RColors.sale : RColors.brownDark, borderRadius: BorderRadius.circular(20)),
                      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500)),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: small ? const EdgeInsets.fromLTRB(8, 8, 8, 10) : const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  height: 38,
                  child: Text(p.title(s.ar),
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: TX.cardTitle.copyWith(color: RColors.ink, fontSize: small ? 11.5 : null)),
                ),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: p.inStock
                        ? PriceText(p, size: small ? 12 : 14)
                        : Text(p.comingSoon ? s.t('قريبًا', 'Soon') : s.t('نفدت الكمية', 'Sold out'), style: const TextStyle(fontSize: 12.5, color: RColors.muted)),
                  ),
                  if (p.inStock && !bar && !noAdd)
                    Builder(
                      builder: (btn) => Pressable(
                        onTap: () => quickAdd(btn, p),
                        child: Container(
                          width: small ? 28 : 34,
                          height: small ? 28 : 34,
                          decoration: const BoxDecoration(color: RColors.brown, shape: BoxShape.circle),
                          child: Icon(Icons.shopping_bag_outlined, size: small ? 14 : 17, color: RColors.onBrown),
                        ),
                      ),
                    ),
                ]),
                if (bar) ...[const SizedBox(height: 8), AddBar(p)],
              ]),
            ),
          ]),
        ),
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
      color: const Color(0xE6FFFFFF),
      shape: const CircleBorder(),
      child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(6), child: Icon(icon, size: 17, color: color))),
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
    return GridView.builder(
      shrinkWrap: shrink,
      physics: shrink ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      itemCount: products.length,
      gridDelegate: BK.live(context)
          ? BK.grid(w)
          : ProductLook.delegate(w),
      itemBuilder: (_, i) => Reveal(index: i % 6, child: ProductCard(products[i])),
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
    final from = CartFx.rectOf(context);
    final msg = await context.read<CartState>().add(p.id);
    if (context.mounted) {
      CartFx.celebrate(context, p.image, from: from);
      // as on the product page: «تمت الإضافة إلى سلتك» with «متابعة التسوق» / «عرض السلة»
      if (msg.isNotEmpty) toast(context, msg, icon: Icons.shopping_bag_outlined);
      showAddedSheet(context, p, const []);
    }
  } on ApiException catch (e) {
    if (!context.mounted) return;
    toast(context, e.message, error: true);
    // the Booo website opens the product when it needs a choice (colour, size...)
    if (BK.on(context) && e.status == 422) Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p)));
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

void toast(BuildContext context, String msg, {bool error = false, IconData? icon}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(icon ?? (error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded), color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(msg, style: AppFonts.style(size: 13.5, weight: FontWeight.w500, color: Colors.white))),
      ]),
      backgroundColor: error ? RColors.sale : RColors.brownDark,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      duration: const Duration(milliseconds: 2200),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ));
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: RColors.brownInk)));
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
            child: Icon(icon, size: 38, color: RColors.brownInk),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: TX.medium, color: RColors.ink)),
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
      minimumSize: const Size(140, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: AppFonts.style(size: TX.button.fontSize, weight: TX.button.fontWeight),
    );

ButtonStyle brownButton() => ElevatedButton.styleFrom(
      backgroundColor: RColors.brown,
      foregroundColor: RColors.onBrown,
      disabledBackgroundColor: const Color(0xFFD9CFC7),
      elevation: 0,
      minimumSize: const Size(140, 54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: AppFonts.style(size: TX.button.fontSize, weight: TX.button.fontWeight),
    );

/// Outlined companion button (same font, burgundy outline).
ButtonStyle lineButton() => OutlinedButton.styleFrom(
      foregroundColor: RColors.ink,
      side: const BorderSide(color: RColors.line, width: 1.2),
      minimumSize: const Size(140, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: AppFonts.style(size: TX.button.fontSize, weight: TX.button.fontWeight),
    );

InputDecoration field(String label, {IconData? icon}) => InputDecoration(
      labelText: label,
      prefixIcon: icon == null ? null : Icon(icon, color: RColors.muted),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RColors.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RColors.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RColors.brownInk, width: 1.3)),
    );
