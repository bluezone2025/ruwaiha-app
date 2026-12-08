// BOOO: the Booo website's own look in the app (its Tailwind palette, sizes, cards and buttons),
// copied from templates/booo (input.css, tailwind.config.js, partials/booo/card.blade.php) so the
// app's screens look exactly like the site. Used only when the store runs the Booo website (its
// cart answers at /api/booo/cart); every other store keeps the app's own look.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../screens/product_screen.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';

class BK {
  static const main = Color(0xFFDCEDC8), yellow = Color(0xFFFFF59D), pink = Color(0xFFF8A6B8), peri = Color(0xFFBFCEEC);
  static const ink = Color(0xFF1F1F1F), mute = Color(0xFF6B6B6B), line = Color(0xFFECECEC), white = Colors.white;

  // --fs-*: phones use the smaller titles of the design
  static const xs = 12.0, sm = 13.5, base = 15.0, md = 17.0, lg = 18.0, xl = 20.0, x2 = 23.0;
  static const rCard = 20.0, rInner = 16.0;

  static const card = [BoxShadow(color: Color(0x0D000000), blurRadius: 16, offset: Offset(0, 4), spreadRadius: -4)];
  static const pill = [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 6), spreadRadius: -4)];

  /// The store runs the Booo website (known once its cart answered).
  static bool on(BuildContext context) => context.read<CartState>().site == true;

  /// The same, inside build(): the widget is drawn again once the store is known.
  static bool live(BuildContext context) => context.select<CartState, bool>((c) => c.site == true);

  /// Cairo, the website's font (Arabic and English).
  static final String? font = () {
    try {
      return GoogleFonts.cairo().fontFamily;
    } catch (_) {
      return null;
    }
  }();

  static TextStyle t(double size, {FontWeight w = FontWeight.w700, Color color = ink, double? height, TextDecoration? deco}) =>
      TextStyle(fontFamily: font, fontSize: size, fontWeight: w, color: color, height: height, decoration: deco);

  /// .booo-card
  static BoxDecoration box({Color color = white, double r = rCard, Color border = line}) =>
      BoxDecoration(color: color, borderRadius: BorderRadius.circular(r), border: Border.all(color: border), boxShadow: card);

  /// «18.500 د.ك»
  static String kwd(double v, bool ar) => '${v.toStringAsFixed(3)} ${ar ? 'د.ك' : 'KWD'}';
}

/// .booo-btn-primary: baby green, ink text, 16 radius, 48 high.
class BoooButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  const BoooButton({super.key, required this.child, this.onTap, this.color = BK.main});
  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? .6 : 1,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          // 48 high and as wide as its place (not stretched to the whole screen in a bottom bar)
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: BK.pill),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(child: DefaultTextStyle.merge(style: BK.t(BK.base, w: FontWeight.w800), textAlign: TextAlign.center, child: child)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// .booo-input
InputDecoration boooInput(String hint, {Widget? prefix}) => InputDecoration(
      hintText: hint,
      hintStyle: BK.t(BK.sm, w: FontWeight.w600, color: BK.mute),
      prefixIcon: prefix,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: BK.line, width: 1.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: BK.main, width: 3)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: BK.pink, width: 1.5)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: BK.pink, width: 2)),
    );

/// A round pill like the site's age / brand badges.
class BoooPill extends StatelessWidget {
  final String text;
  final Color color;
  const BoooPill(this.text, {super.key, this.color = BK.main});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: BK.t(BK.xs, w: FontWeight.w900)),
      );
}

/// The site's product card (partials/booo/card.blade.php): white card, square picture, heart at the
/// top and a green «+» at the bottom of the picture, price with the old price and the discount, brand, title.
class BoooCard extends StatelessWidget {
  final Product p;
  const BoooCard(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final wish = context.watch<WishlistState>();
    final fav = s.signedIn && (wish.has(p.id) || (wish.ids.isEmpty && p.isFavourite));
    final old = p.hasDiscount ? p.price : 0.0;
    final disc = p.hasDiscount && p.price > 0 ? ((1 - p.salePrice / p.price) * 100).round() : 0;
    final brand = '${p.raw['brand_name'] ?? (p.raw['brand'] is Map ? (p.raw['brand'] as Map)['name'] ?? '' : '')}'.trim();
    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id, preview: p)));
    return GestureDetector(
      onTap: open,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BK.box(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(fit: StackFit.expand, children: [
                Hero(tag: 'p-${p.id}', child: NetImage(p.image)),
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: _Round(
                    onTap: () => toggleWish(context, p.id),
                    child: Icon(fav ? Icons.favorite : Icons.favorite_border, size: 20, color: fav ? BK.ink : BK.mute),
                  ),
                ),
                if (p.inStock)
                  PositionedDirectional(
                    bottom: 10,
                    end: 10,
                    child: Builder(
                      builder: (b) => _Round(
                        color: BK.main,
                        shadow: BK.pill,
                        onTap: () => quickAdd(b, p),
                        child: Text('+', style: BK.t(22, w: FontWeight.w900, height: 1)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 2, children: [
                Text(BK.kwd(p.finalPrice, s.ar), style: BK.t(BK.md, w: FontWeight.w900)),
                if (old > 0) Text(old.toStringAsFixed(3), style: BK.t(BK.xs, color: BK.mute, deco: TextDecoration.lineThrough)),
                if (disc > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: BK.yellow, borderRadius: BorderRadius.circular(99)),
                    child: Text('-$disc%', style: BK.t(11, w: FontWeight.w900)),
                  ),
              ]),
              if (brand.isNotEmpty && brand != 'null') Text(brand.toUpperCase(), style: BK.t(11, w: FontWeight.w900)),
              const SizedBox(height: 4),
              SizedBox(
                height: 42,
                child: Text(p.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: BK.t(BK.sm, w: FontWeight.w700, height: 1.55)),
              ),
              if (!p.inStock)
                Text(p.comingSoon ? s.t('قريباً', 'Soon') : s.t('نفدت الكمية', 'Sold out'), style: BK.t(BK.xs, color: BK.mute)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Round extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final List<BoxShadow>? shadow;
  const _Round({required this.child, required this.onTap, this.color = Colors.white, this.shadow});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: shadow ?? const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))]),
          child: child,
        ),
      );
}

/// A white circle button with a thin line (the product page's back / heart, share).
class BoooCircle extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double size;
  final Color color, border;
  final double radius;
  const BoooCircle({super.key, required this.child, this.onTap, this.size = 40, this.color = Colors.white, this.border = BK.line, this.radius = 99});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius), border: Border.all(color: border, width: 1.5)),
          child: child,
        ),
      );
}


/// The top of a website page: back circle and «الرئيسية › title», then the big title.
class BoooPageHead extends StatelessWidget {
  final String title;
  final String crumb;
  const BoooPageHead(this.title, {super.key, this.crumb = ''});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (Navigator.of(context).canPop()) ...[
              BoooCircle(size: 36, onTap: () => Navigator.of(context).maybePop(), child: Text(s.ar ? '›' : '‹', style: BK.t(18, w: FontWeight.w900))),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text.rich(
                TextSpan(style: BK.t(BK.sm, color: BK.mute), children: [
                  TextSpan(text: s.t('الرئيسية', 'Home')),
                  if (crumb.isNotEmpty) TextSpan(text: '  ›  $crumb'),
                  const TextSpan(text: '  ›  '),
                  TextSpan(text: title, style: BK.t(BK.sm)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Text(title, style: BK.t(BK.x2, w: FontWeight.w900)),
        ]),
      ),
    );
  }
}
