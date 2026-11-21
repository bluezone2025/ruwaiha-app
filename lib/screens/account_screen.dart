import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'auth_screens.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final u = s.user ?? {};
    final name = '${u['name'] ?? ''}';
    final wa = s.settingText(['whatsapp', 'whatsapp_number', 'phone', 'mobile']).replaceAll(RegExp(r'[^0-9]'), '');
    final mail = s.settingText(['email', 'contact_email']);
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
              child: Text(name.isNotEmpty ? name.characters.first.toUpperCase() : 'R', style: const TextStyle(color: RColors.brown, fontWeight: FontWeight.w900, fontSize: 22)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.signedIn ? s.t('أهلًا بك', 'Welcome') : s.t('أهلًا بك في رويحه', 'Welcome to Ruwaiha'), style: const TextStyle(color: Color(0xFFF3E3D1), fontSize: 13)),
                Text(s.signedIn ? (name.isEmpty ? '${u['email'] ?? ''}' : name) : s.t('سجّل الدخول لمتابعة طلباتك', 'Sign in to follow your orders'),
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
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
          _Tile(Icons.favorite_border, s.t('المفضلة', 'Favourites'), () => Shell.goTab(context, 3)),
        ],
        const SizedBox(height: 8),
        _Tile(Icons.language, s.t('اللغة: العربية', 'Language: English'), () => s.setLang(s.ar ? 'en' : 'ar')),
        _Tile(Icons.info_outline, s.t('من نحن', 'About us'), () => openInfo(context, 'about', s.t('من نحن', 'About us'))),
        _Tile(Icons.privacy_tip_outlined, s.t('سياسة الخصوصية', 'Privacy policy'), () => openInfo(context, 'privacy_policy', s.t('سياسة الخصوصية', 'Privacy policy'))),
        _Tile(Icons.description_outlined, s.t('الشروط والأحكام', 'Terms & conditions'), () => openInfo(context, 'terms', s.t('الشروط والأحكام', 'Terms & conditions'))),
        if (wa.isNotEmpty) _Tile(Icons.chat_outlined, s.t('تواصل معنا عبر واتساب', 'Chat on WhatsApp'), () => launchUrl(Uri.parse('https://wa.me/$wa'), mode: LaunchMode.externalApplication)),
        if (mail.isNotEmpty) _Tile(Icons.mail_outline, s.t('راسلنا', 'Email us'), () => launchUrl(Uri.parse('mailto:$mail'))),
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
        Center(child: Text('${AppConfig.appName} · ruwaihakw.com', style: const TextStyle(color: RColors.muted, fontSize: 12))),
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
          child: Icon(icon, color: danger ? RColors.sale : RColors.brown, size: 20),
        ),
        title: Text(text, style: TextStyle(fontWeight: FontWeight.w700, color: c, fontSize: 14.5)),
        trailing: const Icon(Icons.chevron_right_rounded, color: RColors.muted),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

/// Store pages (about, privacy, terms) from the dashboard; falls back to the website page.
Future<void> openInfo(BuildContext context, String type, String title) async {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => InfoScreen(type: type, title: title)));
}

class InfoScreen extends StatefulWidget {
  final String type, title;
  const InfoScreen({super.key, required this.type, required this.title});
  @override
  State<InfoScreen> createState() => _InfoScreenState();
}

class _InfoScreenState extends State<InfoScreen> {
  String? text;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final ar = context.read<AppState>().ar;
    final tries = {
      'about': ['About Us', 'About us', 'about', 'about_us', 'aboutUs'],
      'privacy_policy': ['Privacy Policy', 'Privacy policy', 'privacy_policy', 'privacy'],
      'terms': ['Terms and Conditions', 'Terms & Conditions', 'Terms', 'terms', 'terms_conditions'],
    }[widget.type]!;
    for (final t in tries) {
      try {
        final r = await ApiClient.instance.get('/info/${Uri.encodeComponent(t)}');
        final d = r['data'];
        String body = '';
        if (d is Map) {
          final mm = d['info'] is Map ? d['info'] as Map : d;
          body = '${(ar ? (mm['content_ar'] ?? mm['details_ar'] ?? mm['description_ar'] ?? mm['text_ar']) : (mm['content_en'] ?? mm['details_en'] ?? mm['description_en'] ?? mm['text_en'])) ?? mm['content'] ?? mm['details'] ?? mm['description'] ?? ''}';
        } else if (d is String) {
          body = d;
        }
        body = stripHtml(body);
        if (body.isNotEmpty) {
          text = body;
          break;
        }
      } catch (_) {}
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: widget.title),
      body: loading
          ? const Loading()
          : text == null
              ? EmptyState(
                  icon: Icons.open_in_new_rounded,
                  title: s.t('الصفحة متاحة على موقعنا', 'This page is on our website'),
                  button: s.t('فتح الموقع', 'Open website'),
                  onTap: () => launchUrl(Uri.parse(AppConfig.siteUrl), mode: LaunchMode.externalApplication),
                )
              : SingleChildScrollView(padding: const EdgeInsets.all(20), child: Text(text!, style: const TextStyle(fontSize: 15, height: 1.9))),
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

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: s.t('طلباتي', 'My orders')),
      body: loading
          ? const Loading()
          : error != null
              ? ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load)
              : orders.isEmpty
                  ? EmptyState(icon: Icons.receipt_long_outlined, title: s.t('لا توجد طلبات حتى الآن', 'No orders yet'))
                  : RefreshIndicator(
                      color: RColors.brown,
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
                                  child: const Icon(Icons.inventory_2_outlined, color: RColors.brown),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('${s.t('طلب رقم', 'Order')} #${o['id']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                                    Text('${o['created_at'] ?? ''}'.split('T').first, style: const TextStyle(color: RColors.muted, fontSize: 12.5)),
                                  ]),
                                ),
                                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text(money(asDouble(o['total']), s.ar), style: const TextStyle(fontWeight: FontWeight.w800, color: RColors.brown)),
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
      child: Text(m == null ? status : (ar ? m[0] : m[1]), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: RColors.text)),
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
                      title: Text(p.title(s.ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('× ${it['quantity'] ?? 1}'),
                      trailing: Text(money(asDouble(it['total'] ?? it['producttotal'] ?? it['price']), s.ar), style: const TextStyle(fontWeight: FontWeight.w800)),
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
          Text(a, style: TextStyle(color: bold ? RColors.ink : RColors.muted, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          const Spacer(),
          Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w700, fontSize: bold ? 17 : 14)),
        ]),
      );
}
