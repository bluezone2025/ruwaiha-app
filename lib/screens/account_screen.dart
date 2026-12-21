import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_config.dart';
import '../booo/addresses.dart';
import '../booo/gift_cards.dart';
import '../booo/header.dart';
import '../booo/invoice.dart';
import '../booo/kit.dart';
import '../booo/pages.dart';
import '../config.dart';
import '../fonts.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import 'auth_screens.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  /// The Booo account page, in the app's own polished look: a profile card (sign in / create account for a
  /// visitor), four shortcuts in one card, then the settings and help as titled groups; WhatsApp only when
  /// the store has set a number; sign out and delete account at the end.
  Widget _booo(BuildContext context, AppState s) {
    final u = s.user ?? {};
    final name = '${u['name'] ?? ''}'.trim();
    final contact = '${(u['phone'] ?? '').toString().isNotEmpty ? u['phone'] : u['email'] ?? ''}';
    void go(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    void signedGo(Widget page) => go(s.signedIn ? page : const LoginScreen());
    final chevron = Icon(s.ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, size: 20, color: const Color(0xFFB5B5B5));

    Widget iconBox(Widget icon, {Color color = const Color(0xFFF4F6F1)}) => Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(BK.r(11))),
          child: icon,
        );
    Widget row(Widget lead, String t, VoidCallback onTap, {Widget? trail, bool last = false, Color? textColor}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFF1F1F1)))),
              child: Row(children: [
                lead,
                const SizedBox(width: 12),
                Expanded(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(BK.base, w: FontWeight.w700, color: textColor ?? BK.ink))),
                trail ?? chevron,
              ]),
            ),
          ),
        );
    Widget group(String title, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 22, 6, 8),
            child: Text(title, style: BK.t(BK.sm, w: FontWeight.w800, color: BK.mute)),
          ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(20)), boxShadow: BK.card, border: Border.all(color: const Color(0xFFF0F0F0))),
            child: Column(children: rows),
          ),
        ]);
    Widget shortcut(IconData icon, String t, VoidCallback onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(BK.r(16)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(color: BK.main, shape: BoxShape.circle),
                  child: Icon(icon, size: 22, color: BK.ink),
                ),
                const SizedBox(height: 8),
                FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: BK.t(12.5, w: FontWeight.w800))),
              ]),
            ),
          ),
        );
    Widget lang() => Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: const Color(0xFFF4F4F4), borderRadius: BorderRadius.circular(BK.r(11))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final e in const [('ar', 'عربي'), ('en', 'English')])
              GestureDetector(
                onTap: () => s.setLang(e.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: (e.$1 == 'ar') == s.ar ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(BK.r(9)),
                    boxShadow: (e.$1 == 'ar') == s.ar ? const [BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))] : null,
                  ),
                  child: Text(e.$2, style: BK.t(BK.xs, w: (e.$1 == 'ar') == s.ar ? FontWeight.w800 : FontWeight.w600, color: (e.$1 == 'ar') == s.ar ? BK.ink : BK.mute)),
                ),
              ),
          ]),
        );
    Widget pill(String t, VoidCallback onTap, {bool solid = true}) => Expanded(
          child: Pressable(
            onTap: onTap,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: solid ? BK.ink : Colors.white,
                borderRadius: BorderRadius.circular(BK.r(14)),
                border: solid ? null : Border.all(color: const Color(0xFFE2E2E2)),
              ),
              child: Text(t, style: BK.t(BK.sm, w: FontWeight.w800, color: solid ? Colors.white : BK.ink)),
            ),
          ),
        );
    final wa = boooWhatsapp();
    final initial = s.signedIn && name.isNotEmpty ? name.characters.first.toUpperCase() : '';

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F5),
      body: SafeArea(
        bottom: false,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 32), physics: const BouncingScrollPhysics(), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(s.t('حسابي', 'My account'), style: BK.t(24, w: FontWeight.w900)),
          ),
          const SizedBox(height: 14),
          // the profile card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BK.r(24)),
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [BK.main, Color.lerp(BK.main, Colors.white, .65)!],
              ),
              boxShadow: BK.card,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: BK.card),
                  child: initial.isNotEmpty ? Text(initial, style: BK.t(23, w: FontWeight.w900)) : const Icon(Icons.person_rounded, size: 30, color: BK.ink),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.signedIn ? (name.isNotEmpty ? name : s.t('أهلاً بك', 'Welcome')) : s.t('أهلاً بك 👋', 'Welcome 👋'),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: BK.t(BK.lg, w: FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text(s.signedIn ? contact : s.t('سجّل دخولك لتتابع طلباتك وعناوينك ومفضلتك', 'Sign in to follow your orders, addresses and wishlist'),
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: BK.t(BK.xs, w: FontWeight.w600, color: const Color(0xFF555555), height: 1.45)),
                  ]),
                ),
                if (s.signedIn)
                  BoooCircle(size: 40, onTap: () => go(const BoooProfileScreen()), child: const Icon(Icons.edit_outlined, size: 18, color: BK.ink)),
              ]),
              if (!s.signedIn) ...[
                const SizedBox(height: 16),
                Row(children: [
                  pill(s.t('تسجيل الدخول', 'Sign in'), () => go(const LoginScreen())),
                  const SizedBox(width: 10),
                  pill(s.t('إنشاء حساب', 'Create account'), () => go(const RegisterScreen()), solid: false),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          // shortcuts, in one card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(20)), boxShadow: BK.card, border: Border.all(color: const Color(0xFFF0F0F0))),
            child: Row(children: [
              shortcut(Icons.inventory_2_outlined, s.t('طلباتي', 'Orders'), () => signedGo(const OrdersScreen())),
              shortcut(Icons.location_on_outlined, s.t('عناويني', 'Addresses'), () => signedGo(const BoooAddressesScreen())),
              shortcut(Icons.favorite_border_rounded, s.t('المفضلة', 'Wishlist'), () => Shell.goTab(context, 2)),
              shortcut(Icons.notifications_none_rounded, s.t('الإشعارات', 'Alerts'), () => go(const BoooNotificationsScreen())),
            ]),
          ),
          group(s.t('الإعدادات', 'Settings'), [
            row(iconBox(const Icon(Icons.language_rounded, size: 18, color: BK.ink)), s.t('اللغة', 'Language'), () => s.setLang(s.ar ? 'en' : 'ar'), trail: lang(), last: !s.signedIn),
            if (s.signedIn) row(iconBox(const Icon(Icons.person_outline_rounded, size: 18, color: BK.ink)), s.t('بياناتي', 'My details'), () => go(const BoooProfileScreen()), last: true),
          ]),
          group(s.t('المساعدة والمعلومات', 'Help & info'), [
            if (context.select<CartState, bool>((c) => c.giftCards))
              row(iconBox(const Icon(Icons.card_giftcard_rounded, size: 18, color: BK.ink)), s.t('بطاقات الهدايا', 'Gift cards'), () => go(const BoooGiftCardsScreen())),
            row(iconBox(const Icon(Icons.support_agent_rounded, size: 18, color: BK.ink)), s.t('تواصل معنا', 'Contact us'), () => go(const ContactScreen())),
            if (wa.isNotEmpty)
              row(iconBox(const Icon(Icons.chat_rounded, size: 18, color: Color(0xFF25A244)), color: const Color(0xFFE9F7EE)), s.t('راسلنا على واتساب', 'Chat on WhatsApp'),
                  () => launchUrl(Uri.parse('https://wa.me/$wa'), mode: LaunchMode.externalApplication)),
            // the store's own pages (privacy, terms, delivery...) as the website shows them
            BoooPageLinks(row: (icon, t, onTap) => row(iconBox(Text(icon, style: const TextStyle(fontSize: 16))), t, onTap)),
          ]),
          if (s.signedIn) ...[
            const SizedBox(height: 22),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(20)), boxShadow: BK.card, border: Border.all(color: const Color(0xFFF0F0F0))),
              child: Column(children: [
                row(iconBox(const Icon(Icons.logout_rounded, size: 18, color: Color(0xFFD64545)), color: const Color(0xFFFDECEC)), s.t('تسجيل الخروج', 'Sign out'), () async {
                  await s.logout();
                  if (context.mounted) {
                    context.read<WishlistState>().clear();
                    context.read<CartState>().refresh();
                  }
                }, textColor: const Color(0xFFD64545), trail: const SizedBox.shrink()),
                row(iconBox(const Icon(Icons.person_remove_outlined, size: 18, color: BK.mute)), s.t('حذف الحساب', 'Delete account'), () => confirmDelete(context),
                    last: true, textColor: BK.mute, trail: const SizedBox.shrink()),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (BK.live(context)) return _booo(context, s);
    final u = s.user ?? {};
    final name = '${u['name'] ?? ''}';
    return Scaffold(
      appBar: BrandHeader(title: s.t('حسابي', 'My account')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [RColors.brown, RColors.brownDark]),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Colors.white,
              child: Text(name.isNotEmpty ? name.characters.first.toUpperCase() : 'R', style: const TextStyle(color: RColors.brownInk, fontWeight: FontWeight.w600, fontSize: 22)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.signedIn ? s.t('أهلًا بك', 'Welcome') : s.t('أهلًا بك في رويحه', 'Welcome to Ruwaiha'), style: const TextStyle(color: Color(0xFFF3E3D1), fontSize: 13)),
                Text(s.signedIn ? (name.isEmpty ? '${u['email'] ?? ''}' : name) : s.t('سجّل الدخول لمتابعة طلباتك', 'Sign in to follow your orders'),
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w500)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        if (!s.signedIn)
          ElevatedButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
            style: brownButton(),
            child: Text(s.t('تسجيل الدخول / إنشاء حساب', 'Sign in / Create account')),
          ),
        if (s.signedIn) ...[
          _Tile(Icons.receipt_long_outlined, s.t('طلباتي', 'My orders'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersScreen()))),
          _Tile(Icons.favorite_border, s.t('المفضلة', 'Favourites'), () => Shell.goTab(context, 2)),
        ],
        const SizedBox(height: 8),
        _Tile(Icons.language, s.t('اللغة: العربية', 'Language: English'), () => s.setLang(s.ar ? 'en' : 'ar')),
        _Tile(Icons.support_agent_rounded, s.t('تواصل معنا', 'Contact us'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ContactScreen()))),
        _Tile(Icons.info_outline, s.t('من نحن', 'About us'), () => openInfo(context, 'about', s.t('من نحن', 'About us'))),
        _Tile(Icons.privacy_tip_outlined, s.t('سياسة الخصوصية', 'Privacy policy'), () => openInfo(context, 'privacy_policy', s.t('سياسة الخصوصية', 'Privacy policy'))),
        _Tile(Icons.description_outlined, s.t('الشروط والأحكام', 'Terms & conditions'), () => openInfo(context, 'terms', s.t('الشروط والأحكام', 'Terms & conditions'))),
        _Tile(Icons.assignment_return_outlined, s.t('سياسة الاستبدال والاسترجاع', 'Returns & refunds'), () => openInfo(context, 'returns', s.t('سياسة الاستبدال والاسترجاع', 'Returns & refunds'))),
        if (s.signedIn) ...[
          const SizedBox(height: 8),
          _Tile(Icons.logout_rounded, s.t('تسجيل الخروج', 'Sign out'), () async {
            await s.logout();
            if (context.mounted) {
              context.read<WishlistState>().clear();
              context.read<CartState>().refresh();
            }
          }, danger: true),
          _Tile(Icons.person_remove_outlined, s.t('حذف الحساب', 'Delete account'), () => confirmDelete(context), danger: true),
        ],
        const SizedBox(height: 24),
        const Center(child: Text(AppConfig.appName, style: TextStyle(color: RColors.muted, fontSize: 12))),
      ]),
    );
  }

  Future<void> confirmDelete(BuildContext context) async {
    final s = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(s.t('حذف الحساب', 'Delete account')),
        content: Text(s.t('سيتم حذف حسابك وبياناتك نهائيًا ولا يمكن التراجع عن ذلك. هل تريد المتابعة؟', 'Your account and data will be deleted permanently. This cannot be undone. Continue?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.t('إلغاء', 'Cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(s.t('حذف نهائي', 'Delete'), style: const TextStyle(color: RColors.sale))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await s.deleteAccount();
      if (context.mounted) {
        context.read<WishlistState>().clear();
        context.read<CartState>().clearLocal();
        toast(context, s.t('تم حذف الحساب', 'Account deleted'));
      }
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final bool danger;
  const _Tile(this.icon, this.text, this.onTap, {this.danger = false});
  @override
  Widget build(BuildContext context) {
    final c = danger ? RColors.sale : RColors.ink;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: RColors.line)),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: danger ? const Color(0xFFFBEAE6) : RColors.sand, borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, color: danger ? RColors.sale : RColors.brownInk, size: 20),
        ),
        title: Text(text, style: TX.title.copyWith(fontWeight: TX.regular, color: c)),
        trailing: Icon(Directionality.of(context) == TextDirection.rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: RColors.muted),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

/// Store pages (about, privacy, terms, returns) shown inside the app.
Future<void> openInfo(BuildContext context, String type, String title) async {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => InfoScreen(type: type, title: title)));
}

/// One block of a store page: a heading, a paragraph or a list item.
class _Block {
  final String kind; // h | p | li
  final String text;
  const _Block(this.kind, this.text);
}

class InfoScreen extends StatefulWidget {
  final String type, title;
  const InfoScreen({super.key, required this.type, required this.title});
  @override
  State<InfoScreen> createState() => _InfoScreenState();
}

class _InfoScreenState extends State<InfoScreen> {
  List<_Block> blocks = [];
  bool loading = true, failed = false;

  static const pages = {
    // page path, then the content areas to read (alternatives separated by |).
    'about': ['/aboutUs', '.wf-about-story, .wf-about-values|main'],
    'privacy_policy': ['/privacy-policy', '.legal-v2__body|main'],
    'terms': ['/terms-and-conditions', '.legal-v2__body|main'],
    'returns': ['/returns-and-refunds', '.legal-v2__body|main'],
  };

  @override
  void initState() {
    super.initState();
    load();
  }

  /// Reads the page the store edits in its dashboard and turns it into native text (no browser).
  Future<void> load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    final ar = context.read<AppState>().ar;
    final page = pages[widget.type]!;
    try {
      final r = await http.get(Uri.parse('${AppConfig.siteUrl}${page[0]}'), headers: {'Accept': 'text/html', 'Accept-Language': ar ? 'ar' : 'en'});
      final doc = html_parser.parse(r.body);
      doc.querySelectorAll('script, style, noscript, header, footer, nav, form, button, svg').forEach((e) => e.remove());
      final out = <_Block>[];
      final seen = <String>{};
      for (final sel in page[1].split('|')) {
        final roots = doc.querySelectorAll(sel.trim());
        if (roots.isEmpty) continue;
        for (final root in roots) {
          for (final e in root.querySelectorAll('h1, h2, h3, h4, p, li')) {
            final t = e.text.replaceAll(RegExp(r'\s+'), ' ').trim();
            if (t.length < 2 || seen.contains(t) || t == widget.title) continue;
            if (e.querySelectorAll('p, li').isNotEmpty) continue;
            seen.add(t);
            final tag = e.localName ?? 'p';
            out.add(_Block(tag.startsWith('h') ? 'h' : (tag == 'li' ? 'li' : 'p'), t));
          }
        }
        if (out.isNotEmpty) break;
      }
      blocks = out;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final empty = blocks.isEmpty || blocks.every((b) => b.text.contains('سيتم إضافة') || b.text.toLowerCase().contains('will be added'));
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: widget.title),
      body: loading
          ? const GridSkeleton(count: 2)
          : failed
              ? ErrorRetry(s.t('تعذر تحميل الصفحة', 'Could not load the page'), load)
              : empty
                  ? EmptyState(
                      icon: Icons.hourglass_empty_rounded,
                      title: s.t('سيتم نشر محتوى هذه الصفحة قريبًا.\nلأي استفسار يسعدنا تواصلك معنا.', 'This page will be published soon.\nFor any question, contact us.'),
                      button: s.t('تواصل معنا', 'Contact us'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ContactScreen())),
                    )
                  : ListView(padding: const EdgeInsets.fromLTRB(22, 22, 22, 40), children: [
                      for (int i = 0; i < blocks.length; i++)
                        Reveal(
                          index: i,
                          child: Padding(
                            padding: EdgeInsets.only(top: blocks[i].kind == 'h' && i > 0 ? 18 : 0, bottom: 8),
                            child: blocks[i].kind == 'li'
                                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    const Padding(padding: EdgeInsets.only(top: 9), child: CircleAvatar(radius: 3, backgroundColor: RColors.brown)),
                                    const SizedBox(width: 10),
                                    Expanded(child: Text(blocks[i].text, style: TX.body.copyWith(color: RColors.text))),
                                  ])
                                : Text(
                                    blocks[i].text,
                                    style: blocks[i].kind == 'h'
                                        ? TX.section.copyWith(color: RColors.ink, height: 1.5)
                                        : TX.body.copyWith(color: RColors.text, height: 1.9),
                                  ),
                          ),
                        ),
                    ]),
    );
  }
}

/// Contact page inside the app: phone, WhatsApp, email and social accounts from the dashboard settings.
class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    String digits(String v) => v.replaceAll(RegExp(r'[^0-9]'), '');
    final phone = digits(s.settingText(['phone', 'mobile']));
    var wa = digits(s.settingText(['whatsapp', 'whatsapp_number']));
    if (wa.isEmpty) wa = phone;
    if (wa.length == 8) wa = '965$wa';
    final mail = s.settingText(['email', 'contact_email']);
    final insta = s.settingText(['instagram_link']);
    final snap = s.settingText(['snapchat_link']);
    final x = s.settingText(['twitter_link']);
    final address = s.settingText(['address']);
    final rows = <(IconData, String, String, Uri)>[
      if (wa.isNotEmpty) (Icons.chat_rounded, s.t('واتساب', 'WhatsApp'), '+$wa', Uri.parse('https://wa.me/$wa')),
      if (phone.isNotEmpty) (Icons.call_rounded, s.t('اتصال', 'Call'), phone, Uri.parse('tel:$phone')),
      if (mail.isNotEmpty) (Icons.mail_rounded, s.t('البريد الإلكتروني', 'Email'), mail, Uri.parse('mailto:$mail')),
      if (insta.startsWith('http')) (Icons.camera_alt_rounded, 'Instagram', insta.replaceAll(RegExp(r'^https?://(www\.)?'), ''), Uri.parse(insta)),
      if (snap.startsWith('http')) (Icons.chat_bubble_rounded, 'Snapchat', snap.replaceAll(RegExp(r'^https?://(www\.)?'), ''), Uri.parse(snap)),
      if (x.startsWith('http')) (Icons.alternate_email_rounded, 'X', x.replaceAll(RegExp(r'^https?://(www\.)?'), ''), Uri.parse(x)),
    ];
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: s.t('تواصل معنا', 'Contact us')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Reveal(
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [TokColor.garnet, TokColor('hero', 0xFF3B0813), TokColor('primary', 0xFF6B1024)]),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.support_agent_rounded, color: Color(0xFFF7F3EE), size: 34),
              const SizedBox(height: 12),
              Text(s.t('يسعدنا تواصلك معنا', 'We are happy to hear from you'), style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w400)),
              const SizedBox(height: 6),
              Text(s.t('لأي استفسار عن منتج أو طلب، تواصل معنا وسنرد عليك في أقرب وقت.', 'For any question about a product or an order, reach us and we will reply soon.'),
                  style: const TextStyle(color: Color(0xCCF7F3EE), fontSize: 13.5, height: 1.7, fontWeight: FontWeight.w300)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        for (int i = 0; i < rows.length; i++)
          Reveal(
            index: i + 1,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => launchUrl(rows[i].$4, mode: LaunchMode.externalApplication),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: const Color(0x0F6B1024), borderRadius: BorderRadius.circular(14)),
                        child: Icon(rows[i].$1, color: RColors.brownInk, size: 21),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(rows[i].$2, style: TX.title.copyWith(color: RColors.ink)),
                          const SizedBox(height: 2),
                          Text(rows[i].$3, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(color: RColors.muted, fontSize: 12.5)),
                        ]),
                      ),
                      Icon(s.ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: RColors.muted),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        if (address.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              const Icon(Icons.location_on_outlined, color: RColors.muted, size: 18),
              const SizedBox(width: 6),
              Text(address, style: const TextStyle(color: RColors.muted, fontSize: 13)),
            ]),
          ),
      ]),
    );
  }
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Map<String, dynamic>> orders = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await ApiClient.instance.get('/orders');
      orders = asList(dig(r, ['data', 'orders']) ?? r['data']);
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'x';
    }
    if (mounted) setState(() => loading = false);
  }

  /// One order as the website lists it: #id, status, gift, date, the pieces' pictures, total, invoice.
  Widget _boooOrder(AppState s, Map<String, dynamic> o) {
    const st = {
      'pending': ['قيد الانتظار', 'Pending', 'y'],
      'in_process': ['قيد التجهيز', 'Being prepared', 'g'],
      'processing': ['قيد التجهيز', 'Being prepared', 'g'],
      'shipped': ['قيد التوصيل', 'Out for delivery', 'g'],
      'delivered': ['تم التوصيل', 'Delivered', 'w'],
      'cancelled': ['ملغي', 'Cancelled', 'g'],
      'canceled': ['ملغي', 'Cancelled', 'g'],
    };
    final m = st['${o['status'] ?? ''}'.toLowerCase()];
    final label = m == null ? '${o['status_in_language'] ?? o['status'] ?? ''}' : (s.ar ? m[0] : m[1]);
    final bg = m == null || m[2] == 'w' ? Colors.white : (m[2] == 'y' ? BK.yellow : BK.main);
    final pics = [
      for (final it in asList(o['items'] ?? o['order_items']))
        '${dig(it, ['product', 'image_url']) ?? dig(it, ['product', 'image']) ?? it['image'] ?? ''}',
    ].where((x) => x.startsWith('http')).toList();
    final when = '${o['created_at'] ?? ''}'.replaceAll('T', ' ');
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: asInt(o['id'])))),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(BK.r(16)), border: Border.all(color: BK.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 6, children: [
            Text('#${o['id']}', style: BK.t(BK.base, w: FontWeight.w900)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: bg == Colors.white ? Border.all(color: BK.line) : null),
              child: Text(label, style: BK.t(BK.xs, w: FontWeight.w900)),
            ),
            if (o['gift_send'] == true || o['gift_send'] == 1)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(99)),
                child: Text('🎁 ${s.t('هدية', 'Gift')}', style: BK.t(BK.xs, w: FontWeight.w900)),
              ),
          ]),
          const SizedBox(height: 4),
          Text(when.length > 16 ? when.substring(0, 16) : when, style: BK.t(BK.xs, color: BK.mute)),
          if (pics.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final p in pics)
                  Container(
                    width: 48,
                    height: 48,
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(BK.r(12)), border: Border.all(color: BK.line)),
                    child: NetImage(p),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: BK.line))),
            child: Row(children: [
              Expanded(
                child: Text.rich(TextSpan(style: BK.t(BK.sm, color: BK.mute), children: [
                  TextSpan(text: '${s.t('الإجمالي:', 'Total:')} '),
                  TextSpan(text: BK.kwd(asDouble(o['total']), s.ar), style: BK.t(BK.md, w: FontWeight.w900)),
                ])),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(BK.r(12))),
                child: Text('📄 ${s.t('عرض الطلب', 'View order')}', style: BK.t(BK.xs, w: FontWeight.w800)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (BK.live(context)) {
      return Scaffold(
        backgroundColor: BK.bg,
        appBar: BrandHeader(showBack: true, title: s.t('سجل طلباتي', 'My orders')),
        body: loading
            ? const Center(child: CircularProgressIndicator(color: BK.ink, strokeWidth: 2))
            : RefreshIndicator(
                color: BK.ink,
                onRefresh: load,
                child: ListView(padding: const EdgeInsets.all(16), physics: const AlwaysScrollableScrollPhysics(), children: [
                  if (error != null) ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load),
                  if (error == null && orders.isEmpty) Text(s.t('لا توجد طلبات حتى الآن.', 'No orders yet.'), style: BK.t(BK.sm, color: BK.mute)),
                  for (final o in orders) ...[_boooOrder(s, o), const SizedBox(height: 12)],
                ]),
              ),
      );
    }
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: s.t('طلباتي', 'My orders')),
      body: loading
          ? const Loading()
          : error != null
              ? ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load)
              : orders.isEmpty
                  ? EmptyState(icon: Icons.receipt_long_outlined, title: s.t('لا توجد طلبات حتى الآن', 'No orders yet'))
                  : RefreshIndicator(
                      color: RColors.brownInk,
                      onRefresh: load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: orders.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final o = orders[i];
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: asInt(o['id'])))),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: RColors.line)),
                              child: Row(children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(color: RColors.sand, borderRadius: BorderRadius.circular(12)),
                                  child: const Icon(Icons.inventory_2_outlined, color: RColors.brownInk),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('${s.t('طلب رقم', 'Order')} #${o['id']}', style: const TextStyle(fontWeight: FontWeight.w500)),
                                    Text('${o['created_at'] ?? ''}'.split('T').first, style: const TextStyle(color: RColors.muted, fontSize: 12.5)),
                                  ]),
                                ),
                                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text(money(asDouble(o['total']), s.ar), style: const TextStyle(fontWeight: FontWeight.w600, color: RColors.brownInk)),
                                  StatusChip('${o['status'] ?? ''}'),
                                ]),
                              ]),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final ar = context.watch<AppState>().ar;
    const map = {
      'pending': ['قيد المراجعة', 'Pending'],
      'processing': ['قيد التجهيز', 'Processing'],
      'shipped': ['تم الشحن', 'Shipped'],
      'delivered': ['تم التوصيل', 'Delivered'],
      'completed': ['مكتمل', 'Completed'],
      'cancelled': ['ملغي', 'Cancelled'],
      'canceled': ['ملغي', 'Cancelled'],
    };
    final m = map[status.toLowerCase()];
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: RColors.sandSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: RColors.line)),
      child: Text(m == null ? status : (ar ? m[0] : m[1]), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: RColors.text)),
    );
  }
}

class OrderDetailScreen extends StatefulWidget {
  final int orderId;
  const OrderDetailScreen({super.key, required this.orderId});
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Map<String, dynamic>? order;
  List<Map<String, dynamic>> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await ApiClient.instance.get('/order/${widget.orderId}');
      final d = r['data'];
      final o = d is Map ? (d['order'] ?? d) : null;
      if (o is Map) order = Map<String, dynamic>.from(o);
      items = asList(d is Map ? (d['items'] ?? order?['items']) : null);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (BK.live(context)) return BoooInvoiceScreen(orderId: widget.orderId);
    final o = order;
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: '${s.t('طلب رقم', 'Order')} #${widget.orderId}'),
      body: loading
          ? const Loading()
          : o == null
              ? EmptyState(icon: Icons.receipt_long_outlined, title: s.t('تعذر تحميل الطلب', 'Could not load the order'))
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Row(children: [StatusChip('${o['status'] ?? ''}'), const Spacer(), Text('${o['created_at'] ?? ''}'.split('T').first, style: const TextStyle(color: RColors.muted))]),
                  const SizedBox(height: 12),
                  ...items.map((it) {
                    final p = Product(it['product'] is Map ? Map<String, dynamic>.from(it['product']) : <String, dynamic>{});
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ClipRRect(borderRadius: BorderRadius.circular(10), child: Container(color: RColors.sandSoft, width: 54, height: 54, child: NetImage(p.image, fit: BoxFit.contain))),
                      title: Text(p.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text('× ${it['quantity'] ?? 1}'),
                      trailing: Text(money(asDouble(it['total'] ?? it['producttotal'] ?? it['price']), s.ar), style: const TextStyle(fontWeight: FontWeight.w600)),
                    );
                  }),
                  const Divider(height: 28),
                  _row(s.t('المجموع الفرعي', 'Subtotal'), money(asDouble(o['subtotal']), s.ar)),
                  if (asDouble(o['discount']) > 0) _row(s.t('الخصم', 'Discount'), '- ${money(asDouble(o['discount']), s.ar)}'),
                  _row(s.t('التوصيل', 'Delivery'), money(asDouble(o['shipping_cost']), s.ar)),
                  _row(s.t('الإجمالي', 'Total'), money(asDouble(o['total']), s.ar), bold: true),
                  const SizedBox(height: 10),
                  _row(s.t('طريقة الدفع', 'Payment'), '${o['payment_method'] ?? ''}'),
                ]),
    );
  }

  Widget _row(String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Text(a, style: TextStyle(color: bold ? RColors.ink : RColors.muted, fontWeight: bold ? FontWeight.w500 : FontWeight.w400)),
          const Spacer(),
          Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w600 : FontWeight.w500, fontSize: bold ? 17 : 14)),
        ]),
      );
}


/// The website's «بياناتي الشخصية»: full name, phone, email and «حفظ التعديلات».
class BoooProfileScreen extends StatefulWidget {
  const BoooProfileScreen({super.key});
  @override
  State<BoooProfileScreen> createState() => _BoooProfileScreenState();
}

class _BoooProfileScreenState extends State<BoooProfileScreen> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: '${context.read<AppState>().user?['name'] ?? ''}');
  late final phone = TextEditingController(text: '${context.read<AppState>().user?['phone'] ?? ''}');
  late final email = TextEditingController(text: '${context.read<AppState>().user?['email'] ?? ''}');
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final s = context.read<AppState>();
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await s.saveProfile({'name': name.text.trim(), 'phone': phone.text.trim(), if (email.text.trim().isNotEmpty) 'email': email.text.trim()});
      if (mounted) toast(context, s.t('تم حفظ بياناتك', 'Your details are saved'));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذّر الحفظ', 'Could not save'), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    Widget label(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: BK.t(BK.xs, color: BK.mute, w: FontWeight.w800)));
    return Scaffold(
      backgroundColor: BK.bg,
      appBar: BrandHeader(showBack: true, title: s.t('بياناتي الشخصية', 'My details')),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BK.box(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              label(s.t('الاسم الكامل *', 'Full name *')),
              TextFormField(controller: name, style: BK.t(BK.sm), decoration: boooInput(''), validator: (v) => (v ?? '').trim().isEmpty ? s.t('مطلوب', 'Required') : null),
              const SizedBox(height: 14),
              label(s.t('رقم الهاتف *', 'Phone number *')),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                style: BK.t(BK.sm),
                decoration: boooInput(''),
                validator: (v) => (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length < 8 ? s.t('أدخل رقم هاتف صحيح', 'Enter a valid phone number') : null,
              ),
              const SizedBox(height: 14),
              label(s.t('البريد الإلكتروني (اختياري)', 'Email (optional)')),
              TextFormField(controller: email, keyboardType: TextInputType.emailAddress, textDirection: TextDirection.ltr, style: BK.t(BK.sm), decoration: boooInput('')),
              const SizedBox(height: 20),
              BoooButton(
                onTap: busy ? null : save,
                child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: BK.ink)) : Text(s.t('حفظ التعديلات', 'Save changes')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
