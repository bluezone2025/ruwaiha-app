import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../app_config.dart';
import '../booo/header.dart';
import '../booo/kit.dart';
import '../config.dart';
import '../fonts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';

// ---------------------------------------------------------------- shared look

/// Burgundy top with the brand, then a white rounded sheet holding the form.
class _AuthShell extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> children;
  const _AuthShell({required this.title, required this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) {
    if (BK.live(context)) {
      // the Booo website: one white card with the logo, the title and a line under it
      final s = context.watch<AppState>();
      final logo = BzApp.instance.logo.isNotEmpty ? BzApp.instance.logo : s.logoUrl;
      return Scaffold(
        backgroundColor: BK.bg,
        appBar: const PreferredSize(preferredSize: Size.fromHeight(64), child: BoooBar(back: true)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 32, 16, 32), children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BK.box(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (logo.isNotEmpty) Center(child: SizedBox(height: 44, width: 120, child: NetImage(logo, fit: BoxFit.contain))),
              const SizedBox(height: 10),
              Text(title, textAlign: TextAlign.center, style: BK.t(BK.xl, w: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(subtitle, textAlign: TextAlign.center, style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600)),
              const SizedBox(height: 24),
              ...children,
            ]),
          ),
        ]),
      );
    }
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: RColors.sandSoft,
      body: Stack(children: [
        Container(
          height: top + 300,
          decoration: const BoxDecoration(
            gradient: RadialGradient(center: Alignment(0.6, -0.6), radius: 1.3, colors: [TokColor.heroLight, TokColor.hero, TokColor.heroDeep], stops: [0, .5, 1]),
          ),
          child: Stack(children: [
            Positioned(
              top: top + 30,
              right: -70,
              child: Transform.rotate(
                angle: -25 * math.pi / 180,
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x26FF788C), width: 1.5)),
                ),
              ),
            ),
          ]),
        ),
        SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(0, top + 8, 0, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                ),
              ),
            ),
            Reveal(
              offset: 12,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 6, 28, 30),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('RUWAIHA', style: AppFontsLabel.style),
                  const SizedBox(height: 10),
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w300, height: 1.35)),
                  const SizedBox(height: 6),
                  Text(subtitle, style: const TextStyle(color: Color(0xCCF7F3EE), fontSize: 14, fontWeight: FontWeight.w300, height: 1.6)),
                ]),
              ),
            ),
            Reveal(
              index: 2,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [BoxShadow(color: Color(0x1A3B0813), blurRadius: 40, offset: Offset(0, 16))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class AppFontsLabel {
  static const TextStyle style = TextStyle(color: Color(0xB3F7F3EE), fontSize: 11, fontWeight: FontWeight.w400, letterSpacing: 5);
}

InputDecoration _input(String label, IconData icon, {Widget? suffix}) => CartState.siteKnown
    ? boooInput('').copyWith(labelText: label, labelStyle: BK.t(BK.sm, color: BK.mute, w: FontWeight.w700), suffixIcon: suffix)
    : InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: RColors.muted, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: RColors.sandSoft,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0x00000000))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RColors.brownInk, width: 1.3)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RColors.sale)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RColors.sale, width: 1.3)),
    );

Widget _submit({required String label, required bool busy, required VoidCallback onTap}) => CartState.siteKnown
    ? BoooButton(
        onTap: busy ? null : onTap,
        child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: BK.ink)) : Text(label),
      )
    : SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: busy ? null : onTap,
        style: brownButton(),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: busy
              ? const SizedBox(key: ValueKey('b'), width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(label, key: const ValueKey('t')),
        ),
      ),
    );

// ---------------------------------------------------------------- sign in

/// Sign in with the same account as the website. Returns true when signed in.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController(), pass = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false, hide = true;

  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    final s = context.read<AppState>();
    final cart = context.read<CartState>();
    final guest = List<Map<String, dynamic>>.from(cart.items);
    try {
      await s.login(email.text.trim(), pass.text);
      if (!mounted) return;
      await cart.moveGuestItems(guest);
      if (!mounted) return;
      context.read<WishlistState>().refresh();
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذر تسجيل الدخول، حاول مرة أخرى', 'Could not sign in, try again'), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final booo = BK.live(context);
    return _AuthShell(
      title: booo ? s.t('تسجيل الدخول', 'Sign in') : s.t('أهلاً بعودتك', 'Welcome back'),
      subtitle: booo
          ? s.t('أهلاً بعودتك إلى عالم بووو لألعاب الأطفال', 'Welcome back to the booo world of toys')
          : s.t('سجّل الدخول لمتابعة طلباتك ومفضلتك.', 'Sign in to follow your orders and favourites.'),
      children: [
        Form(
          key: form,
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                // the Booo website signs in with the phone number or the email
                decoration: _input(booo ? s.t('رقم الهاتف أو البريد الإلكتروني *', 'Phone number or email *') : s.t('البريد الإلكتروني', 'Email'), Icons.alternate_email_rounded),
                validator: (v) => booo
                    ? ((v ?? '').trim().isEmpty ? s.t('مطلوب', 'Required') : null)
                    : ((v ?? '').contains('@') ? null : s.t('أدخل بريدًا إلكترونيًا صحيحًا', 'Enter a valid email')),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: pass,
                obscureText: hide,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => submit(),
                autofillHints: const [AutofillHints.password],
                decoration: _input(
                  s.t('كلمة المرور', 'Password'),
                  Icons.lock_outline_rounded,
                  suffix: IconButton(
                    icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: RColors.muted, size: 20),
                    onPressed: () => setState(() => hide = !hide),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty ? s.t('أدخل كلمة المرور', 'Enter your password') : null,
              ),
            ]),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ForgotPasswordScreen(email: email.text.trim()))),
            child: Text(s.t('نسيت كلمة المرور؟', 'Forgot password?'), style: booo ? BK.t(BK.xs, color: BK.mute) : const TextStyle(color: RColors.brownInk, fontWeight: FontWeight.w500, fontSize: 13)),
          ),
        ),
        const SizedBox(height: 6),
        _submit(label: booo ? s.t('دخول إلى حسابي', 'Sign in to my account') : s.t('تسجيل الدخول', 'Sign in'), busy: busy, onTap: submit),
        const SizedBox(height: 20),
        if (booo)
          Center(
            child: GestureDetector(
              onTap: () async {
                final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const RegisterScreen()));
                if (ok == true && context.mounted) Navigator.of(context).pop(true);
              },
              child: Text.rich(TextSpan(style: BK.t(BK.xs, color: BK.mute), children: [
                TextSpan(text: '${s.t('ليس لديك حساب؟', 'No account yet?')} '),
                TextSpan(text: s.t('إنشاء حساب جديد', 'Create a new account'), style: BK.t(BK.xs, w: FontWeight.w900)),
              ])),
            ),
          ),
        if (!booo) ...[
        Row(children: [
          const Expanded(child: Divider(color: RColors.line)),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(s.t('جديد في رويحه؟', 'New to Ruwaiha?'), style: const TextStyle(color: RColors.muted, fontSize: 12.5))),
          const Expanded(child: Divider(color: RColors.line)),
        ]),
        const SizedBox(height: 16),
        SizedBox(
          height: 54,
          child: OutlinedButton(
            onPressed: () async {
              final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const RegisterScreen()));
              if (ok == true && context.mounted) Navigator.of(context).pop(true);
            },
            style: lineButton(),
            child: Text(s.t('إنشاء حساب جديد', 'Create a new account')),
          ),
        ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- register

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final name = TextEditingController(), email = TextEditingController(), phone = TextEditingController(), pass = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false, hide = true;

  @override
  void dispose() {
    for (final c in [name, email, phone, pass]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    final s = context.read<AppState>();
    final cart = context.read<CartState>();
    final guest = List<Map<String, dynamic>>.from(cart.items);
    try {
      await s.register(name.text.trim(), email.text.trim(), phone.text.trim(), pass.text);
      if (!mounted) return;
      await cart.moveGuestItems(guest);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, s.t('تعذر إنشاء الحساب، حاول مرة أخرى', 'Could not create the account, try again'), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final booo = BK.live(context);
    return _AuthShell(
      title: booo ? s.t('إنشاء حساب جديد', 'Create a new account') : s.t('حساب جديد', 'New account'),
      subtitle: booo
          ? s.t('انضم لعائلة بووو وتابع طلباتك وعناوينك بسهولة', 'Join the booo family and follow your orders and addresses easily')
          : s.t('أنشئ حسابك لتتبّع طلباتك وتحفظ عطورك المفضلة.', 'Create your account to track orders and save favourites.'),
      children: [
        Form(
          key: form,
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: name,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: _input(s.t('الاسم', 'Name'), Icons.person_outline_rounded),
                validator: (v) => (v ?? '').trim().isEmpty ? s.t('أدخل اسمك', 'Enter your name') : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: _input(s.t('البريد الإلكتروني', 'Email'), Icons.alternate_email_rounded),
                validator: (v) => (v ?? '').contains('@') ? null : s.t('أدخل بريدًا إلكترونيًا صحيحًا', 'Enter a valid email'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: _input(booo ? s.t('رقم الهاتف *', 'Phone number *') : s.t('رقم الهاتف', 'Phone'), Icons.phone_iphone_rounded),
                // the Booo website asks for the phone (customers also sign in with it)
                validator: (v) => booo && (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length < 8 ? s.t('أدخل رقم هاتف صحيح', 'Enter a valid phone number') : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: pass,
                obscureText: hide,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => submit(),
                autofillHints: const [AutofillHints.newPassword],
                decoration: _input(
                  s.t('كلمة المرور (8 أحرف على الأقل)', 'Password (at least 8 characters)'),
                  Icons.lock_outline_rounded,
                  suffix: IconButton(
                    icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: RColors.muted, size: 20),
                    onPressed: () => setState(() => hide = !hide),
                  ),
                ),
                validator: (v) => (v ?? '').length < 8 ? s.t('كلمة المرور 8 أحرف على الأقل', 'At least 8 characters') : null,
              ),
            ]),
          ),
        ),
        const SizedBox(height: 22),
        _submit(label: s.t('إنشاء الحساب', 'Create account'), busy: busy, onTap: submit),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(booo ? s.t('لديك حساب بالفعل؟', 'Already have an account?') : s.t('لديك حساب؟', 'Have an account?'), style: booo ? BK.t(BK.xs, color: BK.mute) : const TextStyle(color: RColors.muted, fontSize: 13)),
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text(s.t('تسجيل الدخول', 'Sign in'), style: booo ? BK.t(BK.xs, w: FontWeight.w900) : const TextStyle(color: RColors.brownInk, fontWeight: FontWeight.w500, fontSize: 13)),
          ),
        ]),
      ],
    );
  }
}

// ---------------------------------------------------------------- forgot password

/// Asks the store to email a reset link, from inside the app.
/// The store API has no endpoint for this, so the app sends the same request as the store's own form
/// (with its security token) and reads the answer.
Future<String?> requestPasswordReset(String email, bool ar) async {
  final base = AppConfig.siteUrl;
  final client = http.Client();
  final jar = <String, String>{};
  void keep(http.BaseResponse r) {
    final raw = r.headers['set-cookie'];
    if (raw == null) return;
    for (final part in raw.split(RegExp(r',(?=\s*[A-Za-z0-9_\-]+=)'))) {
      final kv = part.split(';').first.trim();
      final i = kv.indexOf('=');
      if (i > 0) jar[kv.substring(0, i)] = kv.substring(i + 1);
    }
  }

  String cookies() => jar.entries.map((e) => '${e.key}=${e.value}').join('; ');
  final failed = ar ? 'تعذر إرسال الرابط الآن، حاول مرة أخرى بعد قليل.' : 'Could not send the link now, please try again shortly.';
  try {
    final lang = {'Accept-Language': ar ? 'ar' : 'en', 'Accept': 'text/html'};
    final page = await client.get(Uri.parse('$base/password/reset'), headers: lang);
    keep(page);
    final token = RegExp(r'name="_token"\s+value="([^"]+)"').firstMatch(page.body)?.group(1);
    if (token == null) return failed;
    final req = http.Request('POST', Uri.parse('$base/password/email'))
      ..followRedirects = false
      ..headers.addAll({...lang, 'Cookie': cookies(), 'Referer': '$base/password/reset'})
      ..bodyFields = {'_token': token, 'email': email};
    final res = await client.send(req);
    keep(res);
    await res.stream.drain<void>();
    if (res.statusCode == 419 || res.statusCode == 429 || res.statusCode >= 500) return failed;
    final back = await client.get(Uri.parse('$base/password/reset'), headers: {...lang, 'Cookie': cookies()});
    final doc = html_parser.parse(back.body);
    for (final e in doc.querySelectorAll('[class*="error"], [class*="invalid"], [class*="danger"]')) {
      final t = e.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (t.length >= 4 && t.length < 300) return t;
    }
    return null;
  } catch (_) {
    return failed;
  } finally {
    client.close();
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  final String email;
  const ForgotPasswordScreen({super.key, this.email = ''});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final email = TextEditingController(text: widget.email);
  final form = GlobalKey<FormState>();
  bool busy = false, sent = false;

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final s = context.read<AppState>();
    setState(() => busy = true);
    final err = await requestPasswordReset(email.text.trim(), s.ar);
    if (!mounted) return;
    setState(() {
      busy = false;
      sent = err == null;
    });
    if (err != null) toast(context, err, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final booo = BK.live(context);
    return _AuthShell(
      title: booo ? s.t('نسيت كلمة المرور', 'Forgot your password') : s.t('استعادة كلمة المرور', 'Reset password'),
      subtitle: booo
          ? s.t('اكتب بريدك الإلكتروني وسنرسل إليك رابط تغيير كلمة المرور', 'Type your email and we will send you a link to change your password')
          : s.t('أدخل بريدك الإلكتروني وسنرسل لك رابطًا لتعيين كلمة مرور جديدة.', 'Enter your email and we will send you a link to set a new password.'),
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: sent
              ? Column(key: const ValueKey('sent'), children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.elasticOut,
                    builder: (_, v, c) => Transform.scale(scale: v, child: c),
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: const BoxDecoration(color: Color(0xFFE7F6EC), shape: BoxShape.circle),
                      child: const Icon(Icons.mark_email_read_outlined, color: Color(0xFF15803D), size: 36),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(s.t('تحقق من بريدك', 'Check your inbox'), style: TX.headline.copyWith(color: RColors.ink)),
                  const SizedBox(height: 6),
                  Text(
                    s.t('إذا كان البريد ${email.text.trim()} مسجلاً لدينا فستصلك رسالة فيها رابط تعيين كلمة مرور جديدة. تحقق أيضاً من مجلد الرسائل غير المرغوبة.',
                        'If ${email.text.trim()} is registered with us, you will get an email with a link to set a new password. Check your spam folder too.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: RColors.muted, height: 1.7, fontSize: 13.5),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(onPressed: () => Navigator.of(context).maybePop(), style: brownButton(), child: Text(s.t('العودة لتسجيل الدخول', 'Back to sign in'))),
                  ),
                ])
              : Form(
                  key: form,
                  child: Column(key: const ValueKey('form'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.send,
                      onFieldSubmitted: (_) => submit(),
                      autofillHints: const [AutofillHints.email],
                      decoration: _input(s.t('البريد الإلكتروني', 'Email'), Icons.alternate_email_rounded),
                      validator: (v) => (v ?? '').contains('@') ? null : s.t('أدخل بريدًا إلكترونيًا صحيحًا', 'Enter a valid email'),
                    ),
                    const SizedBox(height: 20),
                    _submit(label: s.t('إرسال رابط الاستعادة', 'Send reset link'), busy: busy, onTap: submit),
                  ]),
                ),
        ),
      ],
    );
  }
}

/// Opens the sign-in screen when needed. Returns true when the customer is signed in.
Future<bool> ensureSignedIn(BuildContext context) async {
  if (context.read<AppState>().signedIn) return true;
  final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
  return ok == true;
}
