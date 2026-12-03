class WorkoutDay {
  int? id;
  int profileId;
  int? templateId;
  String name;
  String type;
  DateTime date;
  String status;
  int? durationMinutes;
  String? notes;
  DateTime? startedAt;
  DateTime? completedAt;
  int? weekNumber;
  int? cycleNumber;
  String? userMood; // 'ready' / 'tired' — самочувствие перед стартом
  int replacedWithHome; // 1 — день заменён на домашнюю тренировку
  String? originalSnapshot; // 👇 НОВОЕ: снимок исходного дня до замены на домашнюю

  WorkoutDay({
    this.id,
    required this.profileId,
    this.templateId,
    required this.name,
    this.type = 'strength',
    DateTime? date,
    this.status = 'planned',
    this.durationMinutes,
    this.notes,
    this.startedAt,
    this.completedAt,
    this.weekNumber,
    this.cycleNumber,
    this.userMood,
    this.replacedWithHome = 0,
    this.originalSnapshot, // 👇 НОВОЕ
  }) : date = date ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'profileId': profileId,
      'templateId': templateId,
      'name': name,
      'type': type,
      'date': date.toIso8601String(),
      'status': status,
      'durationMinutes': durationMinutes,
      'notes': notes,
      'startedAt': startedAt?.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
      'weekNumber': weekNumber,
      'cycleNumber': cycleNumber,
      'userMood': userMood,
      'replacedWithHome': replacedWithHome,
      'originalSnapshot': originalSnapshot, // 👇 НОВОЕ
    };
  }

  factory WorkoutDay.fromMap(Map<String, dynamic> map) {
    return WorkoutDay(
      id: map['id'],
      profileId: map['profileId'] ?? 0,
      templateId: map['templateId'],
      name: map['name'] ?? '',
      type: map['type'] ?? 'strength',
      date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
      status: map['status'] ?? 'planned',
      durationMinutes: map['durationMinutes'],
      notes: map['notes'],
      startedAt: DateTime.tryParse(map['startedAt']?.toString() ?? ''),
      completedAt: DateTime.tryParse(map['completedAt']?.toString() ?? ''),
      weekNumber: map['weekNumber'],
      cycleNumber: map['cycleNumber'],
      userMood: map['userMood'],
      // у старых записей колонки нет → null → 0 (не заменён)
      replacedWithHome: (map['replacedWithHome'] as int?) ?? 0,
      originalSnapshot: map['originalSnapshot'] as String?, // 👇 НОВОЕ
    );
  }

  WorkoutDay copyWith({
    int? id,
    int? profileId,
    int? templateId,
    String? name,
    String? type,
    DateTime? date,
    String? status,
    int? durationMinutes,
    String? notes,
    DateTime? startedAt,
    DateTime? completedAt,
    int? weekNumber,
    int? cycleNumber,
    String? userMood,
    int? replacedWithHome,
    String? originalSnapshot, // 👇 НОВОЕ
  }) {
    return WorkoutDay(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      templateId: templateId ?? this.templateId,
      name: name ?? this.name,
      type: type ?? this.type,
      date: date ?? this.date,
      status: status ?? this.status,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      notes: notes ?? this.notes,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      weekNumber: weekNumber ?? this.weekNumber,
      cycleNumber: cycleNumber ?? this.cycleNumber,
      userMood: userMood ?? this.userMood,
      replacedWithHome: replacedWithHome ?? this.replacedWithHome,
      // 👇 НОВОЕ: снимок чистится пустой строкой (''), а не null —
      // copyWith с null не перезаписывает значение
      originalSnapshot: originalSnapshot ?? this.originalSnapshot,
    );
  }

  // читаемая проверка для UI и фильтров прогрессии
  bool get isHomeReplacement => replacedWithHome == 1;

  String get statusLabel {
    switch (status) {
      case 'planned': return 'Запланирована';
      case 'in_progress': return 'В процессе';
      case 'completed': return 'Завершена';
      case 'skipped': return 'Пропущена';
      case 'missed': return 'Пропущена';
      default: return 'Запланирована';
    }
  }
}

class WorkoutExercise {
  int? id;
  int workoutDayId;
  String itemType;
  int itemId;
  int order;
  int? replacedByItemId;
  String? replacementReason;
  bool replacementPermanent;
  int sets;
  String reps;
  int restSeconds;
  int durationSeconds;
  bool isWarmup;
  bool isCoolDown;
  String? notes;
  int? blockNumber;

  WorkoutExercise({
    this.id,
    required this.workoutDayId,
    required this.itemType,
    required this.itemId,
    required this.order,
    this.replacedByItemId,
    this.replacementReason,
    this.replacementPermanent = false,
    this.sets = 3,
    this.reps = '10-12',
    this.restSeconds = 60,
    this.durationSeconds = 30,
    this.isWarmup = false,
    this.isCoolDown = false,
    this.notes,
    this.blockNumber,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workoutDayId': workoutDayId,
      'itemType': itemType,
      'itemId': itemId,
      'order': order,
      'replacedByItemId': replacedByItemId,
      'replacementReason': replacementReason,
      'replacementPermanent': replacementPermanent ? 1 : 0,
      'sets': sets,
      'reps': reps,
      'restSeconds': restSeconds,
      'durationSeconds': durationSeconds,
      'isWarmup': isWarmup ? 1 : 0,
      'isCoolDown': isCoolDown ? 1 : 0,
      'notes': notes,
      'blockNumber': blockNumber,
    };
  }

  factory WorkoutExercise.fromMap(Map<String, dynamic> map) {
    return WorkoutExercise(
      id: map['id'],
      workoutDayId: map['workoutDayId'] ?? 0,
      itemType: map['itemType'] ?? 'exercise',
      itemId: map['itemId'] ?? 0,
      order: map['order'] ?? 1,
      replacedByItemId: map['replacedByItemId'],
      replacementReason: map['replacementReason'],
      replacementPermanent: map['replacementPermanent'] == 1,
      sets: map['sets'] ?? 3,
      reps: map['reps'] ?? '10-12',
      restSeconds: map['restSeconds'] ?? 60,
      durationSeconds: map['durationSeconds'] ?? 30,
      isWarmup: map['isWarmup'] == 1,
      isCoolDown: map['isCoolDown'] == 1,
      notes: map['notes'],
      blockNumber: map['blockNumber'],
    );
  }

  WorkoutExercise copyWith({
    int? id,
    int? workoutDayId,
    String? itemType,
    int? itemId,
    int? order,
    int? replacedByItemId,
    String? replacementReason,
    bool? replacementPermanent,
    int? sets,
    String? reps,
    int? restSeconds,
    int? durationSeconds,
    bool? isWarmup,
    bool? isCoolDown,
    String? notes,
    int? blockNumber,
  }) {
    return WorkoutExercise(
      id: id ?? this.id,
      workoutDayId: workoutDayId ?? this.workoutDayId,
      itemType: itemType ?? this.itemType,
      itemId: itemId ?? this.itemId,
      order: order ?? this.order,
      replacedByItemId: replacedByItemId ?? this.replacedByItemId,
      replacementReason: replacementReason ?? this.replacementReason,
      replacementPermanent: replacementPermanent ?? this.replacementPermanent,
      sets: sets ?? this.sets,
      reps: reps ?? this.reps,
      restSeconds: restSeconds ?? this.restSeconds,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      isWarmup: isWarmup ?? this.isWarmup,
      isCoolDown: isCoolDown ?? this.isCoolDown,
      notes: notes ?? this.notes,
      blockNumber: blockNumber ?? this.blockNumber,
    );
  }

  int get effectiveItemId => replacedByItemId ?? itemId;
  bool get isReplaced => replacedByItemId != null;
}

class WorkoutSet {
  int? id;
  int workoutExerciseId;
  int order;
  double? weight;
  int? reps;
  bool completed;
  String? notes;

  WorkoutSet({
    this.id,
    required this.workoutExerciseId,
    required this.order,
    this.weight,
    this.reps,
    this.completed = false,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workoutExerciseId': workoutExerciseId,
      'order': order,
      'weight': weight,
      'reps': reps,
      'completed': completed ? 1 : 0,
      'notes': notes,
    };
  }

  factory WorkoutSet.fromMap(Map<String, dynamic> map) {
    return WorkoutSet(
      id: map['id'],
      workoutExerciseId: map['workoutExerciseId'] ?? 0,
      order: map['order'] ?? 1,
      weight: (map['weight'] as num?)?.toDouble(),
      reps: map['reps'],
      completed: map['completed'] == 1,
      notes: map['notes'],
    );
  }

  WorkoutSet copyWith({
    int? id,
    int? workoutExerciseId,
    int? order,
    double? weight,
    int? reps,
    bool? completed,
    String? notes,
  }) {
    return WorkoutSet(
      id: id ?? this.id,
      workoutExerciseId: workoutExerciseId ?? this.workoutExerciseId,
      order: order ?? this.order,
      weight: weight ?? this.weight,
      reps: reps ?? this.reps,
      completed: completed ?? this.completed,
      notes: notes ?? this.notes,
    );
  }
}
// ═══ ФАЙЛ workout_day.dart ЗАВЕРШЁН ═══
