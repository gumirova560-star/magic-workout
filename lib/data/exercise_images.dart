import 'package:flutter/material.dart';
import '../widgets/fairy_glow.dart'; // Общий виджет свечения: обводка + ореол на тёмной теме

// ═══════════════════════════════════════════════════════════════
// Картинки упражнений для экранов челленджей.
//
// Ключ — id из challenge_data.dart (kDailyChallenges).
// Значение — путь к ассету.
//
// Как добавить новую картинку:
//   1. Положи файл в assets/fairy/
//   2. Добавь строку ниже, продублировав id челленджа.
//   3. Проверь, что папка подключена в pubspec.yaml
//      (если папка подключена целиком — ничего больше не нужно).
//
// Если картинки для id нет — виджет покажет пустоту (SizedBox.shrink),
// экраны продолжат работать как раньше.
// ═══════════════════════════════════════════════════════════════
const Map<String, String> kExerciseImages = {
  // ═══ Статика ═══
  'chair_30': 'assets/fairy/fairy_wall_sit.webp',   // Стульчик у стены
  'plank_180': 'assets/fairy/fairy_plank.png',      // Планка

  // ═══ Накопительные ═══
  'mountain_climbers_80': 'assets/fairy/fairy_climbers.png',   // Скалолазы
  'squats_100': 'assets/fairy/fairy_squats.png',
  // 'pushups_50': 'assets/fairy/fairy_pushups.webp',
  'crunches_100': 'assets/fairy/fairy_crunches.png', // Скручивания (временно: поза «отдыха», в бэклоге перегенерация)
  'side_lunges_60': 'assets/fairy/fairy_lunges.png', // Боковые выпады (новая фея; файл переименуй из «присед без фона.png»)
};

// Для утреннего круга: имя упражнения -> id челленджа с той же картинкой.
// Если картинки нет — диалог покажет эмодзи, как раньше.
// Берпи заменили скалолазом — по духу самое близкое упражнение.
const Map<String, String> kCircuitExerciseToTaskId = {
  'Приседания': 'squats_100',
  'Отжимания': 'pushups_50',
  'Скручивания': 'crunches_100',
  'Планка': 'plank_180',
  'Берпи': 'mountain_climbers_80',
};

/// Виджет картинки упражнения. Показывает ассет по taskId,
/// а при отсутствии картинки ничего не занимает и не ломает разметку.
/// На тёмной теме картинка получает белую обводку и свечение
/// (как фея в пузырьке) — через общий GlowingFairy.
class ExerciseImage extends StatelessWidget {
  final String taskId;
  final double height;

  const ExerciseImage({super.key, required this.taskId, this.height = 180});

  @override
  Widget build(BuildContext context) {
    final path = kExerciseImages[taskId];
    if (path == null) return const SizedBox.shrink();

    // GlowingFairy сам решает: обводка и свечение на тёмной теме,
    // обычная картинка на светлой. errorBuilder внутри.
    return GlowingFairy(
      asset: path,
      size: height,
    );
  }
}
