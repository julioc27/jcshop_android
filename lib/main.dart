import 'package:flutter/material.dart';
import 'db/app_db.dart';
import 'screens/login_screen.dart';
import 'screens/home_shell.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDb.instance.database; // init
  final logged = await AuthService.instance.restoreSession();
  runApp(JcShopApp(initialLogged: logged));
}

class JcShopApp extends StatelessWidget {
  final bool initialLogged;
  const JcShopApp({super.key, required this.initialLogged});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gestión de Ventas JC',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F7A5A)),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      home: initialLogged ? const HomeShell() : const LoginScreen(),
    );
  }
}
