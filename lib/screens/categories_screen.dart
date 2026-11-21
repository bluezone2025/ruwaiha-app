import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'category_products_screen.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});
  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<Category> cats = [];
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
      final r = await ApiClient.instance.get('/categories');
      cats = asList(dig(r, ['data', 'categories']) ?? r['data']).map(Category.new).toList();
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
      appBar: BrandHeader(title: s.t('الأقسام', 'Sections')),
      body: loading
          ? const Loading()
          : error != null
              ? ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load)
              : RefreshIndicator(
                  color: RColors.brown,
                  onRefresh: load,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: cats.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 14, crossAxisSpacing: 14, childAspectRatio: .86),
                    itemBuilder: (_, i) {
                      final c = cats[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(category: c))),
                        child: Container(
                          decoration: BoxDecoration(color: RColors.sandSoft, borderRadius: BorderRadius.circular(18), border: Border.all(color: RColors.line)),
                          padding: const EdgeInsets.all(10),
                          child: Column(children: [
                            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(14), child: NetImage(c.image, width: double.infinity))),
                            const SizedBox(height: 10),
                            Text(c.title(s.ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: RColors.ink)),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
