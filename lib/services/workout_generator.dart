import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/exercise.dart';
import '../models/stretch.dart';
import '../models/user_profile.dart';
import '../models/workout_day.dart';
import '../models/workout_template.dart';
import '../data/base_exercises.dart';
import 'database_helper.dart';
import 'week_analyzer.dart';
import '../screens/workout/widgets/set_row.dart';

class WorkoutGenerator {
  static Random _random = Random();

  static void setSeed(int seed) {
    _random = Random(seed);
  }

  static const Map<String, List<String>> _zoneExpand = {
    'legs': ['quads', 'hamstrings', 'legs', 'calves', 'feet', 'adductors'],
    'glutes': ['glutes', 'hamstrings'],
    'abs': ['abs', 'obliques', 'core'],
    'chest': ['chest'],
    'back': ['back', 'lats', 'traps', 'lower_back'],
    'arms': ['arms', 'biceps', 'triceps', 'forearms'],
    'shoulders': ['shoulders', 'traps'],
  };

  static const Map<String, List<String>> _adjacentZones = {
    'glutes': ['legs', 'abs'],
    'legs': ['glutes', 'abs'],
    'abs': ['glutes', 'legs'],
    'chest': ['shoulders', 'arms'],
    'back': ['shoulders', 'arms'],
    'shoulders': ['chest', 'back'],
    'arms': ['chest', 'back'],
  };

  static String _norm(String s) => s;

  static Set<String> _buildBlockedZones(List<String> limitations) {
    final blocked = zonesBlockedByLimitations(limitations).toSet();
    for (final lim in limitations) {
      blocked.add(_norm(lim).toLowerCase());
    }
    return blocked;
  }

  static bool _isBlocked(Exercise e, Set<String> blockedZones) {
    if (blockedZones.isEmpty) return false;
    if (exerciseBlockedByLimitations(e, blockedZones.toList())) return true;
    for (final m in e.muscleGroups) {
      if (blockedZones.contains(m)) return true;
      for (final zone in blockedZones) {
        if ((_zoneExpand[zone] ?? const <String>[]).contains(m)) return true;
      }
    }
    return false;
  }

  static bool _isExcludedForGym(String exerciseName) {
    final lower = exerciseName.toLowerCase();
    const excludedWords = [
      'полотенц', 'мячик', 'пальц', 'внешней стороне стопы', 'вакуум',
      'танц', 'бой с тенью',
      'джеки', 'джампинг джек',
      'махи руками', 'ytw-разведения', 'наклоне с утяжел',
      'балансировк',
      'велосипед',
      'высоким подниманием колен',
    ];
    return excludedWords.any((w) => lower.contains(w));
  }

  static bool isJumpRopeName(String name) {
    final n = name.toLowerCase();
    return n.contains('скакалк') ||
        (n.contains('прыжк') &&
            !n.contains('тумбу') &&
            !n.contains('присед') &&
            !n.contains('джеки'));
  }

  static Future<List<WorkoutDay>> generateMonthPlan(
    UserProfile profile, {
    bool smart = true,
  }) async {
    if (profile.id == null) throw Exception('Profile ID обязателен');

    final db = await DatabaseHelper.instance.database;
    final profileRows = await db.query(
      'user_profiles',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [profile.id],
    );
    if (profileRows.isEmpty) {
      throw StateError('Профиль id=${profile.id} не найден в базе');
    }

    final maxCycle = await DatabaseHelper.instance.getMaxCycleNumber(profile.id!);
    final newCycle = maxCycle + 1;

    final rawExercises = await DatabaseHelper.instance.getExercises();
    final Map<int, Exercise> exerciseById = {
      for (final ex in rawExercises)
        if (ex.id != null) ex.id!: ex,
    };

    final prefs = await SharedPreferences.getInstance();
    final allowBaseChange =
        prefs.getBool('allow_base_change_${profile.id}_$maxCycle') ?? false;
    final bool shouldChangeBase = allowBaseChange;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final bool hasWorkoutToday = await _hasWorkoutToday(profile.id!);
    final weekdaySlots = await _resolveWeekdaySlots(
      profile,
      now.weekday,
      hasWorkoutToday: hasWorkoutToday,
    );

    final Map<int, List<Exercise>> baseToKeepByDay = {};
    final Set<int> oldBaseIds = {};

    int setsAdjustment = 0;
    if (smart) {
      try {
        final missed = await WeekAnalyzer.missedLastWeek(profile.id!);
        if (missed >= 2) setsAdjustment = -1;
      } catch (_) {}
    }

    final Map<int, double> lastWeightByExercise = {};
    final Map<int, int> lastRepsByExercise = {};
    if (smart) {
      try {
        final cycleFilter = maxCycle > 0 ? 'AND wd.cycleNumber = ?' : '';
        final args = <Object?>[
          profile.id,
          if (maxCycle > 0) maxCycle,
        ];
        final weightRows = await db.rawQuery('''
          SELECT COALESCE(we.replacedByItemId, we.itemId) AS exerciseId,
                 MAX(ws.weight) AS maxWeight,
                 MAX(ws.reps) AS maxReps
          FROM workout_sets ws
          JOIN workout_exercises we ON we.id = ws.workoutExerciseId
          JOIN workout_days wd ON wd.id = we.workoutDayId
          WHERE wd.profileId = ?
            $cycleFilter
            AND wd.type != 'challenge'
            AND COALESCE(wd.replacedWithHome, 0) = 0
            AND ws.completed = 1
            AND we.itemType = 'exercise'
            AND (ws.weight IS NULL OR ws.weight > 0)
          GROUP BY COALESCE(we.replacedByItemId, we.itemId)
        ''', args);

        for (final row in weightRows) {
          final exId = row['exerciseId'];
          if (exId is! int) continue;

          final ex = exerciseById[exId];
          if (ex != null && _isTimedExercise(ex.name)) continue;
          if (ex != null && isJumpRopeName(ex.name)) continue;

          // 🔧 ПАТЧ 1: читаем вес из БД
          final w = row['maxWeight'];
          if (w is num && w > 0) lastWeightByExercise[exId] = w.toDouble();

          final r = row['maxReps'];
          if (r is num) lastRepsByExercise[exId] = r.toInt();
        }

        for (final entry in lastWeightByExercise.entries) {
          final key = 'last_weight_${profile.id}_${entry.key}';
          final stored = prefs.getDouble(key) ?? 0.0;
          if (entry.value > stored) await prefs.setDouble(key, entry.value);
        }
        for (final entry in lastRepsByExercise.entries) {
          final key = 'last_reps_${profile.id}_${entry.key}';
          final stored = prefs.getInt(key) ?? 0;
          if (entry.value > stored) await prefs.setInt(key, entry.value);
        }
      } catch (_) {}
    }

    double? weightFor(int? exId) {
      if (exId == null) return null;
      final fromDb = lastWeightByExercise[exId];
      if (fromDb != null && fromDb > 0) return fromDb;
      final stored = prefs.getDouble('last_weight_${profile.id}_$exId');
      return (stored != null && stored > 0) ? stored : null;
    }

    if (maxCycle > 0) {
      final prevWeeks = await DatabaseHelper.instance.getWorkoutDaysByWeek(
        profileId: profile.id!, weekNumber: 4, cycleNumber: maxCycle,
      );

      if (prevWeeks.isNotEmpty) {
        prevWeeks.sort((a, b) => a.date.compareTo(b.date));
        for (int dayIdx = 0; dayIdx < prevWeeks.length; dayIdx++) {
          final pd = prevWeeks[dayIdx];
          final exs = await DatabaseHelper.instance.getWorkoutExercises(pd.id!);
          final dayBases = <Exercise>[];

          for (final we in exs) {
            if (we.itemType == 'exercise' && !we.isCoolDown && !we.isWarmup) {
              final ex = exerciseById[we.replacedByItemId ?? we.itemId];
              if (ex != null &&
                  isBaseExercise(ex) &&
                  !dayBases.any((e) => e.id == ex.id)) {
                dayBases.add(ex);
                if (ex.id != null) oldBaseIds.add(ex.id!);
              }
            }
          }

          if (!shouldChangeBase) {
            baseToKeepByDay[dayIdx] = dayBases;
          }
        }
      }
    }

    await DatabaseHelper.instance.deleteUnfinishedWorkoutDays(profile.id!);

    final focusGroups = _getFocusGroups(profile);
    final bool isHome = profile.equipment == 'home';

    final Map<int, int> advancedHomeTimedSeconds = {1: 120, 2: 140, 3: 160, 4: 180};
    final Map<int, int> homeTimedSeconds = {1: 60, 2: 80, 3: 100, 4: 120};
    final Map<int, int> homeTimedBeginnerSeconds = {1: 30, 2: 40, 3: 50, 4: 60};

    final Map<int, String> homeRepsBeginner = {
      1: '10-12',
      2: '12-15',
      3: '15',
      4: '15',
    };

    final cardioMode = _computeCardioMode(focusGroups, profile.goal);
    final dayPlans = _createDayTemplates(
      focusGroups,
      profile.daysPerWeek,
      profile.limitations,
      equipment: profile.equipment,
      bodyType: profile.bodyType,
    );

    final Map<String, Exercise> uniqueExercisesMap = {};
    for (final ex in rawExercises) {
      final cleanName = ex.name
          .toLowerCase()
          .replaceAll('ё', 'е')
          .replaceAll(RegExp(r'[^a-zа-я0-9]'), '');
      uniqueExercisesMap.putIfAbsent(cleanName, () => ex);
    }
    final allExercises = uniqueExercisesMap.values.toList();

    final allStretches = await DatabaseHelper.instance.getStretches();

    final monthBases = <List<Exercise>>[];
    final List<Set<String>> homePrevDayNames = [];
    final usedBaseIds = <int>{...oldBaseIds};
    final Set<String> usedFamiliesInMonth = {};

    final int targetStrength =
        _getExerciseCount(profile.sessionMinutes, profile.level);
    int maxBases = (targetStrength / 3).ceil();
    if (profile.level == 'beginner') {
      maxBases = 2;
    }

    for (int i = 0; i < dayPlans.length; i++) {
      if (isHome) {
        final patterns = dayPlans[i];
        if (patterns.length == 1 && patterns.first == 'cardio') {
          monthBases.add(<Exercise>[]);
          continue;
        }
        final dayIndexGlobal = (newCycle - 1) * profile.daysPerWeek + i;
        final prevNames = homePrevDayNames.isNotEmpty
            ? homePrevDayNames.last
            : const <String>{};
        final bases = _pickByPattern(
          allExercises: allExercises,
          patterns: patterns,
          equipment: profile.equipment,
          homeEquipment: profile.homeEquipment,
          level: profile.level,
          limitations: profile.limitations,
          usedIds: usedBaseIds,
          usedFamilies: usedFamiliesInMonth,
          focusZones: focusGroups,
          dayIndex: dayIndexGlobal,
          sessionMinutes: profile.sessionMinutes,
          daysPerWeek: profile.daysPerWeek,
          prevDayNames: prevNames,
        );
        if (bases.isNotEmpty) {
          homePrevDayNames.add({
            for (final ex in bases) _normalizeName(ex.name),
          });
          if (homePrevDayNames.length > 2) homePrevDayNames.removeAt(0);
        }
        for (final ex in bases) {
          if (ex.id != null) usedBaseIds.add(ex.id!);
          usedFamiliesInMonth.add(familyOf(ex));
        }
        monthBases.add(bases);
        continue;
      }

      final int dayMaxBases = min(maxBases, dayPlans[i].length);
      var bases = _pickBasesForDay(
        allExercises: allExercises,
        baseToKeep: baseToKeepByDay[i] ?? [],
        muscleGroups: dayPlans[i],
        equipment: profile.equipment,
        homeEquipment: profile.homeEquipment,
        level: profile.level,
        limitations: profile.limitations,
        usedBaseIds: usedBaseIds,
        oldBaseIds: oldBaseIds,
        usedFamiliesInMonth: usedFamiliesInMonth,
        maxBases: dayMaxBases,
      );

      if (bases.length < dayMaxBases && dayPlans[i].isNotEmpty) {
        final blocked = _buildBlockedZones(profile.limitations);
        final extraCandidates = allExercises.where((e) {
          if (!isBaseExercise(e)) return false;
          if (bases.any((b) => b.id == e.id)) return false;
          if (usedBaseIds.contains(e.id)) return false;
          if (_isBlocked(e, blocked)) return false;
          if (!matchesEquipment(e, profile.equipment,
              homeEquipment: profile.homeEquipment)) return false;
          if (!_isDifficultyAllowed(e, profile.level, profile.equipment)) {
            return false;
          }
          if ((profile.equipment == 'gym' || profile.equipment == 'mixed') &&
              _isExcludedForGym(e.name)) return false;
          if (!e.muscleGroups.any((m) => dayPlans[i].contains(m))) return false;
          return true;
        }).toList()
          ..shuffle(_random);

        for (final extra in extraCandidates) {
          if (bases.length >= dayMaxBases) break;
          bases.add(extra);
          if (extra.id != null) usedBaseIds.add(extra.id!);
        }
      }

      for (final ex in bases) {
        if (ex.id != null) usedBaseIds.add(ex.id!);
      }
      for (final ex in bases) {
        usedFamiliesInMonth.add(familyOf(ex));
      }

      monthBases.add(bases);
    } // ← закрывает for (int i = 0; i < dayPlans.length; i++)

    // ═══ КОНЕЦ ЧАСТИ 1 ═══
        final createdDays = <WorkoutDay>[];

        final List<Set<int>> recentIsolationIds = [];
        final List<Set<String>> recentIsolationFamilies = [];
        final Set<int> usedCardioThisWeek = {};
        Set<String> lastDayCardioNames = {};
        final Set<int> usedBonusIds = {};
        String? lastBonusZone;

        final int isolationWindowDays = profile.daysPerWeek * 2;

        for (int week = 1; week <= 4; week++) {
          usedCardioThisWeek.clear();

          for (int dayIndex = 0; dayIndex < dayPlans.length; dayIndex++) {
            final dayGroups = dayPlans[dayIndex];
            final baseExercises = monthBases[dayIndex];

            final bool hasCardioMachine = profile.equipment == 'gym' ||
                profile.equipment == 'mixed' ||
                profile.equipment == 'both' ||
                (profile.equipment == 'home' &&
                    profile.homeEquipment.any((eq) =>
                        ['treadmill', 'elliptical', 'bike', 'rower', 'stepper']
                            .contains(eq)));
            Exercise? warmupCardioEx;
            if (hasCardioMachine) {
              final warmupCardioList = allExercises
                  .where((e) =>
                      (e.name.contains('дорожк') ||
                          e.name.contains('велотренаж') ||
                          e.name.contains('эллипс')) &&
                      matchesEquipment(e, profile.equipment,
                          homeEquipment: profile.homeEquipment))
                  .toList()
                ..shuffle(_random);
              if (warmupCardioList.isNotEmpty) warmupCardioEx = warmupCardioList.first;
            }

            final isolationExercises = isHome
                ? <Exercise>[]
                : _pickIsolationForDay(
                    allExercises: allExercises,
                    muscleGroups: dayGroups,
                    bases: baseExercises,
                    equipment: profile.equipment,
                    homeEquipment: profile.homeEquipment,
                    level: profile.level,
                    limitations: profile.limitations,
                    maxCount: targetStrength + 4,
                    recentDayIds: recentIsolationIds,
                    repeatWindowSize: isolationWindowDays,
                    recentDayFamilies: recentIsolationFamilies,
                  );

            final dayExercises = [...baseExercises, ...isolationExercises];
            final blocked = _buildBlockedZones(profile.limitations);

            final dayCardios = <Exercise>[];
            if (cardioMode == 'every_day' && dayGroups.isNotEmpty) {
              final uniqueCardio = allExercises.where((e) {
                if (e.id == null || usedCardioThisWeek.contains(e.id)) return false;
                if (warmupCardioEx != null && e.id == warmupCardioEx.id) return false;
                if (lastDayCardioNames.contains(_normalizeName(e.name))) {
                  return false;
                }
                if (!_isCardio(e)) return false;
                if (!matchesEquipment(e, profile.equipment,
                    homeEquipment: profile.homeEquipment)) return false;
                if (!_isDifficultyAllowed(e, profile.level, profile.equipment)) {
                  return false;
                }
                if ((profile.equipment == 'gym' || profile.equipment == 'mixed') &&
                    _isExcludedForGym(e.name)) return false;
                if (_isBlocked(e, blocked)) return false;
                return true;
              }).toList()
                ..shuffle(_random);

              final fallbackCardio = allExercises.where((e) {
                if (e.id == null) return false;
                if (warmupCardioEx != null && e.id == warmupCardioEx.id) return false;
                if (lastDayCardioNames.contains(_normalizeName(e.name))) {
                  return false;
                }
                if (!_isCardio(e)) return false;
                if (!matchesEquipment(e, profile.equipment,
                    homeEquipment: profile.homeEquipment)) return false;
                if (!_isDifficultyAllowed(e, profile.level, profile.equipment)) {
                  return false;
                }
                if ((profile.equipment == 'gym' || profile.equipment == 'mixed') &&
                    _isExcludedForGym(e.name)) return false;
                if (_isBlocked(e, blocked)) return false;
                return true;
              }).toList()
                ..shuffle(_random);

              final cardioCandidates = [...uniqueCardio, ...fallbackCardio];
              final bool isCardioOnlyDay = dayGroups.isEmpty ||
                  (dayGroups.length == 1 && dayGroups.first == 'cardio');

              final bool isLoseWeight = profile.goal == 'lose_weight' ||
                  profile.goal.contains('weight') ||
                  profile.goal.contains('lose');
              final int baseCardioCount = isLoseWeight ? 3 : 1;

              final int cardioCount;
              if (isCardioOnlyDay) {
                cardioCount = (profile.sessionMinutes / 10).round().clamp(2, 6);
              } else if (isHome) {
                cardioCount = isLoseWeight ? 2 : 1;
              } else if (profile.level == 'beginner') {
                cardioCount = isLoseWeight ? 2 : 1;
              } else {
                cardioCount = baseCardioCount;
              }

              final Set<String> addedCardioNames = {};
              for (final ex in cardioCandidates) {
                if (dayCardios.length >= cardioCount) break;
                final normName = _normalizeName(ex.name);
                if (addedCardioNames.contains(normName)) continue;
                dayCardios.add(ex);
                addedCardioNames.add(normName);
                if (ex.id != null) usedCardioThisWeek.add(ex.id!);
              }
            }

            final List<Exercise> combinedList = [...dayExercises, ...dayCardios];
            final uniqueExercises = <Exercise>[];
            final Set<int> seenIds = {};
            final Set<String> seenNames = {};

            for (final ex in combinedList) {
              if (ex.id == null) continue;
              if (seenIds.contains(ex.id)) continue;
              final normName = _normalizeName(ex.name);
              if (seenNames.contains(normName)) continue;
              seenIds.add(ex.id!);
              seenNames.add(normName);
              uniqueExercises.add(ex);
            }

            final strengthList = uniqueExercises.where((e) => !_isCardio(e)).toList();
            final cardioList = uniqueExercises.where((e) => _isCardio(e)).toList();

            if (!isHome) {
              if (strengthList.length > targetStrength) {
                strengthList.removeRange(targetStrength, strengthList.length);
              }
              if (strengthList.length < targetStrength) {
                final remaining = targetStrength - strengthList.length;
                final Set<int> recentIds = {};
                for (int r = 0; r < recentIsolationIds.length && r < 2; r++) {
                  recentIds.addAll(recentIsolationIds[r]);
                }
                final dayFamilies = <String>{
                  for (final e in strengthList) familyOf(e),
                };
                final extras = allExercises.where((e) {
                  if (strengthList.any((u) => u.id == e.id)) return false;
                  if (recentIds.contains(e.id)) return false;
                  if (_isCardio(e)) return false;
                  if (isBaseExercise(e)) return false;
                  if (_isBlocked(e, blocked)) return false;
                  if (dayGroups.isNotEmpty &&
                      !e.muscleGroups.any((m) => dayGroups.contains(m))) return false;
                  if (dayFamilies.contains(familyOf(e))) return false;
                  if ((profile.equipment == 'gym' || profile.equipment == 'mixed') &&
                      _isExcludedForGym(e.name)) return false;
                  if (!matchesEquipment(e, profile.equipment,
                      homeEquipment: profile.homeEquipment)) return false;
                  if (!_isDifficultyAllowed(e, profile.level, profile.equipment)) {
                    return false;
                  }
                  return true;
                }).toList()
                  ..shuffle(_random);

                for (int i = 0; i < remaining && i < extras.length; i++) {
                  strengthList.add(extras[i]);
                  dayFamilies.add(familyOf(extras[i]));
                }
              }
            }

            final bool isCardioOnlyDay = dayGroups.isEmpty ||
                (dayGroups.length == 1 && dayGroups.first == 'cardio');
            final bool isLoseWeightTarget = profile.goal == 'lose_weight' ||
                profile.goal.contains('weight') ||
                profile.goal.contains('lose');

            int targetCardio;
            if (isCardioOnlyDay) {
              targetCardio = 5;
            } else if (cardioMode == 'off') {
              targetCardio = 0;
            } else if (isHome) {
              targetCardio = isLoseWeightTarget ? 2 : 1;
            } else if (profile.level == 'beginner') {
              targetCardio = isLoseWeightTarget ? 2 : 1;
            } else {
              targetCardio = isLoseWeightTarget ? 3 : 1;
            }

            if (cardioList.length > targetCardio) {
              cardioList.removeRange(targetCardio, cardioList.length);
            } else if (cardioList.length < targetCardio) {
              final extras = allExercises.where((e) {
                if (cardioList.any((u) => u.id == e.id)) return false;
                if (warmupCardioEx != null && e.id == warmupCardioEx.id) return false;
                if (!_isCardio(e)) return false;
                if (_isBlocked(e, blocked)) return false;
                if (!_isDifficultyAllowed(e, profile.level, profile.equipment)) {
                  return false;
                }
                if ((profile.equipment == 'gym' || profile.equipment == 'mixed') &&
                    _isExcludedForGym(e.name)) return false;
                if (!matchesEquipment(e, profile.equipment,
                    homeEquipment: profile.homeEquipment)) return false;
                return true;
              }).toList()
                ..shuffle(_random);
              for (int i = 0;
                  i < targetCardio - cardioList.length && i < extras.length;
                  i++) {
                cardioList.add(extras[i]);
              }
            }

            lastDayCardioNames = {
              for (final e in cardioList) _normalizeName(e.name),
            };

            strengthList.sort((a, b) =>
                _getExerciseWeight(a).compareTo(_getExerciseWeight(b)));
            cardioList.sort((a, b) =>
                _getExerciseWeight(a).compareTo(_getExerciseWeight(b)));

            final List<Exercise?> finalOrder = [];
            if (isLoseWeightTarget && strengthList.isNotEmpty) {
              final int numBlocks = (strengthList.length / 3).ceil();
              final Exercise? lastCardio =
                  cardioList.isNotEmpty ? cardioList.last : null;
              final List<Exercise> cardioBetween = cardioList.length > 1
                  ? cardioList.sublist(0, cardioList.length - 1)
                  : <Exercise>[];

              int sIdx = 0;
              int cIdx = 0;
              for (int b = 0; b < numBlocks; b++) {
                for (int i = 0; i < 3 && sIdx < strengthList.length; i++) {
                  finalOrder.add(strengthList[sIdx++]);
                }
                if (b < numBlocks - 1 && cIdx < cardioBetween.length) {
                  finalOrder.add(cardioBetween[cIdx++]);
                }
              }
              while (cIdx < cardioBetween.length) {
                finalOrder.add(cardioBetween[cIdx++]);
              }
              finalOrder.add(null);
              if (lastCardio != null) finalOrder.add(lastCardio);
            } else {
              finalOrder.addAll(strengthList);
              finalOrder.add(null);
              finalOrder.addAll(cardioList);
            }

            uniqueExercises.clear();
            for (final e in finalOrder) {
              if (e != null) uniqueExercises.add(e);
            }

            final dayDate = today.add(Duration(
                days: (week - 1) * 7 +
                    weekdaySlots[dayIndex % weekdaySlots.length]));
            bool isChallengeDay = (week == 3 && dayIndex == 1);
            final dayType = isChallengeDay ? 'challenge' : 'strength';

            String dayName;
            if (isChallengeDay) {
              dayName = 'Неделя $week: День Челленджа';
            } else if (isHome) {
              if (isCardioOnlyDay) {
                dayName = 'Неделя $week: Кардио-день';
              } else {
                final letter = ['A', 'B', 'C'][dayIndex % 3];
                dayName = 'Неделя $week: Всё тело $letter';
              }
            } else {
              dayName =
                  'Неделя $week: День ${dayIndex + 1}: ${dayGroups.where((g) => g != 'cardio').map(_groupLabel).join(' + ')}';
            }

            final day = WorkoutDay(
              profileId: profile.id!,
              name: dayName,
              type: dayType,
              weekNumber: week,
              cycleNumber: newCycle,
              status: 'planned',
              durationMinutes: isChallengeDay ? 45 : profile.sessionMinutes,
              date: dayDate,
            );

            final dayId = await DatabaseHelper.instance.createWorkoutDay(day);

            if (isChallengeDay && !isHome) {
              lastBonusZone = null;
              createdDays.add(day.copyWith(id: dayId));
              continue;
            }
            if (isChallengeDay) {
              lastBonusZone = null;
            }

            final baseSets = _getSets(profile.level);
            final finalSets = (baseSets + setsAdjustment).clamp(2, 5);
            final progression = _getProgressionParams(week, profile.goal,
                profile.level, finalSets, _getRest(profile.goal),
                _getReps(profile.goal));

            int setsCount = progression.sets;

            if (warmupCardioEx != null) {
              final warmupExId = await DatabaseHelper.instance.addWorkoutExercise(
                WorkoutExercise(
                  workoutDayId: dayId,
                  itemType: 'exercise',
                  itemId: warmupCardioEx.id!,
                  order: 0,
                  durationSeconds: 300,
                  isWarmup: true,
                  sets: 1,
                  reps: '5 мин',
                ),
              );
              await DatabaseHelper.instance.addWorkoutSet(
                WorkoutSet(
                    workoutExerciseId: warmupExId,
                    order: 1,
                    completed: false),
              );
            }

            int order = 1;
            final warmup = _pickWarmup(allStretches, dayGroups, 8,
                limitations: profile.limitations);
            for (final stretch in warmup) {
              final warmupExId = await DatabaseHelper.instance.addWorkoutExercise(
                WorkoutExercise(
                  workoutDayId: dayId,
                  itemType: 'stretch',
                  itemId: stretch.id!,
                  order: order++,
                  durationSeconds: stretch.durationSeconds,
                  isWarmup: true,
                ),
              );
              await DatabaseHelper.instance.addWorkoutSet(
                WorkoutSet(
                    workoutExerciseId: warmupExId,
                    order: 1,
                    completed: false),
              );
            }

            order = 100;
            for (final ex in finalOrder) {
              if (ex == null) {
                if (order < 151) order = 151;
                continue;
              }
              if (order == 150) order = 151;

              final lowerName = ex.name.toLowerCase();
              final isJumpRope = isJumpRopeName(ex.name);
              final isHighIntensityCardio = _isHighIntensityCardio(lowerName);
              final isShadowBoxing = lowerName.contains('бой с тенью');
              final isBoxJump = lowerName.contains('тумбу');
              final isCardio = isCardioOf(ex);

              int localSetsCount;
              String repsStr;
              if (isJumpRope) {
                localSetsCount = 3;
                if (profile.level == 'advanced') {
                  repsStr = '100 повт';
                } else if (profile.level == 'intermediate') {
                  repsStr = '50 повт';
                } else {
                  repsStr = '30 повт';
                }
              } else if (isShadowBoxing) {
                localSetsCount = 3;
                repsStr = profile.level == 'beginner' ? '1 мин' : '3 мин';
              } else if (isBoxJump) {
                localSetsCount = 3;
                repsStr = '12 повт';
              } else if (isHighIntensityCardio) {
                localSetsCount = 3;
                repsStr = profile.level == 'beginner' ? '20 сек' : '30 сек';
              } else if (isCardio) {
                localSetsCount = 1;
                int minutes = 10;
                if (isCardioOnlyDay) {
                  minutes = profile.level == 'beginner' ? 10 : 15;
                } else {
                  if (profile.goal == 'lose_weight') {
                    minutes = 5;
                  } else if (profile.goal == 'tone') {
                    minutes = 10;
                  } else {
                    minutes = 10;
                  }
                }
                if (profile.level == 'beginner' && minutes > 10) {
                  minutes = 10;
                }
                repsStr = '$minutes мин';
              } else if (_isTimedExercise(ex.name)) {
                localSetsCount = setsCount;
                int secs;
                if (isHome && profile.level == 'advanced') {
                  secs = advancedHomeTimedSeconds[week] ?? 120;
                } else if (isHome) {
                  secs = (profile.level == 'beginner'
                      ? (homeTimedBeginnerSeconds[week] ?? 30)
                      : (homeTimedSeconds[week] ?? 60));
                } else {
                  secs = progression.timedSeconds;
                }
                if (lowerName.contains('боковая планка')) {
                  secs = (secs * 0.7).round();
                }
                repsStr = '$secs сек';
              } else {
                localSetsCount = setsCount;

                if (isHome) {
                  if (profile.level == 'beginner') {
                    repsStr = homeRepsBeginner[week] ?? '15';
                  } else {
                    final int lastForThisEx = lastRepsByExercise[ex.id] ?? 0;
                    int baseForEx;
                    int step;

                    if (profile.level == 'advanced') {
                      baseForEx = lastForThisEx > 0 ? max(18, min(lastForThisEx - 2, 30)) : 18;
                      step = (week == 2) ? 2 : (week == 3) ? 4 : (week == 4) ? 6 : 0;
                    } else {
                      baseForEx = lastForThisEx > 0 ? max(15, min(lastForThisEx - 2, 30)) : 15;
                      step = (week == 2) ? 3 : (week == 3) ? 5 : (week == 4) ? 7 : 0;
                    }
                    repsStr = '${baseForEx + step}';
                  }
                } else if (isBaseExercise(ex)) {
                  repsStr = progression.reps;
                } else {
                  if (profile.goal == 'strength' || profile.goal == 'gain_mass') {
                    repsStr = '10';
                  } else if (profile.level == 'beginner') {
                    repsStr = progression.reps;
                  } else {
                    repsStr = '15';
                  }
                }
              }

              final workoutExId = await DatabaseHelper.instance.addWorkoutExercise(
                WorkoutExercise(
                  workoutDayId: dayId,
                  itemType: 'exercise',
                  itemId: ex.id!,
                  order: order++,
                  sets: localSetsCount,
                  reps: repsStr,
                  restSeconds: progression.rest,
                  blockNumber: null,
                ),
              );

              if (!isCardio && !isJumpRope) {
                final int wMode = weightModeOf(ex);
                final bool timed = _isTimedExercise(ex.name);
                // 🔧 ПАТЧ 3: инкремент веса по неделе для основного упражнения
                final double? baseWeightRaw =
                    (!timed && wMode >= 1) ? weightFor(ex.id) : null;
                final double weightInc = _weightIncrementForWeek(profile.goal, week);
                final double? baseWeight = baseWeightRaw != null
                    ? _roundTo2_5(baseWeightRaw + weightInc)
                    : null;
                int? plannedReps;
                if (!timed) {
                  plannedReps = _parseReps(repsStr);
                  final int? lastReps = lastRepsByExercise[ex.id];

                  if (isHome &&
                      plannedReps != null &&
                      lastReps != null &&
                      lastReps > plannedReps) {
                    plannedReps = (lastReps > plannedReps + 2)
                        ? plannedReps + 2
                        : lastReps;
                  }
                }

                for (int s = 1; s <= localSetsCount; s++) {
                  await DatabaseHelper.instance.addWorkoutSet(
                    WorkoutSet(
                      workoutExerciseId: workoutExId,
                      order: s,
                      weight: baseWeight,
                      reps: plannedReps,
                      completed: false,
                    ),
                  );
                }
              } else if (isJumpRope) {
                final int plannedJumpReps = profile.level == 'advanced'
                    ? 100
                    : (profile.level == 'intermediate' ? 50 : 30);
                for (int s = 1; s <= localSetsCount; s++) {
                  await DatabaseHelper.instance.addWorkoutSet(
                    WorkoutSet(
                      workoutExerciseId: workoutExId,
                      order: s,
                      weight: null,
                      reps: plannedJumpReps,
                      completed: false,
                    ),
                  );
                }
              } else if (isHighIntensityCardio || isShadowBoxing || isBoxJump) {
                for (int s = 1; s <= localSetsCount; s++) {
                  await DatabaseHelper.instance.addWorkoutSet(
                    WorkoutSet(
                      workoutExerciseId: workoutExId,
                      order: s,
                      weight: null,
                      reps: null,
                      completed: false,
                    ),
                  );
                }
              }
            }

            // ═══ КОНЕЦ ЧАСТИ 2 ═══
                    if (!isHome) {
                      final allZones = [
                        'chest', 'back', 'arms', 'shoulders', 'glutes', 'legs', 'abs'
                      ];
                      final blockedZones = zonesBlockedByLimitations(profile.limitations);

                      final forgottenZones = allZones
                          .where((z) =>
                              !dayGroups.contains(z) && !blockedZones.contains(z))
                          .toList();

                      if (forgottenZones.isNotEmpty) {
                        var availableZones =
                            forgottenZones.where((z) => z != lastBonusZone).toList();
                        if (availableZones.isEmpty) availableZones = forgottenZones;

                        final zonesToTry = List.from(availableZones)..shuffle(_random);

                        final dayFamiliesForBonus = <String>{
                          for (final e in combinedList) familyOf(e),
                        };

                        for (final randomZone in zonesToTry) {
                          var bonusCandidates = allExercises.where((e) {
                            if (e.id == null || isBaseExercise(e) || _isCardio(e)) {
                              return false;
                            }
                            if (!matchesEquipment(e, profile.equipment,
                                homeEquipment: profile.homeEquipment)) return false;
                            if (!_isDifficultyAllowed(
                                e, profile.level, profile.equipment)) {
                              return false;
                            }
                            if (usedBonusIds.contains(e.id)) return false;
                            if ((profile.equipment == 'gym' ||
                                    profile.equipment == 'mixed') &&
                                _isExcludedForGym(e.name)) return false;
                            if (dayFamiliesForBonus.contains(familyOf(e))) return false;
                            if (_isBlocked(e, blocked)) return false;
                            return e.muscleGroups.contains(randomZone);
                          }).toList();

                          if (bonusCandidates.isEmpty) {
                            usedBonusIds.clear();
                            bonusCandidates = allExercises.where((e) {
                              if (e.id == null || isBaseExercise(e) || _isCardio(e)) {
                                return false;
                              }
                              if (!matchesEquipment(e, profile.equipment,
                                  homeEquipment: profile.homeEquipment)) return false;
                              if (!_isDifficultyAllowed(
                                  e, profile.level, profile.equipment)) {
                                return false;
                              }
                              if ((profile.equipment == 'gym' ||
                                      profile.equipment == 'mixed') &&
                                  _isExcludedForGym(e.name)) return false;
                              if (dayFamiliesForBonus.contains(familyOf(e))) return false;
                              if (_isBlocked(e, blocked)) return false;
                              return e.muscleGroups.contains(randomZone);
                            }).toList();
                          }

                          if (bonusCandidates.isNotEmpty) {
                            final bonusEx = (bonusCandidates..shuffle(_random)).first;
                            usedBonusIds.add(bonusEx.id!);
                            lastBonusZone = randomZone;

                            String bonusReps;
                            if (_isTimedExercise(bonusEx.name)) {
                              int secs = progression.timedSeconds;
                              if (bonusEx.name.toLowerCase().contains('боковая планка')) {
                                secs = (secs * 0.7).round();
                              }
                              bonusReps = '$secs сек';
                            } else if (profile.goal == 'strength' ||
                                profile.goal == 'gain_mass') {
                              bonusReps = '10';
                            } else if (profile.level == 'beginner') {
                              bonusReps = progression.reps;
                            } else {
                              bonusReps = '15';
                            }

                            final bonusWorkoutExId =
                                await DatabaseHelper.instance.addWorkoutExercise(
                              WorkoutExercise(
                                workoutDayId: dayId,
                                itemType: 'exercise',
                                itemId: bonusEx.id!,
                                order: 150,
                                sets: setsCount,
                                reps: bonusReps,
                                restSeconds: progression.rest,
                                blockNumber: null,
                              ),
                            );

                            final int bonusMode = weightModeOf(bonusEx);
                            final bool bonusTimed = _isTimedExercise(bonusEx.name);
                            // 🔧 ПАТЧ 4: инкремент веса по неделе для бонусного упражнения
                            final double? bonusBaseWeightRaw =
                                (!bonusTimed && bonusMode >= 1)
                                    ? weightFor(bonusEx.id)
                                    : null;
                            final double? bonusBaseWeight = bonusBaseWeightRaw != null
                                ? _roundTo2_5(bonusBaseWeightRaw +
                                    _weightIncrementForWeek(profile.goal, week))
                                : null;
                            int? bonusPlannedReps;
                            if (!bonusTimed) {
                              bonusPlannedReps = _parseReps(bonusReps);
                              final int? bonusLastReps = lastRepsByExercise[bonusEx.id];

                              if (isHome &&
                                  bonusPlannedReps != null &&
                                  bonusLastReps != null &&
                                  bonusLastReps > bonusPlannedReps) {
                                bonusPlannedReps =
                                    (bonusLastReps > bonusPlannedReps + 2)
                                        ? bonusPlannedReps + 2
                                        : bonusLastReps;
                              }
                            }

                            for (int s = 1; s <= setsCount; s++) {
                              await DatabaseHelper.instance.addWorkoutSet(
                                WorkoutSet(
                                  workoutExerciseId: bonusWorkoutExId,
                                  order: s,
                                  weight: bonusBaseWeight,
                                  reps: bonusPlannedReps,
                                  completed: false,
                                ),
                              );
                            }
                            break;
                          }
                        }
                      }
                    }

                    final coolDown = _pickCoolDown(allStretches, dayGroups, 5,
                        limitations: profile.limitations);
                    for (final stretch in coolDown) {
                      final stretchExId =
                          await DatabaseHelper.instance.addWorkoutExercise(
                        WorkoutExercise(
                          workoutDayId: dayId,
                          itemType: 'stretch',
                          itemId: stretch.id!,
                          order: 1000 + order++,
                          durationSeconds: stretch.durationSeconds,
                          isCoolDown: true,
                        ),
                      );
                      await DatabaseHelper.instance.addWorkoutSet(
                        WorkoutSet(
                            workoutExerciseId: stretchExId,
                            order: 1,
                            completed: false),
                      );
                    }
                    createdDays.add(day.copyWith(id: dayId));

                    final dayIsolationIds =
                        isolationExercises.map((e) => e.id).whereType<int>().toSet();
                    recentIsolationIds.insert(0, dayIsolationIds);
                    final dayIsolationFamilies =
                        isolationExercises.map((e) => familyOf(e)).toSet();
                    recentIsolationFamilies.insert(0, dayIsolationFamilies);

                    final memoryLimit = isolationWindowDays;
                    if (recentIsolationIds.length > memoryLimit) {
                      recentIsolationIds
                          .removeRange(memoryLimit, recentIsolationIds.length);
                    }
                    if (recentIsolationFamilies.length > memoryLimit) {
                      recentIsolationFamilies.removeRange(
                          memoryLimit, recentIsolationFamilies.length);
                    }
                  } // ← закрывает for (int dayIndex = 0; ...)
                }   // ← закрывает for (int week = 1; week <= 4; week++)
                return createdDays;
              }     // ← закрывает generateMonthPlan

              // ═══ РАСКЛАДКА ПО ВЫБРАННЫМ ДНЯМ НЕДЕЛИ ═══

              static Future<bool> _hasWorkoutToday(int profileId) async {
                try {
                  final now = DateTime.now();
                  final start = DateTime(now.year, now.month, now.day);
                  final end = start.add(const Duration(days: 1));
                  final days = await DatabaseHelper.instance.getWorkoutDaysBetween(
                    profileId: profileId,
                    from: start,
                    to: end,
                  );
                  return days.any((d) =>
                      d.status == 'completed' || d.status == 'in_progress');
                } catch (_) {
                  return false;
                }
              }

              static Future<List<int>> _resolveWeekdaySlots(
                UserProfile profile,
                int todayWeekday, {
                bool hasWorkoutToday = false,
              }) async {
                final selected = profile.trainingWeekdays.toSet().toList()..sort();

                if (selected.isEmpty) {
                  return _weekdayOffsets(profile.daysPerWeek, todayWeekday,
                      hasWorkoutToday: hasWorkoutToday);
                }

                final offsets = <int>{};
                for (final w in selected) {
                  final off = (w - todayWeekday) % 7;
                  if (off == 0 && hasWorkoutToday) continue;
                  offsets.add(off);
                }
                for (int off = 1; off < 7 && offsets.length < profile.daysPerWeek; off++) {
                  offsets.add(off);
                }
                if (offsets.isEmpty) offsets.add(1);

                final sorted = offsets.toList()..sort();
                return sorted.take(profile.daysPerWeek).toList();
              }

              static List<int> _weekdayOffsets(int daysPerWeek, int todayWeekday,
                  {bool hasWorkoutToday = false}) {
                const patterns = {
                  1: [1],
                  2: [1, 4],
                  3: [1, 3, 5],
                  4: [1, 2, 4, 6],
                  5: [1, 2, 3, 5, 6],
                  6: [1, 2, 3, 4, 5, 6],
                  7: [1, 2, 3, 4, 5, 6, 7],
                };
                final pattern = patterns[daysPerWeek.clamp(1, 7)]!;

                final offsets = pattern
                    .map((w) => (w - todayWeekday) % 7)
                    .toSet()
                    .toList()
                  ..sort();

                if (hasWorkoutToday && offsets.contains(0)) {
                  offsets.remove(0);
                  offsets.add(7);
                }

                if (offsets.contains(0)) {
                  return offsets;
                }
                return [0, ...offsets.take(daysPerWeek - 1)];
              }

              // ═══ ПАТТЕРНЫ ДЛЯ ДОМА ═══

              static String _patternOf(Exercise e) {
                if (isCardioOf(e)) return 'cardio';
                final n = e.name.toLowerCase();

                if (n.contains('румынск') ||
                    n.contains('становая') ||
                    n.contains('мостик') ||
                    n.contains('хип траст') ||
                    n.contains('hip thrust') ||
                    n.contains('подъем таза') ||
                    n.contains('подъём таза') ||
                    n.contains('махи гирей') ||
                    n.contains('махи гирями')) {
                  return 'hinge';
                }

                if (n.contains('тяга') ||
                    n.contains('подтягивани') ||
                    n.contains('шраги')) {
                  return 'pull';
                }

                if (n.contains('отжимани') ||
                    n.contains('жим') ||
                    n.contains('разводк') ||
                    n.contains('брусь') ||
                    n.contains('французский') ||
                    n.contains('пуловер')) {
                  return 'push';
                }

                if (n.contains('выпад') || n.contains('болгарск')) return 'lunge';
                if (n.contains('присед') || n.contains('сед')) return 'squat';

                if (n.contains('планк') ||
                    n.contains('скручиван') ||
                    n.contains('лодочк') ||
                    n.contains('уголок') ||
                    n.contains('стульчик') ||
                    n.contains('велосипед') ||
                    n.contains('подъем ног') ||
                    n.contains('подъём ног')) {
                  return 'core';
                }

                if (e.muscleGroups.any(
                    (m) => ['chest', 'shoulders', 'triceps'].contains(m))) {
                  return 'push';
                }
                if (e.muscleGroups.any(
                    (m) => ['back', 'lats', 'biceps', 'traps'].contains(m))) {
                  return 'pull';
                }
                if (e.muscleGroups.any((m) => ['quads'].contains(m))) return 'squat';
                if (e.muscleGroups.any((m) => ['hamstrings', 'glutes'].contains(m))) {
                  return 'hinge';
                }
                if (e.muscleGroups.any(
                    (m) => ['abs', 'obliques', 'core'].contains(m))) {
                  return 'core';
                }

                return 'core';
              }

              static String patternOf(Exercise e) => _patternOf(e);

              // ═══ РАЗОВАЯ ЗАМЕНА ДНЯ ЗАЛА НА ДОМАШНЮЮ ТРЕНИРОВКУ ═══
              static Future<bool> replaceDayWithHome({
                required WorkoutDay day,
                required UserProfile profile,
                required List<String> homeEquipment,
              }) async {
                if (day.id == null || profile.id == null) return false;
                if (day.status != 'planned') return false;

                final equipment = homeEquipment.toList();
                final int week = day.weekNumber ?? 1;
                final int dayId = day.id!;

                final rawExercises = await DatabaseHelper.instance.getExercises();
                final Map<int, Exercise> exerciseById = {
                  for (final ex in rawExercises)
                    if (ex.id != null) ex.id!: ex,
                };
                final Map<String, Exercise> uniqueExercisesMap = {};
                for (final ex in rawExercises) {
                  final cleanName = ex.name
                      .toLowerCase()
                      .replaceAll('ё', 'е')
                      .replaceAll(RegExp(r'[^a-zа-я0-9]'), '');
                  uniqueExercisesMap.putIfAbsent(cleanName, () => ex);
                }
                final allExercises = uniqueExercisesMap.values.toList();
                final allStretches = await DatabaseHelper.instance.getStretches();

                final Map<int, int> lastRepsByExercise = {};
                try {
                  final db = await DatabaseHelper.instance.database;
                  final cycle = day.cycleNumber;
                  final cycleFilter = cycle != null ? 'AND wd.cycleNumber = ?' : '';
                  final args = <Object?>[
                    profile.id,
                    if (cycle != null) cycle,
                  ];
                  final weightRows = await db.rawQuery('''
                    SELECT COALESCE(we.replacedByItemId, we.itemId) AS exerciseId,
                           MAX(ws.reps) AS maxReps
                    FROM workout_sets ws
                    JOIN workout_exercises we ON we.id = ws.workoutExerciseId
                    JOIN workout_days wd ON wd.id = we.workoutDayId
                    WHERE wd.profileId = ?
                      $cycleFilter
                      AND wd.replacedWithHome = 0
                      AND wd.type != 'challenge'
                      AND ws.completed = 1
                      AND we.itemType = 'exercise'
                      AND (ws.weight IS NULL OR ws.weight > 0)
                    GROUP BY COALESCE(we.replacedByItemId, we.itemId)
                  ''', args);
                  for (final row in weightRows) {
                    final exId = row['exerciseId'];
                    if (exId is! int) continue;

                    final ex = exerciseById[exId];
                    if (ex != null && _isTimedExercise(ex.name)) continue;
                    if (ex != null && isJumpRopeName(ex.name)) continue;

                    final r = row['maxReps'];
                    if (r is num) lastRepsByExercise[exId] = r.toInt();
                  }
                } catch (_) {}

                final Map<int, int> advancedHomeTimedSeconds = {1: 120, 2: 140, 3: 160, 4: 180};
                final Map<int, int> homeTimedSeconds = {1: 60, 2: 80, 3: 100, 4: 120};
                final Map<int, int> homeTimedBeginnerSeconds = {1: 30, 2: 40, 3: 50, 4: 60};
                final Map<int, String> homeRepsBeginner = {
                  1: '10-12', 2: '12-15', 3: '15', 4: '15',
                };

                int setsAdjustment = 0;
                try {
                  final missed = await WeekAnalyzer.missedLastWeek(profile.id!);
                  if (missed >= 2) setsAdjustment = -1;
                } catch (_) {}

                final focusGroups = _getFocusGroups(profile);
                final patternPlans = _createHomePatternTemplates(
                    focusGroups, profile.daysPerWeek, profile.limitations,
                    bodyType: profile.bodyType);
                final strengthVariants = patternPlans
                    .where((p) => !(p.length == 1 && p.first == 'cardio'))
                    .toList();

                int positionInWeek = 0;
                if (day.weekNumber != null) {
                  final weekDays = await DatabaseHelper.instance.getWorkoutDaysByWeek(
                      profileId: profile.id!, weekNumber: week, cycleNumber: day.cycleNumber);
                  weekDays.sort((a, b) => a.date.compareTo(b.date));
                  final idx = weekDays.indexWhere((d) => d.id == day.id);
                  if (idx >= 0) positionInWeek = idx;
                }
                final int dayIndexGlobal = (week - 1) * profile.daysPerWeek + positionInWeek;
                final patterns = strengthVariants.isNotEmpty
                    ? strengthVariants[dayIndexGlobal % strengthVariants.length]
                    : const ['push', 'pull', 'squat', 'hinge', 'core'];

                final Set<int> usedIds = {};
                final Set<String> usedFamilies = {};
                try {
                  final cycleDays = await DatabaseHelper.instance.getWorkoutDays(
                      profileId: profile.id!, limit: 200);
                  for (final d in cycleDays) {
                    if (d.id == day.id) continue;
                    if (d.cycleNumber != day.cycleNumber) continue;
                    final exs = await DatabaseHelper.instance.getWorkoutExercises(d.id!);
                    for (final we in exs) {
                      if (we.itemType != 'exercise') continue;
                      final id = we.replacedByItemId ?? we.itemId;
                      if (id <= 0) continue;
                      usedIds.add(id);
                      final ex = exerciseById[id];
                      if (ex != null) usedFamilies.add(familyOf(ex));
                    }
                  }
                } catch (_) {}

                final blocked = _buildBlockedZones(profile.limitations);
                final bases = _pickByPattern(
                  allExercises: allExercises,
                  patterns: patterns,
                  equipment: 'home',
                  homeEquipment: equipment,
                  level: profile.level,
                  limitations: profile.limitations,
                  usedIds: usedIds,
                  usedFamilies: usedFamilies,
                  focusZones: focusGroups,
                  dayIndex: dayIndexGlobal,
                  sessionMinutes: profile.sessionMinutes,
                  daysPerWeek: profile.daysPerWeek,
                );

                final bool hasCardioMachine = equipment.any((eq) =>
                    ['treadmill', 'elliptical', 'bike', 'rower', 'stepper'].contains(eq));
                final Exercise? warmEx;
                if (hasCardioMachine) {
                  final warmupCardioList = allExercises
                      .where((e) =>
                          (e.name.contains('дорожк') ||
                              e.name.contains('велотренаж') ||
                              e.name.contains('эллипс')) &&
                          matchesEquipment(e, 'home', homeEquipment: equipment))
                      .toList()
                    ..shuffle(_random);
                  warmEx = warmupCardioList.isNotEmpty ? warmupCardioList.first : null;
                } else {
                  warmEx = null;
                }

                final cardioMode = _computeCardioMode(focusGroups, profile.goal);
                final dayCardios = <Exercise>[];
                final bool isLoseWeight = profile.goal == 'lose_weight' ||
                    profile.goal.contains('weight') || profile.goal.contains('lose');
                if (cardioMode == 'every_day') {
                  final int cardioCount = isLoseWeight ? 2 : 1;
                  final Set<String> addedNames = {};
                  final cardioCandidates = allExercises
                      .where((e) {
                        if (e.id == null) return false;
                        if (warmEx != null && e.id == warmEx.id) return false;
                        if (!_isCardio(e)) return false;
                        if (!matchesEquipment(e, 'home', homeEquipment: equipment)) return false;
                        if (!_isDifficultyAllowed(e, profile.level, 'home')) return false;
                        if (_isBlocked(e, blocked)) return false;
                        return true;
                      })
                      .toList()
                    ..shuffle(_random);
                  for (final ex in cardioCandidates) {
                    if (dayCardios.length >= cardioCount) break;
                    final normName = _normalizeName(ex.name);
                    if (addedNames.contains(normName)) continue;
                    dayCardios.add(ex);
                    addedNames.add(normName);
                  }
                }

                final combinedList = [...bases, ...dayCardios];
                final unique = <Exercise>[];
                final Set<int> seenIds = {};
                final Set<String> seenNames = {};
                for (final ex in combinedList) {
                  if (ex.id == null) continue;
                  if (seenIds.contains(ex.id)) continue;
                  final normName = _normalizeName(ex.name);
                  if (seenNames.contains(normName)) continue;
                  seenIds.add(ex.id!);
                  seenNames.add(normName);
                  unique.add(ex);
                }
                final strengthList = unique.where((e) => !_isCardio(e)).toList();
                final cardioList = unique.where((e) => _isCardio(e)).toList();

                final int targetCardio = isLoseWeight ? 2 : 1;
                if (cardioList.length > targetCardio) {
                  cardioList.removeRange(targetCardio, cardioList.length);
                }

                if (strengthList.isEmpty && cardioList.isEmpty) return false;

                final List<Exercise?> finalOrder = [];
                finalOrder.addAll(strengthList);
                finalOrder.add(null);
                finalOrder.addAll(cardioList);

                final existing = await DatabaseHelper.instance.getWorkoutExercises(dayId);

                final bool alreadyHome = (day.replacedWithHome ?? 0) == 1;
                String? snapshotJson;
                if (!alreadyHome) {
                  final snapshot = <String, dynamic>{'exercises': []};
                  for (final e in existing) {
                    final sets = await DatabaseHelper.instance.getWorkoutSets(e.id!);
                    (snapshot['exercises'] as List).add({
                      'itemType': e.itemType,
                      'itemId': e.itemId,
                      'replacedByItemId': e.replacedByItemId,
                      'order': e.order,
                      'sets': e.sets,
                      'reps': e.reps,
                      'restSeconds': e.restSeconds,
                      'blockNumber': e.blockNumber,
                      'durationSeconds': e.durationSeconds,
                      'isWarmup': e.isWarmup == true,
                      'isCoolDown': e.isCoolDown == true,
                      'setsList': [
                        for (final s in sets)
                          {
                            'order': s.order,
                            'weight': s.weight,
                            'reps': s.reps,
                            'completed': s.completed,
                          },
                      ],
                    });
                  }
                  snapshotJson = jsonEncode(snapshot);
                }

                for (final e in existing) {
                  if (e.id != null) await DatabaseHelper.instance.deleteWorkoutExercise(e.id!);
                }

                final baseSets = _getSets(profile.level);
                final finalSets = (baseSets + setsAdjustment).clamp(2, 5);
                final progression = _getProgressionParams(week, profile.goal,
                    profile.level, finalSets, _getRest(profile.goal), _getReps(profile.goal));
                int setsCount = progression.sets;

                if (warmEx != null) {
                  final warmupExId = await DatabaseHelper.instance.addWorkoutExercise(
                    WorkoutExercise(
                      workoutDayId: dayId,
                      itemType: 'exercise',
                      itemId: warmEx.id!,
                      order: 0,
                      durationSeconds: 300,
                      isWarmup: true,
                      sets: 1,
                      reps: '5 мин',
                    ),
                  );
                  await DatabaseHelper.instance.addWorkoutSet(
                      WorkoutSet(workoutExerciseId: warmupExId, order: 1, completed: false));
                }

                int order = 1;
                final warmup = _pickWarmup(allStretches, patterns, 8,
                    limitations: profile.limitations);
                for (final stretch in warmup) {
                  final warmupExId = await DatabaseHelper.instance.addWorkoutExercise(
                    WorkoutExercise(
                      workoutDayId: dayId,
                      itemType: 'stretch',
                      itemId: stretch.id!,
                      order: order++,
                      durationSeconds: stretch.durationSeconds,
                      isWarmup: true,
                    ),
                  );
                  await DatabaseHelper.instance.addWorkoutSet(
                      WorkoutSet(workoutExerciseId: warmupExId, order: 1, completed: false));
                }

                order = 100;
                for (final ex in finalOrder) {
                  if (ex == null) {
                    if (order < 151) order = 151;
                    continue;
                  }
                  if (order == 150) order = 151;

                  final lowerName = ex.name.toLowerCase();
                  final isJumpRope = isJumpRopeName(ex.name);
                  final isHighIntensityCardio = _isHighIntensityCardio(lowerName);
                  final isShadowBoxing = lowerName.contains('бой с тенью');
                  final isBoxJump = lowerName.contains('тумбу');
                  final isCardio = isCardioOf(ex);

                  int localSetsCount;
                  String repsStr;
                  if (isJumpRope) {
                    localSetsCount = 3;
                    if (profile.level == 'advanced') {
                      repsStr = '100 повт';
                    } else if (profile.level == 'intermediate') {
                      repsStr = '50 повт';
                    } else {
                      repsStr = '30 повт';
                    }
                  } else if (isShadowBoxing) {
                    localSetsCount = 3;
                    repsStr = profile.level == 'beginner' ? '1 мин' : '3 мин';
                  } else if (isBoxJump) {
                    localSetsCount = 3;
                    repsStr = '12 повт';
                  } else if (isHighIntensityCardio) {
                    localSetsCount = 3;
                    repsStr = profile.level == 'beginner' ? '20 сек' : '30 сек';
                  } else if (isCardio) {
                    localSetsCount = 1;
                    int minutes = 10;
                    if (profile.goal == 'lose_weight') {
                      minutes = 5;
                    } else if (profile.goal == 'tone') {
                      minutes = 10;
                    }
                    if (profile.level == 'beginner' && minutes > 10) minutes = 10;
                    repsStr = '$minutes мин';
                  } else if (_isTimedExercise(ex.name)) {
                    localSetsCount = setsCount;
                    int secs;
                    if (profile.level == 'advanced') {
                      secs = advancedHomeTimedSeconds[week] ?? 120;
                    } else if (profile.level == 'beginner') {
                      secs = homeTimedBeginnerSeconds[week] ?? 30;
                    } else {
                      secs = homeTimedSeconds[week] ?? 60;
                    }
                    if (lowerName.contains('боковая планка')) {
                      secs = (secs * 0.7).round();
                    }
                    repsStr = '$secs сек';
                  } else {
                    localSetsCount = setsCount;

                    if (profile.level == 'beginner') {
                      repsStr = homeRepsBeginner[week] ?? '15';
                    } else {
                      final int lastForThisEx = lastRepsByExercise[ex.id] ?? 0;
                      int baseForEx;
                      int step;

                      if (profile.level == 'advanced') {
                        baseForEx = lastForThisEx > 0 ? max(18, min(lastForThisEx - 2, 30)) : 18;
                        step = (week == 2) ? 2 : (week == 3) ? 4 : (week == 4) ? 6 : 0;
                      } else {
                        baseForEx = lastForThisEx > 0 ? max(15, min(lastForThisEx - 2, 30)) : 15;
                        step = (week == 2) ? 3 : (week == 3) ? 5 : (week == 4) ? 7 : 0;
                      }
                      repsStr = '${baseForEx + step}';
                    }
                  }

                  final workoutExId = await DatabaseHelper.instance.addWorkoutExercise(
                    WorkoutExercise(
                      workoutDayId: dayId,
                      itemType: 'exercise',
                      itemId: ex.id!,
                      order: order++,
                      sets: localSetsCount,
                      reps: repsStr,
                      restSeconds: progression.rest,
                      blockNumber: null,
                    ),
                  );

                  if (!isCardio && !isJumpRope) {
                    final bool timed = _isTimedExercise(ex.name);
                    int? plannedReps;
                    if (!timed) {
                      plannedReps = _parseReps(repsStr);
                      final int? lastReps = lastRepsByExercise[ex.id];
                      if (plannedReps != null && lastReps != null && lastReps > plannedReps) {
                        plannedReps = (lastReps > plannedReps + 2) ? plannedReps + 2 : lastReps;
                      }
                    }
                    for (int s = 1; s <= localSetsCount; s++) {
                      await DatabaseHelper.instance.addWorkoutSet(WorkoutSet(
                        workoutExerciseId: workoutExId,
                        order: s,
                        weight: null,
                        reps: plannedReps,
                        completed: false,
                      ));
                    }
                  } else if (isJumpRope) {
                    final int plannedJumpReps = profile.level == 'advanced'
                        ? 100
                        : (profile.level == 'intermediate' ? 50 : 30);
                    for (int s = 1; s <= localSetsCount; s++) {
                      await DatabaseHelper.instance.addWorkoutSet(WorkoutSet(
                        workoutExerciseId: workoutExId,
                        order: s,
                        weight: null,
                        reps: plannedJumpReps,
                        completed: false,
                      ));
                    }
                  } else if (isHighIntensityCardio || isShadowBoxing || isBoxJump) {
                    for (int s = 1; s <= localSetsCount; s++) {
                      await DatabaseHelper.instance.addWorkoutSet(WorkoutSet(
                        workoutExerciseId: workoutExId,
                        order: s,
                        weight: null,
                        reps: null,
                        completed: false,
                      ));
                    }
                  }
                }

                final coolDown = _pickCoolDown(allStretches, patterns, 5,
                    limitations: profile.limitations);
                for (final stretch in coolDown) {
                  final stretchExId = await DatabaseHelper.instance.addWorkoutExercise(
                    WorkoutExercise(
                      workoutDayId: dayId,
                      itemType: 'stretch',
                      itemId: stretch.id!,
                      order: 1000 + order++,
                      durationSeconds: stretch.durationSeconds,
                      isCoolDown: true,
                    ),
                  );
                  await DatabaseHelper.instance.addWorkoutSet(
                      WorkoutSet(workoutExerciseId: stretchExId, order: 1, completed: false));
                }

                final String newName =
                    day.name.contains('· 🏠') ? day.name : '${day.name} · 🏠';
                await DatabaseHelper.instance.updateWorkoutDay(day.copyWith(
                  name: newName,
                  replacedWithHome: 1,
                  originalSnapshot: snapshotJson,
                ));

                return true;
              }

              // ═══ ОТМЕНА ЗАМЕНЫ: возврат дня к исходному заловому ═══
              static Future<bool> restoreDayFromHome({required WorkoutDay day}) async {
                if (day.id == null) return false;
                if ((day.replacedWithHome ?? 0) != 1) return false;
                final raw = day.originalSnapshot;
                if (raw == null || raw.isEmpty) return false;

                final Map<String, dynamic> snapshot;
                try {
                  snapshot = jsonDecode(raw) as Map<String, dynamic>;
                } catch (_) {
                  return false;
                }
                final int dayId = day.id!;

                final existing = await DatabaseHelper.instance.getWorkoutExercises(dayId);
                for (final e in existing) {
                  if (e.id != null) await DatabaseHelper.instance.deleteWorkoutExercise(e.id!);
                }

                for (final rawEx in (snapshot['exercises'] as List?) ?? const []) {
                  final ex = rawEx as Map<String, dynamic>;
                  final weId = await DatabaseHelper.instance.addWorkoutExercise(
                    WorkoutExercise(
                      workoutDayId: dayId,
                      itemType: ex['itemType'] as String? ?? 'exercise',
                      itemId: ex['itemId'] as int? ?? 0,
                      replacedByItemId: ex['replacedByItemId'] as int?,
                      order: ex['order'] as int? ?? 0,
                      sets: ex['sets'] as int? ?? 1,
                      reps: ex['reps'] as String? ?? '15',
                      restSeconds: ex['restSeconds'] as int? ?? 60,
                      durationSeconds: ex['durationSeconds'] as int? ?? 0,
                      isWarmup: ex['isWarmup'] as bool? ?? false,
                      isCoolDown: ex['isCoolDown'] as bool? ?? false,
                    ),
                  );
                  for (final rawSet in (ex['setsList'] as List?) ?? const []) {
                    final s = rawSet as Map<String, dynamic>;
                    await DatabaseHelper.instance.addWorkoutSet(WorkoutSet(
                      workoutExerciseId: weId,
                      order: s['order'] as int? ?? 1,
                      weight: (s['weight'] as num?)?.toDouble(),
                      reps: s['reps'] as int?,
                      completed: s['completed'] as bool? ?? false,
                    ));
                  }
                }

                await DatabaseHelper.instance.updateWorkoutDay(day.copyWith(
                  name: day.name.replaceAll(' · 🏠', ''),
                  replacedWithHome: 0,
                  originalSnapshot: null,
                ));
                return true;
              }

              // ═══ КОНЕЦ ЧАСТИ 3 ═══
            // ═══ ГЕНЕРАЦИЯ ВНЕПЛАНОВОГО ДНЯ ═══
            static Future<WorkoutDay?> generateExtraDay(UserProfile profile) async {
              if (profile.id == null) return null;

              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);

              final existingToday = await DatabaseHelper.instance.getWorkoutDaysBetween(
                profileId: profile.id!,
                from: today,
                to: today.add(const Duration(days: 1)),
              );
              if (existingToday.any((d) => d.type == 'extra')) {
                return null;
              }

              final maxCycle = await DatabaseHelper.instance.getMaxCycleNumber(profile.id!);

              final rawExercises = await DatabaseHelper.instance.getExercises();
              final allStretches = await DatabaseHelper.instance.getStretches();
              final focusGroups = _getFocusGroups(profile);
              final isHome = profile.equipment == 'home';
              final blocked = _buildBlockedZones(profile.limitations);

              final day = WorkoutDay(
                profileId: profile.id!,
                name: 'Внеплановая тренировка',
                type: 'extra',
                weekNumber: 1,
                cycleNumber: maxCycle > 0 ? maxCycle : 1,
                status: 'planned',
                durationMinutes: profile.sessionMinutes,
                date: today,
              );
              final dayId = await DatabaseHelper.instance.createWorkoutDay(day);

              List<Exercise> selectedExercises = [];

              if (isHome) {
                final patterns = _createHomePatternTemplates(
                    focusGroups, 1, profile.limitations, bodyType: profile.bodyType).first;

                selectedExercises = _pickByPattern(
                  allExercises: rawExercises,
                  patterns: patterns,
                  equipment: profile.equipment,
                  homeEquipment: profile.homeEquipment,
                  level: profile.level,
                  limitations: profile.limitations,
                  usedIds: {},
                  usedFamilies: {},
                  focusZones: focusGroups,
                  dayIndex: 0,
                  sessionMinutes: profile.sessionMinutes,
                  daysPerWeek: 1,
                );
              } else {
                final List<Exercise> bases = [];
                for (final zone in focusGroups) {
                  if (zone == 'cardio') continue;
                  final zoneBases = _pickBasesForDay(
                    allExercises: rawExercises,
                    baseToKeep: [],
                    muscleGroups: [zone],
                    equipment: profile.equipment,
                    homeEquipment: profile.homeEquipment,
                    level: profile.level,
                    limitations: profile.limitations,
                    usedBaseIds: {},
                    oldBaseIds: {},
                    usedFamiliesInMonth: {},
                    maxBases: 1,
                  );
                  bases.addAll(zoneBases);
                }
                selectedExercises.addAll(bases);

                final int targetStrength = _getExerciseCount(profile.sessionMinutes, profile.level);
                final int isoNeeded = targetStrength - bases.length;

                if (isoNeeded > 0) {
                  final isolations = _pickIsolationForDay(
                    allExercises: rawExercises,
                    muscleGroups: focusGroups,
                    bases: bases,
                    equipment: profile.equipment,
                    homeEquipment: profile.homeEquipment,
                    level: profile.level,
                    limitations: profile.limitations,
                    maxCount: isoNeeded + 2,
                    recentDayIds: [],
                    repeatWindowSize: 0,
                    recentDayFamilies: [],
                  );
                  selectedExercises.addAll(isolations.take(isoNeeded));
                }
              }

              final cardioMode = _computeCardioMode(focusGroups, profile.goal);
              if (cardioMode == 'every_day') {
                final isLoseWeight = profile.goal == 'lose_weight' || profile.goal.contains('weight') || profile.goal.contains('lose');
                final int cardioCount = isLoseWeight ? 2 : 1;
                final Set<String> addedNames = {};

                final cardioCandidates = rawExercises
                    .where((e) {
                      if (e.id == null) return false;
                      if (!_isCardio(e)) return false;
                      if (!matchesEquipment(e, profile.equipment, homeEquipment: profile.homeEquipment)) return false;
                      if (!_isDifficultyAllowed(e, profile.level, profile.equipment)) return false;
                      if (_isBlocked(e, blocked)) return false;
                      return true;
                    })
                    .toList()
                  ..shuffle(_random);

                for (final ex in cardioCandidates) {
                  if (selectedExercises.where((e) => _isCardio(e)).length >= cardioCount) break;
                  final normName = _normalizeName(ex.name);
                  if (addedNames.contains(normName)) continue;
                  selectedExercises.add(ex);
                  addedNames.add(normName);
                }
              }

              if (selectedExercises.isEmpty) {
                try {
                  final db = await DatabaseHelper.instance.database;
                  await db.delete('workout_days', where: 'id = ?', whereArgs: [dayId]);
                } catch (_) {}
                return null;
              }

              int order = 100;
              for (final ex in selectedExercises) {
                final sets = _getSets(profile.level);

                String repsStr;
                final lowerName = ex.name.toLowerCase();
                final isJump = isJumpRopeName(ex.name);
                final isCardio = isCardioOf(ex);

                if (isJump) {
                  repsStr = profile.level == 'advanced' ? '100 повт' : (profile.level == 'intermediate' ? '50 повт' : '30 повт');
                } else if (isCardio) {
                  repsStr = '10 мин';
                } else {
                  repsStr = _getReps(profile.goal);
                }

                final weId = await DatabaseHelper.instance.addWorkoutExercise(
                  WorkoutExercise(
                    workoutDayId: dayId,
                    itemType: 'exercise',
                    itemId: ex.id!,
                    order: order++,
                    sets: isCardio && !isJump ? 1 : sets,
                    reps: repsStr,
                    restSeconds: _getRest(profile.goal),
                  ),
                );

                final int setsToAdd = isCardio && !isJump ? 1 : sets;
                for (int s = 1; s <= setsToAdd; s++) {
                  await DatabaseHelper.instance.addWorkoutSet(WorkoutSet(
                    workoutExerciseId: weId,
                    order: s,
                    completed: false,
                  ));
                }
              }

              final warmup = _pickWarmup(allStretches, focusGroups, 5, limitations: profile.limitations);
              int warmupOrder = 1;
              for (final stretch in warmup) {
                await DatabaseHelper.instance.addWorkoutExercise(
                  WorkoutExercise(workoutDayId: dayId, itemType: 'stretch', itemId: stretch.id!, order: warmupOrder++, isWarmup: true, durationSeconds: stretch.durationSeconds),
                );
              }

              return day.copyWith(id: dayId);
            }

            // ═══ СОЗДАНИЕ КАСТОМНОГО ДНЯ (ИЗ КОНСТРУКТОРА) ═══
            static Future<WorkoutDay?> createCustomDay(
                UserProfile profile,
                List<Exercise> exercises,
                Map<int, List<SetData>> setsData, {
                  bool finishImmediately = false,
                  Map<int, int>? blockNumbers,
                }) async {
              if (profile.id == null || exercises.isEmpty) return null;

              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);
              final maxCycle = await DatabaseHelper.instance.getMaxCycleNumber(profile.id!);
              final allStretches = await DatabaseHelper.instance.getStretches();

              final day = WorkoutDay(
                profileId: profile.id!,
                name: 'Моя тренировка',
                type: 'custom',
                weekNumber: null,
                cycleNumber: maxCycle > 0 ? maxCycle : 1,
                status: finishImmediately ? 'completed' : 'planned',
                completedAt: finishImmediately ? DateTime.now() : null,
                durationMinutes: profile.sessionMinutes,
                date: today,
              );
              final dayId = await DatabaseHelper.instance.createWorkoutDay(day);

              // 👇 ДОБАВЛЯЕМ РАЗМИНКУ
              final focusZones = exercises.expand((e) => e.muscleGroups).toSet().toList();
              final warmup = _pickWarmup(allStretches, focusZones, 8, limitations: profile.limitations);

              int warmupOrder = 1;
              for (final stretch in warmup) {
                final warmupExId = await DatabaseHelper.instance.addWorkoutExercise(
                  WorkoutExercise(
                    workoutDayId: dayId,
                    itemType: 'stretch',
                    itemId: stretch.id!,
                    order: warmupOrder++,
                    durationSeconds: stretch.durationSeconds,
                    isWarmup: true,
                  ),
                );
                await DatabaseHelper.instance.addWorkoutSet(
                    WorkoutSet(workoutExerciseId: warmupExId, order: 1, completed: false));
              }

              // 👇 ДОБАВЛЯЕМ ОСНОВНЫЕ УПРАЖНЕНИЯ С ПОДХОДАМИ ИЗ КОНСТРУКТОРА
              int order = 100;
              for (int i = 0; i < exercises.length; i++) {
                final ex = exercises[i];
                final sets = setsData[ex.id] ?? [];
                final setsCount = sets.isNotEmpty ? sets.length : 1;

                final weId = await DatabaseHelper.instance.addWorkoutExercise(
                  WorkoutExercise(
                    workoutDayId: dayId,
                    itemType: 'exercise',
                    itemId: ex.id!,
                    order: order++,
                    sets: setsCount,
                    reps: '15',
                    restSeconds: _getRest(profile.goal),
                    blockNumber: blockNumbers?[i],
                  ),
                );

                for (int s = 1; s <= setsCount; s++) {
                  final set = s <= sets.length ? sets[s - 1] : SetData(reps: 15, completed: false);
                  await DatabaseHelper.instance.addWorkoutSet(WorkoutSet(
                    workoutExerciseId: weId,
                    order: s,
                    weight: set.weight,
                    reps: set.reps,
                    completed: set.completed,
                  ));
                }
              }

              // 👇 ДОБАВЛЯЕМ ЗАМИНКУ
              final coolDown = _pickCoolDown(allStretches, [], 5, limitations: profile.limitations);
              int coolOrder = 1000;
              for (final stretch in coolDown) {
                final stretchExId = await DatabaseHelper.instance.addWorkoutExercise(
                  WorkoutExercise(
                      workoutDayId: dayId,
                      itemType: 'stretch',
                      itemId: stretch.id!,
                      order: coolOrder++,
                      isCoolDown: true,
                      durationSeconds: stretch.durationSeconds
                  ),
                );
                await DatabaseHelper.instance.addWorkoutSet(
                    WorkoutSet(workoutExerciseId: stretchExId, order: 1, completed: false));
              }

              return day.copyWith(id: dayId);
            }

            // ═══ СОЗДАНИЕ ДНЯ ИЗ ШАБЛОНА ═══
            static Future<WorkoutDay?> createDayFromTemplate(UserProfile profile, WorkoutTemplate template) async {
              if (profile.id == null) return null;

              final items = await DatabaseHelper.instance.getTemplateItems(template.id!);
              if (items.isEmpty) return null;

              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);
              final maxCycle = await DatabaseHelper.instance.getMaxCycleNumber(profile.id!);

              final day = WorkoutDay(
                profileId: profile.id!,
                name: 'Шаблон: ${template.name}',
                type: 'custom',
                weekNumber: null,
                cycleNumber: maxCycle > 0 ? maxCycle : 1,
                status: 'planned',
                durationMinutes: template.estimatedMinutes,
                date: today,
              );
              final dayId = await DatabaseHelper.instance.createWorkoutDay(day);

              for (final item in items) {
                final weId = await DatabaseHelper.instance.addWorkoutExercise(
                  WorkoutExercise(
                    workoutDayId: dayId,
                    itemType: item.itemType,
                    itemId: item.itemId,
                    replacedByItemId: item.replacedByItemId,
                    order: item.order,
                    sets: item.sets,
                    reps: item.reps,
                    restSeconds: item.restSeconds,
                    durationSeconds: item.durationSeconds,
                    isCoolDown: item.isCoolDown,
                  ),
                );

                if (item.itemType == 'exercise') {
                  for (int s = 1; s <= item.sets; s++) {
                    await DatabaseHelper.instance.addWorkoutSet(WorkoutSet(
                      workoutExerciseId: weId,
                      order: s,
                      completed: false,
                    ));
                  }
                }
              }

              return day.copyWith(id: dayId);
            }

            // ═══ ШАБЛОНЫ ДЛЯ ДОМА И ЗАЛА ═══
            static List<List<String>> _createHomePatternTemplates(
                List<String> focus, int days, List<String> limitations,
                {String? bodyType}) {
              final hasCardio = focus.contains('cardio');
              final withCardioDay = hasCardio && days >= 3;
              final strengthDays = withCardioDay ? days - 1 : days;

              List<String> order;
              switch (bodyType) {
                case 'pear':
                  order = ['hinge', 'push', 'squat', 'pull', 'core'];
                  break;
                case 'apple':
                  order = ['core', 'pull', 'hinge', 'push', 'squat'];
                  break;
                case 'hourglass':
                  order = ['hinge', 'core', 'squat', 'push', 'pull'];
                  break;
                case 'rectangle':
                  order = ['hinge', 'push', 'squat', 'pull', 'core'];
                  break;
                case 'inverted_triangle':
                  order = ['hinge', 'squat', 'lunge', 'pull', 'push'];
                  break;
                default:
                  order = ['push', 'pull', 'squat', 'hinge', 'core'];
              }

              final variants = [
                order,
                [...order.skip(2), ...order.take(2)],
                [...order.skip(4), ...order.take(4)],
              ];

              final plans = <List<String>>[];
              for (int d = 0; d < strengthDays; d++) {
                plans.add(variants[d % variants.length]);
              }
              if (withCardioDay) plans.add(['cardio']);
              return plans;
            }

            static List<List<String>> _createDayTemplates(
                List<String> focus, int days, List<String> limitations,
                {String equipment = 'gym', String? bodyType}) {
              if (equipment == 'home') {
                return _createHomePatternTemplates(
                    focus, days, limitations, bodyType: bodyType);
              }

              final blocked = _buildBlockedZones(limitations);
              final zoneBlocked = zonesBlockedByLimitations(limitations);
              final hasCardio = focus.contains('cardio');
              final pool = focus
                  .where((g) =>
                      g != 'cardio' && !blocked.contains(g) && !zoneBlocked.contains(g))
                  .toList();
              final isOnlyCardio = focus.length == 1 && hasCardio;
              if (pool.isEmpty && !isOnlyCardio) {
                pool.addAll(['glutes', 'abs', 'legs']
                    .where((g) => !zoneBlocked.contains(g)));
              }

              final plans = List.generate(days, (_) => <String>[]);
              if (isOnlyCardio) return plans;

              int cardioDaysCount = 0;
              if (hasCardio) cardioDaysCount = (days >= 3) ? 1 : 0;

              final strengthDays = days - cardioDaysCount;

              final List<String> everyDayZones = List.from(pool);
              if (everyDayZones.length < 3) {
                for (final g in List.from(everyDayZones)) {
                  for (final adj in (_adjacentZones[g] ?? [])) {
                    if (!everyDayZones.contains(adj) &&
                        !blocked.contains(adj) &&
                        !zoneBlocked.contains(adj) &&
                        everyDayZones.length < 3) {
                      everyDayZones.add(adj);
                    }
                  }
                }
              }

              for (int d = 0; d < strengthDays; d++) {
                final shifted = [
                  ...everyDayZones.skip(d % everyDayZones.length),
                  ...everyDayZones.take(d % everyDayZones.length)
                ];
                plans[d] = shifted;
              }
              return plans;
            }

            static List<Exercise> _pickByPattern({
              required List<Exercise> allExercises,
              required List<String> patterns,
              required String equipment,
              required List<String> homeEquipment,
              required String level,
              required List<String> limitations,
              required Set<int> usedIds,
              required Set<String> usedFamilies,
              required List<String> focusZones,
              required int dayIndex,
              required int sessionMinutes,
              required int daysPerWeek,
              Set<String> prevDayNames = const {},
            }) {
              final blocked = _buildBlockedZones(limitations);
              final result = <Exercise>[];
              final usedPatterns = <String>{};

              bool passes(Exercise e) {
                if (e.id == null) return false;
                if (_isBlocked(e, blocked)) return false;
                if (!matchesEquipment(e, equipment, homeEquipment: homeEquipment)) {
                  return false;
                }
                if (!_isDifficultyAllowed(e, level, equipment)) return false;
                return true;
              }

              bool notInPrevDay(Exercise e) =>
                  !prevDayNames.contains(_normalizeName(e.name));

              for (final pattern in patterns) {
                if (pattern == 'cardio') continue;
                if (usedPatterns.contains(pattern)) continue;

                var baseCandidates = allExercises.where((e) {
                  if (!isBaseExercise(e)) return false;
                  if (usedIds.contains(e.id)) return false;
                  if (!passes(e)) return false;
                  if (!notInPrevDay(e)) return false;
                  if (_patternOf(e) != pattern) return false;
                  return true;
                }).toList();

                if (baseCandidates.isNotEmpty) {
                  final fresh = baseCandidates
                      .where((e) => !usedFamilies.contains(familyOf(e)))
                      .toList();
                  final pool = fresh.isNotEmpty ? fresh : baseCandidates;
                  final pick = _pickBestCandidate(pool, level, equipment,
                      homeEquipment: homeEquipment)!;
                  result.add(pick);
                  usedIds.add(pick.id!);
                  usedFamilies.add(familyOf(pick));
                  usedPatterns.add(pattern);
                  continue;
                }

                var isolation = allExercises.where((e) {
                  if (isBaseExercise(e)) return false;
                  if (_isCardio(e)) return false;
                  if (usedIds.contains(e.id)) return false;
                  if (usedFamilies.contains(familyOf(e))) return false;
                  if (!passes(e)) return false;
                  if (!notInPrevDay(e)) return false;
                  return _patternOf(e) == pattern;
                }).toList();

                if (isolation.isEmpty) {
                  isolation = allExercises.where((e) {
                    if (isBaseExercise(e)) return false;
                    if (_isCardio(e)) return false;
                    if (usedIds.contains(e.id)) return false;
                    if (!passes(e)) return false;
                    if (!notInPrevDay(e)) return false;
                    return _patternOf(e) == pattern;
                  }).toList();
                }

                if (isolation.isEmpty) {
                  isolation = allExercises.where((e) {
                    if (!passes(e)) return false;
                    return _patternOf(e) == pattern;
                  }).toList();
                }

                if (isolation.isEmpty) continue;

                final pick = _pickBestCandidate(isolation, level, equipment,
                    homeEquipment: homeEquipment)!;
                result.add(pick);
                usedIds.add(pick.id!);
                usedFamilies.add(familyOf(pick));
                usedPatterns.add(pattern);
              }

              final zonesForExtra = focusZones.where((z) => z != 'cardio').toList();
              if (zonesForExtra.isEmpty) return result;

              int extraCount;
              if (sessionMinutes >= 60) {
                extraCount = 2;
              } else if (daysPerWeek <= 2 && zonesForExtra.length >= 2) {
                extraCount = 2;
              } else {
                extraCount = 1;
              }
              extraCount = extraCount.clamp(1, zonesForExtra.length);

              for (int k = 0; k < extraCount; k++) {
                final zoneIdx = (dayIndex + k) % zonesForExtra.length;
                final focusZone = zonesForExtra[zoneIdx];
                final zoneMembers = _zoneExpand[focusZone] ?? [focusZone];

                var extraCandidates = allExercises.where((e) {
                  if (usedIds.contains(e.id)) return false;
                  if (usedFamilies.contains(familyOf(e))) return false;
                  if (!passes(e)) return false;
                  if (!notInPrevDay(e)) return false;
                  if (usedPatterns.contains(_patternOf(e))) return false;
                  final hitsZone = e.muscleGroups
                      .any((m) => m == focusZone || zoneMembers.contains(m));
                  if (!hitsZone) return false;
                  return true;
                }).toList();

                if (extraCandidates.isEmpty) {
                  extraCandidates = allExercises.where((e) {
                    if (usedIds.contains(e.id)) return false;
                    if (!passes(e)) return false;
                    if (!notInPrevDay(e)) return false;
                    if (usedPatterns.contains(_patternOf(e))) return false;
                    final hitsZone = e.muscleGroups
                        .any((m) => m == focusZone || zoneMembers.contains(m));
                    if (!hitsZone) return false;
                    return true;
                  }).toList();
                }

                if (extraCandidates.isEmpty) continue;

                final pick = _pickBestCandidate(extraCandidates, level, equipment,
                    homeEquipment: homeEquipment)!;
                result.add(pick);
                usedIds.add(pick.id!);
                usedFamilies.add(familyOf(pick));
                usedPatterns.add(_patternOf(pick));
              }

              return result;
            }

            static List<Exercise> _pickBasesForDay({
              required List<Exercise> allExercises,
              required List<Exercise> baseToKeep,
              required List<String> muscleGroups,
              required String equipment,
              required List<String> homeEquipment,
              required String level,
              required List<String> limitations,
              required Set<int> usedBaseIds,
              required Set<int> oldBaseIds,
              required Set<String> usedFamiliesInMonth,
              required int maxBases,
            }) {
              final blocked = _buildBlockedZones(limitations);
              final result = <Exercise>[];
              final Set<String> zonesCovered = {};
              final Set<String> usedFamilies = {};
              int lowerBodyBases = baseToKeep
                  .where((e) => ['glutes', 'legs'].contains(getExerciseZone(e)))
                  .length;

              for (final ex in baseToKeep) {
                if (!isBaseExercise(ex)) continue;
                if (result.length >= maxBases) break;
                result.add(ex);
                zonesCovered.add(getExerciseZone(ex));
                usedFamilies.add(familyOf(ex));
              }

              for (final zone in muscleGroups) {
                if (zone == 'cardio' || zonesCovered.contains(zone)) continue;
                if ((zone == 'glutes' || zone == 'legs') && lowerBodyBases >= 2) continue;

                if (result.length >= maxBases) break;

                final freshCandidates = allExercises.where((e) {
                  if (!isBaseExercise(e)) return false;
                  if (usedBaseIds.contains(e.id)) return false;
                  if (_isBlocked(e, blocked)) return false;
                  if (!matchesEquipment(e, equipment, homeEquipment: homeEquipment)) {
                    return false;
                  }
                  if (!_isDifficultyAllowed(e, level, equipment)) return false;
                  if (getExerciseZone(e) != zone) return false;
                  if (usedFamilies.contains(familyOf(e))) return false;
                  if (usedFamiliesInMonth.contains(familyOf(e))) return false;
                  if ((equipment == 'gym' || equipment == 'mixed') &&
                      _isExcludedForGym(e.name)) return false;
                  return true;
                }).toList();

                if (freshCandidates.isNotEmpty) {
                  final pick = _pickBestCandidate(freshCandidates, level, equipment,
                      homeEquipment: homeEquipment)!;
                  result.add(pick);
                  zonesCovered.add(zone);
                  usedFamilies.add(familyOf(pick));
                  if (['glutes', 'legs'].contains(zone)) lowerBodyBases++;
                } else {
                  final fallbackCandidates = allExercises.where((e) {
                    if (!isBaseExercise(e)) return false;
                    if (_isBlocked(e, blocked)) return false;
                    if (!matchesEquipment(e, equipment, homeEquipment: homeEquipment)) {
                      return false;
                    }
                    if (!_isDifficultyAllowed(e, level, equipment)) return false;
                    if (getExerciseZone(e) != zone) return false;
                    if (usedFamilies.contains(familyOf(e))) return false;
                    if ((equipment == 'gym' || equipment == 'mixed') &&
                        _isExcludedForGym(e.name)) return false;
                    return true;
                  }).toList();

                  if (fallbackCandidates.isNotEmpty) {
                    final pick = _pickBestCandidate(fallbackCandidates, level, equipment,
                        homeEquipment: homeEquipment)!;
                    result.add(pick);
                    zonesCovered.add(zone);
                    usedFamilies.add(familyOf(pick));
                    if (['glutes', 'legs'].contains(zone)) lowerBodyBases++;
                  }
                }
              }
              return result;
            }

            static List<Exercise> _pickIsolationForDay({
              required List<Exercise> allExercises,
              required List<String> muscleGroups,
              required List<Exercise> bases,
              required String equipment,
              required List<String> homeEquipment,
              required String level,
              required List<String> limitations,
              required int maxCount,
              required List<Set<int>> recentDayIds,
              required int repeatWindowSize,
              required List<Set<String>> recentDayFamilies,
            }) {
              final blocked = _buildBlockedZones(limitations);
              final result = <Exercise>[];

              int? repeatLevel(int? id) {
                if (id == null) return null;
                for (int i = 0; i < recentDayIds.length && i < repeatWindowSize; i++) {
                  if (recentDayIds[i].contains(id)) return i;
                }
                return null;
              }

              final crossDayFamilies = <String>{};
              for (int i = 0; i < recentDayFamilies.length && i < repeatWindowSize; i++) {
                crossDayFamilies.addAll(recentDayFamilies[i]);
              }

              final usedIds = <int>{...bases.map((b) => b.id).whereType<int>()};
              final usedFamilies = <String>{...bases.map((b) => familyOf(b))};

              Exercise? pickFromZone(String zone) {
                final candidates = allExercises.where((e) {
                  if (e.id == null) return false;
                  if (usedIds.contains(e.id)) return false;
                  if (isBaseExercise(e)) return false;
                  if (_isCardio(e)) return false;
                  if (_isBlocked(e, blocked)) return false;
                  if (!matchesEquipment(e, equipment, homeEquipment: homeEquipment)) {
                    return false;
                  }
                  if (!_isDifficultyAllowed(e, level, equipment)) return false;
                  if (getExerciseZone(e) != zone) return false;
                  if ((equipment == 'gym' || equipment == 'mixed') &&
                      _isExcludedForGym(e.name)) return false;
                  final fam = familyOf(e);
                  if (usedFamilies.contains(fam)) return false;
                  return true;
                }).toList();

                final allowed = candidates.where((e) {
                  final lvl = repeatLevel(e.id);
                  return lvl == null || lvl >= repeatWindowSize;
                }).toList();

                if (allowed.isNotEmpty) {
                  final fresh = allowed
                      .where((e) =>
                          repeatLevel(e.id) == null &&
                          !crossDayFamilies.contains(familyOf(e)))
                      .toList();
                  final pick = _pickBestCandidate(
                      fresh.isNotEmpty ? fresh : allowed, level, equipment,
                      homeEquipment: homeEquipment)!;
                  usedIds.add(pick.id!);
                  usedFamilies.add(familyOf(pick));
                  return pick;
                }

                if (candidates.isNotEmpty) {
                  candidates.sort((a, b) =>
                      (repeatLevel(b.id) ?? 0).compareTo(repeatLevel(a.id) ?? 0));
                  final pick = candidates.first;
                  usedIds.add(pick.id!);
                  usedFamilies.add(familyOf(pick));
                  return pick;
                }

                return null;
              }

              for (final base in bases) {
                if (result.length >= maxCount) break;
                final baseZone = getExerciseZone(base);

                List<String> zones;
                switch (baseZone) {
                  case 'glutes':    zones = ['glutes', 'abs']; break;
                  case 'legs':      zones = ['legs', 'glutes']; break;
                  case 'abs':       zones = ['abs', _random.nextBool() ? 'glutes' : 'legs']; break;
                  case 'chest':     zones = ['chest', 'back']; break;
                  case 'back':      zones = ['back', 'chest']; break;
                  case 'shoulders': zones = ['shoulders', 'back']; break;
                  case 'arms':      zones = ['arms', 'chest']; break;
                  default:          zones = [baseZone, baseZone];
                }

                Exercise? first = pickFromZone(zones[0]);
                Exercise? second = pickFromZone(zones[1]);

                if (first != null) result.add(first);
                if (second != null) result.add(second);
              }

              while (result.length < maxCount) {
                var extras = allExercises.where((e) {
                  if (e.id == null || usedIds.contains(e.id)) return false;
                  if (isBaseExercise(e) || _isCardio(e)) return false;
                  if (_isBlocked(e, blocked)) return false;
                  if (!matchesEquipment(e, equipment, homeEquipment: homeEquipment)) {
                    return false;
                  }
                  if (!_isDifficultyAllowed(e, level, equipment)) return false;
                  if ((equipment == 'gym' || equipment == 'mixed') &&
                      _isExcludedForGym(e.name)) return false;
                  if (!e.muscleGroups.any((m) => muscleGroups.contains(m))) return false;
                  if (usedFamilies.contains(familyOf(e))) return false;
                  if (crossDayFamilies.contains(familyOf(e))) return false;
                  return true;
                }).toList()..shuffle(_random);

                if (extras.isEmpty) {
                  extras = allExercises.where((e) {
                    if (e.id == null || usedIds.contains(e.id)) return false;
                    if (isBaseExercise(e) || _isCardio(e)) return false;
                    if (_isBlocked(e, blocked)) return false;
                    if (!matchesEquipment(e, equipment, homeEquipment: homeEquipment)) {
                      return false;
                    }
                    if (!_isDifficultyAllowed(e, level, equipment)) return false;
                    if ((equipment == 'gym' || equipment == 'mixed') &&
                        _isExcludedForGym(e.name)) return false;
                    if (!e.muscleGroups.any((m) => muscleGroups.contains(m))) return false;
                    if (usedFamilies.contains(familyOf(e))) return false;
                    return true;
                  }).toList()..shuffle(_random);
                }

                if (extras.isEmpty) break;
                result.add(extras.first);
                usedIds.add(extras.first.id!);
                usedFamilies.add(familyOf(extras.first));
              }

              return result;
            }

            static Exercise? _pickBestCandidate(
                List<Exercise> candidates,
                String level,
                String equipment, {
                  List<String> homeEquipment = const [],
                }) {
              if (candidates.isEmpty) return null;

              final bool hasRealEquipment = equipment != 'bodyweight' &&
                  (equipment != 'home' || homeEquipment.isNotEmpty);

              if (level != 'beginner' && hasRealEquipment) {
                final weighted = candidates
                    .where((e) => e.equipment.any((eq) => eq != 'bodyweight'))
                    .toList();

                if (weighted.isNotEmpty) {
                  weighted.shuffle(_random);
                  return weighted.first;
                }
              }

              if (level != 'beginner' &&
                  equipment == 'home' &&
                  homeEquipment.contains('ankle_weights')) {
                final ankleFriendly =
                    candidates.where((e) => weightModeOf(e) == 1).toList();
                if (ankleFriendly.isNotEmpty) {
                  ankleFriendly.shuffle(_random);
                  return ankleFriendly.first;
                }
              }

              candidates.shuffle(_random);
              return candidates.first;
            }

            static List<String> _getFocusGroups(UserProfile profile) {
              List<String> focus = [];

              if (profile.focusAreas.isNotEmpty) {
                focus = profile.focusAreas.map(_norm).toList();
              } else if (profile.bodyType != null) {
                switch (profile.bodyType) {
                  case 'pear':
                    focus = ['glutes', 'legs', 'shoulders'];
                    break;
                  case 'inverted_triangle':
                    focus = ['glutes', 'legs', 'abs'];
                    break;
                  case 'rectangle':
                    focus = ['glutes', 'shoulders', 'legs'];
                    break;
                  case 'apple':
                    focus = ['abs', 'legs'];
                    break;
                  case 'hourglass':
                    focus = ['glutes', 'abs', 'legs'];
                    break;
                  default:
                    break;
                }
              }

              if (focus.isEmpty) {
                if (profile.goal == 'lose_weight') {
                  focus = ['glutes', 'abs', 'legs'];
                  if (!focus.contains('cardio')) focus.add('cardio');
                } else if (profile.gender == 'female') {
                  focus = ['glutes', 'abs', 'legs'];
                } else {
                  focus = ['chest', 'back', 'arms', 'legs'];
                }
              }

              final int maxFocus;
              if (profile.equipment == 'home') {
                maxFocus = 2;
              } else {
                maxFocus = profile.level == 'beginner' ? 2 : 3;
              }
              if (focus.length > maxFocus) {
                focus = focus.take(maxFocus).toList();
              }

              return focus;
            }

            static String _computeCardioMode(List<String> focus, String goal) {
              if (goal == 'strength' || goal == 'gain_mass') return 'off';
              if (focus.contains('cardio')) return 'every_day';

              final bool isLoseWeight =
                  goal == 'lose_weight' || goal.contains('weight') || goal.contains('lose');
              if (isLoseWeight || goal == 'tone') return 'every_day';

              return 'off';
            }

            static bool _isHighIntensityCardio(String lowerName) {
              if (lowerName.contains('берпи') ||
                  lowerName.contains('скалолаз') ||
                  lowerName.contains('джеки') ||
                  lowerName.contains('подниманием колен') ||
                  lowerName.contains('подниманием колени')) return true;
              if (lowerName.contains('канат') &&
                  (lowerName.contains('махи') ||
                      lowerName.contains('волны') ||
                      lowerName.contains('бэтл'))) return true;
              return false;
            }

            static bool _isTimedExercise(String name) {
              final lower = name.toLowerCase();
              const keywords = [
                'планка', 'plank', 'бег', 'дорожк',
                'велотренаж', 'эллипс', 'гребл', 'кардио',
                'стульчик', 'уголок'
              ];
              if (keywords.any((kw) => lower.contains(kw))) return true;
              if (lower.contains('скалолаз')) return true;
              if (lower.contains('канат') &&
                  (lower.contains('махи') ||
                      lower.contains('волны') ||
                      lower.contains('бэтл'))) return true;
              return false;
            }

            static bool _isCardio(Exercise ex) => isCardioOf(ex);

            static bool matchesEquipment(
                Exercise e,
                String equipment, {
                  List<String> homeEquipment = const [],
                }) {
              final lowerName = e.name.toLowerCase();

              if (equipment == 'gym' ||
                  equipment == 'mixed' ||
                  equipment == 'both' ||
                  equipment == 'any') {
                return true;
              }

              if (equipment == 'bodyweight') {
                final iron = ['гантел', 'штанг', 'гирей', 'блин', 'гриф', 'резинк', 'в висе'];
                for (final word in iron) {
                  if (lowerName.contains(word)) return false;
                }
                return e.equipment.contains('bodyweight');
              }

              if (equipment == 'dumbbells') {
                final heavy = ['штанг', 'гирей', 'блин', 'гриф'];
                for (final word in heavy) {
                  if (lowerName.contains(word)) return false;
                }
                return e.equipment.contains('bodyweight') ||
                    e.equipment.contains('dumbbells') ||
                    e.equipment.contains('resistance_band');
              }

              if (equipment == 'home') {
                const machineCardioMap = <String, String>{
                  'дорожк': 'treadmill',
                  'велотренаж': 'bike',
                  'эллипс': 'elliptical',
                  'гребл': 'rower',
                  'степпер': 'stepper',
                };
                for (final entry in machineCardioMap.entries) {
                  if (lowerName.contains(entry.key)) {
                    return homeEquipment.contains(entry.value);
                  }
                }
                const hangingWords = [
                  'подтягиван', 'в висе', 'турник', 'перекладин', 'на брусьях',
                ];
                if (hangingWords.any((w) => lowerName.contains(w))) {
                  if (lowerName.contains('брусьях')) {
                    return homeEquipment.contains('dip_bar');
                  }
                  return homeEquipment.contains('pullup_bar');
                }

                const gymOnly = [
                  'тренажер', 'тренажёр', 'блок', 'кроссовер', 'смит', 'т-гриф',
                  'бабочка', 'тумбу', 'тумба', 'платформ', 'паттерн', 'босу', 'полусфер',
                  'жим ногами', 'гакк',
                ];
                for (final word in gymOnly) {
                  if (lowerName.contains(word)) return false;
                }

                final allowed = <String>{'bodyweight', ...homeEquipment};
                if (e.equipment.isEmpty) return true;
                return e.equipment.every(allowed.contains);
              }

              return true;
            }

            static bool isDifficultyAllowed(Exercise e, String level, String equipment) =>
                _isDifficultyAllowed(e, level, equipment);

            static bool isExcludedForGym(String exerciseName) =>
                _isExcludedForGym(exerciseName);

            static bool isTimedExercise(String name) => _isTimedExercise(name);

            static int timedSecondsFor(String level, int? week) {
              final w = week ?? 1;
              if (level == 'beginner') {
                return const {1: 30, 2: 40, 3: 50, 4: 30}[w] ?? 30;
              }
              return const {1: 60, 2: 80, 3: 100, 4: 60}[w] ?? 60;
            }

            static bool _isDifficultyAllowed(Exercise e, String level, String equipment) {
              final lowerName = e.name.toLowerCase();

              if (level == 'beginner') {
                const forbiddenKeywords = [
                  'на одной ноге', 'на одной руке',
                  'штанг',
                  'в висе', 'подтягивания',
                  'на брусьях', 'к подбородку',
                  'гиперэкстензия с весом', 'складной нож',
                  'французский жим', 'жим штанги лёжа',
                  'болгарский', 'наклоны',
                  'хип-траст', 'хип траст',
                  'берпи', 'скакалк', 'тумбу',
                  'высоким подниманием колен', 'канат', 'гребл'
                ];

                if (forbiddenKeywords.any((word) => lowerName.contains(word))) {
                  return false;
                }

                return e.difficulty == 'beginner' || e.difficulty == 'intermediate';
              }

              if (level == 'intermediate') {
                const hardCoreKeywords = [
                  'приседания на одной ноге', 'в висе', 'на тумбу', 'прыжки на тумбу',
                  'подтягивания', 'берпи'
                ];
                if (hardCoreKeywords.any((word) => lowerName.contains(word))) return false;

                if (equipment != 'bodyweight' && equipment != 'home') {
                  const tooEasyKeywords = ['с собственным весом', 'с колен', 'без веса'];
                  if (tooEasyKeywords.any((word) => lowerName.contains(word))) {
                    return false;
                  }
                }

                return e.difficulty != 'advanced';
              }

              return true;
            }

            static String _normalizeName(String name) {
              var s = name.toLowerCase();
              const removals = [
                'на одной ноге', 'на одной руке', 'на двух ногах', 'на двух руках',
                'на одну ногу', 'на одну руку', 'одной ногой', 'одной рукой',
                'на 1 ноге', 'на 1 руке', 'с одной ногой', 'с одной рукой',
                'с гантелями', 'с гантелью', 'с гантелей', 'с одной гантелью',
                'со штангой', 'с штангой', 'с гирей', 'с эспандером', 'с резинкой',
                'с бодибаром', 'с блином', 'с мячом', 'с фитболом', 'в наклоне',
                'с упором', 'на скамье', 'на полу', 'на коленях', 'сидя', 'стоя',
                'лёжа', 'лежа', 'вис', 'вися', 'правой', 'левой',
                'собственным весом', 'свой вес',
                'в кроссовере', 'в блоке', 'в тренажере', 'в тренажёре',
                'на тренажере', 'на тренажёре', 'в кроссовер', 'с блоком',
                'с тросом', 'на тросе', 'с рукоятью',
                'на турнике', 'на брусьях', 'с опорой', 'без опоры', 'с весом',
                'без веса', 'с грифом'
              ];
              for (final r in removals) {
                s = s.replaceAll(r, '');
              }
              s = s.replaceAll('упражнение', '').replaceAll('подходы', '');
              s = s.replaceAll('мостик', 'мост')
                  .replaceAll('хип траст', 'мост')
                  .replaceAll('hip thrust', 'мост')
                  .replaceAll('подъем таза', 'мост');
              s = s.replaceAll('ягодичный', '')
                  .replaceAll('болгарский', 'выпад')
                  .replaceAll('боковая планка', 'планка');
              s = s.replaceAll('ё', 'е');
              s = s.replaceAll(RegExp(r'[^a-zа-я0-9]'), '');
              return s.trim();
            }

            static String _groupLabel(String code) {
              const map = {
                'glutes': 'ягодицы', 'legs': 'ноги', 'abs': 'пресс', 'chest': 'грудь',
                'back': 'спина', 'arms': 'руки', 'shoulders': 'плечи',
                'quads': 'квадрицепс', 'hamstrings': 'бицепс бедра', 'calves': 'голень',
                'biceps': 'бицепс', 'triceps': 'трицепс', 'forearms': 'предплечья',
                'lats': 'широчайшие', 'traps': 'трапеции', 'lower_back': 'поясница',
                'core': 'кор', 'full_body': 'всё тело', 'cardio': 'кардио',
                'feet': 'стопы', 'adductors': 'приводящие',
                'push': 'жим', 'pull': 'тяга', 'squat': 'присед',
                'hinge': 'мостик/тяга', 'lunge': 'выпад',
              };
              return map[code] ?? code;
            }

            static bool _stretchBlocked(
                String muscleGroup, Set<String> blockedZones) {
              if (blockedZones.contains(muscleGroup)) return true;
              for (final zone in blockedZones) {
                if ((_zoneExpand[zone] ?? const <String>[]).contains(muscleGroup)) {
                  return true;
                }
              }
              return false;
            }

            static List<Stretch> _pickCoolDown(
                List<Stretch> all, List<String> groups, int max,
                {List<String> limitations = const []}) {
              final blockedZones = zonesBlockedByLimitations(limitations).toSet();
              final rel = all
                  .where((s) =>
                      s.category == 'classic' &&
                      (groups.contains(s.muscleGroup) ||
                          s.muscleGroup == 'full_body' ||
                          s.muscleGroup == 'back') &&
                      !_stretchBlocked(s.muscleGroup, blockedZones) &&
                      !(blockedZones.contains('legs') &&
                          s.muscleGroup == 'adductors'))
                  .toList();
              rel.shuffle(_random);
              return rel.take(max).toList();
            }

            // ═══ КОНЕЦ ЧАСТИ 4 ═══
                  static List<Stretch> _pickWarmup(
                      List<Stretch> all, List<String> dayGroups, int max,
                      {List<String> limitations = const []}) {
                    final blockedZones = zonesBlockedByLimitations(limitations).toSet();
                    final warmups = all.where((s) => s.category == 'warmup').toList();
                    if (warmups.isEmpty) return [];

                    bool blockedByName(String name) {
                      if (blockedZones.contains('legs')) {
                        if (name.contains('ногами') ||
                            name.contains('коленями') ||
                            name.contains('Приседания')) {
                          return true;
                        }
                      }
                      if (blockedZones.contains('glutes') && name.contains('Мостик')) {
                        return true;
                      }
                      if (blockedZones.contains('shoulders') &&
                          (name.contains('плечами') || name.contains('руками'))) {
                        return true;
                      }
                      if ((blockedZones.contains('back') ||
                              blockedZones.contains('lower_back')) &&
                          name.contains('Наклоны корпуса')) {
                        return true;
                      }
                      return false;
                    }

                    const baseNames = [
                      'Вращения головой', 'Вращения плечами', 'Махи руками',
                      'Наклоны корпуса в стороны', 'Круги тазом', 'Махи ногами',
                      'Вращения коленями',
                    ];

                    final result = <Stretch>[];
                    for (final name in baseNames) {
                      if (blockedByName(name)) continue;
                      final match = warmups.where((s) => s.name == name).toList();
                      if (match.isNotEmpty) result.add(match.first);
                    }

                    String? targetName;
                    if (dayGroups.isEmpty) {
                      targetName = 'Джампинг Джек';
                    } else {
                      final first = dayGroups.first;
                      switch (first) {
                        case 'glutes':
                        case 'hinge':
                          targetName = 'Мостик ягодичный (разминка)';
                          break;
                        case 'abs':
                        case 'core':
                        case 'back':
                        case 'pull':
                          targetName = 'Кошка-корова (разминка)';
                          break;
                        case 'legs':
                        case 'quads':
                        case 'hamstrings':
                        case 'squat':
                        case 'lunge':
                          targetName = 'Приседания без веса (разминка)';
                          break;
                        case 'shoulders':
                        case 'chest':
                        case 'arms':
                        case 'push':
                          targetName = 'Круги руками (разминка)';
                          break;
                        case 'cardio':
                          targetName = 'Джампинг Джек';
                          break;
                        default:
                          targetName = null;
                      }
                    }

                    if (targetName != null) {
                      final bool targetBlocked = blockedByName(targetName) ||
                          (blockedZones.contains('legs') &&
                              targetName.contains('Джек'));
                      final match = blockedByName(targetName)
                          ? const <Stretch>[]
                          : warmups.where((s) => s.name == targetName).toList();
                      if (!targetBlocked &&
                          match.isNotEmpty &&
                          !result.any((s) => s.name == targetName)) {
                        result.add(match.first);
                      }
                    }

                    return result.take(max).toList();
                  }

                  static int _getSets(String level) =>
                      level == 'beginner' ? 2 : (level == 'advanced' ? 4 : 3);

                  static String _getReps(String goal) => goal == 'strength'
                      ? '6-8'
                      : (goal == 'gain_mass' ? '8-10' : (goal == 'tone' ? '15-18' : '15-20'));

                  static int _getRest(String goal) => goal == 'strength'
                      ? 120
                      : (goal == 'gain_mass' ? 90 : (goal == 'lose_weight' ? 45 : 60));

                  static _ProgressionParams _getProgressionParams(int week, String goal,
                      String level, int baseSets, int baseRest, String baseReps) {
                    int sets = baseSets;
                    String reps = baseReps;
                    int rest = baseRest;
                    int timedSeconds = 60;
                    int cardioMinutes = 15;
                    if (goal == 'lose_weight') {
                      rest = 45;
                    }

                    if (goal == 'tone') {
                      if (week == 1) {
                        reps = (level == 'beginner') ? '10-12' : '15';
                      } else if (week == 2) {
                        reps = (level == 'beginner') ? '12-15' : '18';
                      } else if (week == 3) {
                        reps = (level == 'beginner') ? '15' : '18';
                      } else {
                        reps = '15';
                      }
                    } else {
                      if (week == 1) {
                        reps = (goal == 'strength' || goal == 'gain_mass')
                            ? '10-12'
                            : (level == 'beginner' ? '10-12' : '15');
                      } else if (week == 2) {
                        reps = (goal == 'strength' || goal == 'gain_mass')
                            ? '10-12'
                            : (level == 'beginner' ? '12-15' : '18');
                      } else if (week == 3) {
                        reps = (goal == 'strength' || goal == 'gain_mass')
                            ? '12-14'
                            : (level == 'beginner' ? '15' : '18');
                      } else if (week == 4) {
                        reps = (goal == 'strength' || goal == 'gain_mass')
                            ? '10-12'
                            : '15';
                      }
                    }

                    if (level == 'beginner') {
                      if (week == 1) {
                        timedSeconds = 30;
                      } else if (week == 2) {
                        timedSeconds = 40;
                      } else if (week == 3) {
                        timedSeconds = 50;
                      } else {
                        timedSeconds = 30;
                      }
                    } else {
                      if (week == 1) {
                        timedSeconds = 60;
                      } else if (week == 2) {
                        timedSeconds = 80;
                      } else if (week == 3) {
                        timedSeconds = 100;
                      } else {
                        timedSeconds = 60;
                      }
                    }

                    return _ProgressionParams(
                        sets: sets,
                        reps: reps,
                        rest: rest,
                        timedSeconds: timedSeconds,
                        cardioMinutes: cardioMinutes);
                  }

                  static int _getExerciseCount(int sessionMinutes, String level) {
                    int count = (sessionMinutes / 7.5).round();
                    if (level == 'beginner') {
                      count = (count * 0.8).round();
                      if (count > 9) count = 9;
                    }
                    if (count > 12) count = 12;
                    return ((count / 3).ceil() * 3).clamp(3, 18);
                  }

                  static int _getExerciseWeight(Exercise ex) {
                    if (!isBaseExercise(ex)) return 10;
                    switch (ex.difficulty) {
                      case 'advanced':
                        return 1;
                      case 'intermediate':
                        return 2;
                      case 'beginner':
                        return 3;
                      default:
                        return 4;
                    }
                  }

                  static int? _parseReps(String repsStr) {
                    final match = RegExp(r'(\d+)').firstMatch(repsStr);
                    if (match == null) return null;
                    return int.tryParse(match.group(1) ?? '');
                  }

                  // ═══ ПРОГРЕССИЯ ВЕСА ПО НЕДЕЛЯМ ЦИКЛА ═══
                  // tone:     w1=base,  w2=base,    w3=base+2.5, w4=base+2.5
                  // strength: w1=base,  w2=base+2.5, w3=base+5,  w4=base+5
                  static double _weightIncrementForWeek(String goal, int week) {
                    final g = goal.toLowerCase();
                    if (g == 'tone') {
                      return week >= 3 ? 2.5 : 0.0;
                    }
                    if (g == 'strength') {
                      if (week <= 1) return 0.0;
                      if (week == 2) return 2.5;
                      return 5.0;
                    }
                    return 0.0;
                  }

                  static double _roundTo2_5(double v) => (v / 2.5).round() * 2.5;
                } // ← закрывает class WorkoutGenerator

                class _ProgressionParams {
                  final int sets;
                  final int rest;
                  final String reps;
                  final int timedSeconds;
                  final int cardioMinutes;

                  _ProgressionParams({
                    required this.sets,
                    required this.reps,
                    required this.rest,
                    required this.timedSeconds,
                    required this.cardioMinutes,
                  });
                }
                // ═══ КОНЕЦ ЧАСТИ 5 ═══