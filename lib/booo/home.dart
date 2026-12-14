// BOOO app home (the approved design «تصور تطبيق Booo»): an app's home, not a web page.
// A short header (logo and the bell), the search as a tap-to-open pill with the filters next to it,
// the store's section tiles as round «stories», the top picture as a rounded card, one product row
// switched by «وصل حديثاً ⚡ / الأكثر مبيعاً ⭐ / ...» chips, and the same-day delivery card.
// Words, colours and pictures are the website's (App Studio). Used only when the store runs Booo.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../screens/products_screen.dart';
import '../screens/search_screen.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/product_styles.dart';
import '../widgets/site_blocks.dart';
import 'header.dart';
import 'kit.dart';

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

String _pick(Map m, String key, bool ar) {
  String clean(Object? v) {
    final t = '${v ?? ''}'.trim();
    return t == 'null' ? '' : t;
  }

  final a = clean(m['${key}_ar']), e = clean(m['${key}_en']);
  return ar ? (a.isNotEmpty ? a : e) : (e.isNotEmpty ? e : a);
}

/// Logo at the start, the bell at the end; under it the search pill and the filters button.
class BoooAppHeader extends StatelessWidget {
  const BoooAppHeader({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final logo = context.watch<BzApp>().logo.isNotEmpty ? BzApp.instance.logo : s.logoUrl;
    return Container(
      color: BK.bg,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 48,
              child: Row(children: [
                SizedBox(height: 40, width: 104, child: logo.isEmpty ? Align(alignment: AlignmentDirectional.centerStart, child: Text(AppConfig.appName, style: BK.t(BK.xl, w: FontWeight.w900))) : NetImage(logo, fit: BoxFit.contain)),
                const Spacer(),
                const BoooBell(),
              ]),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: s.t('بحث', 'Search'),
                  child: Pressable(
                    onTap: () => _push(context, const SearchScreen()),
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
                      child: Row(children: [
                        const Icon(Icons.search_rounded, size: 21, color: BK.ink),
                        const SizedBox(width: 10),
                        Expanded(child: Text(s.t('ابحث عن ألعاب، ماركات، أعمار...', 'Search toys, brands, ages...'), maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(BK.base, w: FontWeight.w500, color: BK.mute))),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                label: s.t('الفلاتر', 'Filters'),
                child: Pressable(
                  onTap: () => _push(context, const ProductsScreen()),
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(color: BK.ink, borderRadius: BorderRadius.circular(BK.r(16))),
                    child: const Icon(Icons.tune_rounded, size: 21, color: BK.main),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// The section tiles of App Studio (بنات، أولاد، بيبي...) as round «stories»: the picture in a ring.
class BoooStories extends StatelessWidget {
  final List<Map<String, dynamic>> tiles;
  const BoooStories(this.tiles, {super.key});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return SizedBox(
      height: 98,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: tiles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final m = tiles[i];
          final name = _pick(m, 'name', ar);
          return Semantics(
            button: true,
            label: name,
            child: Pressable(
              onTap: () => openSiteLink(context, '${m['link_type'] ?? 'all'}', '${m['link_value'] ?? ''}', title: name),
              child: SizedBox(
                width: 68,
                child: Column(children: [
                  Container(
                    width: 66,
                    height: 66,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? BK.ink : BK.main),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: BK.yellow, border: Border.all(color: Colors.white, width: 3)),
                      child: NetImage('${m['image'] ?? ''}'),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: BK.t(12.5, w: FontWeight.w600)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The top picture of App Studio as a rounded card (it opens what the top points to).
class BoooHeroCard extends StatelessWidget {
  final String image;
  final Map hero;
  const BoooHeroCard({super.key, required this.image, required this.hero});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    final title = _pick(hero, 'title', ar), sub = _pick(hero, 'sub', ar), btn = _pick(hero, 'btn', ar);
    final type = '${hero['link_type'] ?? 'all'}', value = '${hero['link_value'] ?? ''}';
    // App Studio: «الارتفاع» and «محاذاة النص»
    final height = const {'short': 150.0, 'tall': 240.0}['${hero['height'] ?? ''}'] ?? 184.0;
    final center = '${hero['align'] ?? ''}' == 'center';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Pressable(
        onTap: () => type == 'all' || type.isEmpty ? _push(context, const ProductsScreen()) : openSiteLink(context, type, value, title: title),
        child: Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: BK.yellow, borderRadius: BorderRadius.circular(BK.r(20))),
          child: Stack(fit: StackFit.expand, children: [
            if (image.isNotEmpty) NetImage(image),
            if (title.isNotEmpty || btn.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [Color(0xF2FFF59D), Color(0x00FFF59D)], stops: [.45, 1]),
                ),
                child: Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (title.isNotEmpty) SizedBox(width: center ? null : 200, child: Text(title, maxLines: 3, textAlign: center ? TextAlign.center : TextAlign.start, style: BK.t(BK.xl, w: FontWeight.w900, height: 1.35))),
                  if (sub.isNotEmpty) ...[const SizedBox(height: 4), SizedBox(width: center ? null : 200, child: Text(sub, maxLines: 2, textAlign: center ? TextAlign.center : TextAlign.start, style: BK.t(BK.sm, w: FontWeight.w600)))],
                  if (btn.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(99)),
                      child: Text(btn, style: BK.t(BK.sm, w: FontWeight.w800)),
                    ),
                  ],
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

/// One row of products, switched by chips (وصل حديثاً ⚡ / الأكثر مبيعاً ⭐ / ...), with «عرض الكل».
class BoooTabbedRow extends StatefulWidget {
  final List<(String, List<Product>, VoidCallback)> tabs;
  const BoooTabbedRow(this.tabs, {super.key});
  @override
  State<BoooTabbedRow> createState() => _BoooTabbedRowState();
}

class _BoooTabbedRowState extends State<BoooTabbedRow> {
  int on = 0;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (widget.tabs.isEmpty) return const SizedBox.shrink();
    final k = on.clamp(0, widget.tabs.length - 1);
    final items = widget.tabs[k].$2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 38,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: widget.tabs.length + 1,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            if (i == widget.tabs.length) {
              return Center(
                child: GestureDetector(
                  onTap: widget.tabs[k].$3,
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(s.t('عرض الكل', 'View all'), style: BK.t(BK.sm, w: FontWeight.w800, deco: TextDecoration.underline))),
                ),
              );
            }
            final sel = i == k;
            return Semantics(
              button: true,
              selected: sel,
              child: GestureDetector(
                onTap: () => setState(() => on = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: sel ? BK.ink : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: sel ? BK.ink : BK.line)),
                  child: Text(widget.tabs[i].$1, style: BK.t(BK.sm, w: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? Colors.white : BK.ink)),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (context, box) {
        final w = (box.maxWidth - 32 - 12) / 2.15;
        final look = ProductLook.side;
        final h = ProductLook.extent(w, look);
        return SizedBox(
          height: h,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: ListView.separated(
              key: ValueKey(k),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              clipBehavior: Clip.none,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => SizedBox(width: w, height: h, child: ProductCard(items[i], look: look)),
            ),
          ),
        );
      }),
    ]);
  }
}

/// «توصيل في نفس اليوم 🚚» with the store's delivery note (App Studio, product page note).
class BoooDeliveryCard extends StatelessWidget {
  const BoooDeliveryCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final note = _pick(BzApp.instance.group('product'), 'note', s.ar);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(20)), border: Border.all(color: BK.line)),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(BK.r(14))),
            child: const Icon(Icons.local_shipping_outlined, color: BK.ink, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('توصيل في نفس اليوم 🚚', 'Same-day delivery 🚚'), style: BK.t(BK.base, w: FontWeight.w800)),
              if (note.isNotEmpty) Text(note, style: BK.t(BK.xs, w: FontWeight.w600, color: BK.mute, height: 1.5)),
            ]),
          ),
        ]),
      ),
    );
  }
}
