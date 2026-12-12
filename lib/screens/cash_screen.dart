import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../services/auth_service.dart';

class CashScreen extends StatefulWidget {
  const CashScreen({super.key});
  @override
  State<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends State<CashScreen> {
  Map<String, Object?>? openSession;
  List<Map<String, Object?>> movements = [];
  bool loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final db = await AppDb.instance.database;
    final user = AuthService.instance.current!;
    final rows = await db.query('cash_sessions', where: "user_id=? AND status='open'", whereArgs: [user.id], orderBy: 'id DESC', limit: 1);
    Map<String, Object?>? s = rows.isEmpty ? null : rows.first;
    List<Map<String, Object?>> mv = [];
    if (s != null) {
      mv = await db.query('cash_movements', where: 'cash_session_id=?', whereArgs: [s['id']], orderBy: 'id DESC');
    }
    setState(() { openSession = s; movements = mv; loading = false; });
  }

  Future<void> _open() async {
    final ctrl = TextEditingController(text: '0');
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(title: const Text('Abrir caja'), content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText:'Monto inicial')), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('Cancelar')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Abrir'))]));
    if (ok != true) return;
    final db = await AppDb.instance.database;
    final user = AuthService.instance.current!;
    await db.insert('cash_sessions', {'user_id': user.id, 'opening_amount': double.tryParse(ctrl.text.replaceAll(',','.')) ?? 0, 'status': 'open', 'opened_at': DateTime.now().toIso8601String()});
    _load();
  }

  Future<double> _expected(int sessionId) async {
    final db = await AppDb.instance.database;
    final s = (await db.query('cash_sessions', where:'id=?', whereArgs:[sessionId], limit:1)).first;
    final opening = (s['opening_amount'] as num).toDouble();
    final sales = (await db.rawQuery("SELECT COALESCE(SUM(cash_amount),0) v FROM sales WHERE cash_session_id=? AND status='completed'", [sessionId])).first['v'] as num;
    final incomes = (await db.rawQuery("SELECT COALESCE(SUM(amount),0) v FROM cash_movements WHERE cash_session_id=? AND type='income'", [sessionId])).first['v'] as num;
    final expenses = (await db.rawQuery("SELECT COALESCE(SUM(amount),0) v FROM cash_movements WHERE cash_session_id=? AND type='expense'", [sessionId])).first['v'] as num;
    return opening + sales.toDouble() + incomes.toDouble() - expenses.toDouble();
  }

  Future<void> _close() async {
    final s = openSession; if (s == null) return;
    final expected = await _expected(s['id'] as int);
    final ctrl = TextEditingController(text: expected.toStringAsFixed(2));
    final note = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>AlertDialog(title: const Text('Cerrar caja'), content: Column(mainAxisSize: MainAxisSize.min, children:[
      Text('Esperado en efectivo: ${expected.toStringAsFixed(2)}'),
      TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText:'Monto contado')),
      TextField(controller: note, decoration: const InputDecoration(labelText:'Nota')),
    ]), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('Cancelar')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Cerrar'))]));
    if (ok != true) return;
    final db = await AppDb.instance.database;
    final closing = double.tryParse(ctrl.text.replaceAll(',','.')) ?? 0;
    await db.update('cash_sessions', {'status':'closed','closing_amount':closing,'expected_amount':expected,'closed_at':DateTime.now().toIso8601String(),'note':note.text.trim()}, where:'id=?', whereArgs:[s['id']]);
    _load();
  }

  Future<void> _movement() async {
    final s = openSession; if (s == null) return;
    final amount = TextEditingController();
    final note = TextEditingController();
    String type = 'income';
    final ok = await showDialog<bool>(context: context, builder: (ctx)=>StatefulBuilder(builder:(ctx,setS)=>AlertDialog(title: const Text('Movimiento de caja'), content: Column(mainAxisSize: MainAxisSize.min, children:[
      DropdownButtonFormField<String>(value:type, items: const [DropdownMenuItem(value:'income', child: Text('Entrada')), DropdownMenuItem(value:'expense', child: Text('Salida'))], onChanged:(v)=>setS(()=>type=v??'income')),
      TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText:'Monto')),
      TextField(controller: note, decoration: const InputDecoration(labelText:'Nota')),
    ]), actions:[TextButton(onPressed: ()=>Navigator.pop(ctx,false), child: const Text('Cancelar')), FilledButton(onPressed: ()=>Navigator.pop(ctx,true), child: const Text('Guardar'))])));
    if (ok != true) return;
    final db = await AppDb.instance.database;
    await db.insert('cash_movements', {'cash_session_id': s['id'], 'type': type, 'amount': double.tryParse(amount.text.replaceAll(',','.')) ?? 0, 'note': note.text.trim(), 'created_at': DateTime.now().toIso8601String()});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    final s = openSession;
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (s == null) ...[
        const Text('No hay caja abierta.', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _open, icon: const Icon(Icons.lock_open), label: const Text('Abrir caja')),
      ] else ...[
        Card(child: ListTile(title: const Text('Caja abierta'), subtitle: Text('Apertura: ${(s['opening_amount'] as num).toStringAsFixed(2)} · ${((s['opened_at'] as String).replaceFirst('T',' ').substring(0,16))}'))),
        Row(children:[FilledButton.icon(onPressed: _movement, icon: const Icon(Icons.swap_vert), label: const Text('Movimiento')), const SizedBox(width:8), OutlinedButton.icon(onPressed: _close, icon: const Icon(Icons.lock), label: const Text('Cerrar caja'))]),
        const SizedBox(height: 12),
        const Text('Movimientos', style: TextStyle(fontWeight: FontWeight.bold)),
        ...movements.map((m)=>ListTile(leading: Icon(m['type']=='income'?Icons.add_circle:Icons.remove_circle, color: m['type']=='income'?Colors.green:Colors.red), title: Text('${m['type']=='income'?'+':'-'} ${(m['amount'] as num).toStringAsFixed(2)}'), subtitle: Text('${m['note'] ?? ''}'))),
      ]
    ]);
  }
}
