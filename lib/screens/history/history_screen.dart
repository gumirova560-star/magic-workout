import 'dart:typed_data';
import 'package:excel/excel.dart' hide Border; // 👈 Скрываем Border
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/user_profile.dart';
import '../../models/workout_day.dart';
import '../../services/database_helper.dart';
import '../../services/fairy_reaction_service.dart';
import '../../widgets/header_actions_row.dart';
import 'history_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  UserProfile? _activeProfile;
  List<WorkoutDay> _allHistory = [];
  List<WorkoutDay> _customWorkouts = []; // 👈 свои тренировки живут отдельно

  Map<String, Map<int, List<WorkoutDay>>> _groupedHistory = {};

  bool _loading = true;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _loadData();
    FairyReactionService().addWorkoutListener(_onWorkoutCompleted);
  }

  void _onWorkoutCompleted() { if (mounted) _loadData(); }

  @override
  void dispose() {
    FairyReactionService().removeWorkoutListener(_onWorkoutCompleted);
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    var profiles = await DatabaseHelper.instance.getProfiles();
    if (profiles.isEmpty) {
      if (!mounted) return;
      setState(() { _activeProfile = null; _allHistory = []; _customWorkouts = []; _loading = false; });
      return;
    }

    final active = profiles.first;
    final history = await DatabaseHelper.instance.getWorkoutDays(profileId: active.id!, limit: 500);

    final relevantHistory = history.where((w) => w.status == 'completed' || w.status == 'in_progress').toList();
    relevantHistory.sort((a, b) => a.date.compareTo(b.date));

    if (!mounted) return;
    setState(() {
      _activeProfile = active;
      _allHistory = relevantHistory;
      _applyFilter(_filter);
      _loading = false;
    });
  }

  int _extractNum(String s) => int.tryParse(s.replaceAll(RegExp(r'\D'), '')) ?? 0;

  /// Свои (внеплановые) тренировки: не привязаны к неделе плана.
  /// Если кастомные у тебя хранятся иначе (например, type != 'custom'),
  /// поправь только эту проверку — остальной код трогать не нужно.
  bool _isCustomWorkout(WorkoutDay d) {
    return (d.weekNumber == null || d.weekNumber == 0) || d.type == 'custom';
  }

  String _pluralWorkouts(int n) {
    if (n % 10 == 1 && n % 100 != 11) return 'тренировка';
    if (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14)) return 'тренировки';
    return 'тренировок';
  }

  void _applyFilter(String filter) {
    setState(() {
      _filter = filter;
      List<WorkoutDay> filtered;
      if (filter == 'all') {
        filtered = _allHistory;
      } else if (filter == 'completed') {
        filtered = _allHistory.where((w) => w.status == 'completed').toList();
      } else {
        filtered = _allHistory.where((w) => w.status == 'in_progress').toList();
      }

      // 👇 1) Свои тренировки — в отдельный список, свежие сверху
      final custom = filtered.where(_isCustomWorkout).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      // 👇 2) Плановые группируем как раньше, но без кастомных
      final plan = filtered.where((d) => !_isCustomWorkout(d)).toList();

      final Map<String, Map<int, List<WorkoutDay>>> grouped = {};

      for (final day in plan) {
        final cycle = day.cycleNumber ?? 1;
        final week = day.weekNumber ?? 1;
        final cycleKey = 'Цикл $cycle';

        grouped.putIfAbsent(cycleKey, () => {});
        grouped[cycleKey]!.putIfAbsent(week, () => []);
        grouped[cycleKey]![week]!.add(day);
      }

      final sortedGrouped = <String, Map<int, List<WorkoutDay>>>{};
      final cycleKeys = grouped.keys.toList()..sort((a, b) => _extractNum(b).compareTo(_extractNum(a)));

      for (final ck in cycleKeys) {
        final weeks = grouped[ck]!;
        final sortedWeeks = <int, List<WorkoutDay>>{};
        final weekKeys = weeks.keys.toList()..sort((a, b) => b.compareTo(a));

        for (final wk in weekKeys) {
          sortedWeeks[wk] = weeks[wk]!.reversed.toList();
        }
        sortedGrouped[ck] = sortedWeeks;
      }

      _groupedHistory = sortedGrouped;
      _customWorkouts = custom;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_activeProfile == null) return _buildNoProfileState(context);

    final hasCustom = _customWorkouts.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('История'),
        actions: [
          const HeaderActionsRow(),
          IconButton(icon: const Icon(Icons.share_rounded), onPressed: _allHistory.isEmpty ? null : _exportToExcel),
          IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: _allHistory.isEmpty ? null : _clearHistory),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                _buildFilterChip('all', 'Все', Icons.all_inclusive_rounded),
                const SizedBox(width: 8),
                _buildFilterChip('completed', 'Завершены', Icons.check_rounded),
                const SizedBox(width: 8),
                _buildFilterChip('in_progress', 'В процессе', Icons.hourglass_bottom_rounded),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadData,
              child: (_groupedHistory.isEmpty && !hasCustom)
                  ? _buildEmptyState(context)
                  : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _groupedHistory.keys.length + (hasCustom ? 1 : 0),
                itemBuilder: (context, index) {
                  final customOffset = hasCustom ? 1 : 0;

                  // 👇 Секция «Свои тренировки» — всегда первой
                  if (index == 0 && customOffset == 1) {
                    return _buildCustomGroup(context, _customWorkouts);
                  }

                  final cycleIndex = index - customOffset;
                  final cycleKey = _groupedHistory.keys.elementAt(cycleIndex);
                  final weeks = _groupedHistory[cycleKey]!;
                  return _buildCycleGroup(context, cycleKey, weeks);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomGroup(BuildContext context, List<WorkoutDay> workouts) {
    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      shadowColor: const Color(0xFF00B894).withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF00B894), Color(0xFF55E6C1)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: false,
            iconColor: Colors.white,
            collapsedIconColor: Colors.white,
            shape: const Border(),
            collapsedShape: const Border(),
            childrenPadding: const EdgeInsets.only(bottom: 12),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
              child: const Icon(Icons.edit_note_rounded, color: Colors.white, size: 20),
            ),
            title: const Text(
              'СВОИ ТРЕНИРОВКИ',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Colors.white, letterSpacing: 1.2),
            ),
            subtitle: Text(
              '${workouts.length} ${_pluralWorkouts(workouts.length)}',
              style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
            ),
            children: workouts.map((d) => _buildHistoryCard(context, d)).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildCycleGroup(BuildContext context, String cycleKey, Map<int, List<WorkoutDay>> weeks) {
    final totalDays = weeks.values.expand((e) => e).length;
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      shadowColor: const Color(0xFF6C5CE7).withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF6C5CE7), Color(0xFFA29BFE)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            iconColor: Colors.white,
            collapsedIconColor: Colors.white,
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
              child: const Icon(Icons.fitness_center, color: Colors.white, size: 20),
            ),
            title: Text(
              cycleKey.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Colors.white, letterSpacing: 1.2),
            ),
            subtitle: Text(
              '$totalDays ${_pluralWorkouts(totalDays)}',
              style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
            ),
            initiallyExpanded: false,
            shape: const Border(),
            collapsedShape: const Border(),
            childrenPadding: const EdgeInsets.only(bottom: 12),
            children: weeks.entries.map((wEntry) {
              final weekNum = wEntry.key;
              final days = wEntry.value;

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                elevation: 0,
                // 👇 Эффект стекла
                color: Colors.white.withValues(alpha: 0.15),
                // 👇 Обрезка краев
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: ExpansionTile(
                  backgroundColor: Colors.transparent,
                  collapsedBackgroundColor: Colors.transparent,
                  // 👇 Скругленные углы
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  title: Text(
                      'Неделя $weekNum',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white)
                  ),
                  subtitle: Text(
                      '${days.length} ${_pluralWorkouts(days.length)}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)
                  ),
                  initiallyExpanded: false,
                  iconColor: Colors.white,
                  collapsedIconColor: Colors.white,
                  children: days.map((d) => _buildHistoryCard(context, d)).toList(),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label, IconData icon) {
    final isActive = _filter == value;
    final theme = Theme.of(context);
    return FilterChip(
      selected: isActive,
      onSelected: (_) => _applyFilter(value),
      avatar: Icon(icon, size: 16, color: isActive ? Colors.white : theme.colorScheme.onSurface),
      label: Text(label),
      labelStyle: TextStyle(color: isActive ? Colors.white : theme.colorScheme.onSurface, fontWeight: FontWeight.w600),
      selectedColor: theme.colorScheme.primary,
      backgroundColor: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isActive ? Colors.transparent : theme.colorScheme.onSurface.withValues(alpha: 0.2))),
      showCheckmark: false,
    );
  }

  Widget _buildHistoryCard(BuildContext context, WorkoutDay workout) {
    final isCompleted = workout.status == 'completed';
    final color = isCompleted ? const Color(0xFF00B894) : const Color(0xFFE17055);
    final icon = isCompleted ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded;
    final statusText = isCompleted ? 'Завершена' : 'В процессе';

    return ListTile(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryDetailScreen(workout: workout))),
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
      title: Text(workout.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(
        '${workout.date.day}.${workout.date.month}.${workout.date.year} · $statusText',
        style: const TextStyle(color: Colors.white70, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
    );
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Очистить историю?'),
        content: const Text('Все завершённые и текущие тренировки будут удалены. Плановые дни останутся.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Очистить', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;

    if (_activeProfile?.id != null) {
      await DatabaseHelper.instance.deleteHistoryWorkoutDays(_activeProfile!.id!);
    }

    if (!mounted) return;
    _loadData();
  }

  Future<void> _exportToExcel() async {
    if (_activeProfile == null || _allHistory.isEmpty) return;
    try {
      var excel = Excel.createExcel();
      Sheet sheetObject = excel['История тренировок'];
      sheetObject.appendRow([TextCellValue('Дата'), TextCellValue('Название'), TextCellValue('Тип'), TextCellValue('Минуты'), TextCellValue('Статус')]);
      for (var day in _allHistory) {
        sheetObject.appendRow([
          TextCellValue('${day.date.day}.${day.date.month}.${day.date.year}'), TextCellValue(day.name),
          TextCellValue(day.type == 'yoga' ? 'Йога' : 'Силовая'), IntCellValue(day.durationMinutes ?? 0),
          TextCellValue(day.status == 'completed' ? 'Завершена' : 'В процессе'),
        ]);
      }
      final bytes = excel.save();
      if (bytes != null) {
        final file = XFile.fromData(Uint8List.fromList(bytes), name: 'History_${_activeProfile!.name}.xlsx', mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        if (!mounted) return;
        await Share.shareXFiles([file], text: 'Моя история тренировок (${_activeProfile!.name})');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка экспорта: $e')));
    }
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_rounded, size: 80, color: theme.colorScheme.primary.withValues(alpha: 0.3)),
            const SizedBox(height: 24),
            Text('Пока нет тренировок', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text('Завершите первую тренировку,\nчтобы она появилась здесь.', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
          ],
        ),
      ),
    );
  }

  Widget _buildNoProfileState(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person_add_rounded, size: 80, color: theme.colorScheme.primary.withValues(alpha: 0.5)),
              const SizedBox(height: 24),
              Text('Нет профиля', style: theme.textTheme.displaySmall),
              const SizedBox(height: 8),
              Text('Создайте профиль во вкладке «Профиль»', textAlign: TextAlign.center, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
            ],
          ),
        ),
      ),
    );
  }
}
