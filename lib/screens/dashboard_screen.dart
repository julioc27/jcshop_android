import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../db/app_db.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, num> stats = {};
  bool loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final db = await AppDb.instance.database;
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final salesToday = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM sales WHERE status='completed' AND substr(created_at,1,10)=?", [today])) ?? 0;
    final totalToday = (await db.rawQuery("SELECT COALESCE(SUM(total),0) v FROM sales WHERE status='completed' AND substr(created_at,1,10)=?", [today])).first['v'] as num? ?? 0;
    final products = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM products WHERE active=1")) ?? 0;
    final low = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM products WHERE active=1 AND stock<=min_stock")) ?? 0;
    final customers = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM customers")) ?? 0;
    final openCash = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM cash_sessions WHERE status='open'")) ?? 0;
    setState(() { stats = {'salesToday': salesToday, 'totalToday': totalToday, 'products': products, 'low': low, 'customers': customers, 'openCash': openCash}; loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    Widget card(String title, String value, IconData icon, Color color) => Card(
      child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        CircleAvatar(backgroundColor: color.withOpacity(.15), child: Icon(icon, color: color)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 13)), Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))]))
      ])),
    );
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Resumen del negocio', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Datos guardados localmente en este dispositivo.'),
        const SizedBox(height: 16),
        Wrap(spacing: 12, runSpacing: 12, children: [
          SizedBox(width: 260, child: card('Ventas de hoy', '${stats['salesToday']}', Icons.receipt_long, Colors.teal)),
          SizedBox(width: 260, child: card('Total vendido hoy', (stats['totalToday'] ?? 0).toStringAsFixed(2), Icons.payments, Colors.green)),
          SizedBox(width: 260, child: card('Productos activos', '${stats['products']}', Icons.inventory_2, Colors.indigo)),
          SizedBox(width: 260, child: card('Bajo mínimo', '${stats['low']}', Icons.warning_amber, Colors.orange)),
          SizedBox(width: 260, child: card('Clientes', '${stats['customers']}', Icons.people, Colors.blue)),
          SizedBox(width: 260, child: card('Cajas abiertas', '${stats['openCash']}', Icons.account_balance_wallet, Colors.purple)),
        ]),
        const SizedBox(height: 20),
        const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Esta es la base de la APK (Flutter + SQLite). Incluye POS, productos, ventas, caja, clientes y respaldo local. Puedes ampliarla con más módulos del sistema PHP (compras, devoluciones, reportes avanzados, etc.).'))),
      ]),
    );
  }
}
