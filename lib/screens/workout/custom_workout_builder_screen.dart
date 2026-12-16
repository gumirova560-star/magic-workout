import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/exercise.dart';
import '../../models/user_profile.dart';
import '../../models/workout_day.dart';
import '../../models/workout_template.dart';
import '../../services/database_helper.dart';
import '../../services/workout_generator.dart';
import '../../services/energy_service.dart';
import '../../data/base_exercises.dart';
import '../../data/fairy_mood.dart';
import '../../services/fairy_reaction_service.dart';

import 'widgets/exercise_card.dart';
import 'widgets/set_row.dart';
import 'workout_complete_screen.dart';

class CustomWorkoutBuilderScreen extends StatefulWidget {
  final UserProfile profile;
  const CustomWorkoutBuilderScreen({super.key, required this.profile});

  @override
  State<CustomWorkoutBuilderScreen> createState() => _CustomWorkoutBuilderScreenState();
}

class _CustomWorkoutBuilderScreenState extends State<CustomWorkoutBuilderScreen> {
  final List<Exercise> _selectedExercises = [];
  final Map<int, List<SetData>> _setsData = {};
  bool _saving = false;
  List<Exercise> _allExercises = [];
  bool _loadingCatalog = true;

  // ═══ Таймер отдыха ═══
  int _globalRestSeconds = 60;
  Timer? _restTimer;
  int _restTimeLeft = 0;
  int _restTotalTime = 0;
  bool _isRestTimerRunning = false;
  bool _isRestTimerPaused = false;
  DateTime? _restEndsAt;

  // ═══ Блоки и круги ═══
  bool _hasBlocks = false;
  final Map<int, int> _blockByIndex = {};
  final Set<String> _collapsedCircles = {};

  @override
  void initState() {
    super.initState();
    _loadCatalog();
    _loadSavedRestTime();
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    final exs = await DatabaseHelper.instance.getExercises();
    if (!mounted) return;
    setState(() {
      _allExercises = exs;
      _loadingCatalog = false;
    });
  }

  Future<void> _loadSavedRestTime() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt('global_rest_seconds');
    if (saved != null && mounted) {
      setState(() => _globalRestSeconds = saved);
    }
  }

  bool get _hasBlockedSelected => _selectedExercises.any(
        (e) => exerciseBlockedByLimitations(e, widget.profile.limitations),
  );

  void _showBlockedWarning() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'В тренировке есть упражнения, противопоказанные при ваших ограничениях. Уберите их, чтобы продолжить.',
        ),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 3),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  ТАЙМЕР ОТДЫХА
  // ═══════════════════════════════════════════════════════════

  void _startRestTimer() {
    _restTimer?.cancel();
    setState(() {
      _restTotalTime = _globalRestSeconds;
      _restTimeLeft = _globalRestSeconds;
      _isRestTimerRunning = true;
      _isRestTimerPaused = false;
    });
    _restEndsAt = DateTime.now().add(Duration(seconds: _globalRestSeconds));
    _restTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tickRest());
  }

  void _tickRest() {
    if (!mounted || _isRestTimerPaused || _restEndsAt == null) return;
    final left = _restEndsAt!.difference(DateTime.now()).inSeconds;
    if (left <= 0) {
      _stopRestTimer();
    } else if (left != _restTimeLeft) {
      setState(() => _restTimeLeft = left);
    }
  }

  void _stopRestTimer() {
    _restTimer?.cancel();
    _restEndsAt = null;
    if (!mounted) return;
    setState(() {
      _isRestTimerRunning = false;
      _isRestTimerPaused = false;
    });
  }

  void _togglePauseRestTimer() {
    setState(() {
      if (_isRestTimerPaused) {
        _isRestTimerPaused = false;
        _restEndsAt = DateTime.now().add(Duration(seconds: _restTimeLeft));
      } else {
        _isRestTimerPaused = true;
        _restEndsAt = null;
      }
    });
  }

  void _showRestTimePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Время отдыха',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [30, 45, 60, 90, 120].map((sec) {
                return ChoiceChip(
                  label: Text('$sec сек'),
                  selected: _globalRestSeconds == sec,
                  onSelected: (_) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setInt('global_rest_seconds', sec);
                    if (mounted) setState(() => _globalRestSeconds = sec);
                    Navigator.pop(ctx);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopRestTimer(BuildContext context) {
    final theme = Theme.of(context);
    final progress = _restTotalTime > 0 ? _restTimeLeft / _restTotalTime : 0.0;
    final minutes = (_restTimeLeft / 60).floor();
    final seconds = _restTimeLeft % 60;
    final timeStr =
        '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _isRestTimerPaused
            ? const Color(0xFFFDCB6E)
            : theme.colorScheme.primary,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                _isRestTimerPaused
                    ? Icons.pause_circle_filled_rounded
                    : Icons.timer_rounded,
                color: Colors.white,
                size: 28,
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isRestTimerPaused ? 'Пауза' : 'Отдых',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    timeStr,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                icon: Icon(
                  _isRestTimerPaused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                  color: Colors.white,
                ),
                onPressed: _togglePauseRestTimer,
              ),
              TextButton(
                onPressed: _stopRestTimer,
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Пропустить',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.3),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  БЛОКИ И КРУГИ
  // ═══════════════════════════════════════════════════════════

  String _circleKey(int blockNum, int circleNum) => '${blockNum}_$circleNum';

  bool _isCircleCollapsed(int blockNum, int circleNum) =>
      _collapsedCircles.contains(_circleKey(blockNum, circleNum));

  void _toggleCircle(int blockNum, int circleNum) {
    final key = _circleKey(blockNum, circleNum);
    setState(() {
      if (_collapsedCircles.contains(key)) {
        _collapsedCircles.remove(key);
      } else {
        _collapsedCircles.add(key);
      }
    });
  }

  Map<int, int> _computeBlockDistribution() {
    final distribution = <int, int>{};

    final List<int> baseIndices = [];
    final List<int> isolationIndices = [];

    for (int i = 0; i < _selectedExercises.length; i++) {
      final ex = _selectedExercises[i];
      if (isCardioOf(ex)) continue;
      if (isBaseExercise(ex)) {
        baseIndices.add(i);
      } else {
        isolationIndices.add(i);
      }
    }

    if (baseIndices.isEmpty) {
      for (final idx in isolationIndices) {
        distribution[idx] = 1;
      }
      return distribution;
    }

    if (isolationIndices.isEmpty && baseIndices.length > 3) {
      for (int b = 0; b < baseIndices.length; b++) {
        distribution[baseIndices[b]] = (b ~/ 3) + 1;
      }
      return distribution;
    }

    final baseCount = baseIndices.length;
    final isoCount = isolationIndices.length;

    int isoPerBase = isoCount == 0 ? 0 : (isoCount / baseCount).ceil().clamp(1, 2);
    if (isoCount < baseCount) isoPerBase = 1;

    int isoIndex = 0;
    for (int b = 0; b < baseCount; b++) {
      final blockNum = b + 1;
      distribution[baseIndices[b]] = blockNum;

      final remainingBases = baseCount - b - 1;
      final remainingIso = isoCount - isoIndex;
      int maxForThisBlock = isoPerBase;

      if (remainingBases > 0) {
        final minForRest = remainingBases;
        maxForThisBlock = (remainingIso - minForRest).clamp(0, isoPerBase);
      } else {
        maxForThisBlock = remainingIso;
      }

      int taken = 0;
      while (taken < maxForThisBlock && isoIndex < isolationIndices.length) {
        distribution[isolationIndices[isoIndex]] = blockNum;
        isoIndex++;
        taken++;
      }
    }

    while (isoIndex < isolationIndices.length) {
      distribution[isolationIndices[isoIndex]] = baseCount;
      isoIndex++;
    }

    return distribution;
  }

  void _createBlocks() {
    if (_selectedExercises.isEmpty) return;
    final dist = _computeBlockDistribution();
    if (dist.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Нет подходящих упражнений для блоков (все кардио?)')),
      );
      return;
    }
    setState(() {
      _blockByIndex
        ..clear()
        ..addAll(dist);
      _hasBlocks = true;
      _collapsedCircles.clear();
    });
    final maxBlock =
    dist.values.isEmpty ? 0 : dist.values.reduce((a, b) => a > b ? a : b);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Сформировано блоков: $maxBlock')),
    );
  }

  void _resetBlocks() {
    setState(() {
      _blockByIndex.clear();
      _hasBlocks = false;
      _collapsedCircles.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Блоки сброшены')),
    );
  }

  int _totalInCircle(List<int> blockIndices, int circle) {
    int count = 0;
    for (final idx in blockIndices) {
      final ex = _selectedExercises[idx];
      final sets = _setsData[ex.id];
      if (sets != null && circle < sets.length) count++;
    }
    return count;
  }

  int _completedInCircle(List<int> blockIndices, int circle) {
    int count = 0;
    for (final idx in blockIndices) {
      final ex = _selectedExercises[idx];
      final sets = _setsData[ex.id];
      if (sets != null && circle < sets.length && sets[circle].completed) {
        count++;
      }
    }
    return count;
  }

  void _markCircleCompleted(List<int> blockIndices, int circle) {
    setState(() {
      for (final idx in blockIndices) {
        final ex = _selectedExercises[idx];
        final sets = _setsData[ex.id];
        if (sets != null && circle < sets.length) {
          sets[circle] = SetData(
            weight: sets[circle].weight,
            reps: sets[circle].reps,
            completed: true,
          );
        }
      }
    });
  }

  void _addCircleToBlock(List<int> blockIndices) {
    setState(() {
      for (final idx in blockIndices) {
        final ex = _selectedExercises[idx];
        final sets = _setsData[ex.id];
        if (sets != null && sets.length < 10) {
          sets.add(SetData(reps: 15, completed: false));
        }
      }
    });
  }

  // ═══════════════════════════════════════════════════════════
  //  СОХРАНЕНИЕ / ЗАВЕРШЕНИЕ
  // ═══════════════════════════════════════════════════════════

  Future<bool> _promptAndSaveTemplate() async {
    final nameController = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Название шаблона'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(hintText: 'Например: Грудь + Трицепс'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, nameController.text),
              child: const Text('Сохранить')
          ),
        ],
      ),
    );

    if (name != null && name.trim().isNotEmpty) {
      try {
        final template = WorkoutTemplate(
          profileId: widget.profile.id!,
          name: name.trim(),
          type: 'strength',
          estimatedMinutes: widget.profile.sessionMinutes,
          isCustom: true,
        );

        final templateId = await DatabaseHelper.instance.saveTemplate(template);

        for (int i = 0; i < _selectedExercises.length; i++) {
          final ex = _selectedExercises[i];
          final sets = _setsData[ex.id] ?? [];
          final item = TemplateItem(
            templateId: templateId,
            itemType: 'exercise',
            itemId: ex.id!,
            order: i + 1,
            sets: sets.length,
            reps: '15',
            restSeconds: 60,
          );
          await DatabaseHelper.instance.addTemplateItem(item);
        }
        return true;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Ошибка сохранения: $e'), backgroundColor: Colors.red)
          );
        }
      }
    }
    return false;
  }

  Future<void> _finishWorkout() async {
    if (_selectedExercises.isEmpty) return;

    if (_hasBlockedSelected) {
      _showBlockedWarning();
      return;
    }

    int totalSets = 0;
    int completedSets = 0;
    for (final sets in _setsData.values) {
      totalSets += sets.length;
      completedSets += sets.where((s) => s.completed).length;
    }

    if (completedSets < totalSets) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Тренировка не завершена'),
          content: Text('Вы выполнили $completedSets из $totalSets подходов.\n\nВсё равно завершить? Тренировка засчитается, но невыполненные подходы не сохранятся.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Продолжить')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE17055)),
              child: const Text('Завершить'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    } else {
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Завершить тренировку?'),
          content: const Text('Все отмеченные подходы сохранятся в историю. Тренировка будет засчитана.\n\nХотите сохранить её как шаблон, чтобы быстро возвращаться к ней в будущем?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'cancel'), child: const Text('Отмена')),
            TextButton(onPressed: () => Navigator.pop(ctx, 'finish'), child: const Text('Не сохранять')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, 'template'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00B894)),
              child: const Text('В шаблон'),
            ),
          ],
        ),
      );

      if (action == null || action == 'cancel') return;

      if (action == 'template') {
        final saved = await _promptAndSaveTemplate();
        if (!saved && mounted) return;
      }
    }

    setState(() => _saving = true);

    final newDay = await WorkoutGenerator.createCustomDay(
      widget.profile,
      _selectedExercises,
      _setsData,
      finishImmediately: true,
      blockNumbers: _hasBlocks ? _blockByIndex : null,
    );

    if (newDay != null && mounted) {
      FairyReactionService().trigger(
        'workout_completed',
        mood: FairyMood.party,
      );

      await EnergyService.addEnergy(
        profileId: widget.profile.id!,
        delta: 20,
        reason: 'workout_completed',
        refId: newDay.id,
      );

      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => WorkoutCompleteScreen(
            completedDay: newDay,
            exercisesCount: _selectedExercises.length,
            isWeekComplete: false,
            isCycleComplete: false,
            userName: widget.profile.name,
          ),
        ),
      );
    } else if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ошибка при завершении')));
    }
  }

  Future<void> _save() async {
    if (_selectedExercises.isEmpty) return;

    if (_hasBlockedSelected) {
      _showBlockedWarning();
      return;
    }

    setState(() => _saving = true);

    final success = await _promptAndSaveTemplate();

    if (mounted) {
      setState(() => _saving = false);
      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Шаблон успешно сохранен!'), backgroundColor: Colors.green)
        );
      }
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  КАТАЛОГ
  // ═══════════════════════════════════════════════════════════

  void _showCatalog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        String search = '';
        bool hideBlocked = false;
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtered = _allExercises
                .where((e) => e.name.toLowerCase().contains(search.toLowerCase()))
                .where((e) =>
            !hideBlocked ||
                !exerciseBlockedByLimitations(e, widget.profile.limitations))
                .toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.8,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              builder: (_, scrollController) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Поиск упражнения...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surface,
                        ),
                        onChanged: (v) => setModalState(() => search = v),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      title: const Text('Скрыть неподходящие',
                          style: TextStyle(fontSize: 14)),
                      value: hideBlocked,
                      onChanged: (v) => setModalState(() => hideBlocked = v),
                    ),
                    Expanded(
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final ex = filtered[i];
                          final isAdded = _selectedExercises.any((e) => e.id == ex.id);
                          final isBlocked = exerciseBlockedByLimitations(
                            ex,
                            widget.profile.limitations,
                          );
                          final isBase = isBaseExercise(ex);
                          final zoneLabel = getZoneLabel(getExerciseZone(ex));

                          return ListTile(
                            title: Text(
                              ex.name,
                              style: isBlocked
                                  ? const TextStyle(
                                color: Colors.red,
                                decoration: TextDecoration.lineThrough,
                              )
                                  : null,
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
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
                                        ex.muscleGroups.join(', '),
                                        style: const TextStyle(fontSize: 12),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                if (isBlocked) ...[
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Не рекомендуется при ваших ограничениях',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.red,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                isBlocked
                                    ? Icons.block_rounded
                                    : (isAdded
                                    ? Icons.check_circle
                                    : Icons.add_circle_outline),
                                color: isBlocked
                                    ? Colors.red
                                    : (isAdded
                                    ? Colors.green
                                    : Theme.of(context).colorScheme.primary),
                              ),
                              tooltip: isBlocked
                                  ? 'Противопоказано при ваших ограничениях'
                                  : null,
                              onPressed: isBlocked
                                  ? () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Упражнение противопоказано при ваших ограничениях',
                                    ),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                                  : () {
                                setState(() {
                                  if (isAdded) {
                                    _selectedExercises.removeWhere((e) => e.id == ex.id);
                                    _setsData.remove(ex.id);
                                    _blockByIndex.clear();
                                    _hasBlocks = false;
                                  } else {
                                    _selectedExercises.add(ex);
                                    _setsData[ex.id!] = [
                                      SetData(reps: 15, completed: false),
                                      SetData(reps: 15, completed: false),
                                      SetData(reps: 15, completed: false),
                                    ];
                                  }
                                });
                                setModalState(() {});
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  СПИСОК С БЛОКАМИ И КРУГАМИ
  // ═══════════════════════════════════════════════════════════

  List<Widget> _buildListChildren() {
    final children = <Widget>[];

    if (!_hasBlocks || _blockByIndex.isEmpty) {
      for (int i = 0; i < _selectedExercises.length; i++) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildDraftItem(i),
        ));
      }
      return children;
    }

    final groups = <int, List<int>>{};
    for (int i = 0; i < _selectedExercises.length; i++) {
      final b = _blockByIndex[i];
      if (b == null) continue;
      groups.putIfAbsent(b, () => []).add(i);
    }

    final sorted = groups.keys.toList()..sort();

    for (final b in sorted) {
      final indices = groups[b]!;

      int maxCircles = 0;
      for (final idx in indices) {
        final ex = _selectedExercises[idx];
        final sets = _setsData[ex.id];
        if (sets != null && sets.length > maxCircles) {
          maxCircles = sets.length;
        }
      }
      if (maxCircles == 0) maxCircles = 1;

      for (int circle = 0; circle < maxCircles; circle++) {
        final circleNum = circle + 1;
        final total = _totalInCircle(indices, circle);
        final completed = _completedInCircle(indices, circle);
        final isComplete = total > 0 && completed == total;
        final isCollapsed = _isCircleCollapsed(b, circleNum);

        children.add(_buildCircleHeader(
          blockNum: b,
          circleNum: circleNum,
          circleIndex: circle,
          total: total,
          completed: completed,
          isComplete: isComplete,
          isCollapsed: isCollapsed,
          onToggle: () => _toggleCircle(b, circleNum),
          onMarkCompleted: () {
            _markCircleCompleted(indices, circle);
            final key = _circleKey(b, circleNum);
            if (!_collapsedCircles.contains(key)) {
              setState(() => _collapsedCircles.add(key));
            }
          },
        ));

        if (!isCollapsed) {
          for (int localIdx = 0; localIdx < indices.length; localIdx++) {
            final idx = indices[localIdx];
            children.add(Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildDraftItem(
                idx,
                circleIndex: circle,
                isFirstInCircle: localIdx == 0,
              ),
            ));
          }
        }
      }

      children.add(Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 16),
        child: OutlinedButton.icon(
          onPressed: () => _addCircleToBlock(indices),
          icon: const Icon(Icons.add_circle_outline_rounded),
          label: Text('Добавить круг в Блок $b'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            side: const BorderSide(color: Color(0xFF6C5CE7), width: 2),
            foregroundColor: const Color(0xFF6C5CE7),
          ),
        ),
      ));
    }

    for (int i = 0; i < _selectedExercises.length; i++) {
      if (_blockByIndex.containsKey(i)) continue;
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _buildDraftItem(i),
      ));
    }

    return children;
  }

  Widget _buildCircleHeader({
    required int blockNum,
    required int circleNum,
    required int circleIndex,
    required int total,
    required int completed,
    required bool isComplete,
    required bool isCollapsed,
    required VoidCallback onToggle,
    required VoidCallback onMarkCompleted,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF00B894), Color(0xFF55EFC4)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    isComplete
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: Colors.white,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'БЛОК $blockNum — КРУГ $circleNum · $completed/$total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (!isComplete && total > 0)
                    TextButton(
                      onPressed: onMarkCompleted,
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.25),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Весь круг',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    isCollapsed
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDraftItem(
      int index, {
        int? circleIndex,
        bool isFirstInCircle = false,
      }) {
    final ex = _selectedExercises[index];
    final sets = _setsData[ex.id] ?? [];

    final dummyItem = WorkoutExercise(
      id: index,
      workoutDayId: 0,
      itemType: 'exercise',
      itemId: ex.id!,
      order: index + 1,
      sets: sets.length,
      reps: '15',
      restSeconds: 60,
      blockNumber: _hasBlocks ? _blockByIndex[index] : null,
    );

    return ExerciseCard(
      item: dummyItem,
      ex: ex,
      index: index + 1,
      circleIndex: circleIndex,
      isFirstInCircle: isFirstInCircle,
      isViewMode: false,
      started: true,
      sets: sets,
      onSetChanged: (setIndex, data) {
        setState(() {
          if (setIndex >= 0 && setIndex < sets.length) {
            sets[setIndex] = data;
          }
        });
      },
      onSetComplete: () => _startRestTimer(),
      allowComplete: true,
      onAddSet: () {
        setState(() {
          sets.add(SetData(reps: 15, completed: false));
        });
      },
      onDeleteSet: (setIndex) {
        if (sets.length > 1) {
          setState(() {
            sets.removeAt(setIndex);
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Должен остаться хотя бы один подход')));
        }
      },
      onOpenMenu: () {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Удалить упражнение?'),
            content: Text('Удалить «${ex.name}» из тренировки?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
              TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _selectedExercises.removeAt(index);
                      _setsData.remove(ex.id);
                      _blockByIndex.clear();
                      _hasBlocks = false;
                      _collapsedCircles.clear();
                    });
                  },
                  child: const Text('Удалить', style: TextStyle(color: Colors.red))
              ),
            ],
          ),
        );
      },
      onQuickReplace: () {},
      onTryAutoCollapse: (i) {},
      getBaseZone: getExerciseZone,
      isBase: isBaseExercise,
      groupLabel: getZoneLabel,
      isCardio: isCardioOf,
      isTimed: (name) => WorkoutGenerator.isTimedExercise(name),
      weightMode: weightModeFor,
      parseReps: (s) {
        final m = RegExp(r'(\d+)').firstMatch(s);
        return m != null ? int.tryParse(m.group(1)!) : null;
      },
      isHome: widget.profile.equipment == 'home',
      patternOf: (e) => WorkoutGenerator.patternOf(e),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Свой день'),
        actions: [
          IconButton(
            icon: const Icon(Icons.timer_rounded),
            tooltip: 'Время отдыха',
            onPressed: _showRestTimePicker,
          ),
          TextButton(
            onPressed: _selectedExercises.isEmpty || _saving ? null : _save,
            child: const Text('Сохранить'),
          ),
          TextButton(
            onPressed: _selectedExercises.isEmpty || _saving ? null : _finishWorkout,
            child: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text(
              'Завершить',
              style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF00B894)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isRestTimerRunning) _buildTopRestTimer(context),
          if (_selectedExercises.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _hasBlocks ? null : _createBlocks,
                      icon: const Icon(Icons.grid_view_rounded, size: 18),
                      label: Text(_hasBlocks ? 'Блоки созданы' : 'Создать блоки',
                          style: const TextStyle(fontSize: 13)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _hasBlocks ? _resetBlocks : null,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Сбросить',
                          style: TextStyle(fontSize: 13)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _selectedExercises.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.fitness_center, size: 64, color: Colors.grey.withValues(alpha: 0.5)),
                  const SizedBox(height: 16),
                  const Text('Пока нет упражнений', style: TextStyle(fontSize: 18, color: Colors.grey)),
                  const SizedBox(height: 8),
                  const Text('Добавьте упражнения из каталога', style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
                : ListView(
              padding: const EdgeInsets.all(16),
              children: _buildListChildren(),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loadingCatalog ? null : _showCatalog,
        icon: _loadingCatalog ? const CircularProgressIndicator(color: Colors.white) : const Icon(Icons.add),
        label: const Text('Добавить упражнение'),
      ),
    );
  }
}