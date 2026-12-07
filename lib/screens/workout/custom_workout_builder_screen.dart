import 'package:flutter/material.dart';
import '../../models/exercise.dart';
import '../../models/user_profile.dart';
import '../../models/workout_day.dart';
import '../../models/workout_template.dart'; // 👈 ДОБАВЛЕН ИМПОРТ
import '../../services/database_helper.dart';
import '../../services/workout_generator.dart';

class CustomWorkoutBuilderScreen extends StatefulWidget {
  final UserProfile profile;
  const CustomWorkoutBuilderScreen({super.key, required this.profile});

  @override
  State<CustomWorkoutBuilderScreen> createState() => _CustomWorkoutBuilderScreenState();
}

class _CustomWorkoutBuilderScreenState extends State<CustomWorkoutBuilderScreen> {
  final List<Exercise> _selectedExercises = [];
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

  // 👇 ОБНОВЛЕННЫЙ МЕТОД СОХРАНЕНИЯ
  Future<void> _save() async {
    if (_selectedExercises.isEmpty) return;

    // Спрашиваем у пользователя: начать сейчас или сохранить в шаблоны?
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Что сделать с тренировкой?'),
        content: const Text('Вы можете начать её прямо сейчас или сохранить как шаблон для будущих тренировок.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Отмена')
          ),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'template'),
              child: const Text('В шаблоны')
          ),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, 'day'),
              child: const Text('Начать сегодня')
          ),
        ],
      ),
    );

    if (action == null || action == 'cancel') return;

    setState(() => _saving = true);

    if (action == 'template') {
      // Запрашиваем название шаблона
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
          // 1. Создаем сам шаблон
          final template = WorkoutTemplate(
            profileId: widget.profile.id!,
            name: name.trim(),
            type: 'strength',
            estimatedMinutes: widget.profile.sessionMinutes,
            isCustom: true,
          );

          final templateId = await DatabaseHelper.instance.saveTemplate(template);

          // 2. Сохраняем элементы (упражнения) шаблона
          for (int i = 0; i < _selectedExercises.length; i++) {
            final ex = _selectedExercises[i];
            final item = TemplateItem(
              templateId: templateId,
              itemType: 'exercise',
              itemId: ex.id!,
              order: 100 + i,
              sets: 3,
              reps: '15',
              restSeconds: 60,
              durationSeconds: 0,
            );
            await DatabaseHelper.instance.addTemplateItem(item);
          }

          if (mounted) {
            Navigator.pop(context); // Закрываем конструктор
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Шаблон успешно сохранен!'), backgroundColor: Colors.green)
            );
          }
        } catch (e) {
          if (mounted) {
            setState(() => _saving = false);
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Ошибка сохранения шаблона: $e'), backgroundColor: Colors.red)
            );
          }
        }
      } else {
        setState(() => _saving = false);
      }
    } else if (action == 'day') {
      // Создаем тренировку на сегодня
      final newDay = await WorkoutGenerator.createCustomDay(widget.profile, _selectedExercises);

      if (mounted) {
        if (newDay != null) {
          Navigator.pop(context, newDay); // Возвращаем созданный день на главный экран
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ошибка при создании тренировки')));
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
                                  } else {
                                    _selectedExercises.add(ex);
                                  }
                                });
                                setModalState(() {}); // Обновляем галочку в списке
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Свой день'),
        actions: [
          TextButton(
            onPressed: _selectedExercises.isEmpty || _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Сохранить', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ],
      ),
      body: _selectedExercises.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.fitness_center, size: 64, color: Colors.grey.withOpacity(0.5)),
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
        itemBuilder: (_, i) {
          final ex = _selectedExercises[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                child: Text('${i + 1}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
              ),
              title: Text(ex.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(ex.muscleGroups.join(', ')),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => setState(() => _selectedExercises.removeAt(i)),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loadingCatalog ? null : _showCatalog,
        icon: _loadingCatalog ? const CircularProgressIndicator(color: Colors.white) : const Icon(Icons.add),
        label: const Text('Добавить из каталога'),
      ),
    );
  }
}