class User {
  final int id;
  final String name;
  final String username;
  final String role;
  const User({required this.id, required this.name, required this.username, required this.role});

  factory User.fromMap(Map<String, Object?> m) => User(
        id: m['id'] as int,
        name: (m['name'] ?? '') as String,
        username: (m['username'] ?? '') as String,
        role: (m['role'] ?? 'admin') as String,
      );
}

class Product {
  final int id;
  final String code;
  final String name;
  final double cost;
  final double price;
  final double wholesalePrice;
  final double unitsPerCase;
  final double stock;
  final double minStock;
  final String unit;
  final int active;
  final int visibleRetail;
  final int visibleWholesale;
  const Product({
    required this.id,
    required this.code,
    required this.name,
    required this.cost,
    required this.price,
    required this.wholesalePrice,
    required this.unitsPerCase,
    required this.stock,
    required this.minStock,
    required this.unit,
    required this.active,
    required this.visibleRetail,
    required this.visibleWholesale,
  });

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int,
        code: (m['code'] ?? '') as String,
        name: (m['name'] ?? '') as String,
        cost: (m['cost'] as num?)?.toDouble() ?? 0,
        price: (m['price'] as num?)?.toDouble() ?? 0,
        wholesalePrice: (m['wholesale_price'] as num?)?.toDouble() ?? 0,
        unitsPerCase: (m['units_per_case'] as num?)?.toDouble() ?? 1,
        stock: (m['stock'] as num?)?.toDouble() ?? 0,
        minStock: (m['min_stock'] as num?)?.toDouble() ?? 0,
        unit: (m['unit'] ?? 'unidad') as String,
        active: (m['active'] as int?) ?? 1,
        visibleRetail: (m['visible_retail'] as int?) ?? 1,
        visibleWholesale: (m['visible_wholesale'] as int?) ?? 1,
      );
}

class CartLine {
  final Product product;
  double qty;
  final String mode; // retail | wholesale
  double unitPrice;
  CartLine({required this.product, required this.qty, required this.mode, required this.unitPrice});
  double get lineTotal => qty * unitPrice;
}
