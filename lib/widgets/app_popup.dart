import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../app_config.dart';
import 'common.dart';
import 'site_blocks.dart' show openSiteLink;

/// BZ_APP_POPUP: the store's promotional popup (dashboard: «البوب أب الإعلاني»), when App Studio's
/// «البوب أب الإعلاني من لوحة تحكم المتجر» is on. Shown on the home after the popup's own delay, as often as
/// it says: every_visit / session = once each time the app opens, daily = once a day. A tap opens its target.
class AppPopup {
  static bool _done = false; // once per app launch

  static Future<void> maybeShow(BuildContext context) async {
    if (_done) return;
    final f = BzApp.instance.config['features'];
    if (!(f is Map && f['popup'] == true)) return; // off by default
    _done = true;
    Map<String, dynamic>? p;
    try {
      final r = await ApiClient.instance.get('/app/popup');
      final d = dig(r, ['data']);
      if (d is Map && '${d['image'] ?? ''}'.startsWith('http')) p = Map<String, dynamic>.from(d);
    } catch (_) {}
    if (p == null) return;
    final key = 'bz_popup_${p['v'] ?? p['id']}';
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    if ('${p['frequency']}' == 'daily' && prefs != null) {
      final last = prefs.getInt(key) ?? 0;
      if (DateTime.now().millisecondsSinceEpoch - last < const Duration(hours: 24).inMilliseconds) return;
    }
    await Future.delayed(Duration(seconds: asInt(p['delay']).clamp(0, 60)));
    if (!context.mounted) return;
    unawaited(prefs?.setInt(key, DateTime.now().millisecondsSinceEpoch));
    final popup = p;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
        child: Stack(clipBehavior: Clip.none, children: [
          GestureDetector(
            onTap: () {
              Navigator.of(ctx).pop();
              final t = '${popup['link_type'] ?? 'offers'}';
              openSiteLink(context, t == 'offers' ? 'all' : t, '${popup['link_value'] ?? ''}');
            },
            child: ClipRRect(borderRadius: BorderRadius.circular(18), child: NetImage('${popup['image']}', fit: BoxFit.contain)),
          ),
          PositionedDirectional(
            top: -12,
            end: -12,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 3,
              child: IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.of(ctx).pop()),
            ),
          ),
        ]),
      ),
    );
  }
}
