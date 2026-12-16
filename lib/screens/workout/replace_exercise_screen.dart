import 'package:flutter/material.dart';
import '../../models/exercise.dart';
import '../../services/database_helper.dart';
import '../../services/workout_generator.dart';
import '../../data/base_exercises.dart';
import '../exercise/exercise_detail_screen.dart';

class ReplaceExerciseScreen extends StatefulWidget {
  final Exercise original;
  final String? reasonCode;
  final bool allowPermanent;
  final List<String> limitations;

  final String equipment;
  final List<String> homeEquipment;
  final String level;

  const ReplaceExerciseScreen({
    super.key,
    required this.original,
    this.reasonCode,
    this.allowPermanent = true,
    this.limitations = const [],
    this.equipment = 'gym',
    this.homeEquipment = const [],
    this.level = 'intermediate',
  });

  @override
  State<ReplaceExerciseScreen> createState() => _ReplaceExerciseScreenState();
}

class _ReplaceExerciseScreenState extends State<ReplaceExerciseScreen> {
  List<Exercise> _recommended = [];
  List<Exercise> _allExercises = [];
  bool _loading = true;
  String _search = '';
  String _selectedEquipment = 'all';
  bool _showAllMuscles = true;
  bool _hideBlocked = false;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isBlockedByLimits(Exercise e) =>
      exerciseBlockedByLimitations(e, widget.limitations);

  bool _isGymExcluded(Exercise e) =>
      widget.equipment == 'gym' && WorkoutGenerator.isExcludedForGym(e.name);

  bool _isBlockedForProfile(Exercise e) =>
      _isBlockedByLimits(e) || _isGymExcluded(e);

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final all = await DatabaseHelper.instance.getExercises();

    // В зале домашние (gym-исключённые) не показываем вообще.
    // Ограничения по здоровью НЕ скрываем — помечаем в карточке.
    final others = all.where((e) {
      if (e.id == widget.original.id) return false;
      if (_isGymExcluded(e)) return false;
      if (!WorkoutGenerator.matchesEquipment(
        e,
        widget.equipment,
        homeEquipment: widget.homeEquipment,
      )) {
        return false;
      }
      if (!WorkoutGenerator.isDifficultyAllowed(
        e,
        widget.level,
        widget.equipment,
      )) {
        return false;
      }
      return true;
    }).toList();

    setState(() {
      _allExercises = others;
      _loading = false;
    });
    _updateRecommendations();
  }

  void _updateRecommendations() {
    setState(() {
      _recommended = _pickRecommended(_allExercises);
    });
  }

  bool _matchesEquipment(Exercise e) {
    if (_selectedEquipment == 'all') return true;
    if (_selectedEquipment == 'gym_machines') {
      return e.equipment.contains('machine') || e.equipment.contains('cable');
    }
    return e.equipment.contains(_selectedEquipment);
  }

  bool _matchesMuscleGroupAndType(Exercise e) {
    if (_showAllMuscles) return true;
    if (widget.original.muscleGroups.isEmpty) return true;

    final muscleMatch = e.muscleGroups.any(widget.original.muscleGroups.contains);
    final originalIsBase = isBaseExercise(widget.original);
    final candidateIsBase = isBaseExercise(e);
    final typeMatch = originalIsBase == candidateIsBase;

    return muscleMatch && typeMatch;
  }

  List<Exercise> _pickRecommended(List<Exercise> all) {
    final original = widget.original;
    final originalFamily = getExerciseFamily(original.name);
    final originalIsBase = isBaseExercise(original);

    final safeAll = all.where((e) => !_isBlockedByLimits(e)).toList();

    var familyCandidates =
    safeAll.where((e) => getExerciseFamily(e.name) == originalFamily).toList();

    if (_selectedEquipment != 'all') {
      familyCandidates = familyCandidates.where(_matchesEquipment).toList();
    }

    if (familyCandidates.isNotEmpty) {
      return familyCandidates.take(4).toList();
    }

    var muscleCandidates = safeAll.where((e) {
      final muscleMatch = e.muscleGroups.any(original.muscleGroups.contains);
      final typeMatch = isBaseExercise(e) == originalIsBase;
      return muscleMatch && typeMatch;
    }).toList();

    if (_selectedEquipment != 'all') {
      muscleCandidates = muscleCandidates.where(_matchesEquipment).toList();
    }

    muscleCandidates.sort((a, b) {
      final aEq = a.equipment.any(original.equipment.contains) ? 0 : 1;
      final bEq = b.equipment.any(original.equipment.contains) ? 0 : 1;
      return aEq.compareTo(bEq);
    });

    return muscleCandidates.take(4).toList();
  }

  List<Exercise> get _filteredAll {
    var result = _allExercises;
    if (_hideBlocked) {
      result = result.where((e) => !_isBlockedByLimits(e)).toList();
    }
    result = result.where(_matchesMuscleGroupAndType).toList();

    if (_selectedEquipment != 'all') {
      result = result.where(_matchesEquipment).toList();
    }

    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      result = result.where((e) => e.name.toLowerCase().contains(q)).toList();
    }

    return result;
  }

  String _groupLabel(String code) {
    const map = {
      'glutes': 'ягодицы', 'abs': 'пресс', 'obliques': 'косые', 'arms': 'руки',
      'biceps': 'бицепс', 'triceps': 'трицепс', 'shoulders': 'плечи', 'legs': 'ноги',
      'quads': 'бёдра', 'hamstrings': 'задняя поверхность', 'calves': 'голень',
      'back': 'спина', 'lats': 'широчайшие', 'traps': 'трапеции', 'lower_back': 'поясница',
      'chest': 'грудь', 'core': 'кор', 'cardio': 'кардио', 'rotator_cuff': 'манжета',
    };
    return map[code] ?? code;
  }

  Future<void> _pickExercise(Exercise exercise) async {
    if (_isBlockedForProfile(exercise)) {
      final reason = _isGymExcluded(exercise)
          ? 'Это упражнение недоступно в зале (домашнее)'
          : 'Упражнение противопоказано при ваших ограничениях';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(reason),
        duration: const Duration(seconds: 2),
      ));
      return;
    }

    String? typeResult;

    if (widget.allowPermanent) {
      typeResult = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Как заменить?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Заменить на «${exercise.name}»',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.today_rounded),
                title: const Text('Только сегодня'),
                subtitle: const Text('В этой тренировке'),
                onTap: () => Navigator.pop(ctx, 'today'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.save_rounded),
                title: const Text('Навсегда'),
                subtitle: const Text('Изменить и шаблон'),
                onTap: () => Navigator.pop(ctx, 'forever'),
              ),
            ],
          ),
        ),
      );
      if (typeResult == null) return;
    } else {
      typeResult = 'today';
    }

    if (!mounted) return;

    Navigator.pop(context, {
      'newExercise': exercise,
      'permanent': typeResult == 'forever',
      'reason': widget.reasonCode ?? 'other',
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Заменить упражнение')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildOriginalCard(context),
          const SizedBox(height: 16),

          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Поиск по названию...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.isNotEmpty
                  ? IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _search = '');
                },
              )
                  : null,
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildEquipmentChip('all', 'Все'),
              _buildEquipmentChip('bodyweight', 'Своё тело'),
              _buildEquipmentChip('dumbbells', 'Гантели'),
              _buildEquipmentChip('barbell', 'Штанга'),
              _buildEquipmentChip('gym_machines', 'Тренажеры'),
              _buildEquipmentChip('resistance_band', 'Резинки'),
            ],
          ),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Скрыть неподходящие',
                style: TextStyle(fontSize: 14)),
            subtitle: const Text(
                'Не показывать противопоказанные упражнения',
                style: TextStyle(fontSize: 11)),
            value: _hideBlocked,
            onChanged: (v) => setState(() => _hideBlocked = v),
          ),

          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Искать во всех группах мышц',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.7)),
                  ),
                ),
                Switch(
                  value: _showAllMuscles,
                  onChanged: (v) {
                    setState(() => _showAllMuscles = v);
                  },
                ),
              ],
            ),
          ),

          if (_recommended.isNotEmpty && _search.isEmpty) ...[
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded,
                    color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Text('Рекомендуем (Аналоги)',
                    style: theme.textTheme.headlineMedium),
              ],
            ),
            const SizedBox(height: 12),
            ..._recommended.map((e) =>
                _buildExerciseCard(context, e, isRecommended: true)),
            const SizedBox(height: 24),
          ],

          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  _showAllMuscles
                      ? 'Все упражнения'
                      : 'Подходящие упражнения',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.5),
                      fontWeight: FontWeight.w600),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 12),

          if (_filteredAll.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                  child: Text('Аналогов не найдено',
                      style: TextStyle(color: Colors.grey))),
            )
          else
            ..._filteredAll.map((e) => _buildExerciseCard(context, e)),
        ],
      ),
    );
  }

  Widget _buildEquipmentChip(String code, String label) {
    final isSelected = _selectedEquipment == code;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (v) {
        if (v) {
          setState(() => _selectedEquipment = code);
          _updateRecommendations();
        }
      },
    );
  }

  Widget _buildOriginalCard(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.swap_horiz_rounded, color: theme.colorScheme.error),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Меняем:',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.6))),
                Text(widget.original.name,
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseCard(BuildContext context, Exercise exercise,
      {bool isRecommended = false}) {
    final theme = Theme.of(context);
    final groups = exercise.muscleGroups.map(_groupLabel).join(', ');

    final isBlocked = _isBlockedByLimits(exercise);
    final isBase = isBaseExercise(exercise);
    final zoneLabel = getZoneLabel(getExerciseZone(exercise));

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _pickExercise(exercise),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: isRecommended
                      ? const LinearGradient(
                      colors: [Color(0xFF6C5CE7), Color(0xFFA29BFE)])
                      : null,
                  color: isRecommended
                      ? null
                      : theme.colorScheme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isRecommended
                      ? Icons.auto_awesome_rounded
                      : (isBlocked
                      ? Icons.block_rounded
                      : Icons.fitness_center),
                  color: isRecommended
                      ? Colors.white
                      : (isBlocked
                      ? Colors.red
                      : theme.colorScheme.primary),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.name,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: isBlocked ? Colors.red : null,
                        decoration:
                        isBlocked ? TextDecoration.lineThrough : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (isBase)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6C5CE7)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'БАЗА · ${zoneLabel.toUpperCase()}',
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF6C5CE7),
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00B894)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'ИЗОЛЯЦИЯ',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF00B894),
                              ),
                            ),
                          ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            groups,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.6)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (isBlocked) ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Не рекомендуется при ваших ограничениях',
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.red,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                    if (isRecommended && !isBlocked) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6)),
                        child: Text('Аналог',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary)),
                      ),
                    ],
                  ],
                ),
              ),

              IconButton(
                icon: Icon(Icons.info_outline_rounded,
                    color: theme.colorScheme.primary, size: 22),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            ExerciseDetailScreen(exercise: exercise)),
                  );
                },
                tooltip: 'Детали упражнения',
              ),

              Icon(
                isBlocked
                    ? Icons.block_rounded
                    : Icons.chevron_right_rounded,
                color: isBlocked
                    ? Colors.red
                    : theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}