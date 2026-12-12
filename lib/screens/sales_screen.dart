import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../services/auth_service.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  List<Map<String, Object?>> rows = [];
  bool loading = true;
  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final db = await AppDb.instance.database;
    final r = await db.rawQuery('SELECT s.*, c.name as customer_name FROM sales s LEFT JOIN customers c ON c.id=s.customer_id ORDER BY s.id DESC LIMIT 200');
    setState(() { rows = r; loading = false; });
  }

  Future<void> _detail(Map<String, Object?> s) async {
    final db = await AppDb.instance.database;
    final items = await db.query('sale_items', where: 'sale_id=?', whereArgs: [s['id']]);
    if (!mounted) return;
    await showDialog(context: context, builder: (ctx)=>AlertDialog(
      title: Text('Ticket ${s['ticket']}'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children:[
        Text('Cliente: ${s['customer_name_snapshot'] ?? s['customer_name'] ?? 'Mostrador'}'),
        Text('Pago: ${s['payment_method']}   Estado: ${s['status']}'),
        Text('Fecha: ${s['created_at']}'),
        const Divider(),
        ...items.map((it)=>Text('${it['product_name']}  x${(it['qty'] as num)}  = ${(it['line_total'] as num).toStringAsFixed(2)}')),
        const Divider(),
        Text('Subtotal: ${(s['subtotal'] as num).toStringAsFixed(2)}'),
        Text('Descuento: ${(s['discount'] as num).toStringAsFixed(2)}'),
        Text('Total: ${(s['total'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
      ]))),
      actions: [TextButton(onPressed: ()=>Navigator.pop(ctx), child: const Text('Cerrar'))],
    ));
  }

  Future<void> _cancel(Map<String, Object?> s) async {
    if (s['status'] == 'cancelled') return;
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(title: const Text('Anular venta'), content: Text('¿Anular ${s['ticket']}? Se devolverá la existencia.'), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('No')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Anular'))]));
    if (ok != true) return;
    final db = await AppDb.instance.database;
    final user = AuthService.instance.current!;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final items = await txn.query('sale_items', where: 'sale_id=?', whereArgs: [s['id']]);
      for (final it in items) {
        final pid = it['product_id'] as int?;
        final qty = (it['qty'] as num).toDouble();
        if (pid == null) continue;
        final prow = await txn.query('products', where: 'id=?', whereArgs: [pid], limit: 1);
        if (prow.isEmpty) continue;
        final before = (prow.first['stock'] as num).toDouble();
        final after = before + qty;
        await txn.update('products', {'stock': after}, where: 'id=?', whereArgs: [pid]);
        await txn.insert('stock_movements', {'product_id': pid, 'user_id': user.id, 'movement_type': 'sale_cancel', 'qty': qty, 'stock_before': before, 'stock_after': after, 'reference': s['ticket'], 'note': 'Anulación de venta', 'created_at': now});
      }
      await txn.update('sales', {'status': 'cancelled'}, where: 'id=?', whereArgs: [s['id']]);
      // revertir puntos fidelidad
      final cid = s['customer_id'] as int?;
      if (cid != null) {
        final earned = ((s['total'] as num).toDouble()) ~/ 100;
        if (earned > 0) await txn.rawUpdate('UPDATE customers SET loyalty_points = MAX(0, loyalty_points - ?) WHERE id=?', [earned, cid]);
      }
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ListView.builder(padding: const EdgeInsets.all(8), itemCount: rows.length, itemBuilder: (_, i){
      final s = rows[i];
      final cancelled = s['status'] == 'cancelled';
      return Card(child: ListTile(
        title: Text('${s['ticket']} · ${(s['total'] as num).toStringAsFixed(2)}', style: TextStyle(decoration: cancelled ? TextDecoration.lineThrough : null)),
        subtitle: Text('${(s['created_at'] as String).substring(0,16).replaceFirst('T',' ')} · ${s['payment_method']} · ${s['customer_name_snapshot'] ?? 'Mostrador'}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children:[
          if (cancelled) const Padding(padding: EdgeInsets.only(right:8), child: Text('ANULADA', style: TextStyle(color: Colors.red, fontSize: 12))),
          IconButton(icon: const Icon(Icons.visibility), onPressed: ()=>_detail(s)),
          if (!cancelled) IconButton(icon: const Icon(Icons.cancel_outlined), onPressed: ()=>_cancel(s)),
        ]),
        onTap: ()=>_detail(s),
      ));
    });
  }
}
