// BOOO product cards: five tidy shapes in the Booo look, one for each App Studio «كارت المنتج» choice:
//   classic    كلاسيك       picture, then price, brand and two lines of name (the website's card)
//   overlay    صورة كاملة   the picture fills the card, a white strip at the bottom with name and price
//   minimal    بسيط         no frame: picture on a soft panel, one line of name, the price
//   horizontal أفقي         picture at the side of the name, price and add button (one card a row)
//   luxe       فاخر         picture on a cream panel, the text in the middle, an outlined add button
// Every card is exactly as tall as BoooCard.height() says, and every list of cards uses that height,
// so a card never has an empty space under it.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../app_config.dart';
import '../screens/product_screen.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/product_styles.dart';
import 'kit.dart';

class BoooCard extends StatelessWidget {
  final Product p;

  /// A shape forced by the list (a sideways row never uses «أفقي»).
  final String? look;
  const BoooCard(this.p, {super.key, this.look});

  static const styles = {'classic', 'overlay', 'minimal', 'horizontal', 'luxe'};

  /// The shape chosen in App Studio (classic when unknown).
  static String styleOf([String? look]) {
    final c = look ?? ProductLook.card;
    return styles.contains(c) ? c : 'classic';
  }

  /// «شكل الصورة»: طولية = 4:3 upright, otherwise square.
  static double get photo => const {'portrait', 'tall'}.contains(ProductLook.ratio) ? 4 / 3 : 1;

  /// Cards in a row on a screen [w] wide.
  static int cols(double w, [String? look]) {
    if (styleOf(look) == 'horizontal') return w >= 600 ? 2 : 1;
    final base = ProductLook.compact ? 3 : 2;
    return base + (w >= 900 ? 2 : (w >= 600 ? 1 : 0));
  }

  static bool small(double w) => w < 150;

  /// The add-to-cart «+» and button: App Studio «اللون الأساسي (الأزرار والتحديد)», with dark or light
  /// writing on it as the colour needs.
  static Color get addBg => Tokens.resolve('primary') ?? BK.main;
  static Color get addFg => addBg.computeLuminance() > .5 ? const Color(0xFF1F1F1F) : Colors.white;
  static double _t(double h) => h * Tokens.text;
  static String get _add => ProductLook.add;   // circle | bar | none

  /// The exact height of a card [w] wide.
  static double height(double w, [String? look]) {
    final sm = small(w);
    final bar = _add == 'bar';
    switch (styleOf(look)) {
      case 'overlay':
        return w * photo * 1.18 + (bar ? 44 : 0);
      case 'minimal':
        return w * photo + 8 + _t(sm ? 18 : 20) + 2 + _t(sm ? 20 : 23) + (bar ? 44 : 0);
      case 'horizontal':
        return 12 * 2 + 104.0 + (Tokens.text > 1.1 ? 14 : 0);
      case 'luxe':
        final pad = sm ? 8.0 : 10.0;
        return pad * 2 + (w - pad * 2) * photo + 10 + _t(14) + 2 + _t(sm ? 18 : 20) + 4 + _t(sm ? 20 : 23) + (_add == 'none' ? 0 : 8 + 34);
    }
    final pad = sm ? 8.0 : 10.0;
    return pad * 2 + (w - pad * 2) * photo + 10 + _t(sm ? 20 : 23) + 2 + _t(14) + 2 + _t(sm ? 34 : 40) + (bar ? 8 + 38 : 0);
  }

  /// A grid of cards across [w] (with [pad] of padding on both sides together).
  static SliverGridDelegate grid(double w, {double pad = 32, String? look}) {
    final c = cols(w, look);
    final gap = c >= 3 ? 10.0 : 14.0;
    final cell = (w - pad - gap * (c - 1)) / c;
    return SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: c, crossAxisSpacing: gap, mainAxisSpacing: gap, mainAxisExtent: height(cell, look));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth.isFinite ? box.maxWidth : 170.0;
      final d = _Data(context, p);
      switch (styleOf(look)) {
        case 'overlay':
          return _overlay(context, d, w);
        case 'minimal':
          return _minimal(context, d, w);
        case 'horizontal':
          return _horizontal(context, d);
        case 'luxe':
          return _luxe(context, d, w);
      }
      return _classic(context, d, w);
    });
  }

  // ---- classic: the website's card ------------------------------------------------------------
  Widget _classic(BuildContext context, _Data d, double w) {
    final sm = small(w);
    final pad = sm ? 8.0 : 10.0;
    return _Tap(
      d,
      child: Container(
        padding: EdgeInsets.all(pad),
        decoration: BK.box(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(aspectRatio: 1 / photo, child: _Picture(d, radius: BK.r(14), plus: _add == 'circle')),
          const SizedBox(height: 10),
          SizedBox(height: _t(sm ? 20 : 23), child: _Price(d, size: sm ? BK.sm : BK.md)),
          const SizedBox(height: 2),
          // brand and name in one block of a fixed height: with no brand the name moves up
          SizedBox(
            height: _t(14) + 2 + _t(sm ? 34 : 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (d.brand.isNotEmpty) ...[
                SizedBox(height: _t(14), child: Text(d.brand.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(10.5, w: FontWeight.w900, color: BK.mute, height: 1.3))),
                const SizedBox(height: 2),
              ],
              Text(d.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: BK.t(sm ? BK.xs : BK.sm, w: FontWeight.w700, height: 1.45)),
            ]),
          ),
          if (_add == 'bar') ...[const SizedBox(height: 8), SizedBox(height: 38, child: _AddBar(d))],
        ]),
      ),
    );
  }

  // ---- overlay: the picture fills the card --------------------------------------------------------
  Widget _overlay(BuildContext context, _Data d, double w) {
    final sm = small(w);
    return _Tap(
      d,
      child: Container(
        decoration: BK.box(),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              _Picture(d, radius: 0, plus: false),
              PositionedDirectional(
                start: 8,
                end: 8,
                bottom: 8,
                child: Container(
                  padding: EdgeInsets.fromLTRB(10, 8, 10, 8),
                  decoration: BoxDecoration(color: BK.white, borderRadius: BorderRadius.circular(BK.r(14)), boxShadow: BK.pill),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(sm ? BK.xs : BK.sm, w: FontWeight.w700)),
                        const SizedBox(height: 2),
                        _Price(d, size: sm ? BK.sm : BK.base, old: false),
                      ]),
                    ),
                    if (_add == 'circle' && d.p.inStock) ...[const SizedBox(width: 6), _Plus(d, size: sm ? 30 : 34)],
                  ]),
                ),
              ),
            ]),
          ),
          if (_add == 'bar') Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 0), child: SizedBox(height: 32, child: _AddBar(d))),
          if (_add == 'bar') const SizedBox(height: 6),
        ]),
      ),
    );
  }

  // ---- minimal: no frame --------------------------------------------------------------------------
  Widget _minimal(BuildContext context, _Data d, double w) {
    final sm = small(w);
    return _Tap(
      d,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(
          aspectRatio: 1 / photo,
          child: Container(
            decoration: BoxDecoration(color: const Color(0xFFF5F5F2), borderRadius: BorderRadius.circular(BK.r(18))),
            child: _Picture(d, radius: BK.r(18), plus: _add == 'circle'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: _t(sm ? 18 : 20),
          child: Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(sm ? BK.xs : BK.sm, w: FontWeight.w600, color: BK.ink, height: 1.4)),
        ),
        const SizedBox(height: 2),
        SizedBox(height: _t(sm ? 20 : 23), child: _Price(d, size: sm ? BK.sm : BK.base)),
        if (_add == 'bar') ...[const SizedBox(height: 6), SizedBox(height: 38, child: _AddBar(d))],
      ]),
    );
  }

  // ---- horizontal: picture at the side ------------------------------------------------------------
  Widget _horizontal(BuildContext context, _Data d) {
    return _Tap(
      d,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BK.box(),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(aspectRatio: 1, child: _Picture(d, radius: BK.r(14), plus: false, heart: false)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (d.brand.isNotEmpty) Text(d.brand.toUpperCase(), maxLines: 1, style: BK.t(10.5, w: FontWeight.w900, color: BK.mute)),
                    Text(d.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: BK.t(BK.sm, w: FontWeight.w700, height: 1.4)),
                  ]),
                ),
                const SizedBox(width: 6),
                _Heart(d, size: 32),
              ]),
              const Spacer(),
              Row(children: [
                Expanded(child: _Price(d, size: BK.base)),
                if (d.p.inStock && _add != 'none') (_add == 'bar' ? SizedBox(height: 34, child: _AddBar(d, short: true)) : _Plus(d, size: 34)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  // ---- luxe: the text in the middle -------------------------------------------------------------
  Widget _luxe(BuildContext context, _Data d, double w) {
    final sm = small(w);
    final pad = sm ? 8.0 : 10.0;
    return _Tap(
      d,
      child: Container(
        padding: EdgeInsets.all(pad),
        decoration: BoxDecoration(color: BK.white, borderRadius: BorderRadius.circular(BK.r(BK.rCard)), boxShadow: BK.card),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(
            aspectRatio: 1 / photo,
            child: Container(
              decoration: BoxDecoration(color: const Color(0xFFF7F4EE), borderRadius: BorderRadius.circular(BK.r(16))),
              child: _Picture(d, radius: BK.r(16), plus: false),
            ),
          ),
          const SizedBox(height: 10),
          // name, price and (when there is one) the brand under them, in a block of a fixed height
          SizedBox(
            height: _t(14) + 2 + _t(sm ? 18 : 20) + 4 + _t(sm ? 20 : 23),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: _t(sm ? 18 : 20),
                child: Text(d.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(sm ? BK.xs : BK.sm, w: FontWeight.w700, height: 1.4)),
              ),
              const SizedBox(height: 4),
              SizedBox(height: _t(sm ? 20 : 23), child: Center(child: _Price(d, size: sm ? BK.sm : BK.base, center: true))),
              if (d.brand.isNotEmpty) ...[
                const SizedBox(height: 2),
                SizedBox(height: _t(14), child: Text(d.brand.toUpperCase(), textAlign: TextAlign.center, maxLines: 1, style: BK.t(10, w: FontWeight.w800, color: BK.mute, height: 1.3))),
              ],
            ]),
          ),
          if (_add != 'none') ...[
            const SizedBox(height: 8),
            SizedBox(height: 34, child: _AddBar(d, outlined: true)),
          ],
        ]),
      ),
    );
  }
}

/// What every shape shows of one product.
class _Data {
  final Product p;
  final bool ar, fav;
  final String name, brand;
  final double old;
  final int disc;
  final AppState s;
  _Data(BuildContext context, this.p)
      : s = context.watch<AppState>(),
        ar = context.watch<AppState>().ar,
        fav = _fav(context, p),
        name = p.title(context.watch<AppState>().ar),
        brand = _brand(p),
        old = p.hasDiscount ? p.price : 0.0,
        disc = p.hasDiscount && p.price > 0 ? ((1 - p.salePrice / p.price) * 100).round() : 0;

  static bool _fav(BuildContext context, Product p) {
    final s = context.watch<AppState>();
    final wish = context.watch<WishlistState>();
    return s.signedIn && (wish.has(p.id) || (wish.ids.isEmpty && p.isFavourite));
  }

  static String _brand(Product p) {
    final b = '${p.raw['brand_name'] ?? (p.raw['brand'] is Map ? (p.raw['brand'] as Map)['name'] ?? '' : '')}'.trim();
    return b == 'null' ? '' : b;
  }
}

class _Tap extends StatelessWidget {
  final _Data d;
  final Widget child;
  const _Tap(this.d, {required this.child});
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: d.p.id, preview: d.p))),
        child: child,
      );
}

/// The picture with the heart, the discount and (optionally) the green «+»; «نفدت الكمية» on it when sold out.
class _Picture extends StatelessWidget {
  final _Data d;
  final double radius;
  final bool plus, heart;
  const _Picture(this.d, {required this.radius, required this.plus, this.heart = true});
  @override
  Widget build(BuildContext context) {
    final p = d.p;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(fit: StackFit.expand, children: [
        Hero(tag: 'p-${p.id}', child: NetImage(p.image)),
        if (d.disc > 0)
          PositionedDirectional(
            top: 8,
            start: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: BK.yellow, borderRadius: BorderRadius.circular(99)),
              child: Text('-${d.disc}%', style: BK.t(11, w: FontWeight.w900)),
            ),
          ),
        if (heart) PositionedDirectional(top: 8, end: 8, child: _Heart(d, size: 32)),
        if (!p.inStock)
          PositionedDirectional(
            bottom: 8,
            start: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xE6FFFFFF), borderRadius: BorderRadius.circular(99)),
              child: Text(p.comingSoon ? d.s.t('قريباً', 'Soon') : d.s.t('نفدت الكمية', 'Sold out'), style: BK.t(11, w: FontWeight.w800, color: BK.mute)),
            ),
          ),
        if (plus && p.inStock) PositionedDirectional(bottom: 8, end: 8, child: _Plus(d, size: 34)),
      ]),
    );
  }
}

class _Heart extends StatelessWidget {
  final _Data d;
  final double size;
  const _Heart(this.d, {required this.size});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () => toggleWish(context, d.p.id),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))]),
          child: Icon(d.fav ? Icons.favorite : Icons.favorite_border, size: size * .52, color: d.fav ? BK.ink : BK.mute),
        ),
      );
}

class _Plus extends StatelessWidget {
  final _Data d;
  final double size;
  const _Plus(this.d, {required this.size});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () => quickAdd(context, d.p),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: BoooCard.addBg, shape: BoxShape.circle, boxShadow: BK.pill),
          child: Icon(Icons.add_rounded, size: size * .58, color: BoooCard.addFg),
        ),
      );
}

/// Price, old price and nothing else, on one line that shrinks to fit.
class _Price extends StatelessWidget {
  final _Data d;
  final double size;
  final bool old, center;
  const _Price(this.d, {required this.size, this.old = true, this.center = false});
  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: center ? Alignment.center : AlignmentDirectional.centerStart,
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(BK.kwd(d.p.finalPrice, d.ar), style: BK.t(size, w: FontWeight.w900)),
          if (old && d.old > 0) ...[
            const SizedBox(width: 6),
            Text(d.old.toStringAsFixed(3), style: BK.t(BK.xs, color: BK.mute, deco: TextDecoration.lineThrough)),
          ],
        ]),
      );
}

/// «أضف للسلة»: green, or outlined (luxe); [short] = «أضف».
class _AddBar extends StatelessWidget {
  final _Data d;
  final bool outlined, short;
  const _AddBar(this.d, {this.outlined = false, this.short = false});
  @override
  Widget build(BuildContext context) {
    final on = d.p.inStock;
    final label = !on ? d.s.t('غير متوفر', 'Unavailable') : (short ? d.s.t('أضف', 'Add') : d.s.t('أضف للسلة', 'Add to cart'));
    final bg = BoooCard.addBg;
    final line = bg.computeLuminance() > .5 ? BK.ink : bg;
    final fg = outlined ? line : BoooCard.addFg;
    return Pressable(
      onTap: on ? () => quickAdd(context, d.p) : () {},
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: short ? 16 : 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: outlined ? Colors.transparent : (on ? bg : const Color(0xFFF2F2F2)),
          borderRadius: BorderRadius.circular(BK.r(outlined ? 99 : 14)),
          border: outlined ? Border.all(color: on ? line : BK.line, width: 1.2) : null,
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: BK.t(BK.sm, w: FontWeight.w800, color: on ? fg : BK.mute))),
      ),
    );
  }
}
