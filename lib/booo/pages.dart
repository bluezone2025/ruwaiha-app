// BOOO: the store's policy pages as the Booo website shows them (pages/booo_page.blade.php):
// a card with the icon in a green square, the title and a line, then each part.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../main.dart';
import '../state/app_state.dart';
import 'kit.dart';

/// The store's pages, loaded once per app run.
class BoooPages {
  static List<Map<String, dynamic>>? _cache;
  static String _lang = '';
  static Future<List<Map<String, dynamic>>> load(String lang) async {
    if (_cache != null && _lang == lang) return _cache!;
    try {
      final r = await ApiClient.instance.get('/booo/pages');
      _cache = asList(dig(r, ['data', 'pages']));
      _lang = lang;
    } catch (_) {
      return const [];
    }
    return _cache!;
  }
}

/// A row for each page (privacy, terms, delivery...), built by [row] like the other account rows.
class BoooPageLinks extends StatefulWidget {
  final Widget Function(String icon, String title, VoidCallback onTap) row;
  const BoooPageLinks({super.key, required this.row});
  @override
  State<BoooPageLinks> createState() => _BoooPageLinksState();
}

class _BoooPageLinksState extends State<BoooPageLinks> {
  List<Map<String, dynamic>> pages = [];
  String lang = '';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (lang != s.lang) {
      lang = s.lang;
      BoooPages.load(lang).then((p) {
        if (mounted) setState(() => pages = p);
      });
    }
    return Column(children: [
      for (final p in pages)
        widget.row('${p['icon'] ?? '📄'}', '${p['title'] ?? ''}', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BoooPageScreen(p)))),
    ]);
  }
}

class BoooPageScreen extends StatelessWidget {
  final Map<String, dynamic> page;
  const BoooPageScreen(this.page, {super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const BrandHeader(showBack: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BK.box(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.only(bottom: 20),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: BK.line))),
              child: Row(children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: BK.main, borderRadius: BorderRadius.circular(16)),
                  child: Text('${page['icon'] ?? '📄'}', style: const TextStyle(fontSize: 28)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${page['title'] ?? ''}', style: BK.t(BK.x2, w: FontWeight.w900)),
                    if ('${page['subtitle'] ?? ''}'.isNotEmpty) Text('${page['subtitle']}', style: BK.t(BK.sm, color: BK.mute)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            for (final x in asList(page['sections'])) ...[
              Text('${x['heading'] ?? ''}', style: BK.t(BK.md, w: FontWeight.w900)),
              const SizedBox(height: 6),
              Text('${x['body'] ?? ''}', style: BK.t(BK.sm, color: BK.mute, w: FontWeight.w600, height: 1.7)),
              const SizedBox(height: 20),
            ],
          ]),
        ),
      ]),
    );
  }
}
