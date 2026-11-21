import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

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
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: s.t('تسجيل الدخول', 'Sign in')),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(s.t('سجّل الدخول وتابع رحلتك مع رويحه.', 'Sign in and continue your journey with Ruwaiha.'), style: const TextStyle(color: RColors.muted)),
          const SizedBox(height: 20),
          TextFormField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: field(s.t('البريد الإلكتروني', 'Email'), icon: Icons.mail_outline),
            validator: (v) => (v ?? '').contains('@') ? null : s.t('أدخل بريدًا إلكترونيًا صحيحًا', 'Enter a valid email'),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: pass,
            obscureText: hide,
            autofillHints: const [AutofillHints.password],
            decoration: field(s.t('كلمة المرور', 'Password'), icon: Icons.lock_outline).copyWith(
              suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide)),
            ),
            validator: (v) => (v ?? '').isEmpty ? s.t('أدخل كلمة المرور', 'Enter your password') : null,
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => launchUrl(Uri.parse('${AppConfig.siteUrl}/password/reset'), mode: LaunchMode.externalApplication),
              child: Text(s.t('نسيت كلمة المرور؟', 'Forgot password?'), style: const TextStyle(color: RColors.brown)),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: busy ? null : submit,
            style: brownButton(),
            child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(s.t('تسجيل الدخول', 'Sign in')),
          ),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(s.t('ليس لديك حساب؟', 'No account yet?'), style: const TextStyle(color: RColors.muted)),
            TextButton(
              onPressed: () async {
                final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const RegisterScreen()));
                if (ok == true && context.mounted) Navigator.of(context).pop(true);
              },
              child: Text(s.t('إنشاء حساب', 'Create account'), style: const TextStyle(color: RColors.brown, fontWeight: FontWeight.w800)),
            ),
          ]),
        ]),
      ),
    );
  }
}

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
    return Scaffold(
      appBar: BrandHeader(showBack: true, title: s.t('إنشاء حساب', 'Create account')),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          TextFormField(
            controller: name,
            decoration: field(s.t('الاسم', 'Name'), icon: Icons.person_outline),
            validator: (v) => (v ?? '').trim().isEmpty ? s.t('أدخل اسمك', 'Enter your name') : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: field(s.t('البريد الإلكتروني', 'Email'), icon: Icons.mail_outline),
            validator: (v) => (v ?? '').contains('@') ? null : s.t('أدخل بريدًا إلكترونيًا صحيحًا', 'Enter a valid email'),
          ),
          const SizedBox(height: 14),
          TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: field(s.t('رقم الهاتف', 'Phone'), icon: Icons.phone_outlined)),
          const SizedBox(height: 14),
          TextFormField(
            controller: pass,
            obscureText: hide,
            decoration: field(s.t('كلمة المرور (8 أحرف على الأقل)', 'Password (at least 8 characters)'), icon: Icons.lock_outline).copyWith(
              suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide)),
            ),
            validator: (v) => (v ?? '').length < 8 ? s.t('كلمة المرور 8 أحرف على الأقل', 'At least 8 characters') : null,
          ),
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: busy ? null : submit,
            style: brownButton(),
            child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(s.t('إنشاء حساب', 'Create account')),
          ),
        ]),
      ),
    );
  }
}

/// Opens the sign-in screen when needed. Returns true when the customer is signed in.
Future<bool> ensureSignedIn(BuildContext context) async {
  if (context.read<AppState>().signedIn) return true;
  final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
  return ok == true;
}
