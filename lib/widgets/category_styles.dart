import 'package:flutter/material.dart';
import 'site_blocks.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../app_config.dart';
import '../config.dart';
import '../fonts.dart';
import '../screens/category_products_screen.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'effects.dart';

/// Shapes of the store sections (App Studio "شكل الأقسام").
///   home block: bento | circles | squares | cards | strip | list | pill
///   sections tab: grid2 | grid3 | list | large
class CategoryLook {
  static String get home => BzApp.instance.opt('categories', 'style', 'bento');
  static String get page => BzApp.instance.opt('categories', 'page', 'grid2');
}

void openCategory(BuildContext context, Category c) {
  // a tile of App Studio opens what it points to (a section, a product, a list, a link)
  final lt = '${c.raw['_link_type'] ?? ''}';
  if (lt.isNotEmpty) {
    openSiteLink(context, lt, '${c.raw['_link_value'] ?? ''}', title: c.title(true));
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(category: c)));
}

/// An App Studio section tile (name, picture, link) as a section, so every section shape can draw it.
Category tileCategory(Map<String, dynamic> m) {
  String t(String k) {
    final v = '${m[k] ?? ''}'.trim();
    return v == 'null' ? '' : v;
  }

  final ar = t('name_ar'), en = t('name_en');
  return Category({
    'id': int.tryParse(t('link_value')) ?? 0,
    'title_ar': ar.isNotEmpty ? ar : en,
    'title_en': en.isNotEmpty ? en : ar,
    'image': t('image'),
    '_link_type': t('link_type').isEmpty ? 'all' : t('link_type'),
    '_link_value': t('link_value'),
  });
}

const _fade = DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [Color(0xCC000000), Color(0x26000000), Color(0x00000000)],
      stops: [0, .5, 1],
    ),
  ),
);

/// A section picture with its name on a dark fade (cards, strip, large).
class CategoryPhotoCard extends StatelessWidget {
  final Category c;
  final double fontSize;
  const CategoryPhotoCard(this.c, {super.key, this.fontSize = 14});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return Pressable(
      onTap: () => openCategory(context, c),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Tokens.r(18)),
        child: Stack(fit: StackFit.expand, children: [
          Container(color: const Color(0xFF2C1D11), child: NetImage(c.image)),
          _fade,
          PositionedDirectional(
            start: 14,
            end: 14,
            bottom: 14,
            child: Row(children: [
              Expanded(
                child: Text(c.title(ar),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppFonts.style(size: fontSize, weight: FontWeight.w500, color: Colors.white)),
              ),
              Text(ar ? '←' : '→', style: const TextStyle(color: Colors.white)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Round pictures in a row that slides sideways, like stories.
class CategoryCircles extends StatelessWidget {
  final List<Category> cats;
  const CategoryCircles(this.cats, {super.key});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return SizedBox(
      height: 106,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, i) => Reveal(
          index: i,
          child: Pressable(
            onTap: () => openCategory(context, cats[i]),
            child: SizedBox(
              width: 72,
              child: Column(children: [
                Container(
                  width: 70,
                  height: 70,
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [RColors.brown, TokColor('accent', 0xFFC8A367)])),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    child: ClipOval(child: NetImage(cats[i].image)),
                  ),
                ),
                const SizedBox(height: 7),
                Text(cats[i].title(ar), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppFonts.style(size: 11.5, color: RColors.ink)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small square pictures, four in a row, the name under each one.
class CategorySquares extends StatelessWidget {
  final List<Category> cats;
  final int cols;
  const CategorySquares(this.cats, {super.key, this.cols = 4});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return LayoutBuilder(builder: (_, box) {
      final w = (box.maxWidth - 12 * (cols - 1)) / cols;
      return Wrap(spacing: 12, runSpacing: 14, children: [
        for (int i = 0; i < cats.length; i++)
          SizedBox(
            width: w,
            child: Reveal(
              index: i,
              child: Pressable(
                onTap: () => openCategory(context, cats[i]),
                child: Column(children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Tokens.r(14)),
                      child: Container(color: const Color(0xFFF3EFEA), child: NetImage(cats[i].image)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(cats[i].title(ar), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppFonts.style(size: 11.5, color: RColors.ink)),
                ]),
              ),
            ),
          ),
      ]);
    });
  }
}

/// Picture cards, two in a row, the name in a white pill on top of the picture (like the website).
class CategoryPills extends StatelessWidget {
  final List<Category> cats;
  const CategoryPills(this.cats, {super.key});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return LayoutBuilder(builder: (_, box) {
      final w = (box.maxWidth - 12) / 2;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (int i = 0; i < cats.length; i++)
          SizedBox(
            width: w,
            height: w * 16 / 15,
            child: Reveal(
              index: i,
              child: Pressable(
                onTap: () => openCategory(context, cats[i]),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(Tokens.r(20)),
                    border: Border.all(color: const Color(0xFFECECEC)),
                    boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 5))],
                  ),
                  child: Stack(fit: StackFit.expand, children: [
                    NetImage(cats[i].image),
                    Positioned(
                      top: 10,
                      left: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: const Color(0xFFECECEC)),
                          boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 3))],
                        ),
                        child: Text(cats[i].title(ar),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppFonts.style(size: 15, weight: FontWeight.w800, color: RColors.ink)),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]);
    });
  }
}

/// Picture cards, [cols] in a row.
class CategoryCards extends StatelessWidget {
  final List<Category> cats;
  final int cols;
  final double ratio;
  const CategoryCards(this.cats, {super.key, this.cols = 2, this.ratio = .85});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, box) {
      final w = (box.maxWidth - 12 * (cols - 1)) / cols;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (int i = 0; i < cats.length; i++)
          SizedBox(width: w, height: w / ratio, child: Reveal(index: i, child: CategoryPhotoCard(cats[i], fontSize: cols > 2 ? 12.5 : 14))),
      ]);
    });
  }
}

/// Wide picture cards in a row that slides sideways.
class CategoryStrip extends StatelessWidget {
  final List<Category> cats;
  const CategoryStrip(this.cats, {super.key});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => SizedBox(width: 230, child: Reveal(index: i, child: CategoryPhotoCard(cats[i]))),
      ),
    );
  }
}

/// Rows with a small picture, the name and an arrow.
class CategoryList extends StatelessWidget {
  final List<Category> cats;
  const CategoryList(this.cats, {super.key});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    return Column(children: [
      for (int i = 0; i < cats.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Reveal(
            index: i,
            child: Pressable(
              onTap: () => openCategory(context, cats[i]),
              child: Container(
                height: 76,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: RColors.surface,
                  borderRadius: BorderRadius.circular(Tokens.r(16)),
                  boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 12, offset: Offset(0, 4))],
                ),
                child: Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(Tokens.r(12)), child: SizedBox(width: 60, height: 60, child: NetImage(cats[i].image))),
                  const SizedBox(width: 14),
                  Expanded(child: Text(cats[i].title(ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: TX.title.copyWith(color: RColors.ink))),
                  Icon(ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: RColors.muted),
                  const SizedBox(width: 4),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}
