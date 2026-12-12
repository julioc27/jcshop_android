import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:share_plus/share_plus.dart';
import '../db/app_db.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String business = '';
  String currency = 'CUP';
  bool loading = true;
  final nameCtrl = TextEditingController();
  final currencyCtrl = TextEditingController();

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final db = await AppDb.instance.database;
    final rows = await db.query('settings');
    final map = {for (final r in rows) (r['key'] as String): (r['value'] as String? ?? '')};
    business = map['business_name'] ?? 'Gestión de Ventas JC';
    currency = map['currency'] ?? 'CUP';
    nameCtrl.text = business; currencyCtrl.text = currency;
    setState(() { loading = false; });
  }

  Future<void> _save() async {
    final db = await AppDb.instance.database;
    await db.insert('settings', {'key':'business_name','value':nameCtrl.text.trim()}, conflictAlgorithm: ConflictAlgorithm.replace);
    await db.insert('settings', {'key':'currency','value':currencyCtrl.text.trim()}, conflictAlgorithm: ConflictAlgorithm.replace);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ajustes guardados.')));
  }

  Future<void> _backup() async {
    final path = await AppDb.instance.dbFilePath();
    final file = File(path);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se encontró la base de datos.')));
      return;
    }
    await Share.shareXFiles([XFile(path)], text: 'Copia de seguridad JC Shop (SQLite)');
  }

  Future<void> _resetDemo() async {
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(title: const Text('Borrar datos'), content: const Text('Esto eliminará productos, ventas, clientes y caja de este dispositivo (no borra el usuario admin). ¿Continuar?'), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('Cancelar')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Borrar'))]));
    if (ok != true) return;
    final db = await AppDb.instance.database;
    await db.transaction((txn) async {
      for (final t in ['sale_items','sales','cash_movements','cash_sessions','stock_movements','wholesale_offers','products','categories','customers']) {
        await txn.delete(t);
      }
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Datos borrados (se conservó admin).')));
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Ajustes', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre del negocio')),
      const SizedBox(height: 8),
      TextField(controller: currencyCtrl, decoration: const InputDecoration(labelText: 'Moneda')),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('Guardar')),
      const Divider(height: 32),
      const Text('Copia de seguridad local', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('Los datos se guardan localmente en este dispositivo (SQLite). Puedes exportar el archivo de base de datos para guardarlo o moverlo.'),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: _backup, icon: const Icon(Icons.backup), label: const Text('Exportar / compartir backup (.db)')),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: _resetDemo, icon: const Icon(Icons.delete_forever), label: const Text('Borrar datos de prueba')),
      const Divider(height: 32),
      const Text('Acerca de', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('JC Shop POS - APK offline\nVersión base 7.4.0 (recreada desde cero)\nIncluye: POS (minorista/mayorista, ofertas por volumen, descuento, crédito/mixto), productos, ventas/anulación, caja, clientes, backup local.'),
    ]);
  }
}
