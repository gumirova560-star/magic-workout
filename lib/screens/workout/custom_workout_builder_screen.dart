import 'package:flutter/material.dart';
import '../../models/exercise.dart';
import '../../models/user_profile.dart';
import '../../models/workout_day.dart';
import '../../models/workout_template.dart';
import '../../services/database_helper.dart';
import '../../services/workout_generator.dart';
import '../../services/energy_service.dart';
import '../../data/base_exercises.dart';

import 'widgets/exercise_card.dart';
import 'widgets/set_row.dart';
import 'workout_complete_screen.dart'; // 👈 ДОБАВЛЕН ИМПОРТ ЭКРАНА ЗАВЕРШЕНИЯ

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

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    final exs = await DatabaseHelper.instance.getExercises();
    setState(() {
      _allExercises = exs;
      _loadingCatalog = false;
    });
  }

  Future<void> _finishWorkout() async {
    if (_selectedExercises.isEmpty) return;

    // 👇 ПРОВЕРКА: Все ли подходы отмечены галочками?
    int totalSets = 0;
    int completedSets = 0;
    for (final sets in _setsData.values) {
      totalSets += sets.length;
      completedSets += sets.where((s) => s.completed).length;
    }

    if (completedSets < totalSets) {
      // Показываем диалог, как на обычной тренировке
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
      // Если всё отмечено — просто подтверждение
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Завершить тренировку?'),
          content: const Text('Все отмеченные подходы сохранятся в историю. Тренировка будет засчитана.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00B894)),
              child: const Text('Завершить'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    setState(() => _saving = true);

    // Создаем день со статусом 'completed'
    final newDay = await WorkoutGenerator.createCustomDay(
      widget.profile,
      _selectedExercises,
      _setsData,
      finishImmediately: true,
    );

    if (newDay != null && mounted) {
      // Начисляем энергию
      await EnergyService.addEnergy(
        profileId: widget.profile.id!,
        delta: 20,
        reason: 'workout_completed',
        refId: newDay.id,
      );

      // 👇 ПЕРЕХОДИМ НА ЭКРАН ПОЗДРАВЛЕНИЯ, как при обычной тренировке
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => WorkoutCompleteScreen(
            completedDay: newDay,
            exercisesCount: _selectedExercises.length,
            isWeekComplete: false, // Кастомная тренировка не закрывает неделю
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

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Что сделать с тренировкой?'),
        content: const Text('Вы можете сохранить её как шаблон или запланировать на сегодня.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'cancel'), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'template'), child: const Text('В шаблоны')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, 'day'), child: const Text('Запланировать')),
        ],
      ),
    );

    if (action == null || action == 'cancel') return;

    setState(() => _saving = true);

    if (action == 'template') {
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

          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Шаблон успешно сохранен!'), backgroundColor: Colors.green)
            );
          }
        } catch (e) {
          if (mounted) {
            setState(() => _saving = false);
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Ошибка сохранения: $e'), backgroundColor: Colors.red)
            );
          }
        }
      } else {
        setState(() => _saving = false);
      }
    } else if (action == 'day') {
      final newDay = await WorkoutGenerator.createCustomDay(
        widget.profile,
        _selectedExercises,
        _setsData,
        finishImmediately: false,
      );

      if (mounted) {
        if (newDay != null) {
          Navigator.pop(context, newDay);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ошибка при создании')));
          setState(() => _saving = false);
        }
      }
    }
  }

  void _showCatalog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        String search = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtered = _allExercises.where((e) => e.name.toLowerCase().contains(search.toLowerCase())).toList();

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
                    Expanded(
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final ex = filtered[i];
                          final isAdded = _selectedExercises.any((e) => e.id == ex.id);
                          return ListTile(
                            title: Text(ex.name),
                            subtitle: Text(ex.muscleGroups.join(', '), style: const TextStyle(fontSize: 12)),
                            trailing: IconButton(
                              icon: Icon(isAdded ? Icons.check_circle : Icons.add_circle_outline, color: isAdded ? Colors.green : Theme.of(context).colorScheme.primary),
                              onPressed: () {
                                setState(() {
                                  if (isAdded) {
                                    _selectedExercises.removeWhere((e) => e.id == ex.id);
                                    _setsData.remove(ex.id);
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

  Widget _buildDraftItem(int index) {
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
    );

    return ExerciseCard(
      item: dummyItem,
      ex: ex,
      index: index + 1,
      isViewMode: false,
      started: true,
      sets: sets,
      onSetChanged: (setIndex, data) {
        setState(() {
          sets[setIndex] = data;
        });
      },
      onSetComplete: () {},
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
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Должен остаться хотя бы один подход')));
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
      body: _selectedExercises.isEmpty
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
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _selectedExercises.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildDraftItem(i),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loadingCatalog ? null : _showCatalog,
        icon: _loadingCatalog ? const CircularProgressIndicator(color: Colors.white) : const Icon(Icons.add),
        label: const Text('Добавить упражнение'),
      ),
    );
  }
}