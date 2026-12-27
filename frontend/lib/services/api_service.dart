import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/product.dart';

class ApiService {
  static http.Client _client = http.Client();

  @visibleForTesting
  static void setClientForTesting(http.Client client) {
    _client = client;
  }

  static String get baseUrl {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    if (configuredUrl.isNotEmpty) return configuredUrl;

    if (kIsWeb) {
      return 'http://127.0.0.1:8000';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://192.168.1.16:8000';
    }

    return 'http://127.0.0.1:8000';
  }

  static Uri _url(String path) {
    return Uri.parse('$baseUrl$path');
  }

  static dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    }

    var message = 'Request failed (${response.statusCode})';
    try {
      final body = jsonDecode(response.body);
      if (body is Map && body['detail'] != null) {
        message = body['detail'].toString();
      }
    } catch (_) {
      if (response.body.isNotEmpty) message = response.body;
    }
    throw Exception(message);
  }

  // GET /products/
  static Future<List<Product>> getProducts() async {
    final response = await _client
        .get(_url('/products/'), headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    final data = _handleResponse(response);

    if (data is! List) {
      throw Exception('Products API did not return a list.');
    }

    return data.map<Product>((item) {
      return Product.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  static Future<List<Product>> getLowStockProducts() async {
    final response = await _client
        .get(_url('/products/low-stock'))
        .timeout(const Duration(seconds: 15));
    final data = _handleResponse(response);
    if (data is! List) throw Exception('Products API did not return a list.');
    return data
        .map<Product>(
          (item) => Product.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  // POST /products/ - uses the same platform-specific base URL as other APIs.
  static Future<void> createProduct({
    required String name,
    required String category,
    required double price,
    required double costPrice,
    required int stock,
    required int lowStockLimit,
  }) async {
    final response = await _client
        .post(
          _url('/products/'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'name': name,
            'category': category,
            'price': price,
            'cost_price': costPrice,
            'stock': stock,
            'low_stock_limit': lowStockLimit,
          }),
        )
        .timeout(const Duration(seconds: 15));

    _handleResponse(response);
  }

  static Future<void> updateProduct({
    required int id,
    required String name,
    required String category,
    required double price,
    required double costPrice,
    required int stock,
    required int lowStockLimit,
  }) async {
    final response = await _client
        .put(
          _url('/products/$id'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'name': name,
            'category': category,
            'price': price,
            'cost_price': costPrice,
            'stock': stock,
            'low_stock_limit': lowStockLimit,
          }),
        )
        .timeout(const Duration(seconds: 15));
    _handleResponse(response);
  }

  // POST /sales/
  static Future<Map<String, dynamic>> createSale({
    required List<Map<String, dynamic>> items,
  }) async {
    final response = await _client
        .post(
          _url('/sales/'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'items': items}),
        )
        .timeout(const Duration(seconds: 15));

    final data = _handleResponse(response);

    if (data is Map<String, dynamic>) {
      return data;
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw Exception('Unexpected sale response format.');
  }

  // DELETE /products/{id}
  static Future<void> deleteProduct(int id) async {
    final response = await _client
        .delete(_url('/products/$id'), headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    _handleResponse(response);
  }

  static Future<List<Map<String, dynamic>>> getSales({
    int limit = 100,
    int offset = 0,
  }) async {
    final response = await _client
        .get(_url('/sales/?limit=$limit&offset=$offset'))
        .timeout(const Duration(seconds: 15));
    final data = _handleResponse(response);
    if (data is! List) throw Exception('Sales API did not return a list.');
    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  static Future<List<Map<String, dynamic>>> getExpenses({
    int limit = 100,
    int offset = 0,
  }) async {
    final response = await _client
        .get(_url('/expenses/?limit=$limit&offset=$offset'))
        .timeout(const Duration(seconds: 15));
    final data = _handleResponse(response);
    if (data is! List) throw Exception('Expenses API did not return a list.');
    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  static Future<void> createExpense({
    required String description,
    required double amount,
  }) async {
    final response = await _client
        .post(
          _url('/expenses/'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'description': description, 'amount': amount}),
        )
        .timeout(const Duration(seconds: 15));
    _handleResponse(response);
  }

  static Future<void> updateExpense({
    required int id,
    required String description,
    required double amount,
  }) async {
    final response = await _client
        .put(
          _url('/expenses/$id'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'description': description, 'amount': amount}),
        )
        .timeout(const Duration(seconds: 15));
    _handleResponse(response);
  }

  static Future<void> deleteExpense(int id) async {
    final response = await _client
        .delete(_url('/expenses/$id'))
        .timeout(const Duration(seconds: 15));
    _handleResponse(response);
  }

  // GET /
  static Future<bool> testConnection() async {
    try {
      final response = await _client
          .get(_url('/'))
          .timeout(const Duration(seconds: 5));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  // GET /reports/dashboard
  static Future<Map<String, dynamic>> getDashboard() async {
    final response = await _client
        .get(_url('/reports/dashboard'))
        .timeout(const Duration(seconds: 15));

    final data = _handleResponse(response);

    if (data is! Map) {
      throw Exception('Invalid dashboard response');
    }

    return Map<String, dynamic>.from(data);
  }

  // GET /reports/profit
  static Future<Map<String, dynamic>> getProfitSummary() async {
    final response = await _client
        .get(_url('/reports/profit'))
        .timeout(const Duration(seconds: 15));

    final data = _handleResponse(response);

    if (data is! Map) {
      throw Exception('Invalid profit response');
    }

    return Map<String, dynamic>.from(data);
  }

  // GET /reports/top-products
  static Future<List<dynamic>> getTopProducts() async {
    final response = await _client
        .get(_url('/reports/top-products'))
        .timeout(const Duration(seconds: 15));

    final data = _handleResponse(response);

    if (data is! List) {
      throw Exception('Invalid top products response');
    }

    return data;
  }

  static Future<AssistantReply> askAssistant(String question) async {
    final response = await _client
        .post(
          _url('/assistant/query'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'question': question}),
        )
        .timeout(const Duration(seconds: 20));
    final data = _handleResponse(response);
    if (data is! Map || data['answer'] is! String) {
      throw Exception('Assistant returned an invalid response.');
    }
    final mode = data['mode'];
    return AssistantReply(
      answer: data['answer'] as String,
      isGemini: mode == 'gemini',
    );
  }
}

class AssistantReply {
  const AssistantReply({required this.answer, required this.isGemini});

  final String answer;
  final bool isGemini;
}
