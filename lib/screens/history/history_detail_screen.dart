import 'package:flutter/material.dart';
import '../../models/exercise.dart';
import '../../models/stretch.dart';
import '../../models/workout_day.dart';
import '../../services/database_helper.dart';
import '../../data/base_exercises.dart';

class HistoryDetailScreen extends StatefulWidget {
  final WorkoutDay workout;
  const HistoryDetailScreen({super.key, required this.workout});

  @override
  State<HistoryDetailScreen> createState() => _HistoryDetailScreenState();
}

class _HistoryDetailScreenState extends State<HistoryDetailScreen> {
  List<WorkoutExercise> _exercises = [];
  Map<int, Exercise> _exerciseMap = {};
  Map<int, Stretch> _stretchMap = {};
  Map<int, List<WorkoutSet>> _setsMap = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);

    // 1. Загружаем все упражнения этого дня из базы
    final rawExercises = await DatabaseHelper.instance.getWorkoutExercises(widget.workout.id!);

    final exMap = <int, Exercise>{};
    final stMap = <int, Stretch>{};
    final setsMap = <int, List<WorkoutSet>>{};

    // 👇 ГРУППИРУЕМ ПО НАЗВАНИЮ, ЧТОБЫ НАЙТИ ДУБЛИКАТЫ УПРАЖНЕНИЙ
    final Map<String, List<WorkoutExercise>> groupedExs = {};

    for (final we in rawExercises) {
      String key = '${we.itemType}_${we.itemId}';

      // Загружаем подходы
      var sets = await DatabaseHelper.instance.getWorkoutSets(we.id!);

      // 👇 ДЕДУПЛИКАЦИЯ ПОДХОДОВ (убираем дубли из-за бага в базе)
      if (sets.isNotEmpty) {
        final Map<int, WorkoutSet> uniqueByOrder = {};
        for (final s in sets) {
          final existing = uniqueByOrder[s.order];
          // Оставляем выполненный подход, если есть выбор между пустым и выполненным
          if (existing == null || (!existing.completed && s.completed)) {
            uniqueByOrder[s.order] = s;
          }
        }
        // Сортируем по порядку (1, 2, 3...)
        sets = uniqueByOrder.values.toList()..sort((a, b) => a.order.compareTo(b.order));
      }

      setsMap[we.id!] = sets;

      // Формируем ключ на основе очищенного названия
      if (we.itemType == 'exercise') {
        final effectiveId = we.replacedByItemId ?? we.itemId;
        final ex = await DatabaseHelper.instance.getExerciseById(effectiveId);
        if (ex != null) {
          exMap[effectiveId] = ex;
          final cleanName = ex.name.toLowerCase().replaceAll('ё', 'е').replaceAll(RegExp(r'[^a-zа-я0-9]'), '');
          key = 'exercise_$cleanName';
        }
      } else {
        final st = await DatabaseHelper.instance.getStretchById(we.itemId);
        if (st != null) {
          stMap[st.id!] = st;
          final cleanName = st.name.toLowerCase().replaceAll('ё', 'е').replaceAll(RegExp(r'[^a-zа-я0-9]'), '');
          key = 'stretch_$cleanName';
        }
      }

      groupedExs.putIfAbsent(key, () => []).add(we);
    }

    // 2. ПРОХОДИМ ПО ГРУППАМ И УДАЛЯЕМ МУСОР ИЗ БАЗЫ
    final List<WorkoutExercise> uniqueExercises = [];

    for (final entry in groupedExs.entries) {
      final list = entry.value;
      if (list.length == 1) {
        uniqueExercises.add(list.first);
      } else {
        // Нашли дубликаты упражнений. Ищем тот, у которого есть сохраненные результаты
        WorkoutExercise? keeper;
        for (final we in list) {
          final sets = setsMap[we.id!] ?? [];
          if (sets.any((s) => s.completed || s.weight != null)) {
            keeper = we;
            break;
          }
        }
        keeper ??= list.first; // Если результатов нет нигде, оставляем первый

        uniqueExercises.add(keeper);

        // 👇 ФИЗИЧЕСКИ УДАЛЯЕМ ЛИШНИЕ КОПИИ УПРАЖНЕНИЙ ИЗ БАЗЫ ДАННЫХ
        for (final we in list) {
          if (we.id != keeper.id) {
            await DatabaseHelper.instance.deleteWorkoutExercise(we.id!);
          }
        }
      }
    }

    uniqueExercises.sort((a, b) => a.order.compareTo(b.order));

    setState(() {
      _exercises = uniqueExercises;
      _exerciseMap = exMap;
      _stretchMap = stMap;
      _setsMap = setsMap;
      _loading = false;
    });
  }

  bool _isCardio(Exercise ex) {
    final coreGroups = ['abs', 'core', 'obliques'];
    if (ex.muscleGroups.any((m) => coreGroups.contains(m))) return false;
    if (ex.muscleGroups.contains('cardio')) return true;
    final lower = ex.name.toLowerCase();
    return lower.contains('бег') || lower.contains('дорожк') || lower.contains('скакалк') ||
        lower.contains('эллипс') || lower.contains('велотренаж') || lower.contains('велоэргометр') ||
        lower.contains('гребл') || lower.contains('степпер') || lower.contains('кардио');
  }

  bool _isTimed(String name) {
    final lower = name.toLowerCase();
    return lower.contains('планка') || lower.contains('plank') || _isCardioName(lower);
  }

  bool _isCardioName(String lowerName) {
    return lowerName.contains('бег') || lowerName.contains('дорожк') || lowerName.contains('скакалк') ||
        lowerName.contains('эллипс') || lowerName.contains('велотренаж') || lowerName.contains('велоэргометр') ||
        lowerName.contains('гребл') || lowerName.contains('степпер') || lowerName.contains('кардио');
  }

  String _formatDate(DateTime date) {
    final months = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final warmups = _exercises.where((e) => e.isWarmup).toList();
    final coolDowns = _exercises.where((e) => e.isCoolDown).toList();
    final mainExercises = _exercises.where((e) => !e.isWarmup && !e.isCoolDown).toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.workout.name)),
      body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildInfoCard(context),
          if (widget.workout.notes != null && widget.workout.notes!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.amber.withValues(alpha: 0.3))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.notes_rounded, color: Colors.amber, size: 20), const SizedBox(width: 12),
                Expanded(child: Text(widget.workout.notes!, style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic))),
              ]),
            ),
          ],
          const SizedBox(height: 20),

          if (warmups.isNotEmpty) ...[
            Text('Разминка', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 12),
            ...warmups.map((e) => _buildStretchItem(context, e)),
            const SizedBox(height: 20),
          ],

          Text('Упражнения', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 12),
          ...mainExercises.map((e) => _buildExerciseItem(context, e)),

          if (coolDowns.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Заминка', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 12),
            ...coolDowns.map((e) => _buildStretchItem(context, e)),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context) {
    // Теперь _setsMap уже содержит только уникальные подходы, поэтому статистика верная
    final completedSets = _setsMap.values.expand((s) => s).where((s) => s.completed).length;
    final totalSets = _setsMap.values.expand((s) => s).length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6C5CE7), Color(0xFFA29BFE)]), borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_formatDate(widget.workout.date), style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 8),
          Row(children: [
            _infoItem(context, Icons.timer_rounded, widget.workout.durationMinutes != null ? '${widget.workout.durationMinutes}' : '—', 'минут'),
            Container(width: 1, height: 40, color: Colors.white.withValues(alpha: 0.2)),
            _infoItem(context, Icons.fitness_center, '$completedSets', 'подходов'),
            Container(width: 1, height: 40, color: Colors.white.withValues(alpha: 0.2)),
            _infoItem(context, Icons.percent_rounded, totalSets > 0 ? '${(completedSets * 100 / totalSets).round()}' : '0', '%'),
          ]),
        ],
      ),
    );
  }

  Widget _infoItem(BuildContext context, IconData icon, String value, String label) {
    return Expanded(child: Column(children: [
      Icon(icon, color: Colors.white, size: 22), const SizedBox(height: 6),
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
    ]));
  }

  Widget _buildExerciseItem(BuildContext context, WorkoutExercise we) {
    final theme = Theme.of(context);
    final effectiveId = we.replacedByItemId ?? we.itemId;
    final ex = _exerciseMap[effectiveId];
    if (ex == null) return const SizedBox.shrink();

    final isCardio = _isCardio(ex);
    final isTimed = _isTimed(ex.name);
    final isTimeBased = isCardio || isTimed;

    final baseZone = getExerciseZone(ex);
    final zoneLabel = getZoneLabel(baseZone);
    final isBase = isBaseExercise(ex);

    final match = RegExp(r'(\d+)').firstMatch(we.reps);
    String targetTime = match?.group(1) ?? '';
    if (targetTime.isEmpty) targetTime = isTimed ? '60' : '15';

    String repsSuffix = ' повт.';
    if (isCardio) {
      repsSuffix = ' мин';
    } else if (isTimed) repsSuffix = ' сек';

    // 👇 _setsMap уже очищен от дубликатов в _loadData()
    List<WorkoutSet> displaySets = _setsMap[we.id!] ?? [];
    if (displaySets.isEmpty) displaySets = List.generate(we.sets, (i) => WorkoutSet(workoutExerciseId: we.id!, order: i + 1, completed: false));
    final completed = displaySets.where((s) => s.completed).length;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(width: 40, height: 40, decoration: BoxDecoration(color: theme.colorScheme.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)), child: Icon(isCardio ? Icons.directions_run_rounded : Icons.fitness_center, color: theme.colorScheme.primary, size: 20)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ex.name, style: theme.textTheme.headlineMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (!isCardio) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (isBase)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: const Color(0xFF6C5CE7).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                          child: Text('БАЗА - ${zoneLabel.toUpperCase()}', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF6C5CE7))),
                        )
                      else ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: const Color(0xFF00B894).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                          child: const Text('ИЗОЛЯЦИЯ', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF00B894))),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            ex.muscleGroups.map((g) => getZoneLabel(g)).join(' + ').toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 2),
                Text('Выполнено $completed из ${displaySets.length}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
              ])),
            ]),
            const SizedBox(height: 12),
            ...displaySets.map((s) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: s.completed ? theme.colorScheme.primary : theme.colorScheme.onSurface.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)), child: Text('${s.order}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: s.completed ? Colors.white : theme.colorScheme.onSurface.withValues(alpha: 0.5)))),
                const SizedBox(width: 10),
                if (!isTimeBased) ...[
                  Text(s.weight != null ? '${s.weight!.toStringAsFixed(s.weight! % 1 == 0 ? 0 : 1)} кг' : '— кг', style: theme.textTheme.bodyMedium),
                  const SizedBox(width: 12),
                ],
                Text(
                  s.reps != null
                      ? '${s.reps}$repsSuffix'
                      : '$targetTime$repsSuffix',
                  style: theme.textTheme.bodyMedium,
                ),
                const Spacer(),
                Icon(s.completed ? Icons.check_circle_rounded : Icons.circle_outlined, color: s.completed ? theme.colorScheme.primary : theme.colorScheme.onSurface.withValues(alpha: 0.2), size: 20),
              ]),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildStretchItem(BuildContext context, WorkoutExercise we) {
    final theme = Theme.of(context);
    final st = _stretchMap[we.itemId];
    if (st == null) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFF00B894).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.self_improvement, color: Color(0xFF00B894), size: 20)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(st.name, style: theme.textTheme.headlineMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(st.durationLabel, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
          ])),
        ]),
      ),
    );
  }
}