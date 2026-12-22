import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/bill.dart';
import '../models/user.dart';
import '../services/notification_service.dart';

enum BillFilter { all, thisMonth, thisYear, expired }

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _db;

  Future<Database> get database async => _db ??= await _init();

  Future<Database> _init() async {
    final path = join(await getDatabasesPath(), 'bill_reminder.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            full_name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            password_hash TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE bills (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            title TEXT NOT NULL,
            category TEXT NOT NULL,
            amount REAL NOT NULL,
            due_date TEXT NOT NULL,
            front_image TEXT,
            back_image TEXT,
            reminder_enabled INTEGER NOT NULL DEFAULT 1,
            is_paid INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
          )
        ''');
      },
    );
  }

  static String hashPassword(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  // ---------- Users ----------
  Future<int> registerUser(String fullName, String email, String password) async {
    final db = await database;
    final user = User(
      fullName: fullName,
      email: email.trim().toLowerCase(),
      passwordHash: hashPassword(password),
    );
    return db.insert('users', user.toMap()..remove('id'));
  }

  Future<User?> login(String email, String password) async {
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'email = ? AND password_hash = ?',
      whereArgs: [email.trim().toLowerCase(), hashPassword(password)],
      limit: 1,
    );
    return rows.isEmpty ? null : User.fromMap(rows.first);
  }

  // ---------- Bills ----------
  Future<int> addBill(Bill bill) async {
    final db = await database;
    final id = await db.insert('bills', bill.toMap()..remove('id'));
    await NotificationService.instance.scheduleForBill(bill, id);
    return id;
  }

  Future<int> updateBill(Bill bill) async {
    final db = await database;
    final rows = await db.update('bills', bill.toMap(),
        where: 'id = ?', whereArgs: [bill.id]);
    if (bill.id != null) {
      await NotificationService.instance.scheduleForBill(bill, bill.id!);
    }
    return rows;
  }

  Future<int> deleteBill(int id) async {
    final db = await database;
    await NotificationService.instance.cancelForBill(id);
    return db.delete('bills', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Bill>> getBills(int userId, {BillFilter filter = BillFilter.all}) async {
    final db = await database;
    final now = DateTime.now();
    String where = 'user_id = ?';
    final args = <Object>[userId];

    switch (filter) {
      case BillFilter.thisMonth:
        where += ' AND due_date >= ? AND due_date < ?';
        args.addAll([
          DateTime(now.year, now.month, 1).toIso8601String(),
          DateTime(now.year, now.month + 1, 1).toIso8601String(),
        ]);
        break;
      case BillFilter.thisYear:
        where += ' AND due_date >= ? AND due_date < ?';
        args.addAll([
          DateTime(now.year, 1, 1).toIso8601String(),
          DateTime(now.year + 1, 1, 1).toIso8601String(),
        ]);
        break;
      case BillFilter.expired:
        where += ' AND due_date < ? AND is_paid = 0';
        args.add(now.toIso8601String());
        break;
      case BillFilter.all:
        break;
    }

    final rows = await db.query('bills', where: where, whereArgs: args, orderBy: 'due_date ASC');
    return rows.map(Bill.fromMap).toList();
  }
}