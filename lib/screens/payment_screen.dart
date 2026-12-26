import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../booo/invoice.dart';
import '../booo/kit.dart';
import '../api/api_client.dart';
import '../config.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'account_screen.dart';

/// What happens after the store accepted the order.
class PaymentFlow {
  static String? paymentUrl(dynamic r) {
    for (final path in const [
      ['data', 'payment_url'],
      ['data', 'invoice_url'],
      ['data', 'InvoiceURL'],
      ['data', 'url'],
      ['data', 'redirect_url'],
      ['data', 'payment', 'url'],
      ['payment_url'],
      ['url'],
    ]) {
      final v = dig(r, path);
      if (v is String && v.startsWith('http')) return v;
    }
    return null;
  }

  /// Asks the store whether the order is paid (it may take a moment after the gateway's page).
  static Future<bool> isPaid(int id) async {
    if (id <= 0) return false;
    for (var i = 0; i < 3; i++) {
      try {
        final r = await ApiClient.instance.get('/order/$id');
        final st = '${dig(r, ['data', 'payment_status']) ?? dig(r, ['data', 'order', 'payment_status']) ?? ''}'.toLowerCase();
        if (st == 'paid') return true;
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 1200));
    }
    return false;
  }

  static int orderId(dynamic r) {
    for (final path in const [
      ['data', 'order', 'id'],
      ['data', 'order_id'],
      ['data', 'id'],
      ['order', 'id'],
    ]) {
      final v = asInt(dig(r, path));
      if (v > 0) return v;
    }
    return 0;
  }

  static Future<void> afterOrderCreated(BuildContext context, dynamic r, {required bool online}) async {
    final id = orderId(r);
    final url = online ? paymentUrl(r) : null;
    final nav = Navigator.of(context);
    final cart = context.read<CartState>();
    if (url != null && kIsWeb) {
      // App Studio's simulator (web build): no in-app browser there, so the gateway opens in a new tab;
      // the order stays waiting for its payment, as on the website
      try {
        await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
      } catch (_) {} // a blocked pop-up: the waiting screen has the button
      await cart.refresh();
      nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => SimPaymentWait(url: url, orderId: id)), (route) => route.isFirst);
      return;
    }
    if (url != null) {
      final back = await nav.push<bool>(MaterialPageRoute(builder: (_) => PaymentWebView(url: url)));
      // The store checks the payment with the gateway when the customer comes back (its callback page);
      // the order's own status says whether it was paid, never the address the gateway sent back to.
      final paid = back == true && await isPaid(id);
      if (paid) {
        await cart.clearAll();
      } else {
        await cart.refresh();
      }
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => OrderDoneScreen(orderId: id, paid: paid, failed: !paid)),
        (route) => route.isFirst,
      );
      return;
    }
    await cart.clearAll();
    nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => OrderDoneScreen(orderId: id, paid: false)), (route) => route.isFirst);
  }
}

/// The payment page of the gateway, inside the app. Closes itself when the gateway sends the customer back.
class PaymentWebView extends StatefulWidget {
  final String url;
  const PaymentWebView({super.key, required this.url});
  @override
  State<PaymentWebView> createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends State<PaymentWebView> {
  late final WebViewController ctrl;
  int progress = 0;
  bool done = false;

  @override
  void initState() {
    super.initState();
    ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => setState(() => progress = p),
        // The gateway's return address is opened (not stopped): the store's callback page checks the
        // payment and marks the order paid. Once it has loaded, the customer is back.
        onPageFinished: (u) {
          if (backToStore(u)) finish(true);
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  /// True once the gateway has sent the customer back to the store.
  bool backToStore(String url) {
    final u = url.toLowerCase();
    final site = AppConfig.siteUrl.toLowerCase();
    return (site.isNotEmpty && u.startsWith(site)) || u.contains('ruwaihakw.com');
  }

  void finish(bool paid) {
    if (done || !mounted) return;
    done = true;
    Navigator.of(context).pop(paid);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('الدفع الآمن', 'Secure payment')),
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => finish(false)),
        bottom: progress < 100
            ? PreferredSize(preferredSize: const Size.fromHeight(3), child: LinearProgressIndicator(value: progress / 100, color: RColors.brownInk, backgroundColor: RColors.sand))
            : null,
      ),
      body: WebViewWidget(controller: ctrl),
    );
  }
}

/// BZ_SIM_PAY_WAIT: App Studio's simulator (web) only. The gateway's page is in another tab, so this screen
/// waits for the order to be paid (it asks the store every few seconds) instead of saying «تم استلام طلبك»
/// at once. Paid: the order's done screen as in the app. The real apps pay inside the app (PaymentWebView).
class SimPaymentWait extends StatefulWidget {
  final String url;
  final int orderId;
  const SimPaymentWait({super.key, required this.url, required this.orderId});
  @override
  State<SimPaymentWait> createState() => _SimPaymentWaitState();
}

class _SimPaymentWaitState extends State<SimPaymentWait> {
  Timer? timer;
  int tries = 0;
  bool checking = false;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 4), (_) => check());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> check() async {
    if (checking || !mounted) return;
    if (++tries > 75) timer?.cancel(); // about five minutes, then the buttons only
    checking = true;
    var paid = false;
    try {
      final r = await ApiClient.instance.get('/order/${widget.orderId}');
      final st = '${dig(r, ['data', 'payment_status']) ?? dig(r, ['data', 'order', 'payment_status']) ?? ''}'.toLowerCase();
      paid = st == 'paid';
    } catch (_) {}
    checking = false;
    if (!paid || !mounted) return;
    timer?.cancel();
    await context.read<CartState>().clearAll();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => OrderDoneScreen(orderId: widget.orderId, paid: true)), (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 44, height: 44, child: CircularProgressIndicator(strokeWidth: 3, color: RColors.brownInk)),
              const SizedBox(height: 22),
              Text(s.t('بانتظار إتمام الدفع', 'Waiting for the payment'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, color: RColors.ink)),
              const SizedBox(height: 8),
              if (widget.orderId > 0) Text('${s.t('رقم الطلب', 'Order number')}: #${widget.orderId}', style: const TextStyle(color: RColors.muted, fontWeight: FontWeight.w500)),
              const SizedBox(height: 10),
              Text(
                s.t('فُتحت صفحة الدفع في نافذة جديدة. أكمل الدفع هناك، وستظهر النتيجة هنا تلقائيًا.', 'The payment page opened in a new tab. Pay there and the result shows here by itself.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: RColors.text, height: 1.7),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => launchUrl(Uri.parse(widget.url), webOnlyWindowName: '_blank'),
                child: Text(s.t('فتح صفحة الدفع', 'Open the payment page')),
              ),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: check, child: Text(s.t('تحقق من الدفع الآن', 'Check the payment now'))),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => OrderDoneScreen(orderId: widget.orderId, paid: false)), (route) => route.isFirst),
                child: Text(s.t('لاحقًا', 'Later'), style: const TextStyle(color: RColors.muted)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class OrderDoneScreen extends StatelessWidget {
  final int orderId;
  final bool paid;
  final bool failed;
  const OrderDoneScreen({super.key, required this.orderId, required this.paid, this.failed = false});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    // the Booo website shows the order's invoice right after it is placed
    if (BK.live(context)) return BoooInvoiceScreen(orderId: orderId, done: true, failed: failed);
    final ok = !failed;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (_, v, c) => Transform.scale(scale: v, child: c),
                child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(color: ok ? const Color(0xFFE7F6EC) : const Color(0xFFFBEAE6), shape: BoxShape.circle),
                child: Icon(ok ? Icons.check_rounded : Icons.error_outline_rounded, size: 52, color: ok ? const Color(0xFF15803D) : RColors.sale),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                ok ? s.t('تم استلام طلبك بنجاح', 'Your order has been received') : s.t('لم تكتمل عملية الدفع', 'The payment was not completed'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w400, color: RColors.ink),
              ),
              const SizedBox(height: 8),
              if (orderId > 0) Text('${s.t('رقم الطلب', 'Order number')}: #$orderId', style: const TextStyle(color: RColors.muted, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text(
                ok
                    ? (paid ? s.t('تم الدفع، وسنبدأ بتجهيز طلبك.', 'Paid. We will start preparing your order.') : s.t('سنتواصل معك لتأكيد الطلب والتوصيل.', 'We will contact you to confirm the order and delivery.'))
                    : s.t('يمكنك المحاولة مرة أخرى أو التواصل معنا.', 'You can try again or contact us.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: RColors.text, height: 1.7),
              ),
              const SizedBox(height: 26),
              ElevatedButton(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                style: brownButton(),
                child: Text(s.t('متابعة التسوق', 'Continue shopping')),
              ),
              if (s.signedIn) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    final nav = Navigator.of(context);
                    nav.popUntil((r) => r.isFirst);
                    nav.push(MaterialPageRoute(builder: (_) => const OrdersScreen()));
                  },
                  child: Text(s.t('عرض طلباتي', 'View my orders'), style: const TextStyle(color: RColors.brownInk, fontWeight: FontWeight.w500)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
