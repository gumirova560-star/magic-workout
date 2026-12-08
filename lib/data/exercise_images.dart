import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/fairy_glow.dart';

// ═══════════════════════════════════════════════════════════════
// 1. ТОЧНОЕ СОВПАДЕНИЕ (Приоритет)
// Сюда вписывай ТОЧНЫЕ названия упражнений из БД (base_exercises.dart).
// Если картинка одна — она статична. Если две — они анимируются.
// ═══════════════════════════════════════════════════════════════
const Map<String, List<String>> kExactExerciseImages = {
  // ═══ ЯГОДИЦЫ ═══
  'Ягодичный мост': ['assets/fairy/fairy_glute_bridge.png'],
  'Ягодичный мост со штангой': ['assets/fairy/fairy_glute_bridge.png'],
  'Хип-траст': ['assets/fairy/fairy_glute_bridge.png'],
  'Ягодичный мост на одной ноге': ['assets/fairy/fairy_glute_bridge.png'],
  'Ягодичный мост с резинкой (лёжа)': ['assets/fairy/fairy_glute_bridge.png'],
  'Реверанс-выпад': ['assets/fairy/fairy_lunges.png'],

  // ═══ НОГИ ═══
  'Приседания со штангой': ['assets/fairy/fairy_squats.png'],
  'Приседания с гантелями': ['assets/fairy/fairy_squats.png'],
  'Приседания сумо': ['assets/fairy/fairy_squats.png'],
  'Приседания сумо с собственным весом': ['assets/fairy/fairy_squats.png'],
  'Приседания с резинкой над коленями': ['assets/fairy/fairy_squats.png'],
  'Приседания плие': ['assets/fairy/fairy_squats.png'],
  'Приседания плие с резинкой': ['assets/fairy/fairy_squats.png'],
  'Приседания с паузой': ['assets/fairy/fairy_squats.png'],
  'Приседания на стул': ['assets/fairy/fairy_squats.png'],
  'Выпады вперёд с гантелями': ['assets/fairy/fairy_lunges.png'],
  'Болгарский выпад': ['assets/fairy/fairy_lunges.png'],
  'Боковые выпады с гантелями': ['assets/fairy/fairy_lunges.png'],
  'Выпады назад с гантелями': ['assets/fairy/fairy_lunges.png'],
  'Боковые выпады с собственным весом': ['assets/fairy/fairy_lunges.png'],
  'Обратные выпады с собственным весом': ['assets/fairy/fairy_lunges.png'],
  'Стульчик у стены': ['assets/fairy/fairy_wall_sit.png'], // Обновили на png

  // ═══ ПРЕСС ═══
  'Скручивания': ['assets/fairy/fairy_crunches.png'],
  'Скручивания с резинкой': ['assets/fairy/fairy_crunches.png'],
  'Обратные скручивания': ['assets/fairy/fairy_crunches.png'],
  'Подъём ног лёжа': ['assets/fairy/fairy_leg_raises.png'], // Новая фея
  'Планка': ['assets/fairy/fairy_plank.png'],
  'Боковая планка': ['assets/fairy/fairy_plank.png'],
  'Планка с подъемом руки': ['assets/fairy/fairy_plank.png'],
  'Боковая планка с подъемом таза': ['assets/fairy/fairy_plank.png'],
  'Обратная планка': ['assets/fairy/fairy_plank.png'],

  // ═══ ГРУДЬ ═══
  'Отжимания от пола': [
    'assets/fairy/fairy_pushup_up.png',
    'assets/fairy/fairy_pushup_down.png'
  ], // Две картинки для анимации
  'Отжимания с широкой постановкой': [
    'assets/fairy/fairy_pushup_up.png',
    'assets/fairy/fairy_pushup_down.png'
  ],

  // ═══ ДЛЯ ОСТАЛЬНЫХ (добавляй сюда пути, когда сгенерируешь) ═══
  // 'Жим штанги лёжа': ['assets/fairy/fairy_bench_press.png'],
};

// ═══════════════════════════════════════════════════════════════
// 2. СЛОВАРЬ ДЛЯ ЧЕЛЛЕНДЖЕЙ (Используется по taskId)
// ═══════════════════════════════════════════════════════════════
const Map<String, String> kExerciseImages = {
  'chair_30': 'assets/fairy/fairy_wall_sit.png',
  'plank_180': 'assets/fairy/fairy_plank.png',
  'mountain_climbers_80': 'assets/fairy/fairy_climbers.png',
  'squats_100': 'assets/fairy/fairy_squats.png',
  'crunches_100': 'assets/fairy/fairy_crunches.png',
  'side_lunges_60': 'assets/fairy/fairy_lunges.png',
  'glute_bridge_50': 'assets/fairy/fairy_glute_bridge.png',
  'leg_raises_50': 'assets/fairy/fairy_leg_raises.png',
};

const Map<String, String> kCircuitExerciseToTaskId = {
  'Приседания': 'squats_100',
  'Отжимания': 'pushups_50',
  'Скручивания': 'crunches_100',
  'Планка': 'plank_180',
  'Берпи': 'mountain_climbers_80',
};

// ═══════════════════════════════════════════════════════════════
// 3. ПОИСК КАРТИНОК ДЛЯ ЭКРАНА ДЕТАЛЕЙ
// ═══════════════════════════════════════════════════════════════
List<String> getFairyImagesByExerciseName(String exerciseName) {
  // 1. Сначала ищем ТОЧНОЕ совпадение
  if (kExactExerciseImages.containsKey(exerciseName)) {
    return kExactExerciseImages[exerciseName]!;
  }

  // 2. Если точного нет — ищем по ключевым словам (фолбэк)
  final lower = exerciseName.toLowerCase();

  if (lower.contains('присед')) return ['assets/fairy/fairy_squats.png'];
  if (lower.contains('отжима')) return ['assets/fairy/fairy_pushup_up.png', 'assets/fairy/fairy_pushup_down.png'];
  if (lower.contains('скручиван')) return ['assets/fairy/fairy_crunches.png'];
  if (lower.contains('скалолаз')) return ['assets/fairy/fairy_climbers.png'];
  if (lower.contains('выпад')) return ['assets/fairy/fairy_lunges.png'];
  if (lower.contains('планка')) return ['assets/fairy/fairy_plank.png'];
  if (lower.contains('стульчик')) return ['assets/fairy/fairy_wall_sit.png'];
  if (lower.contains('мостик') || lower.contains('мост')) return ['assets/fairy/fairy_glute_bridge.png'];
  if (lower.contains('подъем ног') || lower.contains('подъём ног')) return ['assets/fairy/fairy_leg_raises.png'];

  return []; // Если ничего не нашли
}

// 👇 ВИДЖЕТ ДЛЯ ЧЕЛЛЕНДЖЕЙ (С АНИМАЦИЕЙ)
class ExerciseImage extends StatefulWidget {
  final String taskId;
  final double height;

  const ExerciseImage({super.key, required this.taskId, this.height = 180});

  @override
  State<ExerciseImage> createState() => _ExerciseImageState();
}

class _ExerciseImageState extends State<ExerciseImage> {
  Timer? _timer;
  bool _isUp = true;

  @override
  void initState() {
    super.initState();
    if (widget.taskId == 'pushups_50') {
      _timer = Timer.periodic(const Duration(milliseconds: 800), (t) {
        if (mounted) setState(() => _isUp = !_isUp);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String? path;
    if (widget.taskId == 'pushups_50') {
      path = _isUp ? 'assets/fairy/fairy_pushup_up.png' : 'assets/fairy/fairy_pushup_down.png';
    } else {
      path = kExerciseImages[widget.taskId];
    }

    if (path == null) return const SizedBox.shrink();

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: GlowingFairy(
        key: ValueKey(path),
        asset: path,
        size: widget.height,
      ),
    );
  }
}