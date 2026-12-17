import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../app_config.dart';

dynamic _plain(Object? v) {
  if (v is Map) return v.map((k, x) => MapEntry('$k', _plain(x)));
  if (v is List) return v.map(_plain).toList();
  return v;
}

/// Inside the studio page: apply every draft design it sends, and tell it when the app is ready.
void startSimulatorBridge() {
  web.window.addEventListener(
    'message',
    ((web.MessageEvent e) {
      final data = _plain(e.data.dartify());
      if (data is Map && data['type'] == 'bz-sim-open') {
        BzApp.instance.open('${data['screen'] ?? ''}');
        return;
      }
      if (data is Map && data['type'] == 'bz-sim-splash') {
        BzApp.instance.open('home');
        BzApp.instance.showSplash(Duration(milliseconds: (((double.tryParse(BzApp.instance.opt('splash', 'seconds', '1.5')) ?? 1.5).clamp(1.0, 8.0)) * 1000).round() + 1100));
        return;
      }
      if (data is Map && data['type'] == 'bz-app-config' && data['config'] is Map) {
        BzApp.instance.preview(
          Map<String, dynamic>.from(data['config'] as Map),
          data['meta'] is Map ? Map<String, dynamic>.from(data['meta'] as Map) : null,
        );
      }
    }).toJS,
  );
  web.window.parent?.postMessage({'type': 'bz-sim-ready'}.jsify(), '*'.toJS);
}
