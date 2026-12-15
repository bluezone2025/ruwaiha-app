import '../config.dart';
import 'api_client.dart';

String _img(Map<String, dynamic> m, [String key = 'image']) {
  final u = m['image_url'];
  if (u is String && u.isNotEmpty && !u.endsWith('/uploads/')) return u;
  final p = m[key];
  if (p is String && p.isNotEmpty) return p.startsWith('http') ? p : '${AppConfig.siteUrl}/$p';
  return '';
}

String stripHtml(String? s) {
  if (s == null) return '';
  return s
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

class Product {
  final Map<String, dynamic> raw;
  Product(this.raw);

  int get id => asInt(raw['id']);
  String title(bool ar) => '${(ar ? raw['title_ar'] : raw['title_en']) ?? raw['title_ar'] ?? ''}';
  String details(bool ar) => stripHtml('${(ar ? raw['details_ar'] : raw['details_en']) ?? raw['details_ar'] ?? ''}');
  String get image => _img(raw);
  double get price => asDouble(raw['price']);
  double get salePrice => asDouble(raw['sale_price']);
  bool get hasDiscount => asInt(raw['has_discount']) == 1 && salePrice > 0 && salePrice < price;
  double get finalPrice => hasDiscount ? salePrice : price;
  int get quantity => asInt(raw['quantity']);
  bool get comingSoon => asInt(raw['coming_soon']) == 1;
  bool get inStock => quantity > 0 && !comingSoon;
  bool get hasColor => asInt(raw['has_color']) == 1 || asInt(raw['has_color_and_age']) == 1;
  bool get isFavourite => asInt(raw['is_favourite']) == 1;
  String categoryTitle(bool ar) {
    final c = raw['category'];
    if (c is Map) return '${(ar ? c['title_ar'] : c['title_en']) ?? c['title_ar'] ?? ''}';
    return '';
  }

  List<String> get gallery {
    final out = <String>[];
    if (image.isNotEmpty) out.add(image);
    for (final g in asList(raw['product_images'])) {
      final u = _img(g);
      if (u.isNotEmpty && !out.contains(u)) out.add(u);
    }
    return out;
  }

  /// Colours the product comes in (when it has colours): {id, name, code, quantity}.
  List<Map<String, dynamic>> get colors {
    return asList(raw['prod_colors']).map((c) {
      final color = c['color'] is Map ? Map<String, dynamic>.from(c['color']) : <String, dynamic>{};
      return {
        'id': asInt(c['color_id'] ?? color['id'] ?? c['id']),
        'name_ar': '${color['title_ar'] ?? color['name_ar'] ?? color['name'] ?? ''}',
        'name_en': '${color['title_en'] ?? color['name_en'] ?? color['name'] ?? ''}',
        'code': '${color['code'] ?? color['hex'] ?? ''}',
        'quantity': asInt(c['quantity']),
      };
    }).toList();
  }

  /// Fragrance notes shown on the product page when filled in the dashboard.
  List<MapEntry<String, String>> notes(bool ar) {
    final rows = <MapEntry<String, String>>[];
    void add(String key, String labelAr, String labelEn) {
      final v = raw[key];
      if (v != null && '$v'.trim().isNotEmpty) rows.add(MapEntry(ar ? labelAr : labelEn, '$v'));
    }

    add('fragrance_concentration', 'التركيز', 'Concentration');
    add('fragrance_size', 'الحجم', 'Size');
    add('fragrance_top', 'المقدمة', 'Top notes');
    add('fragrance_heart', 'القلب', 'Heart notes');
    add('fragrance_base', 'القاعدة', 'Base notes');
    return rows;
  }
}

class Category {
  final Map<String, dynamic> raw;
  Category(this.raw);

  /// The sections the website shows: when the store marks its sections with a theme (Booo: «booo»),
  /// the ones of another theme (an old one, «booo_old») are left out.
  static List<Category> shown(Iterable<dynamic> list) {
    final all = list.map((e) => Category(e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map))).toList();
    final themes = all.map((c) => '${c.raw['theme_key'] ?? ''}').where((t) => t.isNotEmpty && t != 'null').toSet();
    if (!themes.contains('booo')) return all;
    return all.where((c) {
      final t = '${c.raw['theme_key'] ?? ''}';
      return t == 'booo' || t.isEmpty || t == 'null';
    }).toList();
  }
  int get id => asInt(raw['id']);
  String title(bool ar) => '${(ar ? raw['title_ar'] : raw['title_en']) ?? raw['title_ar'] ?? ''}';
  String get image => _img(raw);
  List<Product> get previewProducts => asList(raw['products']).map(Product.new).toList();
}

class Slide {
  final Map<String, dynamic> raw;
  Slide(this.raw);
  String get image {
    final u = raw['image_url'];
    if (u is String && u.isNotEmpty) return u;
    return _img(raw);
  }

  bool get isVideo => '${raw['media_type']}' == 'video';
  String get poster => '${raw['poster_url'] ?? ''}';
  String title(bool ar) => '${(ar ? raw['title_ar'] : raw['title_en']) ?? raw['title_ar'] ?? ''}';
  String details(bool ar) => stripHtml('${(ar ? raw['details_ar'] : raw['details_en']) ?? ''}');
  int get productId => asInt(raw['product_id']);
  int get categoryId => asInt(raw['main_category_id']);
  String get link => '${raw['link'] ?? ''}';
}

String money(double v, bool ar) => '${v.toStringAsFixed(3)} ${ar ? AppConfig.currencyAr : AppConfig.currencyEn}';
