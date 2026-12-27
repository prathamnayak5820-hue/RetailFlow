
class Product {
  final int id;
  final String name;
  final String category;
  final double price;
  final double costPrice;
  final int stock;
  final int lowStockLimit;

  Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.costPrice,
    required this.stock,
    required this.lowStockLimit,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: int.parse(json['id'].toString()),
      name: json['name'].toString(),
      category: json['category'].toString(),
      price: double.parse(json['price'].toString()),
      costPrice: double.parse(json['cost_price'].toString()),
      stock: int.parse(json['stock'].toString()),
      lowStockLimit:
          int.parse(json['low_stock_limit'].toString()),
    );
  }
}
