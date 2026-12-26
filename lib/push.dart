import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'app_config.dart';
import 'fonts.dart';
import 'screens/product_screen.dart';
import 'widgets/site_blocks.dart' show openSiteLink;
import 'widgets/common.dart';

/// Opens screens from a notification tap.
final GlobalKey<NavigatorState> bzNavigator = GlobalKey<NavigatorState>();

/// Firebase for client apps built by the platform (App Studio > النشر).
/// Android reads android/app/google-services.json (put there by the build); iPhone gets the same
/// values as build settings. Which services run is chosen per app on the platform:
///   BZ_FB_PUSH (notifications), BZ_FB_ANALYTICS, BZ_FB_CRASH (crash reports).
/// Builds without Firebase (the studio simulator, Ruwaiha's own build) never start it.
class BzFirebase {
  static const _on = bool.fromEnvironment('BZ_FB');
  static const _apiKey = String.fromEnvironment('BZ_FB_IOS_API_KEY');
  static const _appId = String.fromEnvironment('BZ_FB_IOS_APP_ID');
  static const _sender = String.fromEnvironment('BZ_FB_SENDER');
  static const _project = String.fromEnvironment('BZ_FB_PROJECT');
  static const _bucket = String.fromEnvironment('BZ_FB_BUCKET');
  static const _iosBundle = String.fromEnvironment('BZ_FB_IOS_BUNDLE');
  static const push = bool.fromEnvironment('BZ_FB_PUSH');
  static const analytics = bool.fromEnvironment('BZ_FB_ANALYTICS');
  static const crash = bool.fromEnvironment('BZ_FB_CRASH');

  static bool ready = false;
  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> init() async {
    if (!_on || kIsWeb) return;
    try {
      if (_ios) {
        if (_apiKey.isEmpty || _appId.isEmpty) return;
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: _apiKey,
            appId: _appId,
            messagingSenderId: _sender,
            projectId: _project,
            storageBucket: _bucket.isEmpty ? null : _bucket,
            iosBundleId: _iosBundle.isEmpty ? null : _iosBundle,
          ),
        );
      } else {
        await Firebase.initializeApp();
      }
      ready = true;
    } catch (e) {
      debugPrint('firebase: $e');
      return;
    }
    try {
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(analytics);
    } catch (_) {}
    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(crash);
      if (crash) {
        final before = FlutterError.onError;
        FlutterError.onError = (d) {
          FirebaseCrashlytics.instance.recordFlutterFatalError(d);
          before?.call(d);
        };
        PlatformDispatcher.instance.onError = (e, s) {
          FirebaseCrashlytics.instance.recordError(e, s, fatal: true);
          return true;
        };
      }
    } catch (_) {}
    if (push) unawaited(_push());
  }

  /// Asks to show notifications, joins the app's broadcast topics and tells the platform the device.
  static Future<void> _push() async {
    try {
      final m = FirebaseMessaging.instance;
      final perm = await m.requestPermission(alert: true, badge: true, sound: true);
      await m.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;
      try {
        await m.subscribeToTopic('all');
      } catch (_) {}
      final token = await m.getToken();
      if (token != null) unawaited(_register(token));
      m.onTokenRefresh.listen(_register);
      FirebaseMessaging.onMessage.listen((msg) {
        final n = msg.notification;
        final ctx = bzNavigator.currentContext;
        if (n == null || ctx == null || _ios) return;
        toast(ctx, [n.title, n.body].where((t) => t != null && t.isNotEmpty).join('\n'));
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_open);
      final first = await m.getInitialMessage();
      if (first != null) Future.delayed(const Duration(milliseconds: 1200), () => _open(first));
    } catch (e) {
      debugPrint('push: $e');
    }
  }

  static Future<void> _register(String token) async {
    if (BzApp.key.isEmpty) return;
    try {
      await http.post(
        Uri.parse('${BzApp.platform}/api/bz/app/${BzApp.key}/device'),
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: jsonEncode({'token': token, 'platform': _ios ? 'ios' : 'android', 'lang': AppFonts.ar ? 'ar' : 'en'}),
      );
    } catch (_) {}
  }

  /// A tapped notification: "product:12" opens that product, "category:5" that category (BZ_APP_PUSH_CAMPAIGNS),
  /// an https link opens in the browser. The platform counts the open (no personal data).
  static void _open(RemoteMessage msg) {
    final id = '${msg.data['push_id'] ?? ''}'.trim();
    if (id.isNotEmpty && BzApp.key.isNotEmpty) {
      unawaited(http.post(Uri.parse('${BzApp.platform}/api/bz/app/${BzApp.key}/push/$id/open'), headers: {'Accept': 'application/json'}).catchError((_) => http.Response('', 0)));
    }
    final link = '${msg.data['link'] ?? ''}'.trim();
    if (link.isEmpty) return;
    final nav = bzNavigator.currentState;
    if (link.startsWith('product:')) {
      final pid = int.tryParse(link.substring(8));
      if (pid != null && nav != null) nav.push(MaterialPageRoute(builder: (_) => ProductScreen(productId: pid)));
      return;
    }
    if (link.startsWith('category:')) {
      final ctx = bzNavigator.currentContext;
      if (ctx != null) openSiteLink(ctx, 'category', link.substring(9));
      return;
    }
    if (link.startsWith('https://')) {
      launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    }
  }
}
