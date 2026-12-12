import 'package:flutter/material.dart';
import '../db/app_db.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  List<Map<String, Object?>> rows = [];
  bool loading = true;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final db = await AppDb.instance.database;
    rows = await db.query('customers', orderBy: 'name COLLATE NOCASE');
    setState(() { loading = false; });
  }
  Future<void> _edit([Map<String, Object?>? c]) async {
    final name = TextEditingController(text: (c?['name'] ?? '') as String);
    final phone = TextEditingController(text: (c?['phone'] ?? '') as String);
    final addr = TextEditingController(text: (c?['address'] ?? '') as String);
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(title: Text(c==null?'Nuevo cliente':'Editar cliente'), content: Column(mainAxisSize: MainAxisSize.min, children:[
      TextField(controller: name, decoration: const InputDecoration(labelText:'Nombre')),
      TextField(controller: phone, decoration: const InputDecoration(labelText:'Teléfono')),
      TextField(controller: addr, decoration: const InputDecoration(labelText:'Dirección')),
    ]), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('Cancelar')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Guardar'))]));
    if (ok != true || name.text.trim().isEmpty) return;
    final db = await AppDb.instance.database;
    final data = {'name': name.text.trim(), 'phone': phone.text.trim(), 'address': addr.text.trim()};
    if (c==null) { await db.insert('customers', data); } else { await db.update('customers', data, where:'id=?', whereArgs:[c['id']]); }
    _load();
  }
  Future<void> _delete(Map<String, Object?> c) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(title: const Text('Eliminar cliente'), content: Text('¿Eliminar "${c['name']}"?'), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('No')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Sí'))]));
    if (ok != true) return;
    final db = await AppDb.instance.database;
    await db.delete('customers', where:'id=?', whereArgs:[c['id']]);
    _load();
  }
  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: ()=>_edit(), child: const Icon(Icons.add)),
      body: ListView.builder(itemCount: rows.length, itemBuilder: (_, i){
        final c = rows[i];
        return ListTile(
          leading: const Icon(Icons.person),
          title: Text('${c['name']}'),
          subtitle: Text('${c['phone'] ?? ''}  ${c['address'] ?? ''}\nPuntos: ${c['loyalty_points'] ?? 0}'),
          isThreeLine: true,
          trailing: Row(mainAxisSize: MainAxisSize.min, children:[IconButton(icon: const Icon(Icons.edit), onPressed: ()=>_edit(c)), IconButton(icon: const Icon(Icons.delete_outline), onPressed: ()=>_delete(c))]),
        );
      }),
    );
  }
}
