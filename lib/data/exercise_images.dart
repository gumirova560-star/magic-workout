import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/fairy_glow.dart';

// ═══════════════════════════════════════════════════════════════
// 1. ТОЧНОЕ СОВПАДЕНИЕ (Приоритет)
// Здесь только те упражнения, для которых УЖЕ есть картинки.
// Для всех остальных (которых тут нет) будет иконка гантели.
// ═══════════════════════════════════════════════════════════════
const Map<String, List<String>> kExactExerciseImages = {
  // ═══ ЯГОДИЦЫ ═══

  'Ягодичный мост': [
    'assets/fairy/fairy_bridge_1.png',
    'assets/fairy/fairy_bridge_2.png',
    'assets/fairy/fairy_bridge_3.png',
    'assets/fairy/fairy_bridge_4.png',
    'assets/fairy/fairy_bridge_5.png',
    'assets/fairy/fairy_bridge_6.png',
  ],
  'Ягодичный мост со штангой': ['assets/fairy/fairy_glute_bridge_barbell.png'],

  // ═══ НОГИ (ВЫПАДЫ И СТУЛЬЧИК) ═══
  'Выпады вперёд с гантелями': ['assets/fairy/fairy_lunge_backward.png'], // 👈 добавлено .png
  'Болгарский выпад': ['assets/fairy/fairy_bulgarian_lunge.png'],
  'Боковые выпады с гантелями': ['assets/fairy/fairy_lunges.png'],
  'Выпады назад с гантелями': ['assets/fairy/fairy_lunge_backward.png'],
  'Стульчик у стены': ['assets/fairy/fairy_wall_sit.png'],
  'Румынская тяга со штангой': ['assets/fairy/fairy_rdl.png'],
  'Зашагивания на платформу': ['assets/fairy/fairy_step_up.png'],
  'Bird Dog': ['assets/fairy/fairy_bird_dog.png'],
  // ═══ НОГИ (ПРИСЕДАНИЯ) ═══
  'Приседания с гантелями': ['assets/fairy/fairy_squats_dumbbell.png'],
  'Приседания со штангой': ['assets/fairy/fairy_squats.png'],
  'Приседания сумо': ['assets/fairy/fairy_sumo_squat.png'],
  'Приседания сумо с собственным весом': ['assets/fairy/fairy_sumo_bodyweight.png'],

  // ═══ КАРДИО ═══
  'Бег на месте с высоким подниманием колен': ['assets/fairy/fairy_high_knees.png'],
  'Скалолаз (Mountain Climbers)': ['assets/fairy/fairy_climbers.png'],
  'Скакалка': ['assets/fairy/fairy_jump_rope.png'],

  // ═══ ПРЕСС / СПИНА ═══
  'Скручивания': ['assets/fairy/fairy_crunches.png'],
  'Обратные скручивания': ['assets/fairy/fairy_crunches.png'],
  'Подъём ног лёжа': ['assets/fairy/fairy_leg_raises.png'],
  'Планка': ['assets/fairy/fairy_plank.png'],
  'Боковая планка': ['assets/fairy/fairy_side_plank.png'],      // упражнения
  'Лодочка': ['assets/fairy/fairy_superman.png'],

  // ═══ ГРУДЬ ═══
  'Отжимания от пола': [
    'assets/fairy/fairy_pushup_up.png',
    'assets/fairy/fairy_pushup_down.png',
  ],
  'Отжимания с широкой постановкой': [
    'assets/fairy/fairy_pushup_up.png',
    'assets/fairy/fairy_pushup_down.png',
  ],

  // ═══ ЙОГА ═══
  // 👇 Две фазы — виджет сам включит анимацию (медленный темп для йоги)
  'Кошка-корова': [
    'assets/fairy/yoga_cat.png',
    'assets/fairy/yoga_cow.png',
  ],
  'Поза сфинкса': ['assets/fairy/fairy_sphinx.png'],
  'Собака мордой вниз': ['assets/fairy/fairy_downdog.png'],
  'Поза воина I': ['assets/fairy/fairy_warrior_1.png'],
  'Поза воина II': ['assets/fairy/fairy_warrior_2.png'],
  'Поза бабочки': ['assets/fairy/fairy_butterfly.png'],
  'Поза лягушки': ['assets/fairy/fairy_frog.png'],
  'Поза верблюда': ['assets/fairy/fairy_camel.png'],
  'Поза лодки': ['assets/fairy/fairy_boat.png'],
  'Поза моста': ['assets/fairy/fairy_bridge_4.png'],
  'Боковая планка йога': ['assets/fairy/fairy_side_plank_yoga.png'],
  'Планка йога': ['assets/fairy/fairy_plank.png'],
  'Поза голубя': ['assets/fairy/fairy_pigeon.png'],
  'Поза ребёнка': ['assets/fairy/fairy_child.png'],
  'Поза трупа': ['assets/fairy/fairy_corpse.png'],
  'Поза горы': ['assets/fairy/fairy_mountain.png'],
  'Поза дерева': ['assets/fairy/fairy_tree.png'],
  'Скручивание сидя': ['assets/fairy/fairy_seated_twist.png'],
  'Поза кобры': ['assets/fairy/fairy_cobra.png'],
  'Наклон вперёд сидя': ['assets/fairy/fairy_seated_forward_fold.png'],
  'Наклон вперёд стоя': ['assets/fairy/fairy_standing_forward_fold.png'],
  'Поза бабочки лёжа': ['assets/fairy/fairy_reclined_butterfly.png'],
  'Ноги вверх на стене': ['assets/fairy/fairy_legs_up_wall.png'],
  'Поза вытянутого угла': ['assets/fairy/fairy_side_angle_2.png'],
};


// ═══════════════════════════════════════════════════════════════
// 2. СЛОВАРЬ ДЛЯ ЕЖЕДНЕВНЫХ ЧЕЛЛЕНДЖЕЙ (Используется по taskId)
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
  'high_knees_100': 'assets/fairy/fairy_high_knees.png',
  'jump_rope_100': 'assets/fairy/fairy_jump_rope.png',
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
  // Ищем ТОЛЬКО точное совпадение.
  if (kExactExerciseImages.containsKey(exerciseName)) {
    return kExactExerciseImages[exerciseName]!;
  }

  return [];
}

// ═══════════════════════════════════════════════════════════════
// 4. 👇 УНИВЕРСАЛЬНЫЙ ВИДЖЕТ (1 картинка — статично,
//    2 картинки — чередуются с анимацией)
// ═══════════════════════════════════════════════════════════════
class FairyExerciseImage extends StatefulWidget {
  final List<String> assets; // 1 или 2 картинки
  final double height;
  final Duration interval; // темп смены фаз

  const FairyExerciseImage({
    super.key,
    required this.assets,
    this.height = 180,
    this.interval = const Duration(milliseconds: 800),
  });

  @override
  State<FairyExerciseImage> createState() => _FairyExerciseImageState();
}

class _FairyExerciseImageState extends State<FairyExerciseImage> {
  Timer? _timer;
  int _index = 0;

  bool get _isAnimated => widget.assets.length > 1;

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (t) {
      if (mounted) {
        setState(() => _index = (_index + 1) % widget.assets.length);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (_isAnimated) _startTimer();
  }

  @override
  void didUpdateWidget(FairyExerciseImage old) {
    super.didUpdateWidget(old);
    // если список картинок сменился — сбрасываем и перезапускаем
    if (old.assets.join() != widget.assets.join()) {
      _index = 0;
      if (_isAnimated) {
        _startTimer();
      } else {
        _timer?.cancel();
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.assets.isEmpty) return const SizedBox.shrink();

    final path = widget.assets[_index.clamp(0, widget.assets.length - 1)];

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

// ═══════════════════════════════════════════════════════════════
// 5. ВИДЖЕТ ДЛЯ ЧЕЛЛЕНДЖЕЙ (С АНИМАЦИЕЙ)
// ═══════════════════════════════════════════════════════════════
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
      path = _isUp
          ? 'assets/fairy/fairy_pushup_up.png'
          : 'assets/fairy/fairy_pushup_down.png';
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
