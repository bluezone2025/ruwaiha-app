import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_config.dart';
import '../config.dart';
import '../fonts.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'effects.dart';

/// End of the home page (App Studio "تذييل الصفحة"): simple | social | full.
/// Links come from the studio: WhatsApp number, Instagram / TikTok / Snapchat / X accounts, phone, email.
class HomeFooter extends StatelessWidget {
  const HomeFooter({super.key});

  static String _handle(String v) => v.trim().replaceAll('@', '');

  /// (icon, label, link) for every contact filled in the studio.
  static List<(IconData, String, String)> links(bool ar) {
    final f = BzApp.instance.group('footer');
    String v(String k) => '${f[k] ?? ''}'.trim();
    String web(String raw, String base) => raw.startsWith('http') ? raw : '$base${_handle(raw)}';
    final out = <(IconData, String, String)>[];
    final wa = v('whatsapp').replaceAll(RegExp(r'[^0-9]'), '');
    if (wa.isNotEmpty) out.add((Icons.chat_rounded, ar ? 'واتساب' : 'WhatsApp', 'https://wa.me/$wa'));
    if (v('instagram').isNotEmpty) out.add((Icons.camera_alt_outlined, ar ? 'إنستغرام' : 'Instagram', web(v('instagram'), 'https://instagram.com/')));
    if (v('tiktok').isNotEmpty) out.add((Icons.music_note_rounded, ar ? 'تيك توك' : 'TikTok', web(v('tiktok'), 'https://www.tiktok.com/@')));
    if (v('snapchat').isNotEmpty) out.add((Icons.photo_camera_front_outlined, ar ? 'سناب شات' : 'Snapchat', web(v('snapchat'), 'https://www.snapchat.com/add/')));
    if (v('x').isNotEmpty) out.add((Icons.alternate_email_rounded, 'X', web(v('x'), 'https://x.com/')));
    final phone = v('phone').replaceAll(RegExp(r'[^0-9+]'), '');
    if (phone.isNotEmpty) out.add((Icons.call_outlined, ar ? 'اتصال' : 'Call', 'tel:$phone'));
    if (v('email').contains('@')) out.add((Icons.mail_outline_rounded, ar ? 'البريد' : 'Email', 'mailto:${v('email')}'));
    return out;
  }

  static Future<void> open(String link) async {
    try {
      await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final bz = context.watch<BzApp>();
    final f = bz.group('footer');
    final style = bz.opt('footer', 'style', 'simple');
    final name = bz.brandName(s.ar).isNotEmpty ? bz.brandName(s.ar) : AppConfig.appName;
    final about = '${f[s.ar ? 'about_ar' : 'about_en'] ?? ''}'.trim();
    final all = links(s.ar);
    final year = DateTime.now().year;
    final copy = s.t('© $year $name. جميع الحقوق محفوظة', '© $year $name. All rights reserved');

    Widget round((IconData, String, String) l, {bool dark = false}) => Tooltip(
          message: l.$2,
          child: Pressable(
            onTap: () => open(l.$3),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dark ? const Color(0x1FFFFFFF) : RColors.surface,
                border: Border.all(color: dark ? const Color(0x33FFFFFF) : const Color(0x1A000000)),
              ),
              child: Icon(l.$1, size: 20, color: dark ? Colors.white : RColors.brown),
            ),
          ),
        );

    Widget logoOrName(Color color, {bool plate = false}) => bz.logo.isNotEmpty
        ? Container(
            padding: plate ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8) : EdgeInsets.zero,
            decoration: plate ? BoxDecoration(color: const Color(0xF2FFFFFF), borderRadius: BorderRadius.circular(Tokens.r(14))) : null,
            child: SizedBox(height: 40, width: 150, child: NetImage(bz.logo, fit: BoxFit.contain)),
          )
        : Text(name, style: AppFonts.style(size: 20, weight: FontWeight.w500, color: color));

    if (style == 'social') {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(children: [
          Text(s.t('تابعنا وتواصل معنا', 'Follow and contact us'), style: TX.section.copyWith(color: RColors.ink)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
            for (final l in all)
              Pressable(
                onTap: () => open(l.$3),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  decoration: BoxDecoration(color: RColors.surface, borderRadius: BorderRadius.circular(Tokens.r(14)), border: Border.all(color: const Color(0x14000000))),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(l.$1, size: 18, color: RColors.brown),
                    const SizedBox(width: 8),
                    Text(l.$2, style: AppFonts.style(size: 13, weight: FontWeight.w500, color: RColors.ink)),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: 18),
          Text(copy, textAlign: TextAlign.center, style: AppFonts.style(size: 11.5, color: RColors.muted)),
        ]),
      );
    }

    if (style == 'full') {
      return Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
        decoration: BoxDecoration(color: RColors.brownDark, borderRadius: BorderRadius.vertical(top: Radius.circular(Tokens.r(30)))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          logoOrName(Colors.white, plate: true),
          if (about.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(about, style: AppFonts.style(size: 13, color: const Color(0xCCFFFFFF))),
          ],
          if (all.isNotEmpty) ...[
            const SizedBox(height: 18),
            Wrap(spacing: 10, runSpacing: 10, children: [for (final l in all) round(l, dark: true)]),
          ],
          const SizedBox(height: 20),
          Container(height: 1, color: const Color(0x26FFFFFF)),
          const SizedBox(height: 14),
          Text(copy, style: AppFonts.style(size: 11.5, color: const Color(0x99FFFFFF))),
        ]),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(children: [
        Container(width: 40, height: 1, color: RColors.brown),
        const SizedBox(height: 18),
        logoOrName(RColors.ink),
        if (about.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(about, textAlign: TextAlign.center, style: AppFonts.style(size: 12.5, color: RColors.muted)),
        ],
        if (all.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [for (final l in all) round(l)]),
        ],
        const SizedBox(height: 16),
        Text(copy, textAlign: TextAlign.center, style: AppFonts.style(size: 11.5, color: RColors.muted)),
      ]),
    );
  }
}
