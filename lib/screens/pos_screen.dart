import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../repositories/pos_repository.dart';
import '../services/auth_service.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final repo = PosRepository();
  List<Product> products = [];
  List<Map<String, Object?>> customers = [];
  Map<int, List<Map<String, dynamic>>> offers = {};
  final cart = <String, CartLine>{}; // key = id|mode
  String mode = 'retail';
  String q = '';
  String method = 'efectivo';
  final discountCtrl = TextEditingController(text: '0');
  final paidCtrl = TextEditingController(text: '0');
  final cashCtrl = TextEditingController(text: '0');
  final transferCtrl = TextEditingController(text: '0');
  final cardCtrl = TextEditingController(text: '0');
  final notesCtrl = TextEditingController();
  final manualNameCtrl = TextEditingController();
  int? customerId;
  bool manualName = false;
  DateTime? dueDate;
  bool loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final ps = await repo.products(q: q);
    final cs = await repo.customers();
    final os = await repo.offersByProduct();
    setState(() { products = ps; customers = cs; offers = os; loading = false; });
  }

  double get subtotal {
    double s = 0;
    for (final l in cart.values()) {
      final up = l.mode == 'wholesale' ? repo.wholesaleOfferPrice(l.product.wholesalePrice > 0 ? l.product.wholesalePrice : l.product.price, l.qty / (l.product.unitsPerCase <= 0 ? 1 : l.product.unitsPerCase), offers[l.product.id] ?? const []) : l.product.price;
      l.unitPrice = up;
      s += up * l.qty;
    }
    return s;
  }
  double get discount => double.tryParse(discountCtrl.text.replaceAll(',', '.')) ?? 0;
  double get total => (subtotal - discount).clamp(0, double.infinity);

  void _add(Product p) {
    final isW = mode == 'wholesale';
    if (isW && p.visibleWholesale == 0) { _msg('No disponible en mayorista.'); return; }
    if (!isW && p.visibleRetail == 0) { _msg('No disponible en minorista.'); return; }
    final key = '${p.id}|$mode';
    final pack = p.unitsPerCase <= 0 ? 1.0 : p.unitsPerCase;
    final addQty = isW ? pack : 1.0;
    final existing = cart[key];
    final inCart = cart.values.where((e) => e.product.id == p.id).fold<double>(0, (a, b) => a + b.qty);
    if (inCart + addQty > p.stock + 0.0001) { _msg('Sin existencia suficiente.'); return; }
    setState(() {
      if (existing == null) {
        final base = isW ? (p.wholesalePrice > 0 ? p.wholesalePrice : p.price) : p.price;
        cart[key] = CartLine(product: p, qty: addQty, mode: mode, unitPrice: base);
      } else {
        existing.qty += addQty;
      }
      if (method != 'credito' && method != 'mixto') paidCtrl.text = total.toStringAsFixed(2);
    });
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _checkout() async {
    final user = AuthService.instance.current;
    if (user == null) return;
    try {
      final id = await repo.createSale(
        userId: user.id,
        cart: cart.values.toList(),
        discount: discount,
        method: method,
        amountPaid: double.tryParse(paidCtrl.text.replaceAll(',', '.')) ?? 0,
        cashPart: double.tryParse(cashCtrl.text.replaceAll(',', '.')) ?? 0,
        transferPart: double.tryParse(transferCtrl.text.replaceAll(',', '.')) ?? 0,
        cardPart: double.tryParse(cardCtrl.text.replaceAll(',', '.')) ?? 0,
        customerId: manualName ? null : customerId,
        manualName: manualName ? manualNameCtrl.text : null,
        dueDate: (method == 'credito' && dueDate != null) ? dueDate!.toIso8601String().substring(0,10) : null,
        notes: notesCtrl.text,
        offers: offers,
      );
      if (!mounted) return;
      setState(() { cart.clear(); discountCtrl.text='0'; paidCtrl.text='0'; notesCtrl.text=''; manualNameCtrl.text=''; manualName=false; customerId=null; dueDate=null; });
      await _load();
      _msg('Venta registrada (#$id).');
    } catch (e) {
      _msg(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    final filtered = products.where((p) => mode=='wholesale' ? p.visibleWholesale==1 : p.visibleRetail==1).toList();
    final productList = Column(children: [
      Padding(padding: const EdgeInsets.all(8), child: Row(children: [
        SegmentedButton<String>(segments: const [ButtonSegment(value:'retail', label: Text('Minorista')), ButtonSegment(value:'wholesale', label: Text('Mayorista'))], selected: {mode}, onSelectionChanged: (s)=>setState(()=>mode=s.first)),
        const SizedBox(width: 8),
        Expanded(child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar producto...'), onChanged: (v){ q=v; _load(); })),
      ])),
      Expanded(child: ListView.builder(itemCount: filtered.length, itemBuilder: (_, i){
        final p = filtered[i];
        final price = mode=='wholesale' ? (p.wholesalePrice>0?p.wholesalePrice:p.price) : p.price;
        return ListTile(
          title: Text(p.name),
          subtitle: Text('${p.code} · Stock: ${p.stock.toStringAsFixed(2)} ${p.unit}${mode=="wholesale" ? " · Caja: ${p.unitsPerCase}" : ""}'),
          trailing: Text(price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          onTap: () => _add(p),
        );
      })),
    ]);

    final cartView = Column(children: [
      const Padding(padding: EdgeInsets.all(8), child: Text('Carrito', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      Expanded(child: cart.isEmpty ? const Center(child: Text('Toca un producto para agregarlo.')) : ListView(
        children: cart.values.map((l){
          final isW = l.mode=='wholesale';
          final pack = l.product.unitsPerCase <= 0 ? 1.0 : l.product.unitsPerCase;
          final up = isW ? repo.wholesaleOfferPrice(l.product.wholesalePrice>0?l.product.wholesalePrice:l.product.price, l.qty/pack, offers[l.product.id] ?? const []) : l.product.price;
          l.unitPrice = up;
          final hasOffer = isW && up < (l.product.wholesalePrice>0?l.product.wholesalePrice:l.product.price);
          return ListTile(
            dense: true,
            title: Text(l.product.name),
            subtitle: Text('${l.qty.toStringAsFixed(2)} ${l.product.unit} ${isW?"(mayorista)":""} x ${up.toStringAsFixed(2)}${hasOffer?"  🎁 oferta":""}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(l.lineTotal.toStringAsFixed(2)),
              IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: (){
                setState((){ l.qty -= isW?pack:1; if (l.qty <= 0.0001) cart.remove('${l.product.id}|${l.mode}'); });
              }),
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: ()=>setState(()=>cart.remove('${l.product.id}|${l.mode}'))),
            ]),
          );
        }).toList(),
      )),
      const Divider(height: 1),
      Padding(padding: const EdgeInsets.all(8), child: Column(children: [
        Row(children:[const Expanded(child: Text('Subtotal')), Text(subtotal.toStringAsFixed(2))]),
        Row(children:[const SizedBox(width:80, child: Text('Descuento')), const SizedBox(width:8), Expanded(child: TextField(controller: discountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true), onChanged: (_)=>setState((){})))]),
        Row(children:[const Expanded(child: Text('Total', style: TextStyle(fontWeight: FontWeight.bold))), Text(total.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))]),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(value: method, decoration: const InputDecoration(labelText: 'Pago', isDense: true), items: const [
          DropdownMenuItem(value:'efectivo', child: Text('Efectivo')),
          DropdownMenuItem(value:'transferencia', child: Text('Transferencia')),
          DropdownMenuItem(value:'tarjeta', child: Text('Tarjeta')),
          DropdownMenuItem(value:'credito', child: Text('Crédito')),
          DropdownMenuItem(value:'mixto', child: Text('Mixto')),
        ], onChanged: (v)=>setState(()=>method=v??'efectivo')),
        if (method != 'credito' && method != 'mixto') TextField(controller: paidCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Importe recibido', isDense: true)),
        if (method == 'mixto') Row(children: [Expanded(child: TextField(controller: cashCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText:'Efectivo', isDense:true))), const SizedBox(width:6), Expanded(child: TextField(controller: transferCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText:'Transf.', isDense:true))), const SizedBox(width:6), Expanded(child: TextField(controller: cardCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText:'Tarjeta', isDense:true)))]),
        const SizedBox(height: 6),
        Row(children:[
          Expanded(child: DropdownButtonFormField<int?>(value: manualName ? -1 : customerId, isDense: true, decoration: const InputDecoration(labelText: 'Cliente', isDense: true), items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Venta al mostrador')),
            const DropdownMenuItem<int?>(value: -1, child: Text('✎ Nombre manual')),
            ...customers.map((c)=>DropdownMenuItem<int?>(value: c['id'] as int, child: Text('${c['name']}'))),
          ], onChanged: (v)=>setState((){ if (v == -1) { manualName = true; customerId = null; } else { manualName = false; customerId = v; } }))),
        ]),
        if (manualName) TextField(controller: manualNameCtrl, decoration: const InputDecoration(labelText: 'Nombre para este ticket', isDense: true)),
        if (method == 'credito') Row(children:[Expanded(child: Text(dueDate==null?'Vencimiento: (opcional)': 'Vence: ${dueDate!.toIso8601String().substring(0,10)}')), TextButton(onPressed: () async { final d = await showDatePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDate: DateTime.now()); if (d!=null) setState(()=>dueDate=d); }, child: const Text('Elegir'))]),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: cart.isEmpty?null:_checkout, icon: const Icon(Icons.check), label: Text('Cobrar ${total.toStringAsFixed(2)}'))),
      ])),
    ]);

    return LayoutBuilder(builder: (context, c){
      if (c.maxWidth >= 900) {
        return Row(children:[Expanded(flex: 3, child: productList), const VerticalDivider(width:1), Expanded(flex: 2, child: cartView)]);
      }
      return DefaultTabController(length: 2, child: Column(children:[
        const TabBar(tabs:[Tab(text:'Productos'), Tab(text:'Carrito')]),
        Expanded(child: TabBarView(children:[productList, cartView])),
      ]));
    });
  }
}
