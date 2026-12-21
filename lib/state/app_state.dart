import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../config.dart';

/// Session: language, device id (guest cart), signed-in customer.
class AppState extends ChangeNotifier {
  final api = ApiClient.instance;
  String lang = 'ar';
  String? token;
  Map<String, dynamic>? user;
  Map<String, dynamic> setting = {};
  bool ready = false;

  bool get ar => lang == 'ar';
  bool get signedIn => token != null && token!.isNotEmpty;
  String t(String arText, String enText) => ar ? arText : enText;

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    var device = p.getString('device_id') ?? '';
    if (device.isEmpty) {
      final r = Random.secure();
      device = 'app-${DateTime.now().millisecondsSinceEpoch}-${List.generate(12, (_) => r.nextInt(16).toRadixString(16)).join()}';
      await p.setString('device_id', device);
    }
    lang = p.getString('lang') ?? 'ar';
    token = p.getString('token');
    api
      ..deviceId = device
      ..lang = lang
      ..token = token;
    if (signedIn) {
      try {
        final r = await api.get('/user');
        user = r['data'] is Map ? Map<String, dynamic>.from(r['data']) : null;
      } on ApiException catch (e) {
        if (e.status == 401) await _clearToken();
      } catch (_) {}
    }
    try {
      final s = await api.get('/setting');
      final m = dig(s, ['data', 'setting']);
      if (m is Map) setting = Map<String, dynamic>.from(m);
    } catch (_) {}
    ready = true;
    notifyListeners();
  }

  /// Logo from the dashboard settings (falls back to the current website logo).
  String get logoUrl {
    final l = '${setting['logo'] ?? ''}'.trim();
    if (l.isEmpty) return AppConfig.logoUrl;
    return l.startsWith('http') ? l : '${AppConfig.siteUrl}/${l.startsWith('/') ? l.substring(1) : l}';
  }

  /// The moving bar text from the dashboard (empty when it is switched off).
  List<String> get announcements {
    final on = setting['announcement_enabled'];
    if (!(on == true || on == 1 || on == '1')) return [];
    final raw = '${(ar ? setting['announcement_text_ar'] : setting['announcement_text_en']) ?? setting['announcement_text_ar'] ?? ''}';
    return raw.split(RegExp(r'[\n|•]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  String settingText(List<String> keys) {
    for (final k in keys) {
      final v = setting[k];
      if (v != null && '$v'.trim().isNotEmpty) return '$v'.trim();
    }
    return '';
  }

  Future<void> setLang(String l) async {
    lang = l;
    api.lang = l;
    final p = await SharedPreferences.getInstance();
    await p.setString('lang', l);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final r = await api.post('/login', body: {'email': email, 'password': password, 'session_id': api.deviceId});
    await _signedIn(r);
  }

  Future<void> register(String name, String email, String phone, String password) async {
    final r = await api.post('/register', body: {
      'name': name,
      'email': email,
      'phone': phone,
      'password': password,
      'password_confirmation': password,
    });
    await _signedIn(r);
  }

  Future<void> _signedIn(dynamic r) async {
    final tk = dig(r, ['data', 'token']);
    if (tk == null) throw ApiException(t('تعذر تسجيل الدخول', 'Could not sign in'));
    token = '$tk';
    api.token = token;
    final u = dig(r, ['data', 'user']);
    user = u is Map ? Map<String, dynamic>.from(u) : null;
    final p = await SharedPreferences.getInstance();
    await p.setString('token', token!);
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await api.post('/logout');
    } catch (_) {}
    await _clearToken();
    notifyListeners();
  }

  /// Saves the customer's name, phone and email (the website's «بياناتي الشخصية»).
  Future<void> saveProfile(Map<String, String> fields) async {
    final r = await api.post('/profile/update', body: fields);
    final u = dig(r, ['data', 'user']) ?? dig(r, ['data']);
    if (u is Map && u['id'] != null) {
      user = Map<String, dynamic>.from(u);
    } else {
      user = {...?user, ...fields};
    }
    notifyListeners();
  }

  /// Apple asks for a way to delete the account from inside the app.
  Future<void> deleteAccount() async {
    await api.delete('/delete/user');
    await _clearToken();
    notifyListeners();
  }

  Future<void> _clearToken() async {
    token = null;
    user = null;
    api.token = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
  }
}

/// Cart lives on the server (guest: device id, signed in: customer).
class CartState extends ChangeNotifier {
  final api = ApiClient.instance;
  List<Map<String, dynamic>> items = [];
  double subtotal = 0;
  bool loading = false;

  /// The store runs its website's own cart (Booo: options, wrapping and a gift card per piece):
  /// null until known, then true / false.
  bool? get site => _site;
  set site(bool? v) {
    _site = v;
    siteOn = v == true;
  }

  bool? _site;

  /// [site] for code that has no context (card sizes).
  static bool siteOn = false;

  /// The same, for code that has no BuildContext (form fields of the sign in pages).
  static bool siteKnown = false;

  /// Wrapping of all pieces (site carts) and the store's wrapping list.
  double wrapFee = 0;
  List<Map<String, dynamic>> wraps = [];
  bool gifting = false;

  /// The store sells gift cards (the website's «بطاقات الهدايا»).
  bool giftCards = false;

  /// The cart has a gift card / has only gift cards (then online payment only / no delivery).
  bool get hasCards => items.any((i) => i['card'] is Map);
  bool get onlyCards => items.isNotEmpty && items.every((i) => i['card'] is Map);

  /// Delivery is free over this (site carts; 0 = no limit), and the discount code typed in the cart,
  /// handed on to checkout as the website does.
  double freeOver = 0;
  String coupon = '';
  double couponOff = 0;

  int get count => items.fold(0, (s, i) => s + asInt(i['quantity']));

  /// A site cart line in the shape the screens read (product inside, line total).
  static Map<String, dynamic> _line(Map<String, dynamic> m) => {
        ...m,
        'producttotal': m['total'],
        'product': {'id': m['product_id'], 'title_ar': m['title_ar'], 'title_en': m['title_en'], 'image_url': m['image'], 'image': m['image']},
      };

  Future<bool> _siteCart() async {
    if (site == false) return false;
    try {
      final r = await api.get('/booo/cart');
      site = true;
      siteKnown = true;
      items = asList(dig(r, ['data', 'items'])).map(_line).toList();
      subtotal = asDouble(dig(r, ['data', 'subtotal']));
      wrapFee = asDouble(dig(r, ['data', 'wrap_fee']));
      wraps = asList(dig(r, ['data', 'wraps']));
      gifting = dig(r, ['data', 'gifting']) == true;
      freeOver = asDouble(dig(r, ['data', 'free_over']));
      giftCards = dig(r, ['data', 'gift_cards']) == true;
      return true;
    } on ApiException catch (e) {
      if (e.status == 404) site = false;
      if (site == true) rethrow;
      return false;
    }
  }

  Future<void> refresh() async {
    loading = true;
    notifyListeners();
    try {
      if (await _siteCart()) return;
      final r = await api.get('/cart');
      items = asList(dig(r, ['data', 'items']));
      subtotal = asDouble(dig(r, ['data', 'subtotal']));
    } catch (_) {
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Returns the store's message (e.g. "added to cart"); throws ApiException when refused (stock, colour...).
  /// [variantId] is the chosen option (e.g. a colour) and [pieces] the wrapping / gift card of each piece
  /// (site carts only).
  Future<String> add(int productId, {int quantity = 1, int? colorId, int? variantId, List<Map<String, dynamic>>? pieces, Map<int, (List<int>, String)>? images}) async {
    if (site != false) {
      try {
        final body = {
          'product_id': productId,
          'quantity': quantity,
          if (colorId != null) 'color': colorId,
          if (variantId != null) 'variant_id': variantId,
          if (pieces != null && pieces.isNotEmpty) 'items': pieces,
        };
        final r = images != null && images.isNotEmpty ? await api.postForm('/booo/cart/add', formFields(body), pieceFiles(images)) : await api.post('/booo/cart/add', body: body);
        site = true;
        await refresh();
        return '${r is Map ? r['message'] ?? '' : ''}';
      } on ApiException catch (e) {
        if (e.status != 404) rethrow;
        site = false;
      }
    }
    final r = await api.post('/cart/add', body: {
      'product_id': productId,
      'quantity': quantity,
      if (colorId != null) 'color_id': colorId,
    });
    await refresh();
    return '${r is Map ? r['message'] ?? '' : ''}';
  }

  /// Saves the wrapping and gift card of each piece of one line (site carts).
  Future<void> savePieces(int cartId, List<Map<String, dynamic>> pieces, {Map<int, (List<int>, String)>? images}) async {
    if (images != null && images.isNotEmpty) {
      await api.postForm('/booo/cart/$cartId/pieces', formFields({'items': pieces}), pieceFiles(images));
    } else {
      await api.post('/booo/cart/$cartId/pieces', body: {'items': pieces});
    }
    await refresh();
  }

  /// {items: [{wrap_id: 1}]} -> {items[0][wrap_id]: 1}, as a form sends it.
  static Map<String, String> formFields(Map<String, dynamic> body) {
    final out = <String, String>{};
    void walk(String key, dynamic v) {
      if (v is Map) {
        v.forEach((k, x) => walk(key.isEmpty ? '$k' : '$key[$k]', x));
      } else if (v is List) {
        for (int i = 0; i < v.length; i++) {
          walk('$key[$i]', v[i]);
        }
      } else if (v != null) {
        out[key] = '$v';
      }
    }

    walk('', body);
    return out;
  }

  /// The gift card picture of each piece, as items[i][gift_image].
  static Map<String, (List<int>, String)> pieceFiles(Map<int, (List<int>, String)> images) => {for (final e in images.entries) 'items[${e.key}][gift_image]': e.value};

  Future<void> change(int cartId, bool plus) async {
    await api.post('/cart/update', body: {'cart_id': cartId, 'operation': plus ? 'plus' : 'minus'});
    await refresh();
  }

  /// Removes every line (the website's «حذف الكل»).
  Future<void> removeAll() async {
    for (final it in List<Map<String, dynamic>>.from(items)) {
      try {
        await api.delete('/cart/${asInt(it['id'])}');
      } catch (_) {}
    }
    await refresh();
  }

  Future<void> remove(int cartId) async {
    await api.delete('/cart/$cartId');
    await refresh();
  }

  /// The store keeps a guest bag under the device id and a customer bag under the account,
  /// so after signing in the guest items are added to the customer's bag.
  Future<void> moveGuestItems(List<Map<String, dynamic>> guest) async {
    for (final it in guest) {
      final pid = asInt(it['product_id'] ?? dig(it, ['product', 'id']));
      final qty = asInt(it['quantity']);
      if (pid <= 0 || qty <= 0) continue;
      final color = asInt(it['color_id']);
      try {
        final variant = asInt(it['variant_id']);
        await add(pid, quantity: qty, colorId: color > 0 ? color : null, variantId: variant > 0 ? variant : null);
        await api.delete('/cart/${asInt(it['id'])}', asGuest: true);
      } catch (_) {}
    }
    await refresh();
  }

  /// The store does not empty the bag after a cash order placed from the app, so the app does it.
  Future<void> clearAll() async {
    for (final it in List<Map<String, dynamic>>.from(items)) {
      try {
        await api.delete('/cart/${asInt(it['id'])}');
      } catch (_) {}
    }
    await refresh();
  }

  void clearLocal() {
    items = [];
    subtotal = 0;
    wrapFee = 0;
    notifyListeners();
  }
}

/// Wishlist (needs a signed-in customer).
class WishlistState extends ChangeNotifier {
  final api = ApiClient.instance;
  List<Map<String, dynamic>> rows = [];
  final Set<int> ids = {};

  List<Product> get products => rows
      .map((r) => r['product'] is Map ? Product(Map<String, dynamic>.from(r['product'])) : null)
      .whereType<Product>()
      .toList();

  Future<void> refresh() async {
    try {
      final r = await api.get('/wishlist');
      final d = r is Map ? r['data'] : null;
      rows = asList(d is Map ? (d['wishlist'] ?? d['items'] ?? d['data']) : d);
      ids
        ..clear()
        ..addAll(rows.map((e) => asInt(e['product_id'] ?? dig(e, ['product', 'id']))));
    } catch (_) {
      rows = [];
      ids.clear();
    }
    notifyListeners();
  }

  bool has(int productId) => ids.contains(productId);

  Future<void> toggle(int productId) async {
    if (has(productId)) {
      final row = rows.firstWhere((e) => asInt(e['product_id'] ?? dig(e, ['product', 'id'])) == productId, orElse: () => {});
      final rowId = asInt(row['id']);
      ids.remove(productId);
      notifyListeners();
      await api.delete('/wishlist/${rowId > 0 ? rowId : productId}');
    } else {
      ids.add(productId);
      notifyListeners();
      await api.post('/wishlist/store', body: {'product_id': productId});
    }
    await refresh();
  }

  void clear() {
    rows = [];
    ids.clear();
    notifyListeners();
  }
}
