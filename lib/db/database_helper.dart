import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/property.dart';
import '../models/room_inventory.dart';

const String kPropertyTrashDaysSetting = 'property_trash_days';
const String kDefaultPropertyTrashDays = '30';

/// طبقة الوصول لقاعدة البيانات المحلية (SQLite عبر sqflite)
/// Singleton واحد يُستخدم في كل التطبيق
class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'electric_inventory.db');

    return await openDatabase(
      path,
      version: 5,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE properties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        inspector TEXT,
        date TEXT NOT NULL,
        location TEXT,
        status TEXT,
        signaturePath TEXT,
        deletedAt TEXT,
        pointsOverrides TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE rooms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        propertyId INTEGER NOT NULL,
        rowOrder INTEGER NOT NULL,
        roomName TEXT,
        switch1 INTEGER, switch2 INTEGER, switch3 INTEGER, switch4 INTEGER,
        heater INTEGER, shower INTEGER, phone INTEGER,
        socketElectricity INTEGER, socketPower INTEGER,
        plugElectricity INTEGER, plugPower INTEGER,
        sahari INTEGER, najaf INTEGER, spotLight INTEGER, hidden INTEGER, fans INTEGER,
        breaker15 INTEGER, breaker20 INTEGER, breaker30 INTEGER, breaker50 INTEGER,
        breakerSub INTEGER, breakerMain INTEGER, phase3 INTEGER,
        speaker INTEGER, fuse INTEGER, floatSwitch INTEGER,
        feeds TEXT, notes TEXT, photoPath TEXT,
        deletedAt TEXT,
        customData TEXT,
        FOREIGN KEY (propertyId) REFERENCES properties (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE rooms ADD COLUMN deletedAt TEXT');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS settings (
          key TEXT PRIMARY KEY,
          value TEXT
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE properties ADD COLUMN deletedAt TEXT');
    }
    if (oldVersion < 4) {
      // يضيف عمود تخزين قيم "الأعمدة المخصّصة" التي يضيفها المستخدم ديناميكيًا
      // من ميزة إدارة هيكل الجدول (الأقسام والأعمدة) في الشريط الجانبي
      await db.execute('ALTER TABLE rooms ADD COLUMN customData TEXT');
    }
    if (oldVersion < 5) {
      // يضيف عمود تخصيص معاملات النقاط الخاصة بعمارة معيّنة (تخصيص اختياري
      // فوق المعاملات العامة المشتركة بين كل العمارات)
      await db.execute('ALTER TABLE properties ADD COLUMN pointsOverrides TEXT');
    }
  }

  // ---------------- Properties ----------------

  Future<int> insertProperty(Property p) async {
    final db = await database;
    return await db.insert('properties', p.toMap()..remove('id'));
  }

  Future<int> updateProperty(Property p) async {
    final db = await database;
    return await db.update('properties', p.toMap(),
        where: 'id = ?', whereArgs: [p.id]);
  }

  /// حذف نهائي فعلي (يُستخدم من سلة المهملات أو عند التنظيف التلقائي)
  Future<int> deleteProperty(int id) async {
    final db = await database;
    // حذف الغرف المرتبطة أولًا (لضمان التوافق حتى لو كانت foreign_keys غير مفعّلة)
    await db.delete('rooms', where: 'propertyId = ?', whereArgs: [id]);
    return await db.delete('properties', where: 'id = ?', whereArgs: [id]);
  }

  /// نقل عمارة إلى سلة المهملات (حذف ناعم)
  Future<int> softDeleteProperty(int id) async {
    final db = await database;
    return await db.update(
      'properties',
      {'deletedAt': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// استعادة عمارة من سلة المهملات
  Future<int> restoreProperty(int id) async {
    final db = await database;
    return await db.update(
      'properties',
      {'deletedAt': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Property>> getProperties() async {
    final db = await database;
    final result = await db.query(
      'properties',
      where: 'deletedAt IS NULL',
      orderBy: 'date DESC',
    );
    return result.map((e) => Property.fromMap(e)).toList();
  }

  Future<List<Property>> getTrashedProperties() async {
    final db = await database;
    final result = await db.query(
      'properties',
      where: 'deletedAt IS NOT NULL',
      orderBy: 'deletedAt DESC',
    );
    return result.map((e) => Property.fromMap(e)).toList();
  }

  Future<Property?> getProperty(int id) async {
    final db = await database;
    final result =
        await db.query('properties', where: 'id = ?', whereArgs: [id]);
    if (result.isEmpty) return null;
    return Property.fromMap(result.first);
  }

  /// يحذف نهائيًا أي عمارة موجودة بسلة المهملات منذ أكثر من مدة الاحتفاظ
  /// المحددة في الإعدادات (افتراضيًا 30 يومًا). يُستدعى عند بدء التطبيق
  /// وعند فتح الشاشة الرئيسية أو سلة مهملات العمارات.
  Future<int> purgeExpiredProperties() async {
    final daysStr = await getSetting(kPropertyTrashDaysSetting,
        defaultValue: kDefaultPropertyTrashDays);
    final days = int.tryParse(daysStr ?? '') ?? int.parse(kDefaultPropertyTrashDays);
    final threshold = DateTime.now().subtract(Duration(days: days));

    final trashed = await getTrashedProperties();
    var purged = 0;
    for (final p in trashed) {
      if (p.deletedAt != null && p.deletedAt!.isBefore(threshold)) {
        await deleteProperty(p.id!);
        purged++;
      }
    }
    return purged;
  }

  // ---------------- Rooms ----------------

  Future<int> insertRoom(RoomInventory r) async {
    final db = await database;
    return await db.insert('rooms', r.toMap()..remove('id'));
  }

  Future<int> updateRoom(RoomInventory r) async {
    final db = await database;
    return await db.update('rooms', r.toMap(),
        where: 'id = ?', whereArgs: [r.id]);
  }

  Future<int> deleteRoom(int id) async {
    final db = await database;
    return await db.delete('rooms', where: 'id = ?', whereArgs: [id]);
  }

  /// حذف ناعم (نقل إلى سلة المهملات) - يُستخدم عندما تكون السلة مُفعّلة
  Future<int> softDeleteRoom(int id) async {
    final db = await database;
    return await db.update(
      'rooms',
      {'deletedAt': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// استعادة غرفة من سلة المهملات
  Future<int> restoreRoom(int id) async {
    final db = await database;
    return await db.update(
      'rooms',
      {'deletedAt': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// حذف نهائي لغرفة من سلة المهملات
  Future<int> permanentlyDeleteRoom(int id) => deleteRoom(id);

  /// إفراغ كامل سلة المهملات لعمارة معينة
  Future<int> emptyTrash(int propertyId) async {
    final db = await database;
    return await db.delete(
      'rooms',
      where: 'propertyId = ? AND deletedAt IS NOT NULL',
      whereArgs: [propertyId],
    );
  }

  Future<List<RoomInventory>> getRooms(int propertyId) async {
    final db = await database;
    final result = await db.query(
      'rooms',
      where: 'propertyId = ? AND deletedAt IS NULL',
      whereArgs: [propertyId],
      orderBy: 'rowOrder ASC',
    );
    return result.map((e) => RoomInventory.fromMap(e)).toList();
  }

  Future<List<RoomInventory>> getTrashedRooms(int propertyId) async {
    final db = await database;
    final result = await db.query(
      'rooms',
      where: 'propertyId = ? AND deletedAt IS NOT NULL',
      whereArgs: [propertyId],
      orderBy: 'deletedAt DESC',
    );
    return result.map((e) => RoomInventory.fromMap(e)).toList();
  }

  Future<int> nextRowOrder(int propertyId) async {
    final rooms = await getRooms(propertyId);
    if (rooms.isEmpty) return 1;
    return rooms.map((r) => r.rowOrder).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// يحفظ تخصيص معاملات النقاط الخاص بعمارة معيّنة (JSON أو null لإزالة
  /// التخصيص والعودة لاستخدام الإعدادات العامة المشتركة بين كل العمارات)
  Future<void> setPropertyPointsOverride(int propertyId, String? json) async {
    final db = await database;
    await db.update(
      'properties',
      {'pointsOverrides': json},
      where: 'id = ?',
      whereArgs: [propertyId],
    );
  }

  // ---------------- إعدادات عامة للتطبيق (مثل تفعيل سلة المهملات) ----------------

  Future<String?> getSetting(String key, {String? defaultValue}) async {
    final db = await database;
    final result = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    if (result.isEmpty) return defaultValue;
    return result.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------- نسخ احتياطي / استعادة (ميزة إضافية) ----------------

  /// يرجع مسار ملف قاعدة البيانات الفعلي لعمل نسخة احتياطية أو مشاركته
  Future<String> getDbFilePath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'electric_inventory.db');
  }

  Future<void> closeAndReplaceDb(File newDbFile) async {
    final path = await getDbFilePath();
    await _db?.close();
    _db = null;
    await newDbFile.copy(path);
    _db = await _initDb();
  }
}
