import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  final String message;
  final String code;
  final int status;
  ApiException(this.message, {this.code = 'error', this.status = 0});

  @override
  String toString() => message;
}

class Api {
  Api._();
  static final Api instance = Api._();

  static const _tokenKey = 'zp_token';
  static const _userKey = 'zp_user';

  String? token;
  UserProfile? cachedUser;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString(_tokenKey);
    final raw = prefs.getString(_userKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        cachedUser = UserProfile.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());
      } catch (_) {
        cachedUser = null;
      }
    }
  }

  Future<void> _store(String? newToken, UserProfile? user, SharedPreferences prefs) async {
    token = newToken;
    if (newToken == null) {
      await prefs.remove(_tokenKey);
    } else {
      await prefs.setString(_tokenKey, newToken);
    }
    if (user != null) {
      cachedUser = user;
      await prefs.setString(_userKey, jsonEncode(user.toJson()));
    }
  }

  Future<void> saveSession(String newToken, UserProfile user) async {
    final prefs = await SharedPreferences.getInstance();
    await _store(newToken, user, prefs);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await _store(null, null, prefs);
  }

  bool get loggedIn => (token ?? '').isNotEmpty;

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBase}$path');
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (auth && loggedIn) headers['Authorization'] = 'Bearer $token';
    http.Response res;
    try {
      final client = http.Client();
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await client.send(request).timeout(const Duration(seconds: 25));
      res = await http.Response.fromStream(streamed);
      client.close();
    } on SocketException {
      throw ApiException('Internet connection nahi hai. Network check karein.');
    } on HttpException {
      throw ApiException('Server se connection nahi bana. Thodi der baad try karein.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Request failed. Please try again.');
    }

    dynamic data;
    try {
      data = res.body.isEmpty ? {} : jsonDecode(res.body);
    } catch (_) {
      data = {};
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final message = data is Map && data['error'] is String
          ? data['error'] as String
          : 'Something went wrong (${res.statusCode})';
      final code = data is Map && data['code'] is String ? data['code'] as String : 'error';
      if (res.statusCode == 401 && auth) {
        // session expired
        await logout();
      }
      throw ApiException(message, code: code, status: res.statusCode);
    }
    return data;
  }

  Future<ConfigData> config() async {
    final data = await _request('GET', '/config', auth: false);
    return ConfigData.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<AccountData> me() async {
    final data = await _request('GET', '/me');
    return AccountData.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<AccountData> updateProfile({String? name, String? email, String? language}) async {
    await _request('PATCH', '/me', body: {
      if (name != null) 'name': name,
      if (email != null) 'email': email,
      if (language != null) 'language': language,
    });
    return me();
  }

  Future<AccountData> login(String identifier, String password) async {
    final data = await _request('POST', '/auth/login',
        auth: false, body: {'identifier': identifier, 'password': password});
    final map = (data as Map).cast<String, dynamic>();
    final user = UserProfile.fromJson((map['user'] as Map).cast<String, dynamic>());
    await saveSession(map['token'] as String, user);
    return me();
  }

  Future<AccountData> register({
    required String name,
    required String phone,
    required String password,
    String email = '',
    String referralCode = '',
    String language = 'en',
  }) async {
    final data = await _request('POST', '/auth/register', auth: false, body: {
      'name': name,
      'phone': phone,
      'password': password,
      'email': email,
      'referralCode': referralCode,
      'language': language,
    });
    final map = (data as Map).cast<String, dynamic>();
    final user = UserProfile.fromJson((map['user'] as Map).cast<String, dynamic>());
    await saveSession(map['token'] as String, user);
    return me();
  }

  Future<Map<String, dynamic>> forgot(String phone) async {
    final data = await _request('POST', '/auth/forgot', auth: false, body: {'phone': phone});
    return (data as Map).cast<String, dynamic>();
  }

  Future<void> resetPassword(String phone, String code, String password) async {
    await _request('POST', '/auth/reset',
        auth: false, body: {'phone': phone, 'code': code, 'password': password});
  }

  Future<CreatedOrder> createOrder({
    required String platform,
    required String planCode,
    required String method,
    String couponCode = '',
  }) async {
    final data = await _request('POST', '/orders', body: {
      'platform': platform,
      'planCode': planCode,
      'method': method,
      'couponCode': couponCode,
    });
    return CreatedOrder.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<Map<String, dynamic>> validateCoupon(String code, String planCode) async {
    final data = await _request('POST', '/coupons/validate',
        auth: false, body: {'code': code, 'planCode': planCode});
    return (data as Map).cast<String, dynamic>();
  }

  Future<List<OrderSummary>> orders() async {
    final data = await _request('GET', '/orders');
    return ((data as Map)['orders'] as List)
        .whereType<Map>()
        .map((e) => OrderSummary.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<OrderData> order(String id) async {
    final data = await _request('GET', '/orders/$id');
    final map = (data as Map).cast<String, dynamic>();
    final order = (map['order'] as Map).cast<String, dynamic>();
    final checkout = (map['checkout'] as Map?)?.cast<String, dynamic>() ?? {};
    final base = OrderData.fromJson(order);
    return OrderData(
      id: base.id,
      platform: base.platform,
      planCode: base.planCode,
      days: base.days,
      amount: base.amount,
      discount: base.discount,
      total: base.total,
      status: base.status,
      method: base.method,
      utr: base.utr,
      createdAt: base.createdAt,
      checkoutUrl: Json.s(checkout['url']),
      upiIntent: Json.s(checkout['upiIntent']),
      razorpayOrderId: checkout['razorpayOrderId'] is String ? checkout['razorpayOrderId'] as String : null,
      razorpayKeyId: checkout['razorpayKeyId'] is String ? checkout['razorpayKeyId'] as String : null,
    );
  }

  Future<void> submitUtr(String orderId, String utr) async {
    await _request('POST', '/orders/$orderId/utr', body: {'utr': utr});
  }

  Future<void> mockPay(String orderId) async {
    await _request('POST', '/orders/$orderId/mock-pay');
  }

  Future<List<HistoryEntry>> history({int limit = 60}) async {
    final data = await _request('GET', '/history?limit=$limit');
    return ((data as Map)['history'] as List)
        .whereType<Map>()
        .map((e) => HistoryEntry.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<int> syncHistory(List<Map<String, dynamic>> items) async {
    if (items.isEmpty) return 0;
    final data = await _request('POST', '/history', body: {'items': items});
    return Json.i((data as Map)['stored']);
  }

  Future<void> deleteHistory(String id) async {
    await _request('DELETE', '/history/$id');
  }

  Future<EarningsData> earnings() async {
    final data = await _request('GET', '/earnings');
    return EarningsData.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<List<SupportMessage>> supportMessages() async {
    final data = await _request('GET', '/support/messages');
    return ((data as Map)['messages'] as List)
        .whereType<Map>()
        .map((e) => SupportMessage.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<List<SupportMessage>> sendSupport(String body) async {
    final data = await _request('POST', '/support/messages', body: {'body': body});
    return ((data as Map)['messages'] as List)
        .whereType<Map>()
        .map((e) => SupportMessage.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<Map<String, dynamic>> faqs() async {
    final data = await _request('GET', '/support/faqs', auth: false);
    return (data as Map).cast<String, dynamic>();
  }

  Future<void> registerDevice(String deviceId, String model, String os, String version) async {
    await _request('POST', '/devices', body: {
      'deviceId': deviceId,
      'model': model,
      'os': os,
      'appVersion': version,
    });
  }
}
