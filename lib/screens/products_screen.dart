import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Product> items = [];
  List<Map<String, Object?>> categories = [];
  bool loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final db = await AppDb.instance.database;
    final rows = await db.query('products', orderBy: 'name COLLATE NOCASE');
    final cats = await db.query('categories', orderBy: 'name COLLATE NOCASE');
    setState(() { items = rows.map(Product.fromMap).toList(); categories = cats; loading = false; });
  }

  Future<void> _edit([Product? p]) async {
    final code = TextEditingController(text: p?.code ?? '');
    final name = TextEditingController(text: p?.name ?? '');
    final cost = TextEditingController(text: (p?.cost ?? 0).toString());
    final price = TextEditingController(text: (p?.price ?? 0).toString());
    final wholesale = TextEditingController(text: (p?.wholesalePrice ?? 0).toString());
    final upc = TextEditingController(text: (p?.unitsPerCase ?? 1).toString());
    final stock = TextEditingController(text: (p?.stock ?? 0).toString());
    final minStock = TextEditingController(text: (p?.minStock ?? 0).toString());
    final unit = TextEditingController(text: p?.unit ?? 'unidad');
    int? categoryId;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(p == null ? 'Nuevo producto' : 'Editar producto'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: code, decoration: const InputDecoration(labelText: 'Código')),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')),
        TextField(controller: cost, decoration: const InputDecoration(labelText: 'Costo'), keyboardType: TextInputType.number),
        TextField(controller: price, decoration: const InputDecoration(labelText: 'Precio minorista'), keyboardType: TextInputType.number),
        TextField(controller: wholesale, decoration: const InputDecoration(labelText: 'Precio mayorista (por unidad)'), keyboardType: TextInputType.number),
        TextField(controller: upc, decoration: const InputDecoration(labelText: 'Unidades por caja'), keyboardType: TextInputType.number),
        TextField(controller: stock, decoration: const InputDecoration(labelText: 'Existencia'), keyboardType: TextInputType.number),
        TextField(controller: minStock, decoration: const InputDecoration(labelText: 'Stock mínimo'), keyboardType: TextInputType.number),
        TextField(controller: unit, decoration: const InputDecoration(labelText: 'Unidad (ej. unidad, lb)')),
      ])),
      actions: [TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('Cancelar')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Guardar'))],
    ));
    if (ok != true) return;
    if (name.text.trim().isEmpty) return;
    final db = await AppDb.instance.database;
    final data = {
      'code': code.text.trim().isEmpty ? 'P${DateTime.now().millisecondsSinceEpoch}' : code.text.trim(),
      'name': name.text.trim(),
      'cost': double.tryParse(cost.text.replaceAll(',', '.')) ?? 0,
      'price': double.tryParse(price.text.replaceAll(',', '.')) ?? 0,
      'wholesale_price': double.tryParse(wholesale.text.replaceAll(',', '.')) ?? 0,
      'units_per_case': double.tryParse(upc.text.replaceAll(',', '.')) ?? 1,
      'stock': double.tryParse(stock.text.replaceAll(',', '.')) ?? 0,
      'min_stock': double.tryParse(minStock.text.replaceAll(',', '.')) ?? 0,
      'unit': unit.text.trim().isEmpty ? 'unidad' : unit.text.trim(),
      'category_id': categoryId,
      'active': 1,
      'visible_retail': 1,
      'visible_wholesale': 1,
    };
    if (p == null) { await db.insert('products', data); } else { await db.update('products', data, where: 'id=?', whereArgs: [p.id]); }
    _load();
  }

  Future<void> _delete(Product p) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(title: const Text('Eliminar producto'), content: Text('¿Eliminar "${p.name}"?'), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('No')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Sí, eliminar'))]));
    if (ok != true) return;
    final db = await AppDb.instance.database;
    await db.delete('products', where: 'id=?', whereArgs: [p.id]);
    _load();
  }

  Future<void> _addCategory() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(title: const Text('Nueva categoría'), content: TextField(controller: ctrl, decoration: const InputDecoration(labelText:'Nombre')), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('Cancelar')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Guardar'))]));
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final db = await AppDb.instance.database;
    await db.insert('categories', {'name': ctrl.text.trim()});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(children:[
            FilledButton.icon(onPressed: ()=>_edit(), icon: const Icon(Icons.add), label: const Text('Producto')),
            const SizedBox(width: 8),
            OutlinedButton.icon(onPressed: _addCategory, icon: const Icon(Icons.category), label: const Text('Categoría')),
            const Spacer(),
            Text('${items.length} productos'),
          ]),
          const SizedBox(height: 8),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(columns: const [
            DataColumn(label: Text('Código')), DataColumn(label: Text('Nombre')), DataColumn(label: Text('Precio')), DataColumn(label: Text('Mayorista')), DataColumn(label: Text('Stock')), DataColumn(label: Text('')),
          ], rows: [
            for (final p in items) DataRow(cells: [
              DataCell(Text(p.code)),
              DataCell(Text(p.name)),
              DataCell(Text(p.price.toStringAsFixed(2))),
              DataCell(Text(p.wholesalePrice.toStringAsFixed(2))),
              DataCell(Text('${p.stock.toStringAsFixed(2)} ${p.unit}', style: TextStyle(color: p.stock <= p.minStock ? Colors.red : null))),
              DataCell(Row(children:[IconButton(icon: const Icon(Icons.edit), onPressed: ()=>_edit(p)), IconButton(icon: const Icon(Icons.delete_outline), onPressed: ()=>_delete(p))])),
            ])
          ])),
        ],
      ),
    );
  }
}
