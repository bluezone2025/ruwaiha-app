import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';

import 'app_config.dart';
import 'push.dart' show bzNavigator;
import 'screens/product_screen.dart';
import 'widgets/site_blocks.dart' show openSiteLink;

/// BZ_APP_LINKS: a link of the store's website (https://store/1114/product, /5/category, /7/sub_category)
/// tapped on the phone opens inside the app, when the app was built with «روابط المتجر تفتح التطبيق».
/// Any other address of the store just opens the app.
class StoreLinks {
  static StreamSubscription<Uri>? _sub;

  static void start() {
    if (kIsWeb || _sub != null) return;
    try {
      _sub = AppLinks().uriLinkStream.listen(_open, onError: (_) {});
    } catch (e) {
      debugPrint('links: $e');
    }
  }

  static Future<void> _open(Uri u) async {
    final seg = u.pathSegments.where((x) => x.isNotEmpty).toList();
    if (seg.length < 2) return;
    final id = int.tryParse(seg[seg.length - 2]) ?? 0;
    final kind = seg.last;
    if (id <= 0 || !const {'product', 'category', 'sub_category'}.contains(kind)) return;
    // a cold start: wait for the app (start screen, design) before opening the page
    for (var i = 0; i < 40 && (bzNavigator.currentContext == null || BzApp.instance.splashing); i++) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    final ctx = bzNavigator.currentContext;
    if (ctx == null || !ctx.mounted) return;
    if (kind == 'product') {
      bzNavigator.currentState?.push(MaterialPageRoute(builder: (_) => ProductScreen(productId: id)));
    } else {
      openSiteLink(ctx, kind, '$id');
    }
  }
}
