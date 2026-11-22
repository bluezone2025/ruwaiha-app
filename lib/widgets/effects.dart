import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_config.dart';
import 'common.dart';

/// Motion from App Studio ("الحركة والأنيميشن"):
///   level: none | calm | normal | lively (how things appear and react to taps)
///   page:  slide | fade | zoom | up (opening a page)
///   add:   fly | pop | none (adding to the bag)
/// Builds without a platform design keep the built-in motion.
class Motion {
  static String _o(String k, String def) => BzApp.instance.active ? BzApp.instance.opt('motion', k, def) : def;
  static String get level => _o('level', 'normal');
  static String get page => _o('page', 'slide');
  static String get add => _o('add', 'fly');

  /// How much a pressed card shrinks.
  static double get press {
    switch (level) {
      case 'none':
        return 1;
      case 'calm':
        return .97;
      case 'lively':
        return .9;
    }
    return .94;
  }
}

/// Little touches: the chime, the haptic tap, the product flying to the bag and the bag bouncing.
class CartFx {
  static AudioPlayer? _player;
  static final List<GlobalKey> _targets = [];

  /// Goes up every time something lands in the bag; bag icons listen to it and bounce.
  static final ValueNotifier<int> bump = ValueNotifier<int>(0);

  static void register(GlobalKey k) {
    _targets.remove(k);
    _targets.add(k);
  }

  static void unregister(GlobalKey k) => _targets.remove(k);

  static Future<void> ding() async {
    if (!BzApp.instance.feature('sound')) return;
    try {
      final p = _player ??= AudioPlayer();
      await p.stop();
      await p.play(AssetSource('sounds/add.wav'), volume: .55, mode: PlayerMode.lowLatency);
    } catch (_) {}
  }

  static Rect? rectOf(BuildContext? c) {
    if (c == null) return null;
    final ro = c.findRenderObject();
    if (ro is RenderBox && ro.attached && ro.hasSize) return ro.localToGlobal(Offset.zero) & ro.size;
    return null;
  }

  /// The bag icon that is on screen now (not one under another page or in a hidden tab).
  static Rect? _visibleTarget() {
    for (final k in _targets.reversed) {
      final c = k.currentContext;
      if (c == null) continue;
      final route = ModalRoute.of(c);
      if (route != null && !route.isCurrent) continue;
      if (!TickerMode.of(c)) continue;
      final r = rectOf(c);
      if (r != null && r.width > 0) return r;
    }
    return null;
  }

  /// Chime + haptic + the product photo flying from [context] (or [from]) to the bag.
  static void celebrate(BuildContext context, String image, {Rect? from}) {
    HapticFeedback.mediumImpact();
    ding();
    final style = Motion.level == 'none' ? 'none' : Motion.add;
    if (style == 'none') return;
    if (style == 'pop') {
      bump.value++;
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final start = from ?? rectOf(context);
    if (overlay == null || start == null) {
      bump.value++;
      return;
    }
    final mq = MediaQuery.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final end = _visibleTarget()?.center ?? Offset(rtl ? 40 : mq.size.width - 40, mq.padding.top + 36);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Flyer(
        start: start,
        end: end,
        image: image,
        onDone: () {
          entry.remove();
          bump.value++;
        },
      ),
    );
    overlay.insert(entry);
  }
}

class _Flyer extends StatefulWidget {
  final Rect start;
  final Offset end;
  final String image;
  final VoidCallback onDone;
  const _Flyer({required this.start, required this.end, required this.image, required this.onDone});
  @override
  State<_Flyer> createState() => _FlyerState();
}

class _FlyerState extends State<_Flyer> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 780));

  @override
  void initState() {
    super.initState();
    c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.start.center;
    final b = widget.end;
    final ctrl = Offset((a.dx + b.dx) / 2, math.min(a.dy, b.dy) - 140);
    final startSize = math.min(96.0, math.max(56.0, widget.start.shortestSide * .55));
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: c,
        builder: (_, __) {
          final t = Curves.easeInOutCubic.transform(c.value);
          final p = Offset(
            (1 - t) * (1 - t) * a.dx + 2 * (1 - t) * t * ctrl.dx + t * t * b.dx,
            (1 - t) * (1 - t) * a.dy + 2 * (1 - t) * t * ctrl.dy + t * t * b.dy,
          );
          final size = startSize + (20 - startSize) * t;
          final pop = c.value < .15 ? 1 + c.value * 1.2 : 1.18 - .18 * ((c.value - .15) / .85);
          return Stack(children: [
            Positioned(
              left: p.dx - size / 2,
              top: p.dy - size / 2,
              child: Opacity(
                opacity: c.value > .9 ? (1 - c.value) * 10 : 1,
                child: Transform.rotate(
                  angle: -t * math.pi / 5,
                  child: Transform.scale(
                    scale: pop,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [BoxShadow(color: Color(0x553B0813), blurRadius: 16, offset: Offset(0, 8))],
                      ),
                      child: ClipOval(child: NetImage(widget.image)),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// Wrap a bag icon: products fly to it, and it bounces when they land.
class CartTarget extends StatefulWidget {
  final Widget child;
  const CartTarget({super.key, required this.child});
  @override
  State<CartTarget> createState() => _CartTargetState();
}

class _CartTargetState extends State<CartTarget> with SingleTickerProviderStateMixin {
  final key = GlobalKey();
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  void _bounce() {
    if (mounted) c.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    CartFx.register(key);
    CartFx.bump.addListener(_bounce);
  }

  @override
  void dispose() {
    CartFx.unregister(key);
    CartFx.bump.removeListener(_bounce);
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (_, child) {
        final v = c.isAnimating ? math.sin(c.value * math.pi) * (1 - c.value * .4) : 0.0;
        return Transform.scale(scale: 1 + .32 * v, child: child);
      },
      child: KeyedSubtree(key: key, child: widget.child),
    );
  }
}

/// Fades and slides its child in when it first appears; [index] staggers lists.
class Reveal extends StatelessWidget {
  final Widget child;
  final int index;
  final double offset;
  const Reveal({super.key, required this.child, this.index = 0, this.offset = 24});
  @override
  Widget build(BuildContext context) {
    final level = Motion.level;
    if (level == 'none') return child;
    if (level == 'lively') {
      final delay = math.min(index * .07, .45);
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Interval(delay, 1, curve: Curves.easeOutBack),
        builder: (_, v, c) => Opacity(
          opacity: v.clamp(0, 1).toDouble(),
          child: Transform.translate(offset: Offset(0, (1 - v) * offset * 1.6), child: Transform.scale(scale: .92 + .08 * v, child: c)),
        ),
        child: child,
      );
    }
    final calm = level == 'calm';
    final delay = math.min(index * (calm ? .05 : .08), calm ? .3 : .5);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: calm ? 900 : 750),
      curve: Interval(delay, 1, curve: Curves.easeOutCubic),
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * offset * (calm ? .45 : 1)), child: c)),
      child: child,
    );
  }
}

/// Shrinks a little while pressed.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => down = true),
      onTapCancel: () => setState(() => down = false),
      onTapUp: (_) => setState(() => down = false),
      onTap: widget.onTap,
      child: AnimatedScale(scale: down ? Motion.press : 1, duration: const Duration(milliseconds: 120), child: widget.child),
    );
  }
}

/// Soft moving shine for loading placeholders.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment(-1.5 + 3 * c.value, -.2),
          end: Alignment(-.5 + 3 * c.value, .2),
          colors: const [Color(0x00FFFFFF), Color(0x80FFFFFF), Color(0x00FFFFFF)],
        ).createShader(r),
        child: child,
      ),
      child: widget.child,
    );
  }
}

class SkeletonBox extends StatelessWidget {
  final double? width, height;
  final double radius;
  const SkeletonBox({super.key, this.width, this.height, this.radius = 14});
  @override
  Widget build(BuildContext context) =>
      Container(width: width, height: height, decoration: BoxDecoration(color: const Color(0xFFEDE6DE), borderRadius: BorderRadius.circular(radius)));
}

/// Placeholder grid while products load.
class GridSkeleton extends StatelessWidget {
  final int count;
  const GridSkeleton({super.key, this.count = 6});
  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: LayoutBuilder(builder: (_, box) {
        final w = (box.maxWidth - 16 * 2 - 12) / 2;
        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 12, runSpacing: 12, children: [
            for (int i = 0; i < count; i++)
              SizedBox(
                width: w,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SkeletonBox(width: w, height: w * 1.1, radius: 18),
                  const SizedBox(height: 10),
                  SkeletonBox(width: w * .8, height: 12, radius: 6),
                  const SizedBox(height: 8),
                  SkeletonBox(width: w * .45, height: 12, radius: 6),
                ]),
              ),
          ]),
        );
      }),
    );
  }
}
