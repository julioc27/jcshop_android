import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../db/app_db.dart';
import '../models/models.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();
  User? current;

  String _hash(String password) => sha256.convert(utf8.encode(password)).toString();

  Future<bool> login(String username, String password) async {
    final db = await AppDb.instance.database;
    final rows = await db.query('users', where: 'username = ? AND active = 1', whereArgs: [username.trim()], limit: 1);
    if (rows.isEmpty) return false;
    final row = rows.first;
    if (row['password_hash'] != _hash(password)) return false;
    current = User.fromMap(row);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('user_id', current!.id);
    return true;
  }

  Future<bool> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getInt('user_id');
    if (id == null) return false;
    final db = await AppDb.instance.database;
    final rows = await db.query('users', where: 'id = ? AND active = 1', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return false;
    current = User.fromMap(rows.first);
    return true;
  }

  Future<void> logout() async {
    current = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_id');
  }
}
