import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb; // 👈 НОВОЕ: ветка веба
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/user_profile.dart';
import '../../services/database_helper.dart';
import '../../services/fairy_reaction_service.dart';
import 'profile_edit_screen.dart';

class ProfilesScreen extends StatefulWidget {
  const ProfilesScreen({super.key});

  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  UserProfile? _profile;
  bool _loading = true;
  final ImagePicker _picker = ImagePicker();

  static const String _activeProfileIdKey = 'active_profile_id';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // ═══ АКТИВНЫЙ ПРОФИЛЬ ═══
  // Храним id активного профиля в SharedPreferences: логика «profiles.first»
  // хрупкая — при смене сортировки активным станет другой человек.
  Future<UserProfile?> _resolveActiveProfile(List<UserProfile> profiles) async {
    if (profiles.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getInt(_activeProfileIdKey);

    if (savedId != null) {
      final byId = profiles.where((pr) => pr.id == savedId).toList();
      if (byId.isNotEmpty) return byId.first;
    }
    // Fallback: старое поведение — первый по createdAt; запоминаем его
    await prefs.setInt(_activeProfileIdKey, profiles.first.id!);
    return profiles.first;
  }

  // ═══ ХЕШ ПРОФИЛЯ ═══
  // Тот же набор полей, что и в WorkoutScreen._computeProfileHash,
  // включая trainingWeekdays: сравниваем до/после редактирования,
  // чтобы триггерить «профиль изменён» только при реальной смене данных.
  String _computeProfileHash(UserProfile pr) {
    return [
      pr.gender, pr.age, pr.height, pr.weight, pr.level, pr.goal,
      pr.equipment, pr.daysPerWeek, pr.sessionMinutes,
      pr.trainingWeekdays.join(','),
      pr.focusAreas.join(','), pr.limitations.join(','),
    ].join('|');
  }

  Future<void> _loadProfile() async {
    setState(() => _loading = true);

    List<UserProfile> profiles;
    try {
      profiles = await DatabaseHelper.instance.getProfiles();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка загрузки профиля: $e'),
          action: SnackBarAction(label: 'Повторить', onPressed: _loadProfile),
        ),
      );
      return;
    }

    if (profiles.isEmpty) {
      for (int attempt = 0; attempt < 5; attempt++) {
        await Future.delayed(const Duration(milliseconds: 300));
        try {
          profiles = await DatabaseHelper.instance.getProfiles();
        } catch (_) {}
        if (profiles.isNotEmpty) break;
      }
    }

    if (!mounted) return;

    if (profiles.isEmpty) {
      setState(() {
        _profile = null;
        _loading = false;
      });
      await FairyReactionService().setActiveProfile(null, null);
      return;
    }

    final active = await _resolveActiveProfile(profiles);
    if (active == null) {
      setState(() {
        _profile = null;
        _loading = false;
      });
      return;
    }

    await FairyReactionService().setActiveProfile(
      active.id,
      active.name,
      gender: active.gender,
    );

    setState(() {
      _profile = active;
      _loading = false;
    });
  }

  // ═══ АВАТАР ═══
  // Форматы аватара в БД (avatarPath):
  //  1) "/path/to/file.jpg" — файл на устройстве (мобильное);
  //  2) "pref:avatar_..."   — ключ в SharedPreferences, значение — base64 (веб);
  //  3) "iVBORw0KGgo..."    — чистый base64 (легаси, обратная совместимость).
  bool _isFilePath(String? value) =>
      value != null && !value.startsWith('pref:') && value.startsWith('/');

  ImageProvider? _avatarImageProvider(String? avatarPath) {
    if (avatarPath == null || avatarPath.isEmpty) return null;
    if (avatarPath.startsWith('pref:')) return null; // веб-формат: грузим асинхронно
    if (_isFilePath(avatarPath)) {
      final file = File(avatarPath);
      if (file.existsSync()) return FileImage(file);
      return null; // файл удалён — покажем заглушку с инициалом
    }
    // Легаси: старый base64
    try {
      return MemoryImage(base64Decode(avatarPath));
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickAvatar() async {
    if (_profile == null) return;

    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );
    if (image == null) return;

    final bytes = await image.readAsBytes();
    if (!mounted) return; // пользователь мог уйти с экрана во время чтения

    String newRef;
    try {
      if (kIsWeb) {
        // ВЕБ: файловой системы нет — кладём base64 в SharedPreferences,
        // в профиль сохраняем ключ-ссылку "pref:..."
        final prefs = await SharedPreferences.getInstance();
        final key =
            'avatar_${_profile!.id}_${DateTime.now().millisecondsSinceEpoch}';
        await prefs.setString(key, base64Encode(bytes));
        newRef = 'pref:$key';
      } else {
        // МОБИЛЬНОЕ: файл в documents/avatars, в БД — путь
        final dir = await getApplicationDocumentsDirectory();
        final avatarsDir = Directory(p.join(dir.path, 'avatars'));
        if (!avatarsDir.existsSync()) avatarsDir.createSync(recursive: true);
        newRef = p.join(avatarsDir.path,
            'avatar_${_profile!.id}_${DateTime.now().millisecondsSinceEpoch}.jpg');
        await File(newRef).writeAsBytes(bytes);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Не удалось сохранить фото: $e')));
      }
      return;
    }

    // Чистим старый аватар: файл — удаляем файл, pref: — удаляем ключ.
    // Base64-легаси (без префикса) не трогаем.
    final oldPath = _profile!.avatarPath;
    if (oldPath != null) {
      try {
        if (_isFilePath(oldPath)) {
          final oldFile = File(oldPath);
          if (oldFile.existsSync()) oldFile.deleteSync();
        } else if (oldPath.startsWith('pref:')) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(oldPath.substring(5));
        }
      } catch (_) {}
    }

    final updatedProfile = _profile!.copyWith(avatarPath: newRef);
    await DatabaseHelper.instance.updateProfile(updatedProfile);

    if (mounted) {
      setState(() {
        _profile = updatedProfile;
      });
    }
  }

  // 👇 НОВОЕ: виджет аватара с поддержкой веб-формата "pref:..."
  Widget _buildAvatar(UserProfile profile) {
    final theme = Theme.of(context);
    final path = profile.avatarPath;
    const placeholderStyle = TextStyle(
      color: Color(0xFF6C5CE7),
      fontSize: 40,
      fontWeight: FontWeight.bold,
    );

    // ВЕБ: аватар хранится ключом в SharedPreferences — грузим асинхронно
    if (path != null && path.startsWith('pref:')) {
      return FutureBuilder<String?>(
        future: SharedPreferences.getInstance()
            .then((p) => p.getString(path.substring(5))),
        builder: (context, snap) {
          ImageProvider? provider;
          if (snap.hasData && snap.data != null) {
            try {
              provider = MemoryImage(base64Decode(snap.data!));
            } catch (_) {}
          }
          return CircleAvatar(
            radius: 50,
            backgroundColor:
            theme.colorScheme.primary.withValues(alpha: 0.1),
            backgroundImage: provider,
            child: provider == null
                ? Text(
              profile.name.isNotEmpty
                  ? profile.name[0].toUpperCase()
                  : '?',
              style: placeholderStyle.copyWith(
                  color: theme.colorScheme.primary),
            )
                : null,
          );
        },
      );
    }

    // Файл / base64-легаси — прежняя синхронная логика
    final provider = _avatarImageProvider(path);
    return CircleAvatar(
      radius: 50,
      backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
      backgroundImage: provider,
      child: provider == null
          ? Text(
        profile.name.isNotEmpty ? profile.name[0].toUpperCase() : '?',
        style: placeholderStyle.copyWith(
            color: theme.colorScheme.primary),
      )
          : null,
    );
  }

  Future<void> _openEditor() async {
    if (_profile == null) return;

    // Запоминаем хеш до редактирования
    final hashBefore = _computeProfileHash(_profile!);

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileEditScreen(profile: _profile),
      ),
    );

    if (result == true) {
      await _loadProfile();

      final profiles = await DatabaseHelper.instance.getProfiles();
      if (profiles.isEmpty) return;

      final updated = await _resolveActiveProfile(profiles);
      if (updated == null) return;

      await FairyReactionService().setActiveProfile(
        updated.id,
        updated.name,
        gender: updated.gender,
      );

      // Триггерим «профиль изменён» только при реальной смене
      // значимых для плана полей. Открыл-закрыл редактор без правок — фея молчит.
      // Основную подсказку об обновлении плана всё равно ведёт хеш
      // в WorkoutScreen._shouldSuggestPlanUpdate, здесь — страховочный пуш.
      if (_computeProfileHash(updated) != hashBefore) {
        FairyReactionService().trigger(
          'profile_changed_ask',
          nameOverride: updated.name,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Профиль'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _profile == null
          ? _buildEmptyState(context)
          : RefreshIndicator(
        onRefresh: _loadProfile,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildProfileCard(context, _profile!),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openEditor,
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Редактировать профиль'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primary.withValues(alpha: 0.15),
                    theme.colorScheme.primary.withValues(alpha: 0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(32),
              ),
              child: Icon(
                Icons.person_add_rounded,
                size: 60,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text('Нет профиля', style: theme.textTheme.displaySmall),
            const SizedBox(height: 8),
            Text(
              'Создайте профиль,\nчтобы начать тренировки',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ProfileEditScreen(),
                  ),
                );
                if (result == true) {
                  await _loadProfile();

                  // ⚠️ Событие: профиль СОЗДАН
                  final profiles = await DatabaseHelper.instance.getProfiles();
                  if (profiles.isNotEmpty && mounted) {
                    FairyReactionService().trigger(
                      'profile_created',
                      nameOverride: profiles.first.name,
                    );
                  }
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Создать профиль'),
            ),
          ],
        ),
      ),
    );
  }

  // 👇 Универсальное склонение для русского языка: 1 день, 2 дня, 5 дней
  String _plural(int n, String one, String few, String many) {
    final absN = n.abs();
    final mod10 = absN % 10;
    final mod100 = absN % 100;
    if (mod10 == 1 && mod100 != 11) return one;
    if (mod10 >= 2 && mod10 <= 4 && !(mod100 >= 12 && mod100 <= 14)) {
      return few;
    }
    return many;
  }

  String _daysWord(int n) => _plural(n, 'день', 'дня', 'дней');
  String _yearsWord(int n) => _plural(n, 'год', 'года', 'лет');

  Widget _buildProfileCard(BuildContext context, UserProfile profile) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            GestureDetector(
              onTap: _pickAvatar,
              child: _buildAvatar(profile), // 👈 ИЗМЕНЕНО: новый виджет аватара
            ),
            const SizedBox(height: 16),
            Text(
              profile.name,
              style: theme.textTheme.displaySmall,
            ),
            const SizedBox(height: 12),
            _infoRow(context, Icons.person_rounded, profile.genderLabel),
            _infoRow(
              context,
              Icons.cake_rounded,
              '${profile.age} ${_yearsWord(profile.age)}',
            ),
            _infoRow(context, Icons.flag_rounded, profile.goalLabel),
            _infoRow(context, Icons.fitness_center_rounded,
                profile.equipmentLabel),
            _infoRow(
              context,
              Icons.calendar_today_rounded,
              '${profile.daysPerWeek} ${_daysWord(profile.daysPerWeek)} в неделю',
            ),
            // Выбранные дни тренировок («Вт, Пт» или «Не выбрано»)
            _infoRow(context, Icons.event_available_rounded,
                profile.trainingWeekdaysLabel),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(BuildContext context, IconData icon, String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}