import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart'; // 👈 НОВОЕ: для очистки ключей

import '../../services/database_helper.dart';
import '../../services/theme_service.dart';
import '../../services/fairy_reaction_service.dart'; // 👈 НОВОЕ: сброс феи при удалении
import '../../widgets/header_actions_row.dart'; // 👇 НОВОЕ: общий ряд кнопок в шапке
import '../achievements/achievements_screen.dart';
import '../profiles/profiles_screen.dart';
// 👇 ФИКС БАГА 5: живые счётчики из библиотек контента
// (экран лежит в lib/screens/.../ — два ../ поднимают до lib/)
import '../../data/exercises_data.dart';
import '../../data/stretches_data.dart';
import '../../data/yoga_data.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final mode = await ThemeService.loadThemeMode();
    setState(() {
      _themeMode = mode;
      _loading = false;
    });
  }

  Future<void> _changeTheme(ThemeMode mode) async {
    await ThemeService.saveThemeMode(mode);
    setState(() => _themeMode = mode);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Тема: ${ThemeService.getThemeModeLabel(mode)}')));
  }

  Future<void> _clearHistory() async {
    final profiles = await DatabaseHelper.instance.getProfiles();
    if (profiles.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Очистить историю?'),
        content: const Text('Завершённые тренировки будут удалены. Текущий план останется.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Очистить', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.deleteHistoryWorkoutDays(profiles.first.id!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('История очищена')));
  }


  Future<void> _deleteProfile() async {
    final profiles = await DatabaseHelper.instance.getProfiles();
    if (profiles.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить профиль?'),
        content: const Text('Профиль, тренировки и история будут удалены. Это действие нельзя отменить.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Удалить', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;

    for (final p in profiles) {
      await DatabaseHelper.instance.deleteProfile(p.id!);
    }

    // 👇 НОВОЕ: чистим SharedPreferences — стики («3 недели подряд»),
    // челленджи дня, прогресс, аватары (pref:-ключи) и активный профиль.
    // Тему не трогаем — она общая для приложения.
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().toList();
    for (final key in keys) {
      if (key == 'theme_mode') continue;
      await prefs.remove(key);
    }

    // Сбрасываем состояние феи — иначе она приветствует удалённого человека
    await FairyReactionService().setActiveProfile(null, null);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Профиль удалён')));
  }

  // 👇 ФИКС БАГА 5: все цифры считаются из библиотек вживую,
  // а не захардкожены — при изменении контента счётчики всегда верны
  void _showAbout() {
    final exercises = getExercisesData();
    // По уникальным названиям: Dead Bug, Bird Dog и Вакуум повторяются
    // в разных частях библиотеки — без дедупликации цифра была бы завышена
    final exerciseCount = exercises.map((e) => e.name).toSet().length;

    final stretches = getStretchesData();
    final stretchCount = stretches.where((s) => s.category == 'classic').length;
    final yogaPoses = stretches
        .where((s) => s.category == 'yoga' && s.muscleGroup != 'breathing')
        .length;
    final breathingCount = stretches.where((s) => s.muscleGroup == 'breathing').length;
    final warmupCount = stretches.where((s) => s.category == 'warmup').length;

    // Йога-сессии — из yoga_data.dart
    final yogaSessions = getYogaSessionsData().length;

    showAboutDialog(
      context: context,
      applicationName: 'Magic Workout',
      applicationVersion: '1.0.0',
      applicationIcon: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF6C5CE7), Color(0xFFA29BFE)]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.fitness_center, color: Colors.white, size: 32),
      ),
      children: [
        const SizedBox(height: 12),
        const Text('Magic Workout - Приложение для составления и ведения плана тренировок.',
            style: TextStyle(fontSize: 14)),
        const SizedBox(height: 12),
        Text(
          '• Упражнений: $exerciseCount\n'
              '• Растяжек: $stretchCount\n'
              '• Йога-поз: $yogaPoses\n'
              '• Йога-сессий: $yogaSessions\n'
              '• Дыхательных практик: $breathingCount\n'
              '• Разминочных движений: $warmupCount\n'
              '• Автоматический подбор плана',
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки'),
        // 👇 НОВОЕ: общий ряд кнопок — энергия, Сад Феи, Шпаргалка
        actions: const [
          HeaderActionsRow(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ═══ ПРОФИЛЬ ═══
          _sectionTitle(context, 'Профиль'),
          _buildCard(
            context,
            children: [
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: theme.colorScheme.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.person_rounded, color: theme.colorScheme.primary, size: 20),
                ),
                title: const Text('Мой профиль'),
                subtitle: const Text('Изменить личные данные'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilesScreen()));
                },
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ═══ ТЕМА ═══
          _sectionTitle(context, 'Оформление'),
          _buildCard(
            context,
            children: [
              RadioListTile<ThemeMode>(value: ThemeMode.system, groupValue: _themeMode, onChanged: (v) => _changeTheme(v!), title: const Text('Системная'), subtitle: const Text('Как в телефоне'), secondary: const Icon(Icons.brightness_auto_rounded)),
              RadioListTile<ThemeMode>(value: ThemeMode.light, groupValue: _themeMode, onChanged: (v) => _changeTheme(v!), title: const Text('Светлая'), secondary: const Icon(Icons.light_mode_rounded)),
              RadioListTile<ThemeMode>(value: ThemeMode.dark, groupValue: _themeMode, onChanged: (v) => _changeTheme(v!), title: const Text('Тёмная'), secondary: const Icon(Icons.dark_mode_rounded)),
            ],
          ),

          const SizedBox(height: 24),

          // ═══ АКТИВНОСТЬ ═══
          _sectionTitle(context, 'Активность'),
          _buildCard(
            context,
            children: [
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0xFFFFB800).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFB800), size: 20)),
                title: const Text('Мои достижения'),
                subtitle: const Text('Посмотреть заработанные бейджи'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () { Navigator.push(context, MaterialPageRoute(builder: (_) => const AchievementsScreen())); },
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ═══ ДАННЫЕ ═══
          _sectionTitle(context, 'Данные'),
          _buildCard(
            context,
            children: [
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0xFFFDCB6E).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.history_rounded, color: Color(0xFFFDCB6E), size: 20)),
                title: const Text('Очистить историю'),
                subtitle: const Text('Удалить завершённые тренировки'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _clearHistory,
              ),
              const Divider(height: 1),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: theme.colorScheme.error.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)), child: Icon(Icons.delete_forever_rounded, color: theme.colorScheme.error, size: 20)),
                title: const Text('Удалить профиль'),
                subtitle: const Text('Удалить профиль и все данные'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _deleteProfile,
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ═══ О ПРИЛОЖЕНИИ ═══
          _sectionTitle(context, 'О приложении'),
          _buildCard(
            context,
            children: [
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: theme.colorScheme.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)), child: Icon(Icons.info_outline_rounded, color: theme.colorScheme.primary, size: 20)),
                title: const Text('О приложении'),
                subtitle: const Text('Версия 1.0.0'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _showAbout,
              ),
            ],
          ),

          const SizedBox(height: 32),

          Center(
            child: Column(
              children: [
                Text('Magic Workout', style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
                const SizedBox(height: 4),
                Text('Версия 1.0.0', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(text.toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6))),
    );
  }

  Widget _buildCard(BuildContext context, {required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Material(color: Colors.transparent, child: Column(children: children)),
    );
  }
}
// ═══ КОНЕЦ ФАЙЛА settings_screen.dart ═══
