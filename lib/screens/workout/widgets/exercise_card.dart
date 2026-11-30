import 'package:flutter/material.dart';
import '../../../models/exercise.dart';
import '../../../models/workout_day.dart';
import '../widgets/set_row.dart';
import '../../exercise/exercise_detail_screen.dart';

// 👇 ФРАЗЫ ДЛЯ СТАРЫХ УПРАЖНЕНИЙ (когда есть рекорд)
final List<String> _isolationPhrases = [
  'Можешь больше? Делай, но не переусердствуй! С верой в тебя, твоя Фея 🧚‍♀️',
  'Почувствуй жжение в мышце! С верой в тебя, твоя Фея 🧚‍♀️',
  'Главное — техника, а не вес. Сделай качественно! С верой в тебя, твоя Фея 🧚‍♀️',
  'Не гонись за весом, гонись за ощущениями. С верой в тебя, твоя Фея 🧚‍♀️',
  'Сожги эту мышцу! С верой в тебя, твоя Фея 🧚‍♀️',
  'Идеальная форма — залог результата. С верой в тебя, твоя Фея 🧚‍♀️',
];

class ExerciseCard extends StatelessWidget {
  final WorkoutExercise item;
  final Exercise ex;
  final int? circleIndex;
  final int? index;
  final bool isViewMode;
  final bool started;
  final List<SetData> sets;

  final double? lastWeight;
  final int? lastReps;

  final void Function(int index, SetData data) onSetChanged;
  final Function() onSetComplete;
  final bool allowComplete;
  final Function() onAddSet;
  final Function(int) onDeleteSet;
  final Function() onOpenMenu;
  final Function()? onQuickReplace;
  final Function(int) onTryAutoCollapse;

  final String? Function(Exercise) getBaseZone;
  final bool Function(Exercise) isBase;
  final String Function(String) groupLabel;
  final bool Function(Exercise) isCardio;
  final bool Function(String) isTimed;
  final int Function(Exercise) weightMode;
  final int? Function(String) parseReps;

  // 👇 НОВОЕ: паттерны для дома
  final bool isHome;
  final String Function(Exercise)? patternOf;

  // 👇 НОВОЕ: плашка «новое/старое» показывается раз на круг —
  // на первом упражнении круга. Приходит от родителя.
  final bool isFirstInCircle;

  const ExerciseCard({
    super.key,
    required this.item,
    required this.ex,
    this.circleIndex,
    this.index,
    required this.isViewMode,
    required this.started,
    required this.sets,
    required this.onSetChanged,
    required this.onSetComplete,
    this.allowComplete = true,
    required this.onAddSet,
    required this.onDeleteSet,
    required this.onOpenMenu,
    this.onQuickReplace,
    required this.onTryAutoCollapse,
    required this.getBaseZone,
    required this.isBase,
    required this.groupLabel,
    required this.isCardio,
    required this.isTimed,
    required this.weightMode,
    required this.parseReps,
    this.lastWeight,
    this.lastReps,
    // 👇 НОВОЕ
    this.isHome = false,
    this.patternOf,
    this.isFirstInCircle = false, // 👈 НОВОЕ
  });

  // 👇 НОВОЕ: лейблы паттернов для дома
  String _patternLabel(String pattern) {
    const map = {
      'push': 'ЖИМ',
      'pull': 'ТЯГА',
      'squat': 'ПРИСЕД',
      'hinge': 'МОСТИК / ТЯГА',
      'lunge': 'ВЫПАД',
      'core': 'КОР',
      'cardio': 'КАРДИО',
    };
    return map[pattern] ?? pattern.toUpperCase();
  }

  // 👇 НОВОЕ: для безвесовых (wMode == 0) убираем фразы про вес —
  // «не гонись за весом» и «техника, а не вес» им не подходят:
  // прогрессия идёт по повторам, поля веса нет вовсе.
  List<String> _phrasesFor(int wMode) {
    if (wMode == 0) {
      return _isolationPhrases.where((p) => !p.contains('вес')).toList();
    }
    return _isolationPhrases;
  }

  // 👇 НОВОЕ: иконка упражнения. В режиме просмотра — просто картинка.
  // В рабочем режиме — кнопка быстрой замены: тап по гантели открывает
  // ReplaceExerciseScreen сразу, без меню и выбора причины.
  // Маленький значок свапа в углу подсказывает, что тап здесь есть.
  Widget _buildIcon(BuildContext context) {
    final theme = Theme.of(context);
    final bool tappable = !isViewMode && onQuickReplace != null;

    final iconBox = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isCardio(ex)
              ? const [Color(0xFFE17055), Color(0xFFFAB1A0)]
              : const [Color(0xFF6C5CE7), Color(0xFFA29BFE)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        isCardio(ex)
            ? Icons.directions_run_rounded
            : Icons.fitness_center,
        color: Colors.white,
        size: 22,
      ),
    );

    if (!tappable) return iconBox;

    return InkWell(
      onTap: onQuickReplace,
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          iconBox,
          // 👇 Значок свапа в углу — видимый жест быстрой замены
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.swap_horiz_rounded,
                size: 12,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCardio = this.isCardio(ex);
    final isTimedEx = isTimed(ex.name);
    final wMode = weightMode(ex);
    final baseZone = getBaseZone(ex);
    final isThisBase = isBase(ex);
    final defaultReps = parseReps(item.reps);

    final List<int> setIndexesToShow;
    if (sets.isEmpty) {
      setIndexesToShow = [0];
    } else if (circleIndex != null) {
      setIndexesToShow =
      (circleIndex! < sets.length) ? [circleIndex!] : [0];
    } else {
      setIndexesToShow = List.generate(sets.length, (i) => i);
    }

    final bool hasHistory = lastWeight != null || lastReps != null;

    // 👇 НОВОЕ: плашки (баннер феи) — атрибут ТОЛЬКО первого круга.
    // circleIndex == 0 → круг 1, circleIndex 1/2 → круги 2–3 (чисто),
    // null → некруговой режим (тоже считаем одним кругом — показываем).
    final bool isFirstCircle = circleIndex == null || circleIndex == 0;

    // 👇 НОВОЕ: плашка «Новое упражнение / Прошлый раз».
    // ДОМ — на КАЖДОМ силовом упражнении круга 1 (не только на первом):
    // пользователь видит статус по каждому упражнению. Круги 2–3 — чисто.
    // ЗАЛ — как раньше: только изоляция круга 1.
    final bool showFairyBanner = isHome
        ? (!isCardio && isFirstCircle)
        : (!isThisBase && !isCardio && (circleIndex == null || circleIndex == 0));

    // 👇 НОВОЕ: фразы подбираются с учётом режима веса упражнения
    final phrases = _phrasesFor(wMode);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: isViewMode ? null : onOpenMenu,
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  if (index != null) ...[
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$index',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  // 👇 Гантель теперь кнопка быстрой замены (а не просто иконка)
                  _buildIcon(context),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ex.name,
                                style: theme.textTheme.headlineMedium,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (showFairyBanner) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: hasHistory
                                        ? Colors.amber.withValues(alpha: 0.08)
                                        : theme.colorScheme.primary
                                        .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: hasHistory
                                          ? Colors.amber.withValues(alpha: 0.3)
                                          : theme.colorScheme.primary
                                          .withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(hasHistory ? '🏆' : '✨',
                                              style:
                                              const TextStyle(fontSize: 14)),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              hasHistory
                                                  ? 'Прошлый раз: ${lastWeight != null ? "${lastWeight!.toStringAsFixed(lastWeight! % 1 == 0 ? 0 : 1)} кг" : ""}'
                                                  '${lastWeight != null && lastReps != null ? " × " : ""}'
                                                  '${lastReps != null ? "$lastReps ${isTimedEx ? "сек" : "повт."}" : ""}'
                                                  : 'Новое упражнение',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: hasHistory
                                                    ? Colors.amber[800]
                                                    : theme
                                                    .colorScheme.primary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (hasHistory) ...[
                                        const SizedBox(height: 6),
                                        // 👇 ИЗМЕНЕНО: фраза из отфильтрованного
                                        // списка phrases (без «весовых» фраз
                                        // для безвесовых упражнений)
                                        Text(
                                          phrases[(ex.name.hashCode
                                              .abs() +
                                              DateTime.now().day) %
                                              phrases.length],
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color:
                                            theme.colorScheme.primary,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                              if (!isCardio) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    // 👇 ИЗМЕНЕНО: чипы без Flexible и эллипсиса —
                                    // «ИЗОЛЯЦИЯ» / «БАЗА» / паттерн всегда
                                    // влезают целиком. При нехватке места
                                    // сокращается текст групп мышц (Expanded),
                                    // а не чип.
                                    if (isHome && patternOf != null) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF6C5CE7)
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                          BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          _patternLabel(patternOf!(ex)),
                                          style: const TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF6C5CE7),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          ex.muscleGroups
                                              .map((g) => groupLabel(g))
                                              .join(' + ')
                                              .toUpperCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            color: theme.colorScheme.onSurface
                                                .withValues(alpha: 0.5),
                                          ),
                                        ),
                                      ),
                                    ]
                                    // ЗАЛ: старая логика (БАЗА / ИЗОЛЯЦИЯ)
                                    else if (isThisBase)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF6C5CE7)
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                          BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'БАЗА - ${groupLabel(baseZone ?? '').toUpperCase()}',
                                          style: const TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF6C5CE7),
                                          ),
                                        ),
                                      )
                                    else ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF00B894)
                                                .withValues(alpha: 0.1),
                                            borderRadius:
                                            BorderRadius.circular(4),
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
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            ex.muscleGroups
                                                .map((g) => groupLabel(g))
                                                .join(' + ')
                                                .toUpperCase(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.5),
                                            ),
                                          ),
                                        ),
                                      ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        // 👇 ИЗМЕНЕНО: кнопка ↔ убрана — быстрая замена
                        // переехала на иконку гантели (_buildIcon выше).
                        // Освободившаяся ширина отходит названию.
                        IconButton(
                          icon: Icon(Icons.info_outline_rounded,
                              color: theme.colorScheme.primary, size: 22),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ExerciseDetailScreen(exercise: ex)),
                            );
                          },
                          tooltip: 'Детали упражнения',
                        ),
                      ],
                    ),
                  ),
                  if (!isViewMode)
                    Icon(Icons.more_vert_rounded,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.4)),
                ],
              ),
            ),
            if (ex.description.isNotEmpty && circleIndex == null) ...[
              const SizedBox(height: 10),
              Text(
                ex.description,
                style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 14),
            if (setIndexesToShow.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Нет подходов для отображения',
                    style: TextStyle(color: Colors.grey)),
              )
            else
              for (final i in setIndexesToShow)
                SetRow(
                  key: ValueKey('${item.id}_$i'),
                  setNumber: i + 1,
                  setIndex: i,
                  completed: sets.isNotEmpty && i < sets.length
                      ? sets[i].completed
                      : false,
                  initialWeight: sets.isNotEmpty && i < sets.length
                      ? sets[i].weight
                      : null,
                  initialReps: sets.isNotEmpty && i < sets.length
                      ? sets[i].reps ?? defaultReps
                      : defaultReps,
                  readOnly: isViewMode,
                  allowComplete: allowComplete,
                  isCardio: isCardio,
                  isTimed: isTimedEx,
                  hasWeight: wMode > 0,
                  optionalWeight: wMode == 1,
                  targetReps: item.reps,
                  onChanged: (index, data) {
                    if (item.id == null || isViewMode) return;
                    var updatedData = data;
                    if (data.completed &&
                        data.reps == null &&
                        defaultReps != null) {
                      updatedData = SetData(
                        weight: data.weight,
                        reps: defaultReps,
                        completed: data.completed,
                      );
                    }
                    onSetChanged(index, updatedData);
                    if (circleIndex != null && item.id != null) {
                      onTryAutoCollapse(circleIndex!);
                    }
                  },
                  onComplete: () {
                    onSetComplete();
                    if (circleIndex != null && item.id != null) {
                      onTryAutoCollapse(circleIndex!);
                    }
                  },
                  onDelete: circleIndex == null ? () => onDeleteSet(i) : null,
                ),
            if (!isViewMode && started && circleIndex == null && !isCardio)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onAddSet,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Добавить подход'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
// ═══ КОНЕЦ ФАЙЛА exercise_card.dart ═══
