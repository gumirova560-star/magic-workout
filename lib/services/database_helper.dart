import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../data/exercises_data.dart';
import '../data/base_exercises.dart';
import '../models/user_profile.dart';
import '../models/exercise.dart';
import '../models/stretch.dart';
import '../models/yoga_session.dart';
import '../models/workout_template.dart';
import '../models/workout_day.dart';
import '../models/transformation_photo.dart';
import '../models/body_measurement.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  // 👇 ИЗМЕНЕНО: версия 27 → 28 (волна 2: +11 упражнений в каталог)
  static const int _dbVersion = 28;
  static const String _dbName = 'workout_tracker.db';

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(_dbName);
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
      return await databaseFactory.openDatabase(
        filePath,
        options: OpenDatabaseOptions(
          version: _dbVersion,
          onConfigure: (db) async => await db.execute('PRAGMA foreign_keys = ON'),
          onCreate: _createDB,
          onUpgrade: _upgradeDB,
        ),
      );
    }

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      final dir = await getApplicationDocumentsDirectory();
      final path = join(dir.path, filePath);
      return await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: _dbVersion,
          onConfigure: (db) async => await db.execute('PRAGMA foreign_keys = ON'),
          onCreate: _createDB,
          onUpgrade: _upgradeDB,
        ),
      );
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (db) async => await db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE user_profiles (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, gender TEXT NOT NULL, age INTEGER NOT NULL,
        height REAL NOT NULL, weight REAL NOT NULL, level TEXT NOT NULL, goal TEXT NOT NULL, focusAreas TEXT,
        limitations TEXT, equipment TEXT NOT NULL, homeEquipment TEXT, daysPerWeek INTEGER NOT NULL, sessionMinutes INTEGER NOT NULL,
        life_energy INTEGER DEFAULT 0,
        timeRangeLabel TEXT,
        trainingWeekdays TEXT,
        createdAt TEXT NOT NULL, avatarPath TEXT, beforePhotoPath TEXT, beforeSidePath TEXT, beforeBackPath TEXT,
        bodyType TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, muscleGroups TEXT, equipment TEXT,
        difficulty TEXT NOT NULL, contraindications TEXT, description TEXT, technique TEXT, mistakes TEXT,
        tips TEXT, imagePath TEXT, videoUrl TEXT, alternativeIds TEXT, isCustom INTEGER DEFAULT 0,
        exType TEXT, family TEXT, weightMode INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE stretches (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, category TEXT NOT NULL, muscleGroup TEXT NOT NULL,
        durationSeconds INTEGER NOT NULL, bothSides INTEGER DEFAULT 1, description TEXT, technique TEXT,
        benefits TEXT, imagePath TEXT, videoUrl TEXT, isCustom INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE yoga_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, focus TEXT NOT NULL,
        durationMinutes INTEGER NOT NULL, description TEXT, isCustom INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE yoga_steps (
        id INTEGER PRIMARY KEY AUTOINCREMENT, sessionId INTEGER NOT NULL, stretchId INTEGER NOT NULL,
        "order" INTEGER NOT NULL, durationSeconds INTEGER NOT NULL, bothSides INTEGER DEFAULT 1, notes TEXT,
        FOREIGN KEY (sessionId) REFERENCES yoga_sessions (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE workout_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT, profileId INTEGER NOT NULL, name TEXT NOT NULL, type TEXT NOT NULL,
        estimatedMinutes INTEGER NOT NULL, notes TEXT, createdAt TEXT NOT NULL, isCustom INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE template_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT, templateId INTEGER NOT NULL, itemType TEXT NOT NULL, itemId INTEGER NOT NULL,
        "order" INTEGER NOT NULL, sets INTEGER DEFAULT 3, reps TEXT, restSeconds INTEGER DEFAULT 60, durationSeconds INTEGER DEFAULT 30,
        isCoolDown INTEGER DEFAULT 0, replacedByItemId INTEGER, replacementReason TEXT, replacementPermanent INTEGER DEFAULT 0,
        FOREIGN KEY (templateId) REFERENCES workout_templates (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE workout_days (
        id INTEGER PRIMARY KEY AUTOINCREMENT, profileId INTEGER NOT NULL, templateId INTEGER, name TEXT NOT NULL,
        type TEXT NOT NULL, date TEXT NOT NULL, status TEXT NOT NULL, durationMinutes INTEGER, notes TEXT,
        startedAt TEXT, completedAt TEXT, weekNumber INTEGER, cycleNumber INTEGER, userMood TEXT,
        replacedWithHome INTEGER DEFAULT 0, originalSnapshot TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE workout_exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT, workoutDayId INTEGER NOT NULL, itemType TEXT NOT NULL, itemId INTEGER NOT NULL,
        "order" INTEGER NOT NULL, replacedByItemId INTEGER, replacementReason TEXT, replacementPermanent INTEGER DEFAULT 0,
        sets INTEGER DEFAULT 3, reps TEXT, restSeconds INTEGER DEFAULT 60, durationSeconds INTEGER DEFAULT 30,
        isWarmup INTEGER DEFAULT 0,
        isCoolDown INTEGER DEFAULT 0, notes TEXT, blockNumber INTEGER,
        FOREIGN KEY (workoutDayId) REFERENCES workout_days (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE workout_sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT, workoutExerciseId INTEGER NOT NULL, "order" INTEGER NOT NULL,
        weight REAL, reps INTEGER, completed INTEGER DEFAULT 0, notes TEXT,
        FOREIGN KEY (workoutExerciseId) REFERENCES workout_exercises (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE replacement_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT, profileId INTEGER NOT NULL, workoutDayId INTEGER NOT NULL,
        itemType TEXT NOT NULL, originalItemId INTEGER NOT NULL, newItemId INTEGER NOT NULL, reason TEXT NOT NULL,
        notes TEXT, permanent INTEGER DEFAULT 0, createdAt TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE transformations (
        id INTEGER PRIMARY KEY AUTOINCREMENT, profileId INTEGER NOT NULL, imagePath TEXT NOT NULL,
        monthNumber INTEGER NOT NULL, angle TEXT DEFAULT 'front', createdAt TEXT NOT NULL,
        FOREIGN KEY (profileId) REFERENCES user_profiles (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE daily_challenges (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profileId INTEGER NOT NULL,
        date TEXT NOT NULL,
        challengeType TEXT NOT NULL,
        taskId TEXT NOT NULL,
        currentProgress INTEGER DEFAULT 0,
        targetValue INTEGER NOT NULL,
        isCompleted INTEGER DEFAULT 0,
        proofImagePath TEXT,
        rewardGranted INTEGER DEFAULT 0,
        attemptsCount INTEGER DEFAULT 0,
        UNIQUE(profileId, date)
      )
    ''');
    await db.execute('''
      CREATE TABLE energy_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profileId INTEGER NOT NULL,
        delta INTEGER NOT NULL,
        reason TEXT NOT NULL,
        refId INTEGER,
        createdAt TEXT NOT NULL,
        UNIQUE(profileId, reason, refId)
      )
    ''');
    await db.execute('''
      CREATE TABLE garden_flowers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profileId INTEGER NOT NULL,
        slotIndex INTEGER NOT NULL,
        state TEXT DEFAULT 'bloomed',
        flowerType TEXT DEFAULT 'normal',
        rotation INTEGER DEFAULT 0,
        createdAt TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE body_measurements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL,
        month_number INTEGER NOT NULL DEFAULT 0,
        weight REAL, neck REAL, chest REAL, waist REAL, hips REAL,
        arm_left REAL, arm_right REAL,
        thigh_left REAL, thigh_right REAL,
        calf_left REAL, calf_right REAL,
        created_at TEXT NOT NULL,
        UNIQUE(profile_id, month_number)
      )
    ''');

    await db.execute('CREATE INDEX idx_workout_days_profile ON workout_days (profileId, date)');
    await db.execute('CREATE INDEX idx_workout_exercises_day ON workout_exercises (workoutDayId)');
    await db.execute('CREATE INDEX idx_workout_sets_exercise ON workout_sets (workoutExerciseId)');
    await db.execute('CREATE INDEX idx_replacement_profile ON replacement_logs (profileId)');
    await db.execute('CREATE INDEX idx_energy_profile ON energy_transactions (profileId)');
    await db.execute('CREATE INDEX idx_garden_slot ON garden_flowers (profileId, slotIndex)');
    await db.execute('CREATE INDEX idx_body_measurements_profile ON body_measurements (profile_id, month_number)');
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE template_items ADD COLUMN replacedByItemId INTEGER');
      await db.execute('ALTER TABLE template_items ADD COLUMN replacementReason TEXT');
      await db.execute('ALTER TABLE template_items ADD COLUMN replacementPermanent INTEGER DEFAULT 0');
    }
    if (oldVersion < 3) { try { await db.execute('ALTER TABLE workout_templates ADD COLUMN isCustom INTEGER DEFAULT 0'); } catch (_) {} }
    if (oldVersion < 4) { try { await db.execute('ALTER TABLE workout_exercises ADD COLUMN blockNumber INTEGER'); } catch (_) {} }
    if (oldVersion < 5) {
      try {
        await db.execute('ALTER TABLE user_profiles ADD COLUMN avatarPath TEXT');
        await db.execute('ALTER TABLE user_profiles ADD COLUMN beforePhotoPath TEXT');
        await db.execute('''
          CREATE TABLE transformations (
            id INTEGER PRIMARY KEY AUTOINCREMENT, profileId INTEGER NOT NULL, imagePath TEXT NOT NULL,
            monthNumber INTEGER NOT NULL, angle TEXT DEFAULT 'front', createdAt TEXT NOT NULL,
            FOREIGN KEY (profileId) REFERENCES user_profiles (id) ON DELETE CASCADE
          )
        ''');
      } catch (_) {}
    }
    if (oldVersion < 6) {
      try {
        await db.execute('ALTER TABLE user_profiles ADD COLUMN beforeSidePath TEXT');
        await db.execute('ALTER TABLE user_profiles ADD COLUMN beforeBackPath TEXT');
      } catch (_) {}
    }
    if (oldVersion < 7) { try { await db.execute('ALTER TABLE workout_days ADD COLUMN weekNumber INTEGER'); } catch (_) {} }
    if (oldVersion < 8) { try { await db.execute('ALTER TABLE workout_days ADD COLUMN cycleNumber INTEGER'); } catch (_) {} }
    if (oldVersion < 10) { try { await db.execute('ALTER TABLE user_profiles ADD COLUMN bodyType TEXT'); } catch (_) {} }
    if (oldVersion < 11) { try { await db.execute('ALTER TABLE workout_exercises ADD COLUMN isWarmup INTEGER DEFAULT 0'); } catch (_) {} }
    if (oldVersion < 12) {
      try {
        await db.execute('''
          CREATE TABLE daily_challenges (
            id INTEGER PRIMARY KEY AUTOINCREMENT, profileId INTEGER NOT NULL, date TEXT NOT NULL,
            challengeType TEXT NOT NULL, taskId TEXT NOT NULL, currentProgress INTEGER DEFAULT 0,
            targetValue INTEGER NOT NULL, isCompleted INTEGER DEFAULT 0, proofImagePath TEXT,
            UNIQUE(profileId, date)
          )
        ''');
      } catch (_) {}
    }
    if (oldVersion < 13) {
      try { await db.execute('ALTER TABLE user_profiles ADD COLUMN timeRangeLabel TEXT'); } catch (_) {}
    }
    if (oldVersion < 14) {
      try {
        await db.execute('ALTER TABLE user_profiles ADD COLUMN life_energy INTEGER DEFAULT 0');
        await db.execute('ALTER TABLE daily_challenges ADD COLUMN rewardGranted INTEGER DEFAULT 0');
        await db.execute('''
          CREATE TABLE energy_transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT, profileId INTEGER NOT NULL, delta INTEGER NOT NULL,
            reason TEXT NOT NULL, refId INTEGER, createdAt TEXT NOT NULL, UNIQUE(profileId, reason, refId)
          )
        ''');
        await db.execute('CREATE INDEX idx_energy_profile ON energy_transactions (profileId)');
      } catch (_) {}
    }
    if (oldVersion < 15) {
      try {
        await db.execute('ALTER TABLE daily_challenges ADD COLUMN attemptsCount INTEGER DEFAULT 0');
      } catch (_) {}
    }
    if (oldVersion < 16) {
      try {
        await db.execute('''
          CREATE TABLE garden_flowers (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            profileId INTEGER NOT NULL,
            slotIndex INTEGER NOT NULL,
            state TEXT DEFAULT 'bloomed',
            flowerType TEXT DEFAULT 'normal',
            createdAt TEXT NOT NULL,
            UNIQUE(profileId, slotIndex)
          )
        ''');
      } catch (_) {}
    }
    if (oldVersion < 17) {
      try {
        await db.execute('ALTER TABLE garden_flowers ADD COLUMN rotation INTEGER DEFAULT 0');
      } catch (_) {}
    }
    if (oldVersion < 18) {
      try {
        await db.execute('ALTER TABLE user_profiles ADD COLUMN trainingWeekdays TEXT');
      } catch (_) {}
    }
    if (oldVersion < 19) {
      await db.execute('ALTER TABLE garden_flowers RENAME TO garden_flowers_old');
      await db.execute('''
        CREATE TABLE garden_flowers (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          profileId INTEGER NOT NULL,
          slotIndex INTEGER NOT NULL,
          state TEXT DEFAULT 'bloomed',
          flowerType TEXT DEFAULT 'normal',
          rotation INTEGER DEFAULT 0,
          createdAt TEXT NOT NULL
        )
      ''');
      await db.execute('''
        INSERT INTO garden_flowers (id, profileId, slotIndex, state, flowerType, rotation, createdAt)
        SELECT id, profileId, slotIndex, state, flowerType, rotation, createdAt FROM garden_flowers_old
      ''');
      await db.execute('DROP TABLE garden_flowers_old');
      await db.execute('CREATE INDEX idx_garden_slot ON garden_flowers (profileId, slotIndex)');
    }

    if (oldVersion < 20) {
      try { await db.execute('ALTER TABLE exercises ADD COLUMN exType TEXT'); } catch (_) {}
      try { await db.execute('ALTER TABLE exercises ADD COLUMN family TEXT'); } catch (_) {}
      try { await db.execute('ALTER TABLE exercises ADD COLUMN weightMode INTEGER'); } catch (_) {}
    }

    if (oldVersion < 21) {
      try {
        await db.execute('ALTER TABLE user_profiles ADD COLUMN homeEquipment TEXT');
        await db.execute(
            "UPDATE user_profiles SET equipment = 'home', homeEquipment = '' WHERE equipment = 'bodyweight'");
        await db.execute(
            "UPDATE user_profiles SET equipment = 'home', homeEquipment = 'dumbbells,resistance_band' WHERE equipment = 'dumbbells'");
        await db.execute(
            "UPDATE user_profiles SET equipment = 'gym' WHERE equipment = 'mixed'");
      } catch (_) {}
    }

    if (oldVersion < 22) {
      try {
        await db.execute('ALTER TABLE workout_days ADD COLUMN userMood TEXT');
      } catch (_) {}
    }

    if (oldVersion < 23) {
      try {
        // Вызываем обновленный метод (он теперь принимает DatabaseExecutor)
        await _syncExercisesInto(db);
      } catch (_) {}
    }

    // Разовая замена дня зала на домашнюю тренировку
    if (oldVersion < 24) {
      try {
        await db.execute('ALTER TABLE workout_days ADD COLUMN replacedWithHome INTEGER DEFAULT 0');
      } catch (_) {}
    }

    // Снимок исходного дня для отмены замены на домашнюю
    if (oldVersion < 25) {
      try {
        await db.execute(
            'ALTER TABLE workout_days ADD COLUMN originalSnapshot TEXT');
      } catch (_) {}
    }

    // Замеры тела по месяцам (0 = «До»), старый набор колонок
    if (oldVersion < 26) {
      try {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS body_measurements (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            profile_id INTEGER NOT NULL,
            month_number INTEGER NOT NULL DEFAULT 0,
            weight REAL, chest REAL, waist REAL, hips REAL,
            arm_left REAL, arm_right REAL, leg_left REAL, leg_right REAL,
            created_at TEXT NOT NULL,
            UNIQUE(profile_id, month_number)
          )
        ''');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_body_measurements_profile ON body_measurements (profile_id, month_number)');
      } catch (_) {}
    }

    // 👇 НОВОЕ: пересоздание таблицы замеров под новый набор полей
    // (шея, бедро и голень вместо «ноги»). Старые тестовые замеры удаляются.
    if (oldVersion < 27) {
      try {
        await db.execute('DROP TABLE IF EXISTS body_measurements');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS body_measurements (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            profile_id INTEGER NOT NULL,
            month_number INTEGER NOT NULL DEFAULT 0,
            weight REAL, neck REAL, chest REAL, waist REAL, hips REAL,
            arm_left REAL, arm_right REAL,
            thigh_left REAL, thigh_right REAL,
            calf_left REAL, calf_right REAL,
            created_at TEXT NOT NULL,
            UNIQUE(profile_id, month_number)
          )
        ''');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_body_measurements_profile ON body_measurements (profile_id, month_number)');
      } catch (_) {}
    }

    // 👇 НОВОЕ: досинк каталога (волна 2, дек 2025: +11 упражнений).
    // Синк и вставляет недостающих, и обновляет существующих — так
    // свежие значения family/weightMode/contraindications дотащатся
    // и в старые записи каталога.
    if (oldVersion < 28) {
      try {
        await _syncExercisesInto(db);
      } catch (_) {}
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  ПРОФИЛИ
  // ═══════════════════════════════════════════════════════════

  Future<int> addProfile(UserProfile profile) async {
    final db = await database;
    return await db.insert('user_profiles', profile.toMap());
  }

  Future<List<UserProfile>> getProfiles() async {
    final db = await database;
    final maps = await db.query('user_profiles', orderBy: 'createdAt ASC');
    return maps.map((m) => UserProfile.fromMap(m)).toList();
  }

  Future<UserProfile?> getProfileById(int id) async {
    final db = await database;
    final maps = await db.query('user_profiles', where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isEmpty) return null;
    return UserProfile.fromMap(maps.first);
  }

  Future<int> updateProfile(UserProfile profile) async {
    final db = await database;
    return await db.update('user_profiles', profile.toMap(), where: 'id = ?', whereArgs: [profile.id]);
  }

  Future<int> deleteProfile(int id) async {
    final db = await database;
    return await db.delete('user_profiles', where: 'id = ?', whereArgs: [id]);
  }

  // ═══════════════════════════════════════════════════════════
  //  УПРАЖНЕНИЯ
  // ═══════════════════════════════════════════════════════════

  Future<int> addExercise(Exercise exercise) async {
    final db = await database;
    return await db.insert('exercises', exercise.toMap());
  }

  Future<List<Exercise>> getExercises() async {
    final db = await database;
    final maps = await db.query('exercises', orderBy: 'name ASC');
    return maps.map((m) => Exercise.fromMap(m)).toList();
  }

  Future<Exercise?> getExerciseById(int id) async {
    final db = await database;
    final maps = await db.query('exercises', where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isEmpty) return null;
    return Exercise.fromMap(maps.first);
  }

  Future<int> countExercises() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM exercises');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ═══════════════════════════════════════════════════════════
  //  СИНХРОНИЗАЦИЯ КАТАЛОГА УПРАЖНЕНИЙ
  // ═══════════════════════════════════════════════════════════

  Future<void> syncExercises() async {
    final db = await database;
    // ОБОРАЧИВАЕМ В ТРАНЗАКЦИЮ: все вставки/обновления уйдут одним пакетом, это в 10-20 раз быстрее
    await db.transaction((txn) async {
      await _syncExercisesInto(txn);
    });
  }

  // Меняем тип с Database на DatabaseExecutor (работает и с БД, и с транзакцией)
  Future<void> _syncExercisesInto(DatabaseExecutor db) async {
    await _dedupeBuiltinExercises(db);
    final existing = await db.query('exercises', columns: ['id', 'name']);
    final byName = <String, int>{};
    for (final row in existing) {
      final key = (row['name'] as String)
          .toLowerCase()
          .replaceAll('ё', 'е')
          .replaceAll(RegExp(r'[^a-zа-я0-9]'), '');
      byName.putIfAbsent(key, () => row['id'] as int);
    }

    for (final ex in getExercisesData()) {
      final key = ex.name
          .toLowerCase()
          .replaceAll('ё', 'е')
          .replaceAll(RegExp(r'[^a-zа-я0-9]'), '');
      final id = byName[key];
      final data = ex.toMap()..remove('id');

      data['exType'] = isCardioExercise(ex)
          ? 'cardio'
          : (isBaseExercise(ex) ? 'base' : 'isolation');
      data['family'] = getExerciseFamily(ex.name);
      data['weightMode'] = weightModeFor(ex);
      data['contraindications'] = contraindicationsFor(ex.name).join(',');

      if (id == null) {
        await db.insert('exercises', data);
      } else {
        await db.update(
          'exercises',
          data,
          where: 'id = ? AND isCustom = 0',
          whereArgs: [id],
        );
      }
    }
  }

  // Меняем тип с Database на DatabaseExecutor
  Future<void> _dedupeBuiltinExercises(DatabaseExecutor db) async {
    final rows = await db.query('exercises',
        where: 'isCustom = 0', columns: ['id', 'name']);
    String norm(String name) => name
        .toLowerCase()
        .replaceAll('ё', 'е')
        .replaceAll(RegExp(r'[^a-zа-я0-9]'), '');

    final byKey = <String, int>{};
    final dups = <int, int>{};
    for (final row in rows) {
      final key = norm(row['name'] as String);
      final id = row['id'] as int;
      final kept = byKey[key];
      if (kept == null) {
        byKey[key] = id;
      } else if (id < kept) {
        byKey[key] = id;
        dups[kept] = id;
      } else {
        dups[id] = kept;
      }
    }
    if (dups.isEmpty) return;

    for (final entry in dups.entries) {
      final dup = entry.key;
      final kept = entry.value;
      await db.update('workout_exercises', {'itemId': kept},
          where: 'itemId = ?', whereArgs: [dup]);
      await db.update('workout_exercises', {'replacedByItemId': kept},
          where: 'replacedByItemId = ?', whereArgs: [dup]);
      await db.update('template_items', {'itemId': kept},
          where: 'itemId = ?', whereArgs: [dup]);
      await db.update('template_items', {'replacedByItemId': kept},
          where: 'replacedByItemId = ?', whereArgs: [dup]);
      await db.update('replacement_logs', {'originalItemId': kept},
          where: 'originalItemId = ?', whereArgs: [dup]);
      await db.update('replacement_logs', {'newItemId': kept},
          where: 'newItemId = ?', whereArgs: [dup]);
    }
    await db.delete('exercises',
        where: 'id IN (${List.filled(dups.length, '?').join(',')})',
        whereArgs: dups.keys.toList());
  }

  // ═══════════════════════════════════════════════════════════
  //  РАСТЯЖКИ
  // ═══════════════════════════════════════════════════════════

  Future<int> addStretch(Stretch stretch) async {
    final db = await database;
    return await db.insert('stretches', stretch.toMap());
  }

  Future<List<Stretch>> getStretches() async {
    final db = await database;
    final maps = await db.query('stretches', orderBy: 'name ASC');
    return maps.map((m) => Stretch.fromMap(m)).toList();
  }

  Future<Stretch?> getStretchById(int id) async {
    final db = await database;
    final maps = await db.query('stretches', where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isEmpty) return null;
    return Stretch.fromMap(maps.first);
  }

  Future<Stretch?> getStretchByName(String name) async {
    final db = await database;
    final maps = await db.query('stretches', where: 'name = ?', whereArgs: [name], limit: 1);
    if (maps.isEmpty) return null;
    return Stretch.fromMap(maps.first);
  }

  // ═══════════════════════════════════════════════════════════
  //  ЙОГА
  // ═══════════════════════════════════════════════════════════

  Future<int> addYogaSession(YogaSession session) async {
    final db = await database;
    return await db.insert('yoga_sessions', session.toMap());
  }

  Future<List<YogaSession>> getYogaSessions() async {
    final db = await database;
    final maps = await db.query('yoga_sessions', orderBy: 'name ASC');
    return maps.map((m) => YogaSession.fromMap(m)).toList();
  }

  Future<int> addYogaStep(YogaStep step) async {
    final db = await database;
    return await db.insert('yoga_steps', step.toMap());
  }

  Future<List<YogaStep>> getYogaSteps(int sessionId) async {
    final db = await database;
    final maps = await db.query('yoga_steps', where: 'sessionId = ?', whereArgs: [sessionId], orderBy: '"order" ASC');
    return maps.map((m) => YogaStep.fromMap(m)).toList();
  }

  // ═══════════════════════════════════════════════════════════
  //  ШАБЛОНЫ
  // ═══════════════════════════════════════════════════════════

  Future<int> saveTemplate(WorkoutTemplate template) async {
    final db = await database;
    if (template.id == null) {
      return await db.insert('workout_templates', template.toMap());
    } else {
      await db.update('workout_templates', template.toMap(), where: 'id = ?', whereArgs: [template.id]);
      return template.id!;
    }
  }

  Future<List<WorkoutTemplate>> getTemplates(int profileId) async {
    final db = await database;
    final maps = await db.query('workout_templates', where: 'profileId = ?', whereArgs: [profileId], orderBy: 'createdAt ASC');
    return maps.map((m) => WorkoutTemplate.fromMap(m)).toList();
  }

  Future<WorkoutTemplate?> getTemplateById(int id) async {
    final db = await database;
    final maps = await db.query('workout_templates', where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isEmpty) return null;
    return WorkoutTemplate.fromMap(maps.first);
  }

  Future<int> deleteTemplate(int id) async {
    final db = await database;
    return await db.delete('workout_templates', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> addTemplateItem(TemplateItem item) async {
    final db = await database;
    return await db.insert('template_items', item.toMap());
  }

  Future<List<TemplateItem>> getTemplateItems(int templateId) async {
    final db = await database;
    final maps = await db.query('template_items', where: 'templateId = ?', whereArgs: [templateId], orderBy: '"order" ASC');
    return maps.map((m) => TemplateItem.fromMap(m)).toList();
  }

  // ═══════════════════════════════════════════════════════════
  //  ДНИ ТРЕНИРОВОК
  // ═══════════════════════════════════════════════════════════

  Future<int> createWorkoutDay(WorkoutDay day) async {
    final db = await database;
    return await db.insert('workout_days', day.toMap());
  }

  Future<int> createWorkoutDayWithContent(
      WorkoutDay day,
      List<(WorkoutExercise, List<WorkoutSet>)> content,
      ) async {
    final db = await database;
    return db.transaction((txn) async {
      final dayId = await txn.insert('workout_days', day.toMap());

      final exBatch = txn.batch();
      for (final (we, _) in content) {
        exBatch.insert('workout_exercises', we.toMap()..['workoutDayId'] = dayId);
      }
      final exIds = (await exBatch.commit(noResult: false)).cast<int>();

      final setBatch = txn.batch();
      for (int i = 0; i < content.length; i++) {
        final (_, sets) = content[i];
        for (final s in sets) {
          setBatch.insert('workout_sets', s.toMap()..['workoutExerciseId'] = exIds[i]);
        }
      }
      await setBatch.commit(noResult: true);

      return dayId;
    });
  }

  Future<List<WorkoutDay>> getWorkoutDays({required int profileId, int limit = 100}) async {
    final db = await database;
    final maps = await db.query('workout_days', where: 'profileId = ?', whereArgs: [profileId], orderBy: 'date DESC', limit: limit);
    return maps.map((m) => WorkoutDay.fromMap(m)).toList();
  }

  Future<WorkoutDay?> getWorkoutDayById(int id) async {
    final db = await database;
    final maps = await db.query('workout_days', where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isEmpty) return null;
    return WorkoutDay.fromMap(maps.first);
  }

  Future<int> updateWorkoutDay(WorkoutDay day) async {
    final db = await database;
    return await db.update('workout_days', day.toMap(), where: 'id = ?', whereArgs: [day.id]);
  }

  Future<int> deleteWorkoutDay(int id) async {
    final db = await database;
    return await db.delete('workout_days', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<WorkoutDay>> getWorkoutDaysForMonth({required int profileId, required int year, required int month}) async {
    final db = await database;
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    final maps = await db.query(
      'workout_days',
      where: 'profileId = ? AND date >= ? AND date < ?',
      whereArgs: [profileId, start.toIso8601String(), end.toIso8601String()],
      orderBy: 'date ASC',
    );
    return maps.map((m) => WorkoutDay.fromMap(m)).toList();
  }

  Future<List<WorkoutDay>> getWorkoutDaysByWeek({required int profileId, required int weekNumber, int? cycleNumber}) async {
    final db = await database;
    String where = 'profileId = ? AND weekNumber = ?';
    List<dynamic> args = [profileId, weekNumber];

    if (cycleNumber != null) {
      where += ' AND cycleNumber = ?';
      args.add(cycleNumber);
    }

    final maps = await db.query('workout_days', where: where, whereArgs: args, orderBy: 'date ASC');
    return maps.map((m) => WorkoutDay.fromMap(m)).toList();
  }

  Future<int> getMaxCycleNumber(int profileId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT MAX(cycleNumber) as maxCycle FROM workout_days WHERE profileId = ? AND status != ?',
      [profileId, 'planned'],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> unlockNextWeek(int profileId, int nextWeekNumber) async {
    final db = await database;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final days = await db.query(
      'workout_days',
      columns: ['id', 'date', 'status'],
      where: 'profileId = ? AND weekNumber = ?',
      whereArgs: [profileId, nextWeekNumber],
      orderBy: 'id ASC',
    );

    if (days.isEmpty) return;

    DateTime parseDate(dynamic raw) {
      final d = DateTime.parse(raw as String);
      return DateTime(d.year, d.month, d.day);
    }

    bool isDone(String? status) => status == 'completed' || status == 'skipped';

    final fixedDates = <DateTime>{};
    for (final d in days) {
      if (isDone(d['status'] as String?)) {
        fixedDates.add(parseDate(d['date']));
      }
    }

    final planned = days.where((d) => !isDone(d['status'] as String?)).toList();

    final plannedDates = planned.map((d) => parseDate(d['date'])).toList();
    final uniqueOk = plannedDates.toSet().length == plannedDates.length;
    final futureOk = plannedDates.every((d) => !d.isBefore(today));
    if (uniqueOk && futureOk) return;

    final used = Set<DateTime>.from(fixedDates);
    var cursor = today;
    for (final d in planned) {
      while (used.contains(cursor)) {
        cursor = cursor.add(const Duration(days: 1));
      }
      await db.update(
        'workout_days',
        {'date': cursor.toIso8601String()},
        where: 'id = ?',
        whereArgs: [d['id']],
      );
      used.add(cursor);
      cursor = cursor.add(const Duration(days: 1));
    }
  }

  Future<int> deleteUnfinishedWorkoutDays(int profileId) async {
    final db = await database;
    return await db.delete(
      'workout_days',
      where: 'profileId = ? AND status != ?',
      whereArgs: [profileId, 'completed'],
    );
  }

  Future<int> deleteHistoryWorkoutDays(int profileId) async {
    final db = await database;
    return await db.delete(
      'workout_days',
      where: 'profileId = ? AND status IN (?, ?)',
      whereArgs: [profileId, 'completed', 'in_progress'],
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  УПРАЖНЕНИЯ В ТРЕНИРОВКЕ
  // ═══════════════════════════════════════════════════════════

  Future<int> addWorkoutExercise(WorkoutExercise exercise) async {
    final db = await database;
    return await db.insert('workout_exercises', exercise.toMap());
  }

  Future<List<WorkoutExercise>> getWorkoutExercises(int workoutDayId) async {
    final db = await database;
    final maps = await db.query('workout_exercises', where: 'workoutDayId = ?', whereArgs: [workoutDayId], orderBy: '"order" ASC');
    return maps.map((m) => WorkoutExercise.fromMap(m)).toList();
  }

  Future<int> updateWorkoutExercise(WorkoutExercise exercise) async {
    final db = await database;
    return await db.update('workout_exercises', exercise.toMap(), where: 'id = ?', whereArgs: [exercise.id]);
  }

  Future<int> deleteWorkoutExercise(int id) async {
    final db = await database;
    return await db.delete('workout_exercises', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> updateWorkoutExerciseBlock({required int id, int? blockNumber}) async {
    final db = await database;
    return await db.update('workout_exercises', {'blockNumber': blockNumber}, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> clearBlocksForWorkoutDay(int workoutDayId) async {
    final db = await database;
    return await db.update('workout_exercises', {'blockNumber': null}, where: 'workoutDayId = ?', whereArgs: [workoutDayId]);
  }

  Future<void> replaceExerciseInMonth({
    required int profileId,
    required int oldItemId,
    required int newItemId,
    required String reason,
    required bool permanent,
  }) async {
    final db = await database;

    final check = await db.rawQuery('''
      SELECT id FROM workout_exercises
      WHERE itemId = ? AND workoutDayId IN (
        SELECT id FROM workout_days WHERE profileId = ? AND weekNumber IS NOT NULL
      )
    ''', [newItemId, profileId]);

    if (check.isNotEmpty) {
      return;
    }

    await db.rawUpdate('''
      UPDATE workout_exercises
      SET itemId = ?, replacedByItemId = ?, replacementReason = ?, replacementPermanent = ?
      WHERE itemId = ? AND workoutDayId IN (
        SELECT id FROM workout_days WHERE profileId = ? AND weekNumber IS NOT NULL
      )
    ''', [newItemId, newItemId, reason, permanent ? 1 : 0, oldItemId, profileId]);
  }

  // ═══════════════════════════════════════════════════════════
  //  ПОДХОДЫ
  // ═══════════════════════════════════════════════════════════

  Future<int> addWorkoutSet(WorkoutSet set) async {
    final db = await database;
    return await db.insert('workout_sets', set.toMap());
  }

  Future<List<WorkoutSet>> getWorkoutSets(int workoutExerciseId) async {
    final db = await database;
    final maps = await db.query('workout_sets', where: 'workoutExerciseId = ?', whereArgs: [workoutExerciseId], orderBy: '"order" ASC');
    return maps.map((m) => WorkoutSet.fromMap(m)).toList();
  }

  Future<int> updateWorkoutSet(WorkoutSet set) async {
    final db = await database;
    return await db.update('workout_sets', set.toMap(), where: 'id = ?', whereArgs: [set.id]);
  }

  Future<int> deleteWorkoutSet(int id) async {
    final db = await database;
    return await db.delete('workout_sets', where: 'id = ?', whereArgs: [id]);
  }

  // ═══════════════════════════════════════════════════════════
  //  ЭНЕРГИЯ
  // ═══════════════════════════════════════════════════════════

  Future<int> getEnergyBalance(int profileId) async {
    final db = await database;
    final maps = await db.query('user_profiles', columns: ['life_energy'], where: 'id = ?', whereArgs: [profileId], limit: 1);
    if (maps.isEmpty) return 0;
    return (maps.first['life_energy'] as int?) ?? 0;
  }

  Future<bool> tryAddEnergy({
    required int profileId,
    required int delta,
    required String reason,
    int? refId,
  }) async {
    final db = await database;
    try {
      await db.transaction((txn) async {
        await txn.insert('energy_transactions', {
          'profileId': profileId,
          'delta': delta,
          'reason': reason,
          'refId': refId,
          'createdAt': DateTime.now().toIso8601String(),
        });
        await txn.rawUpdate(
          'UPDATE user_profiles SET life_energy = COALESCE(life_energy, 0) + ? WHERE id = ?',
          [delta, profileId],
        );
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getEnergyHistory(int profileId, {int limit = 50}) async {
    final db = await database;
    return await db.query(
      'energy_transactions',
      where: 'profileId = ?',
      whereArgs: [profileId],
      orderBy: 'createdAt DESC',
      limit: limit,
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  ЧЕЛЛЕНДЖИ
  // ═══════════════════════════════════════════════════════════

  Future<Map<String, dynamic>?> getChallengeByDate({required int profileId, required String date}) async {
    final db = await database;
    final maps = await db.query(
      'daily_challenges',
      where: 'profileId = ? AND date = ?',
      whereArgs: [profileId, date],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return maps.first;
  }

  Future<int> insertChallenge(Map<String, dynamic> challenge) async {
    final db = await database;
    return await db.insert('daily_challenges', challenge);
  }

  Future<int> updateChallengeProgress({required int challengeId, required int newProgress, required bool isCompleted}) async {
    final db = await database;
    return await db.update(
      'daily_challenges',
      {
        'currentProgress': newProgress,
        'isCompleted': isCompleted ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [challengeId],
    );
  }

  Future<int> updateChallengeTarget({required int challengeId, required int newTarget}) async {
    final db = await database;
    return await db.update(
      'daily_challenges',
      {'targetValue': newTarget, 'isCompleted': 0},
      where: 'id = ?',
      whereArgs: [challengeId],
    );
  }

  Future<int> markChallengeRewardGranted({required int challengeId}) async {
    final db = await database;
    return await db.update(
      'daily_challenges',
      {'rewardGranted': 1},
      where: 'id = ?',
      whereArgs: [challengeId],
    );
  }

  Future<List<Map<String, dynamic>>> getChallengeHistory(int profileId, {int limit = 30}) async {
    final db = await database;
    return await db.query(
      'daily_challenges',
      where: 'profileId = ?',
      whereArgs: [profileId],
      orderBy: 'date DESC',
      limit: limit,
    );
  }

  Future<int> countCompletedChallenges(int profileId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM daily_challenges WHERE profileId = ? AND isCompleted = 1',
      [profileId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ═══════════════════════════════════════════════════════════
  //  ПРОВЕРКА ПУСТОЙ БАЗЫ
  // ═══════════════════════════════════════════════════════════

  Future<bool> isDatabaseEmpty() async {
    final exercisesCount = await countExercises();
    return exercisesCount == 0;
  }

  // ═══════════════════════════════════════════════════════════
  //  ПРОГРЕСС ВЕСА
  // ═══════════════════════════════════════════════════════════

  Future<List<Map<String, dynamic>>> getWeightProgress({required int profileId, required int exerciseId, int limit = 30}) async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT
        wd.date AS date,
        MAX(ws.weight) AS maxWeight,
        SUM(ws.reps) AS totalReps
      FROM workout_sets ws
      JOIN workout_exercises we ON we.id = ws.workoutExerciseId
      JOIN workout_days wd ON wd.id = we.workoutDayId
      WHERE wd.profileId = ?
        AND (we.itemId = ? OR we.replacedByItemId = ?)
        AND ws.completed = 1
        AND we.isWarmup = 0
      GROUP BY wd.date
      ORDER BY wd.date DESC
      LIMIT ?
    ''', [profileId, exerciseId, exerciseId, limit]);

    return result;
  }

  // ═══════════════════════════════════════════════════════════
  //  АНАЛИЗ НЕДЕЛИ
  // ═══════════════════════════════════════════════════════════

  Future<List<WorkoutDay>> getWorkoutDaysBetween({required int profileId, required DateTime from, required DateTime to}) async {
    final db = await database;
    final maps = await db.query(
      'workout_days',
      where: 'profileId = ? AND date >= ? AND date < ?',
      whereArgs: [profileId, from.toIso8601String(), to.toIso8601String()],
      orderBy: 'date DESC',
    );
    return maps.map((m) => WorkoutDay.fromMap(m)).toList();
  }

  Future<Set<String>> getCompletedNamesInWindow({required int profileId, required DateTime from, required DateTime to}) async {
    final db = await database;
    final maps = await db.query(
      'workout_days',
      columns: ['name'],
      where: 'profileId = ? AND status = ? AND date >= ? AND date < ?',
      whereArgs: [profileId, 'completed', from.toIso8601String(), to.toIso8601String()],
    );
    return maps.map((m) => m['name'] as String).toSet();
  }

  // ═══════════════════════════════════════════════════════════
  //  ПОЛЬЗОВАТЕЛЬСКИЕ ШАБЛОНЫ
  // ═══════════════════════════════════════════════════════════

  Future<List<WorkoutTemplate>> getCustomTemplates(int profileId) async {
    final db = await database;
    final maps = await db.query('workout_templates', where: 'profileId = ? AND isCustom = 1', whereArgs: [profileId], orderBy: 'createdAt DESC');
    return maps.map((m) => WorkoutTemplate.fromMap(m)).toList();
  }

  Future<List<WorkoutTemplate>> getAutoTemplates(int profileId) async {
    final db = await database;
    final maps = await db.query('workout_templates', where: 'profileId = ? AND isCustom = 0', whereArgs: [profileId], orderBy: 'createdAt ASC');
    return maps.map((m) => WorkoutTemplate.fromMap(m)).toList();
  }

  // ═══════════════════════════════════════════════════════════
  //  СОЗДАНИЕ ШАБЛОНА ИЗ ЗАВЕРШЁННОЙ ТРЕНИРОВКИ
  // ═══════════════════════════════════════════════════════════

  Future<int> createTemplateFromWorkoutDay({
    required int profileId,
    required int workoutDayId,
    required String templateName,
    required String type,
    required int estimatedMinutes,
  }) async {
    final db = await database;

    final templateId = await db.insert('workout_templates', {
      'profileId': profileId,
      'name': templateName,
      'type': type,
      'estimatedMinutes': estimatedMinutes,
      'notes': null,
      'createdAt': DateTime.now().toIso8601String(),
      'isCustom': 1,
    });

    final workoutExs = await getWorkoutExercises(workoutDayId);

    for (final we in workoutExs) {
      if (we.isWarmup) continue;

      final sets = await getWorkoutSets(we.id!);
      String repsStr = we.reps;
      if (sets.isNotEmpty) {
        final r = sets.first.reps;
        if (r != null) repsStr = '$r';
      }
      await db.insert('template_items', {
        'templateId': templateId, 'itemType': we.itemType, 'itemId': we.itemId,
        'order': we.order, 'sets': we.sets, 'reps': repsStr, 'restSeconds': we.restSeconds,
        'durationSeconds': we.durationSeconds, 'isCoolDown': we.isCoolDown ? 1 : 0,
        'replacedByItemId': we.replacedByItemId, 'replacementReason': we.replacementReason,
        'replacementPermanent': we.replacementPermanent ? 1 : 0,
      });
    }
    return templateId;
  }

  Future<int> deletePlannedWorkoutDays(int profileId) async {
    final db = await database;
    return await db.delete('workout_days', where: 'profileId = ? AND status = ?', whereArgs: [profileId, 'planned']);
  }

  // ═══════════════════════════════════════════════════════════
  //  ИСТОРИЯ ПО УПРАЖНЕНИЮ
  // ═══════════════════════════════════════════════════════════

  Future<WorkoutSet?> getLastCompletedSetForExercise({required int profileId, required int exerciseId, int daysLimit = 60}) async {
    final db = await database;
    final from = DateTime.now().subtract(Duration(days: daysLimit)).toIso8601String();
    final result = await db.rawQuery('''
      SELECT ws.*
      FROM workout_sets ws
      JOIN workout_exercises we ON we.id = ws.workoutExerciseId
      JOIN workout_days wd ON wd.id = we.workoutDayId
      WHERE wd.profileId = ?
        AND wd.status = 'completed'
        AND wd.date >= ?
        AND (we.replacedByItemId = ? OR we.itemId = ?)
        AND we.itemType = 'exercise'
        AND we.isWarmup = 0
        AND we.isCoolDown = 0
        AND ws.completed = 1
        AND ws.weight IS NOT NULL
      ORDER BY wd.date DESC, ws."order" ASC
      LIMIT 1
    ''', [profileId, from, exerciseId, exerciseId]);

    if (result.isEmpty) return null;
    return WorkoutSet.fromMap(result.first);
  }

  Future<Set<int>> getRecentExerciseIds({required int profileId, int daysLimit = 14}) async {
    final db = await database;
    final from = DateTime.now().subtract(Duration(days: daysLimit)).toIso8601String();
    final maps = await db.rawQuery('''
      SELECT DISTINCT
        COALESCE(we.replacedByItemId, we.itemId) AS exId
      FROM workout_exercises we
      JOIN workout_days wd ON wd.id = we.workoutDayId
      WHERE wd.profileId = ?
        AND wd.date >= ?
        AND we.itemType = 'exercise'
        AND we.isWarmup = 0
        AND we.isCoolDown = 0
    ''', [profileId, from]);
    return maps.map((m) => m['exId'] as int?).whereType<int>().toSet();
  }

  Future<List<WorkoutSet>> getLastWorkoutExerciseSets({
    required int profileId,
    required int exerciseId,
    int daysLimit = 365,
    int? excludeWorkoutDayId,
  }) async {
    final db = await database;
    final from = DateTime.now().subtract(Duration(days: daysLimit)).toIso8601String();
    String excludeCondition = excludeWorkoutDayId != null ? "AND wd.id != $excludeWorkoutDayId" : "";

    final weResult = await db.rawQuery('''
      SELECT we.id
      FROM workout_exercises we
      JOIN workout_days wd ON wd.id = we.workoutDayId
      JOIN workout_sets ws ON ws.workoutExerciseId = we.id
      WHERE wd.profileId = ?
        AND wd.date >= ?
        $excludeCondition
        AND wd.status = 'completed'
        AND wd.type != 'challenge'
        AND COALESCE(wd.replacedWithHome, 0) = 0
        AND (we.replacedByItemId = ? OR we.itemId = ?)
        AND we.itemType = 'exercise'
        AND we.isWarmup = 0
        AND we.isCoolDown = 0
        AND (ws.completed = 1 OR ws.reps IS NOT NULL OR ws.weight IS NOT NULL)
      ORDER BY wd.date DESC, wd.id DESC, ws."order" ASC
      LIMIT 1
    ''', [profileId, from, exerciseId, exerciseId]);

    if (weResult.isEmpty) {
      final fallback = await db.rawQuery('''
        SELECT we.id
        FROM workout_exercises we
        JOIN workout_days wd ON wd.id = we.workoutDayId
        WHERE wd.profileId = ?
          AND wd.date >= ?
          $excludeCondition
          AND wd.status = 'completed'
          AND wd.type != 'challenge'
          AND COALESCE(wd.replacedWithHome, 0) = 0
          AND (we.replacedByItemId = ? OR we.itemId = ?)
          AND we.itemType = 'exercise'
          AND we.isWarmup = 0
          AND we.isCoolDown = 0
        ORDER BY wd.date DESC, wd.id DESC
        LIMIT 1
      ''', [profileId, from, exerciseId, exerciseId]);

      if (fallback.isEmpty) return [];
      final fallbackId = fallback.first['id'] as int?;
      if (fallbackId == null) return [];
      return getWorkoutSets(fallbackId);
    }

    final weId = weResult.first['id'] as int?;
    if (weId == null) return [];
    return getWorkoutSets(weId);
  }

  // ═══════════════════════════════════════════════════════════
  //  ОПТИМИЗАЦИЯ ДОСТИЖЕНИЙ
  // ═══════════════════════════════════════════════════════════

  Future<int> getTotalCompletedSets(int profileId) async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT COUNT(*) as count
      FROM workout_sets ws
      JOIN workout_exercises we ON we.id = ws.workoutExerciseId
      JOIN workout_days wd ON wd.id = we.workoutDayId
      WHERE wd.profileId = ? AND ws.completed = 1 AND we.isWarmup = 0
    ''', [profileId]);
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ═══════════════════════════════════════════════════════════
  //  ФОТО ТРАНСФОРМАЦИИ
  // ═══════════════════════════════════════════════════════════

  Future<int> addTransformationPhoto(TransformationPhoto photo) async {
    final db = await database;
    return await db.insert('transformations', photo.toMap());
  }

  Future<List<TransformationPhoto>> getTransformationPhotos(int profileId) async {
    final db = await database;
    final maps = await db.query('transformations', where: 'profileId = ?', whereArgs: [profileId], orderBy: 'monthNumber ASC');
    return maps.map((m) => TransformationPhoto.fromMap(m)).toList();
  }

  Future<int> deleteTransformationPhoto(int id) async {
    final db = await database;
    return await db.delete('transformations', where: 'id = ?', whereArgs: [id]);
  }

  // ═══════════════════════════════════════════════════════════
  //  ЗАМЕРЫ ТЕЛА ПО МЕСЯЦАМ
  // ═══════════════════════════════════════════════════════════

  Future<BodyMeasurement?> getMeasurement(int profileId, int monthNumber) async {
    final db = await database;
    final rows = await db.query(
      'body_measurements',
      where: 'profile_id = ? AND month_number = ?',
      whereArgs: [profileId, monthNumber],
      limit: 1,
    );
    return rows.isEmpty ? null : BodyMeasurement.fromMap(rows.first);
  }

  Future<Map<int, BodyMeasurement>> getAllMeasurements(int profileId) async {
    final db = await database;
    final rows = await db.query(
      'body_measurements',
      where: 'profile_id = ?',
      whereArgs: [profileId],
    );
    return {
      for (final r in rows)
        (r['month_number'] as int): BodyMeasurement.fromMap(r),
    };
  }

  Future<void> saveMeasurement(BodyMeasurement m) async {
    final db = await database;
    final existing = await getMeasurement(m.profileId, m.monthNumber);
    if (existing == null) {
      await db.insert('body_measurements', m.toMap());
    } else {
      await db.update(
        'body_measurements',
        m.toMap(),
        where: 'id = ?',
        whereArgs: [existing.id],
      );
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  УТИЛИТЫ
  // ═══════════════════════════════════════════════════════════

  Future<void> removeExerciseDuplicates() async {
    final db = await database;
    await _dedupeBuiltinExercises(db);
  }

  Future<void> close() async {
    final db = await instance.database;
    await db.close();
  }

  Future<void> resetForTest() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
// ═══ КОНЕЦ ФАЙЛА database_helper.dart ═══
