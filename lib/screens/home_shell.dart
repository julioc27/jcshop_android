import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'dashboard_screen.dart';
import 'pos_screen.dart';
import 'products_screen.dart';
import 'sales_screen.dart';
import 'cash_screen.dart';
import 'customers_screen.dart';
import 'settings_screen.dart';
import 'login_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _items = [
    (icon: Icons.dashboard_outlined, sel: Icons.dashboard, label: 'Resumen'),
    (icon: Icons.point_of_sale_outlined, sel: Icons.point_of_sale, label: 'POS'),
    (icon: Icons.inventory_2_outlined, sel: Icons.inventory_2, label: 'Productos'),
    (icon: Icons.receipt_long_outlined, sel: Icons.receipt_long, label: 'Ventas'),
    (icon: Icons.account_balance_wallet_outlined, sel: Icons.account_balance_wallet, label: 'Caja'),
    (icon: Icons.people_outline, sel: Icons.people, label: 'Clientes'),
    (icon: Icons.settings_outlined, sel: Icons.settings, label: 'Ajustes'),
  ];

  Widget _page(int i) {
    switch (i) {
      case 0: return const DashboardScreen();
      case 1: return const PosScreen();
      case 2: return const ProductsScreen();
      case 3: return const SalesScreen();
      case 4: return const CashScreen();
      case 5: return const CustomersScreen();
      case 6: return const SettingsScreen();
      default: return const DashboardScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 980;
    final title = _items[_index].label;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Center(child: Text(AuthService.instance.current?.name ?? ''))),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: () async {
              await AuthService.instance.logout();
              if (!context.mounted) return;
              Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
            },
            icon: const Icon(Icons.logout),
          )
        ],
      ),
      body: wide
          ? Row(children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                labelType: NavigationRailLabelType.all,
                destinations: [for (final it in _items) NavigationRailDestination(icon: Icon(it.icon), selectedIcon: Icon(it.sel), label: Text(it.label))],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: _page(_index)),
            ])
          : _page(_index),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index > 3 ? 4 : _index,
              onDestinationSelected: (i) async {
                if (i < 4) { setState(() => _index = i); return; }
                // "Más"
                final picked = await showModalBottomSheet<int>(context: context, builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ListTile(leading: const Icon(Icons.account_balance_wallet), title: const Text('Caja'), onTap: () => Navigator.pop(ctx, 4)),
                  ListTile(leading: const Icon(Icons.people), title: const Text('Clientes'), onTap: () => Navigator.pop(ctx, 5)),
                  ListTile(leading: const Icon(Icons.settings), title: const Text('Ajustes'), onTap: () => Navigator.pop(ctx, 6)),
                ])));
                if (picked != null) setState(() => _index = picked);
              },
              destinations: const [
                NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Resumen'),
                NavigationDestination(icon: Icon(Icons.point_of_sale), label: 'POS'),
                NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Productos'),
                NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Ventas'),
                NavigationDestination(icon: Icon(Icons.more_horiz), label: 'Más'),
              ],
            ),
    );
  }
}
