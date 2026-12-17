import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/fairy_glow.dart';

// ═══════════════════════════════════════════════════════════════
// ЕДИНАЯ ТОЧКА СБОРКИ ПУТИ К АССЕТАМ ФЕЙ.
// При смене формата картинок (png -> webp -> ...) правится
// только эта строка. Имена файлов в картах хранятся без расширения.
// ═══════════════════════════════════════════════════════════════
String fairyAsset(String name) => 'assets/fairy/$name.webp';

// ═══════════════════════════════════════════════════════════════
// 1. ТОЧНОЕ СОВПАДЕНИЕ (Приоритет)
// Здесь только те упражнения, для которых УЖЕ есть картинки.
// Для всех остальных (которых тут нет) будет иконка гантели.
// ═══════════════════════════════════════════════════════════════
final Map<String, List<String>> kExactExerciseImages = {
  // ═══ ЯГОДИЦЫ ═══
  'Ягодичный мост': [
    fairyAsset('fairy_bridge_1'),
    fairyAsset('fairy_bridge_2'),
    fairyAsset('fairy_bridge_3'),
    fairyAsset('fairy_bridge_4'),
    fairyAsset('fairy_bridge_5'),
    fairyAsset('fairy_bridge_6'),
  ],
  'Ягодичный мост со штангой': [fairyAsset('fairy_glute_bridge_barbell')],
  'Ягодичный мост с резинкой (лёжа)': [
    fairyAsset('fairy_glute_bridge_band 1'),
    fairyAsset('fairy_glute_bridge_band 2'),
  ],
  'Ягодичный мост на одной ноге': [fairyAsset('fairy_single_leg_bridge')],
  'Румынская тяга на одной ноге с гантелью':
  [fairyAsset('fairy_single_leg_rdl')],

  // ═══ НОГИ (ВЫПАДЫ И СТУЛЬЧИК) ═══
  'Выпады вперёд с гантелями': [fairyAsset('fairy_lunge_backward')],
  'Болгарский выпад': [
    fairyAsset('fairy_bulgarian_lunge 1'),
    fairyAsset('fairy_bulgarian_lunge 2'),
    fairyAsset('fairy_bulgarian_lunge 3'),
    fairyAsset('fairy_bulgarian_lunge 4'),
  ],
  'Боковые выпады с гантелями': [fairyAsset('fairy_side_lunge_dumbbell')],
  'Боковые выпады с собственным весом': [fairyAsset('fairy_lunges')],
  'Выпады назад с гантелями': [fairyAsset('fairy_lunge_backward')],
  'Стульчик у стены': [fairyAsset('fairy_wall_sit')],
  'Румынская тяга со штангой': [fairyAsset('fairy_rdl')],
  'Зашагивания на платформу': [
    fairyAsset('fairy_step_up 1'),
    fairyAsset('fairy_step_up 2'),
    fairyAsset('fairy_step_up 3'),
    fairyAsset('fairy_step_up 4'),
  ],
  'Зашагивания на платформу с гантелями': [
    fairyAsset('fairy_step_up_dumbbell 1'),
    fairyAsset('fairy_step_up_dumbbell 2'),
    fairyAsset('fairy_step_up_dumbbell 3'),
    fairyAsset('fairy_step_up_dumbbell 4'),
  ],
  'Bird Dog': [fairyAsset('fairy_bird_dog')],
  'Dead Bug': [fairyAsset('fairy_dead_bug')],

  // ═══ НОГИ (ПРИСЕДАНИЯ) ═══
  'Приседания с гантелями': [
    fairyAsset('fairy_squats_dumbbell 1'),
    fairyAsset('fairy_squats_dumbbell 2'),
    fairyAsset('fairy_squats_dumbbell 3'),
    fairyAsset('fairy_squats_dumbbell 4'),
  ],
  'Приседание со штангой': [fairyAsset('fairy_barbell_squat')],
  'Приседания сумо': [fairyAsset('fairy_sumo_squat')],
  'Приседания с паузой': [fairyAsset('fairy_sumo_bodyweight')],
  'Приседания сумо с собственным весом': [
    fairyAsset('fairy_squats_1'),
    fairyAsset('fairy_squats_2'),
    fairyAsset('fairy_squats_3'),
    fairyAsset('fairy_squats_4'),
  ],
  'Приседания плие': [
    fairyAsset('fairy_plie_squat_down'), // нижняя точка
    fairyAsset('fairy_plie_squat_up'),
  ],

  // ═══ НОГИ (С РЕЗИНКОЙ) ═══
  'Отведение ноги в сторону и назад с резинкой': [
    fairyAsset('fairy_band_side_back_combined'),
  ],
  'Отведение ноги лежа на боку': [
    fairyAsset('fairy_side_lying_leg_raise 1'),
    fairyAsset('fairy_side_lying_leg_raise 2'),
    fairyAsset('fairy_side_lying_leg_raise 3'),
    fairyAsset('fairy_side_lying_leg_raise 4'),
  ],
  'Отведение ноги в сторону стоя': [
    fairyAsset('fairy_side_leg_raise_up 1'),
    fairyAsset('fairy_side_leg_raise_up 2'),
    fairyAsset('fairy_side_leg_raise_up 3'),
    fairyAsset('fairy_side_leg_raise_up 4'),
  ],
  'Жим ногами в тренажёре (Leg Press)': [fairyAsset('fairy_leg_press')],
  'Сведение ног в тренажёре': [fairyAsset('fairy_adduction')],
  'Разведение ног в тренажёре': [fairyAsset('fairy_abduction')],
  'Сгибание ног в тренажёре': [fairyAsset('fairy_leg_curl')],
  'Разгибание ног в тренажёре': [fairyAsset('fairy_leg_extension')],
  'Реверанс-выпад': [fairyAsset('fairy_curtsy_lunge')],
  'Разгибание бедра в тренажёре': [fairyAsset('fairy_hip_kickback')],
  'Отведение ноги назад в блоке': [fairyAsset('fairy_cable_kickback')],

  // ═══ КАРДИО ═══
  'Бег на месте с высоким подниманием колен': [fairyAsset('fairy_high_knees')],
  'Скалолаз (Mountain Climbers)': [fairyAsset('fairy_climbers')],
  'Скакалка': [fairyAsset('fairy_jump_rope')],

  // ═══ ПРЕСС / СПИНА ═══
  'Скручивания': [
    fairyAsset('fairy_crunches 1'),
    fairyAsset('fairy_crunches 2'),
    fairyAsset('fairy_crunches 3'),
    fairyAsset('fairy_crunches 4'),
  ],
  'Подъём ног лёжа': [fairyAsset('fairy_leg_raises')],
  'Планка': [fairyAsset('fairy_plank')],
  'Боковая планка': [fairyAsset('fairy_side_plank')],
  'Лодочка': [fairyAsset('fairy_superman')],
  'Ролик для пресса (Ab Wheel)': [fairyAsset('fairy_ab_wheel')],
  'Гиперэкстензия': [fairyAsset('fairy_hyperextension')],
  'Гиперэкстензия с весом': [fairyAsset('fairy_hyperextension_weight')],
  'Скручивание на фитболе': [fairyAsset('fairy_ball_crunch')],
  'Обратные скручивания с мячом': [fairyAsset('fairy_reverse_crunch_ball')],
  'Наклоны в сторону с гантелью': [fairyAsset('fairy_side_bend')],
  // ═══ ГРУДЬ ═══
  'Отжимания от пола': [
    fairyAsset('fairy_pushup_up'),
    fairyAsset('fairy_pushup_down'),
  ],
  'Отжимания с широкой постановкой': [
    fairyAsset('fairy_pushup_up'),
    fairyAsset('fairy_pushup_down'),
  ],
  'Сведение рук в тренажёре': [
    fairyAsset('fairy_pec_deck'),
  ],

  // ═══ ПЛЕЧИ ═══
  'Жим гантелей сидя': [
    fairyAsset('fairy_shoulder_press_up'),
    fairyAsset('fairy_shoulder_press_down'),
  ],
  'Разведения гантелей в стороны': [
    fairyAsset('fairy_lateral_raise_down'), // руки вдоль корпуса
    fairyAsset('fairy_lateral_raise_up'),   // руки на уровне плеч
  ],
  'Тяга гантели одной рукой': [
    fairyAsset('fairy_dumbbell_row_down'), // рука прямая, гантель внизу
    fairyAsset('fairy_dumbbell_row_up'),   // гантель у пояса
  ],
  'Подъём гантелей на бицепс': [
    fairyAsset('fairy_bicep_curl_down'), // руки вдоль корпуса
    fairyAsset('fairy_bicep_curl_up'),   // гантели у плеч
  ],
  'Разгибание рук на блоке': [fairyAsset('fairy_triceps_pushdown')],

  // ═══ ЙОГА ═══
  // 👇 Две фазы — виджет сам включит анимацию (медленный темп для йоги)
  'Кошка-корова': [
    fairyAsset('yoga_cat'),
    fairyAsset('yoga_cow'),
  ],
  'Поза сфинкса': [fairyAsset('fairy_sphinx')],
  'Собака мордой вниз': [fairyAsset('fairy_downdog')],
  'Поза воина I': [fairyAsset('fairy_warrior_1')],
  'Поза воина II': [fairyAsset('fairy_warrior_2')],
  'Поза бабочки': [fairyAsset('fairy_butterfly')],
  'Поза лягушки': [fairyAsset('fairy_frog')],
  'Поза верблюда': [fairyAsset('fairy_camel')],
  'Поза лодки': [fairyAsset('fairy_boat')],
  'Поза моста': [fairyAsset('fairy_bridge_4')],
  'Боковая планка йога': [fairyAsset('fairy_side_plank_yoga')],
  'Планка йога': [fairyAsset('fairy_plank')],
  'Поза голубя': [fairyAsset('fairy_pigeon')],
  'Поза ребёнка': [fairyAsset('fairy_child')],
  'Поза трупа': [fairyAsset('fairy_corpse')],
  'Поза горы': [fairyAsset('fairy_mountain')],
  'Поза дерева': [fairyAsset('fairy_tree')],
  'Скручивание сидя': [fairyAsset('fairy_seated_twist')],
  'Поза кобры': [fairyAsset('fairy_cobra')],
  'Наклон вперёд сидя': [fairyAsset('fairy_seated_forward_fold')],
  'Наклон вперёд стоя': [fairyAsset('fairy_standing_forward_fold')],
  'Поза бабочки лёжа': [fairyAsset('fairy_reclined_butterfly')],
  'Ноги вверх на стене': [fairyAsset('fairy_legs_up_wall')],
  'Поза вытянутого угла': [fairyAsset('fairy_side_angle_2')],
  'Поза ящерицы': [fairyAsset('fairy_lizard')],
  'Поза счастливого ребёнка': [fairyAsset('fairy_happy_baby')],
  'Поза героя': [fairyAsset('fairy_hero')],
};

// ═══════════════════════════════════════════════════════════════
// 2. СЛОВАРЬ ДЛЯ ЕЖЕДНЕВНЫХ ЧЕЛЛЕНДЖЕЙ (Используется по taskId)
// Теперь хранит СПИСКИ картинок: 1 картинка — статично,
// несколько — анимация, как в каталоге упражнений.
// ═══════════════════════════════════════════════════════════════
final Map<String, List<String>> kExerciseImages = {
  'chair_30': [fairyAsset('fairy_wall_sit')],
  'plank_180': [fairyAsset('fairy_plank')],
  'mountain_climbers_80': [fairyAsset('fairy_climbers')],
  'squats_100': [
    fairyAsset('fairy_squats_1'),
    fairyAsset('fairy_squats_2'),
    fairyAsset('fairy_squats_3'),
    fairyAsset('fairy_squats_4'),
  ],
  'crunches_100': [
    fairyAsset('fairy_crunches 1'),
    fairyAsset('fairy_crunches 2'),
    fairyAsset('fairy_crunches 3'),
    fairyAsset('fairy_crunches 4'),
  ],
  'side_lunges_60': [fairyAsset('fairy_lunges')],
  'glute_bridge_50': [fairyAsset('fairy_bridge_4')],
  'leg_raises_50': [fairyAsset('fairy_leg_raises')],
  'high_knees_100': [fairyAsset('fairy_high_knees')],
  'jump_rope_100': [fairyAsset('fairy_jump_rope')],
  'pushups_50': [
    fairyAsset('fairy_pushup_up'),
    fairyAsset('fairy_pushup_down'),
  ],
  'burpees_30': [fairyAsset('fairy_climbers')],
};

const Map<String, String> kCircuitExerciseToTaskId = {
  'Приседания': 'squats_100',
  'Отжимания': 'pushups_50',
  'Скручивания': 'crunches_100',
  'Планка': 'plank_180',
  'Скалолаз': 'mountain_climbers_80',
};

// ═══════════════════════════════════════════════════════════════
// 3. ПОИСК КАРТИНОК ДЛЯ ЭКРАНА ДЕТАЛЕЙ
// Только точное совпадение.
// ═══════════════════════════════════════════════════════════════
List<String> getFairyImagesByExerciseName(String exerciseName) {
  if (kExactExerciseImages.containsKey(exerciseName)) {
    return kExactExerciseImages[exerciseName]!;
  }
  return [];
}

// Удобный хелпер: первая картинка для миниатюры (или null)
String? getExerciseThumbAsset(String exerciseName) {
  final list = getFairyImagesByExerciseName(exerciseName);
  return list.isNotEmpty ? list.first : null;
}

// ═══════════════════════════════════════════════════════════════
// 3.1 МИНИАТЮРА ДЛЯ КАРТОЧЕК УПРАЖНЕНИЙ В СПИСКЕ
// Статичная (без анимации) — чтобы не плодить таймеры
// в длинных списках. Использует первый кадр.
// ═══════════════════════════════════════════════════════════════
class ExerciseThumb extends StatelessWidget {
  final String exerciseName;
  final double size;
  final Widget? fallback;
  final double radius;

  const ExerciseThumb({
    super.key,
    required this.exerciseName,
    this.size = 44,
    this.fallback,
    this.radius = 10,
  });

  @override
  Widget build(BuildContext context) {
    final asset = getExerciseThumbAsset(exerciseName);

    if (asset == null) {
      return fallback ?? Icon(Icons.fitness_center_rounded, size: size * 0.55);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: GlowingFairy(asset: asset, size: size),
    );
  }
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
  int _index = 0;

  List<String> get _assets => kExerciseImages[widget.taskId] ?? const <String>[];

  void _syncTimer() {
    _timer?.cancel();
    if (_assets.length > 1) {
      _timer = Timer.periodic(const Duration(milliseconds: 800), (t) {
        if (mounted) {
          setState(() => _index = (_index + 1) % _assets.length);
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(ExerciseImage old) {
    super.didUpdateWidget(old);
    if (old.taskId != widget.taskId) {
      _index = 0;
      _syncTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assets = _assets;
    if (assets.isEmpty) return const SizedBox.shrink();

    final path = assets[_index.clamp(0, assets.length - 1)];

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
// ═══ КОНЕЦ ФАЙЛА exercise_images.dart ═══