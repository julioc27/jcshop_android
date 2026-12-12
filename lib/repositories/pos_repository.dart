import '../db/app_db.dart';
import '../models/models.dart';
import 'package:sqflite/sqflite.dart';

class PosRepository {
  Future<List<Product>> products({String q = ''}) async {
    final db = await AppDb.instance.database;
    final where = q.trim().isEmpty ? 'active=1' : "active=1 AND (name LIKE ? OR code LIKE ?)";
    final args = q.trim().isEmpty ? <Object?>[] : ['%${q.trim()}%', '%${q.trim()}%'];
    final rows = await db.query('products', where: where, whereArgs: args, orderBy: 'name COLLATE NOCASE');
    return rows.map(Product.fromMap).toList();
  }

  Future<Map<int, List<Map<String, dynamic>>>> offersByProduct() async {
    final db = await AppDb.instance.database;
    final rows = await db.query('wholesale_offers', where: 'active=1', orderBy: 'product_id, min_boxes');
    final map = <int, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      final pid = r['product_id'] as int;
      map.putIfAbsent(pid, () => []).add({'min_boxes': (r['min_boxes'] as num).toDouble(), 'offer_price': (r['offer_price'] as num).toDouble()});
    }
    return map;
  }

  Future<List<Map<String, Object?>>> customers() async {
    final db = await AppDb.instance.database;
    return db.query('customers', orderBy: 'name COLLATE NOCASE');
  }

  /// Regla de oferta (misma que PHP): menor oferta activa alcanzada; nunca supera el precio base.
  double wholesaleOfferPrice(double base, double boxes, List<Map<String, dynamic>> offers) {
    double best = base;
    for (final o in offers) {
      final minB = (o['min_boxes'] as num).toDouble();
      final op = (o['offer_price'] as num).toDouble();
      if (boxes + 0.0001 >= minB && op < best) best = op;
    }
    return best;
  }

  Future<int> createSale({
    required int userId,
    required List<CartLine> cart,
    required double discount,
    required String method,
    required double amountPaid,
    required double cashPart,
    required double transferPart,
    required double cardPart,
    int? customerId,
    String? manualName,
    String? dueDate,
    String? notes,
    required Map<int, List<Map<String, dynamic>>> offers,
  }) async {
    if (cart.isEmpty) throw Exception('Añade al menos un producto.');
    if (method == 'credito' && customerId == null) throw Exception('Para vender a crédito debes seleccionar un cliente registrado.');
    final db = await AppDb.instance.database;
    final now = DateTime.now().toIso8601String();
    return await db.transaction<int>((txn) async {
      double subtotal = 0;
      final lines = <Map<String, Object?>>[];
      final stockAfter = <int, double>{};
      for (final line in cart) {
        if (line.qty <= 0) throw Exception('Cantidad inválida.');
        final prow = (await txn.query('products', where: 'id=? AND active=1', whereArgs: [line.product.id], limit: 1));
        if (prow.isEmpty) throw Exception('Producto no disponible: ${line.product.name}');
        final p = prow.first;
        final isWholesale = line.mode == 'wholesale';
        if (isWholesale && (p['visible_wholesale'] as int? ?? 1) == 0) throw Exception('No disponible mayorista: ${p['name']}');
        if (!isWholesale && (p['visible_retail'] as int? ?? 1) == 0) throw Exception('No disponible minorista: ${p['name']}');
        final currentStock = (p['stock'] as num).toDouble();
        final taken = stockAfter[line.product.id] ?? currentStock;
        if (taken < line.qty) throw Exception('No hay suficiente existencia de: ${p['name']}');
        final unitsPerCase = ((p['units_per_case'] as num?)?.toDouble() ?? 1);
        final pack = unitsPerCase <= 0 ? 1.0 : unitsPerCase;
        if (isWholesale && ((line.qty / pack) - (line.qty / pack).round()).abs() > 0.0001) {
          throw Exception('La venta mayorista de ${p['name']} debe ser múltiplo de $pack ${p['unit']}.');
        }
        final base = isWholesale ? ((p['wholesale_price'] as num?)?.toDouble() ?? 0) : ((p['price'] as num?)?.toDouble() ?? 0);
        final basePrice = base > 0 ? base : ((p['price'] as num).toDouble());
        final unitPrice = isWholesale ? wholesaleOfferPrice(basePrice, line.qty / pack, offers[line.product.id] ?? const []) : ((p['price'] as num).toDouble());
        final lineTotal = double.parse((unitPrice * line.qty).toStringAsFixed(2));
        subtotal += lineTotal;
        stockAfter[line.product.id] = taken - line.qty;
        lines.add({
          'product_id': line.product.id,
          'product_name': p['name'],
          'qty': line.qty,
          'unit_price': unitPrice,
          'unit_cost': (p['cost'] as num?)?.toDouble() ?? 0,
          'line_total': lineTotal,
          'stock_before': taken,
          'stock_after': taken - line.qty,
        });
      }
      if (discount > subtotal) throw Exception('El descuento supera el subtotal.');
      final total = double.parse((subtotal - discount).toStringAsFixed(2));
      double paid = amountPaid;
      double cash = 0, transfer = 0, card = 0, change = 0;
      if (method == 'credito') {
        paid = 0; cash = 0; transfer = 0; card = 0; change = 0;
      } else if (method == 'mixto') {
        cash = cashPart; transfer = transferPart; card = cardPart;
        final mixPaid = double.parse((cash + transfer + card).toStringAsFixed(2));
        if (mixPaid + 0.0001 < total) throw Exception('El pago mixto no cubre el total.');
        change = double.parse((mixPaid - total).toStringAsFixed(2));
        paid = mixPaid; // recibido
        // ajusta a total cubierto (como PHP: paid=total para registro) - guardamos recibido real en paid y change aparte
      } else {
        if (paid + 0.0001 < total) throw Exception('El importe recibido no cubre el total.');
        change = double.parse((paid - total).toStringAsFixed(2));
        if (method == 'efectivo') { cash = total; }
        if (method == 'transferencia') { transfer = total; }
        if (method == 'tarjeta') { card = total; }
      }
      String? customerName;
      if (customerId != null) {
        final crow = await txn.query('customers', where: 'id=?', whereArgs: [customerId], limit: 1);
        if (crow.isNotEmpty) customerName = crow.first['name'] as String?;
      }
      final manual = (manualName ?? '').trim();
      if (manual.isNotEmpty) customerName = manual;

      final cashRows = await txn.query('cash_sessions', where: "user_id=? AND status='open'", whereArgs: [userId], orderBy: 'id DESC', limit: 1);
      final int? cashSessionId = cashRows.isEmpty ? null : cashRows.first['id'] as int;
      final ticket = 'T-${DateTime.now().millisecondsSinceEpoch}';
      final saleId = await txn.insert('sales', {
        'ticket': ticket, 'user_id': userId, 'customer_id': customerId, 'customer_name_snapshot': customerName,
        'cash_session_id': cashSessionId, 'subtotal': subtotal, 'discount': discount, 'total': total,
        'payment_method': method,
        'amount_paid': method == 'credito' ? 0 : paid,
        'cash_amount': cash, 'transfer_amount': transfer, 'card_amount': card,
        'change_due': change, 'notes': (notes ?? '').trim(),
        'due_date': (method == 'credito' && (dueDate ?? '').isNotEmpty) ? dueDate : null,
        'status': 'completed', 'created_at': now,
      });
      for (final l in lines) {
        await txn.insert('sale_items', {
          'sale_id': saleId, 'product_id': l['product_id'], 'product_name': l['product_name'], 'qty': l['qty'], 'unit_price': l['unit_price'], 'unit_cost': l['unit_cost'], 'line_total': l['line_total'],
        });
        await txn.update('products', {'stock': l['stock_after']}, where: 'id=?', whereArgs: [l['product_id']]);
        await txn.insert('stock_movements', {
          'product_id': l['product_id'], 'user_id': userId, 'movement_type': 'sale', 'qty': -(l['qty'] as double), 'stock_before': l['stock_before'], 'stock_after': l['stock_after'], 'reference': ticket, 'note': 'Venta POS', 'created_at': now,
        });
      }
      if (customerId != null) {
        final earned = total ~/ 100; // 1 punto por cada 100
        if (earned > 0) await txn.rawUpdate('UPDATE customers SET loyalty_points = loyalty_points + ? WHERE id=?', [earned, customerId]);
      }
      return saleId;
    });
  }
}
