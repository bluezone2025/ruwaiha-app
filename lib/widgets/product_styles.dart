import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../fonts.dart';
import '../screens/product_screen.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'effects.dart';
import '../booo/cards.dart';

/// How product cards look and how many sit in a row (App Studio "شكل كارت المنتج").
///   card:  classic | overlay | minimal | horizontal | luxe
///   cols:  2 | 3 (cards in a row on a phone)
///   ratio: auto | square | portrait (photo shape)
///   add:   circle | bar | none (the add-to-bag button)
class ProductLook {
  static String get card => BzApp.instance.opt('products', 'card', 'classic');
  static String get ratio => BzApp.instance.opt('products', 'ratio', 'auto');
  static String get add => BzApp.instance.opt('products', 'add', 'circle');

  /// The shape for a row that slides sideways or a fixed two-up grid: «أفقي» needs the whole width there.
  static String? get side => card == 'horizontal' ? 'classic' : null;

  /// Three cards in a row on a phone: smaller text and buttons.
  static bool get compact => BzApp.instance.opt('products', 'cols', '2') == '3';

  /// Cards in a row for a screen [width].
  static int cols(double width, [String? look]) {
    if (CartState.siteOn) return BoooCard.cols(width, look);
    final l = look ?? card;
    if (l == 'horizontal') return width >= 600 ? 2 : 1;
    final base = (int.tryParse(BzApp.instance.opt('products', 'cols', '2')) ?? 2).clamp(2, 3);
    if (width >= 900) return base + 2;
    if (width >= 600) return base + 1;
    return base;
  }

  /// Height of one card [cellW] wide.
  static double extent(double cellW, [String? look]) {
    if (CartState.siteOn) return BoooCard.height(cellW, look);
    final l = look ?? card;
    final bar = add == 'bar' ? 42.0 : 0.0;
    switch (l) {
      case 'horizontal':
        return 136;
      case 'overlay':
        return cellW * (ratio == 'square' ? 1.15 : 1.45) + bar;
      case 'minimal':
        return cellW * _photo(1.2) + 66 + bar;
      case 'luxe':
        return cellW * (ratio == 'square' ? 1.0 : 1.4) + 72 + bar;
    }
    if (ratio == 'auto') return cellW / 0.6 + bar;
    return cellW * _photo(1.25) + 102 + bar;
  }

  static double _photo(double portrait) => ratio == 'square' ? 1.0 : portrait;

  /// Grid layout for a list of cards across [width] (with [hPad] of padding on both sides together).
  static SliverGridDelegate delegate(double width, {double hPad = 32, String? look}) {
    final c = cols(width, look);
    final cellW = (width - hPad - 12 * (c - 1)) / c;
    return SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: c, mainAxisSpacing: 14, crossAxisSpacing: 12, mainAxisExtent: extent(cellW, look));
  }
}

/// What every card shape needs to know about one product.
class CardBits {
  final Product p;
  final bool fav;
  final String? label;
  final bool ar;
  CardBits(BuildContext context, this.p, String? badge)
      : fav = _fav(context, p),
        label = p.hasDiscount ? context.watch<AppState>().t('خصم', 'Sale') : badge,
        ar = context.watch<AppState>().ar;

  static bool _fav(BuildContext context, Product p) {
    final s = context.read<AppState>();
    final wish = context.watch<WishlistState>();
    return s.signedIn && (wish.has(p.id) || (wish.ids.isEmpty && p.isFavourite));
  }

  void open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p)));
}

class FavButton extends StatelessWidget {
  final CardBits b;
  final bool dark;
  const FavButton(this.b, {super.key, this.dark = false});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: dark ? const Color(0x33000000) : const Color(0xE6FFFFFF),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => toggleWish(context, b.p.id),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(b.fav ? Icons.favorite : Icons.favorite_border, size: 17, color: dark ? Colors.white : (b.fav ? RColors.brownInk : RColors.ink)),
        ),
      ),
    );
  }
}

class SaleTag extends StatelessWidget {
  final CardBits b;
  const SaleTag(this.b, {super.key});
  @override
  Widget build(BuildContext context) {
    final t = b.label;
    if (t == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: b.p.hasDiscount ? RColors.sale : RColors.brownDark, borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500)),
    );
  }
}

/// Round bag button (the classic one).
class AddCircle extends StatelessWidget {
  final Product p;
  final double size;
  final bool light;
  const AddCircle(this.p, {super.key, this.size = 34, this.light = false});
  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (btn) => Pressable(
        onTap: () => quickAdd(btn, p),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: light ? Colors.white : RColors.brown, shape: BoxShape.circle),
          child: Icon(Icons.shopping_bag_outlined, size: size * .5, color: light ? RColors.brownInk : RColors.onBrown),
        ),
      ),
    );
  }
}

/// Full-width "add to bag" button under the card.
class AddBar extends StatelessWidget {
  final Product p;
  const AddBar(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Builder(
      builder: (btn) => Pressable(
        onTap: p.inStock ? () => quickAdd(btn, p) : null,
        child: Container(
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.inStock ? RColors.brown : const Color(0xFFE7E5E4),
            borderRadius: BorderRadius.circular(Tokens.r(10)),
          ),
          child: Text(
            p.inStock ? s.t('أضف إلى السلة', 'Add to bag') : (p.comingSoon ? s.t('قريبًا', 'Soon') : s.t('نفدت الكمية', 'Sold out')),
            style: AppFonts.style(size: 12.5, weight: FontWeight.w500, color: p.inStock ? RColors.onBrown : RColors.muted),
          ),
        ),
      ),
    );
  }
}

/// Price, or "sold out / soon" when it cannot be bought.
class PriceOrState extends StatelessWidget {
  final Product p;
  final double size;
  final Color? color;
  const PriceOrState(this.p, {super.key, this.size = 14, this.color});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!p.inStock) {
      return Text(p.comingSoon ? s.t('قريبًا', 'Soon') : s.t('نفدت الكمية', 'Sold out'), style: TextStyle(fontSize: size - 1.5, color: color ?? RColors.muted));
    }
    if (color == null) return PriceText(p, size: size);
    return Text(money(p.finalPrice, s.ar), style: TX.price.copyWith(fontSize: size, color: color));
  }
}

/// Photo filling the card with the name and price on a dark fade at the bottom.
class OverlayProductCard extends StatelessWidget {
  final Product p;
  final String? badge;
  const OverlayProductCard(this.p, {super.key, this.badge});
  @override
  Widget build(BuildContext context) {
    final b = CardBits(context, p, badge);
    final bar = ProductLook.add == 'bar';
    final r = BorderRadius.circular(Tokens.r(18));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: Material(
          color: RColors.surface,
          borderRadius: r,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => b.open(context),
            child: Stack(fit: StackFit.expand, children: [
              Hero(tag: 'p-${p.id}', child: NetImage(p.image)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0xD9000000), Color(0x40000000), Color(0x00000000)],
                    stops: [0, .38, .7],
                  ),
                ),
              ),
              if (!p.inStock) const ColoredBox(color: Color(0x55FFFFFF)),
              PositionedDirectional(top: 8, start: 8, child: FavButton(b, dark: true)),
              PositionedDirectional(top: 11, end: 10, child: SaleTag(b)),
              PositionedDirectional(
                start: 12,
                end: 12,
                bottom: 12,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(p.title(b.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: TX.cardTitle.copyWith(color: Colors.white)),
                      const SizedBox(height: 4),
                      PriceOrState(p, size: 14, color: Colors.white),
                    ]),
                  ),
                  if (p.inStock && ProductLook.add == 'circle') ...[const SizedBox(width: 8), AddCircle(p, size: 32, light: true)],
                ]),
              ),
            ]),
          ),
        ),
      ),
      if (bar) ...[const SizedBox(height: 8), AddBar(p)],
    ]);
  }
}

/// No frame: the photo on a soft background, the name and the price under it.
class MinimalProductCard extends StatelessWidget {
  final Product p;
  final String? badge;
  const MinimalProductCard(this.p, {super.key, this.badge});
  @override
  Widget build(BuildContext context) {
    final b = CardBits(context, p, badge);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => b.open(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Tokens.r(14)),
            child: Stack(fit: StackFit.expand, children: [
              Container(color: const Color(0xFFF3EFEA), child: Hero(tag: 'p-${p.id}', child: NetImage(p.image))),
              if (!p.inStock) const ColoredBox(color: Color(0x66FFFFFF)),
              PositionedDirectional(top: 6, start: 6, child: FavButton(b)),
              PositionedDirectional(top: 9, end: 8, child: SaleTag(b)),
              if (p.inStock && ProductLook.add == 'circle') PositionedDirectional(bottom: 8, end: 8, child: AddCircle(p, size: 30)),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text(p.title(b.ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: TX.cardTitle.copyWith(color: RColors.ink)),
        const SizedBox(height: 2),
        SizedBox(height: 22, child: Align(alignment: AlignmentDirectional.centerStart, child: PriceOrState(p, size: 13.5))),
        if (ProductLook.add == 'bar') ...[const SizedBox(height: 8), AddBar(p)],
      ]),
    );
  }
}

/// Photo on the side, the name, price and button next to it (one card per row).
class HorizontalProductCard extends StatelessWidget {
  final Product p;
  final String? badge;
  const HorizontalProductCard(this.p, {super.key, this.badge});
  @override
  Widget build(BuildContext context) {
    final b = CardBits(context, p, badge);
    final r = BorderRadius.circular(Tokens.r(18));
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: const [BoxShadow(color: Color(0x0F3B0813), blurRadius: 14, offset: Offset(0, 6))]),
      child: Material(
        color: RColors.surface,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => b.open(context),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 118,
              child: Stack(fit: StackFit.expand, children: [
                Hero(tag: 'p-${p.id}', child: NetImage(p.image)),
                if (!p.inStock) const ColoredBox(color: Color(0x66FFFFFF)),
                PositionedDirectional(top: 8, start: 8, child: SaleTag(b)),
              ]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(p.title(b.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: TX.title.copyWith(color: RColors.ink))),
                    const SizedBox(width: 6),
                    FavButton(b),
                  ]),
                  const Spacer(),
                  Row(children: [
                    Expanded(child: PriceOrState(p, size: 15)),
                    if (p.inStock && ProductLook.add != 'none')
                      ProductLook.add == 'bar' ? SizedBox(width: 120, child: AddBar(p)) : AddCircle(p),
                  ]),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Tall photo, thin line and centred text: for perfume, jewellery and fashion.
class LuxeProductCard extends StatelessWidget {
  final Product p;
  final String? badge;
  const LuxeProductCard(this.p, {super.key, this.badge});
  @override
  Widget build(BuildContext context) {
    final b = CardBits(context, p, badge);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => b.open(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Tokens.r(4)),
            child: Stack(fit: StackFit.expand, children: [
              Hero(tag: 'p-${p.id}', child: NetImage(p.image)),
              if (!p.inStock) const ColoredBox(color: Color(0x66FFFFFF)),
              PositionedDirectional(top: 8, start: 8, child: FavButton(b)),
              PositionedDirectional(top: 11, end: 10, child: SaleTag(b)),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Center(child: Container(width: 26, height: 1, color: RColors.brownInk)),
        const SizedBox(height: 8),
        Text(p.title(b.ar),
            textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TX.cardTitle.copyWith(color: RColors.ink, letterSpacing: .3)),
        const SizedBox(height: 4),
        SizedBox(
          height: 24,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(child: PriceOrState(p, size: 13.5)),
            if (p.inStock && ProductLook.add == 'circle') ...[const SizedBox(width: 8), AddCircle(p, size: 24)],
          ]),
        ),
        if (ProductLook.add == 'bar') ...[const SizedBox(height: 8), AddBar(p)],
      ]),
    );
  }
}
