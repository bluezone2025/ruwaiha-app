import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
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
          ? const GridSkeleton()
          : error != null
              ? ErrorRetry(error == 'x' ? s.t('تعذر التحميل', 'Could not load') : error!, load)
              : RefreshIndicator(
                  color: RColors.brown,
                  onRefresh: load,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: cats.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 14, crossAxisSpacing: 14, childAspectRatio: .8),
                    itemBuilder: (_, i) {
                      final c = cats[i];
                      return Reveal(
                        index: i,
                        child: Pressable(
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(category: c))),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Stack(fit: StackFit.expand, children: [
                              NetImage(c.image),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [Color(0xCC000000), Color(0x22000000), Color(0x00000000)],
                                    stops: [0, .5, 1],
                                  ),
                                ),
                              ),
                              PositionedDirectional(
                                start: 14,
                                end: 14,
                                bottom: 14,
                                child: Row(children: [
                                  Expanded(
                                    child: Text(c.title(s.ar), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                                  ),
                                  Text(s.ar ? '←' : '→', style: const TextStyle(color: Colors.white)),
                                ]),
                              ),
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
