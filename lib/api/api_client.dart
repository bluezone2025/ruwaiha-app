import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../config.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

/// Small wrapper around the store API (https://ruwaihakw.com/api).
/// Every answer looks like {status|success, message, data}.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  String? token;
  String deviceId = '';
  String lang = 'ar';

  Map<String, String> _headers({bool json = false, bool asGuest = false}) => {
        'Accept': 'application/json',
        'Accept-Language': lang,
        'X-Device-ID': deviceId,
        if (json) 'Content-Type': 'application/json',
        if (!asGuest && token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) q[k] = '$v';
    });
    return Uri.parse('${AppConfig.apiUrl}$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  /// The web copy only runs inside the App Studio simulator, where every design change rebuilds all
  /// screens. Same reads within 2 minutes are answered from memory so the store does not answer
  /// "Too Many Attempts". Failed reads are not kept; any change (post/delete) empties it.
  static final Map<String, (DateTime, Future<dynamic>)> _simCache = {};

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    if (!kIsWeb) return _get(path, query);
    final k = '${AppConfig.apiUrl}$path|$query|$lang|${token ?? ''}';
    final hit = _simCache[k];
    if (hit != null && DateTime.now().difference(hit.$1) < const Duration(minutes: 2)) return hit.$2;
    final f = _get(path, query);
    _simCache[k] = (DateTime.now(), f);
    f.then((_) {}, onError: (_) {
      if (identical(_simCache[k]?.$2, f)) _simCache.remove(k);
    });
    return f;
  }

  Future<dynamic> _get(String path, Map<String, dynamic>? query) async {
    final res = await http.get(_uri(path, query), headers: _headers()).timeout(const Duration(seconds: 30));
    return _handle(res);
  }

  Future<dynamic> post(String path, {Map<String, dynamic>? body}) async {
    _simCache.clear();
    final res = await http
        .post(_uri(path), headers: _headers(json: true), body: jsonEncode(body ?? {}))
        .timeout(const Duration(seconds: 40));
    return _handle(res);
  }

  /// A form with files (e.g. a gift card picture): [fields] as flat names like items[0][wrap_id],
  /// [files] as name -> (bytes, file name).
  Future<dynamic> postForm(String path, Map<String, String> fields, Map<String, (List<int>, String)> files) async {
    _simCache.clear();
    final req = http.MultipartRequest('POST', _uri(path))
      ..headers.addAll(_headers())
      ..fields.addAll(fields);
    files.forEach((k, f) => req.files.add(http.MultipartFile.fromBytes(k, f.$1, filename: f.$2)));
    final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 60)));
    return _handle(res);
  }

  /// [asGuest] sends the request as the device (no account), e.g. to empty the guest bag after signing in.
  Future<dynamic> delete(String path, {bool asGuest = false}) async {
    _simCache.clear();
    final res = await http.delete(_uri(path), headers: _headers(asGuest: asGuest)).timeout(const Duration(seconds: 30));
    return _handle(res);
  }

  /// Returns the whole decoded body; throws [ApiException] with the store's own message on failure.
  dynamic _handle(http.Response res) {
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException(lang == 'ar' ? 'تعذر الاتصال بالمتجر، حاول مرة أخرى' : 'Could not reach the store, please try again', res.statusCode);
    }
    final ok = res.statusCode >= 200 && res.statusCode < 300 && _flag(body);
    if (!ok) throw ApiException(_message(body), res.statusCode);
    return body;
  }

  bool _flag(dynamic body) {
    if (body is! Map) return true;
    final v = body.containsKey('status') ? body['status'] : (body.containsKey('success') ? body['success'] : true);
    return v == true || v == 1 || v == '1';
  }

  String _message(dynamic body) {
    if (body is Map) {
      final errors = body['errors'] ?? (body['message'] is Map ? body['message'] : null);
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return '${first.first}';
        return '$first';
      }
      final m = body['message'];
      if (m is String && m.isNotEmpty) return m;
    }
    return lang == 'ar' ? 'حدث خطأ، حاول مرة أخرى' : 'Something went wrong, please try again';
  }
}

/// Safe readers for loosely typed JSON.
dynamic dig(dynamic m, List<String> keys) {
  dynamic cur = m;
  for (final k in keys) {
    if (cur is Map && cur.containsKey(k)) {
      cur = cur[k];
    } else {
      return null;
    }
  }
  return cur;
}

List<Map<String, dynamic>> asList(dynamic v) {
  if (v is List) return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  if (v is Map && v['data'] is List) return asList(v['data']);
  return [];
}

double asDouble(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse('$v') ?? 0;
}

int asInt(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? 0;
}
