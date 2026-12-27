
import 'dart:convert';
import 'package:http/http.dart' as http;

class ProductService {
  static const String baseUrl = 'http://192.168.1.16:8000';

  static Future<bool> addProduct({
    required String name,
    required String category,
    required double price,
    required double costPrice,
    required int stock,
    required int lowStockLimit,
  }) async {
    final url = Uri.parse('$baseUrl/products/');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'name': name,
        'category': category,
        'price': price,
        'cost_price': costPrice,
        'stock': stock,
        'low_stock_limit': lowStockLimit,
      }),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 201) {
      return true;
    }

    throw Exception(
      'Failed to add product (${response.statusCode}): ${response.body}',
    );
  }
}