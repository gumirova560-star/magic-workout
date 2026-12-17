import 'package:flutter/material.dart';
import '../../../models/exercise.dart';
import '../../../models/workout_day.dart';
import '../../../data/exercise_images.dart';
import '../widgets/set_row.dart';
import '../../exercise/exercise_detail_screen.dart';

final List<String> _isolationPhrases = [
  'Можешь больше? Делай, но не переусердствуй! С верой в тебя, твоя Фея 🧚‍♀️',
  'Почувствуй жжение в мышце! С верой в тебя, твоя Фея 🧚‍♀️',
  'Главное — техника, а не вес. Сделай качественно! С верой в тебя, твоя Фея 🧚‍♀️',
  'Не гонись за весом, гонись за техникой. С верой в тебя, твоя Фея 🧚‍♀️',
  'Сожги эту мышцу! С верой в тебя, твоя Фея 🧚‍♀️',
  'Идеальная техника — залог результата. С верой в тебя, твоя Фея 🧚‍♀️',
];

final List<String> _deloadPhrases = [
  'Неделя лёгкая — тело восстанавливается и растёт. С верой в тебя, твоя Фея 🧚‍♀️',
  'Сегодня меньше — и это правильно. Сила рождается на отдыхе, твоя Фея 🧚‍♀️',
  'Разгрузка — часть тренировок, а не пропуск. С верой в тебя, твоя Фея 🧚‍♀️',
  'Меньше повторов — глубже восстановление. Твоя Фея 🧚‍♀️',
  'Береги себя в эту неделю — впереди новый цикл. Твоя Фея 🧚‍♀️',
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

  final bool isHome;
  final String Function(Exercise)? patternOf;
  final bool isFirstInCircle;
  final bool isDeloadWeek;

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
    this.isHome = false,
    this.patternOf,
    this.isFirstInCircle = false,
    this.isDeloadWeek = false,
  });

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

  List<String> _phrasesFor(int wMode) {
    if (wMode == 0) {
      return _isolationPhrases.where((p) => !p.contains('вес')).toList();
    }
    return _isolationPhrases;
  }

  Widget _buildIcon(BuildContext context) {
    final theme = Theme.of(context);
    final bool tappable = !isViewMode && onQuickReplace != null;
    final hasFairy = getFairyImagesByExerciseName(ex.name).isNotEmpty;
    final accent = isCardio(ex)
        ? const Color(0xFFE17055)
        : const Color(0xFF6C5CE7);

    final Widget box;
    if (hasFairy) {
      box = Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.2)),
        ),
        child: ExerciseThumb(
          exerciseName: ex.name,
          size: 44,
          fallback: Icon(
            isCardio(ex)
                ? Icons.directions_run_rounded
                : Icons.fitness_center,
            color: accent,
            size: 22,
          ),
        ),
      );
    } else {
      box = Container(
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
    }

    if (!tappable) return box;

    return InkWell(
      onTap: onQuickReplace,
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          box,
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
    final primary = theme.colorScheme.primary;
    final isLight = theme.brightness == Brightness.light;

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
    final bool isFirstCircle = circleIndex == null || circleIndex == 0;

    final bool showFairyBanner = isHome
        ? (!isCardio && isFirstCircle)
        : (!isThisBase && !isCardio && (circleIndex == null || circleIndex == 0));

    final phrases = _phrasesFor(wMode);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: isLight ? 0.5 : null,
      shadowColor: isLight ? primary.withValues(alpha: 0.25) : null,
      color: isLight
          ? Color.alphaBlend(
        primary.withValues(alpha: 0.035),
        theme.colorScheme.surface,
      )
          : null,
      surfaceTintColor: isLight ? Colors.transparent : null,
      shape: isLight
          ? RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: primary.withValues(alpha: 0.16),
          width: 1,
        ),
      )
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (index != null) ...[
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$index',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    _buildIcon(context),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(12),
                    hoverColor: primary.withValues(alpha: 0.05),
                    splashColor: primary.withValues(alpha: 0.1),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ExerciseDetailScreen(exercise: ex),
                        ),
                      );
                    },
                    onLongPress: isViewMode ? null : onOpenMenu,
                    onSecondaryTap: isViewMode ? null : onOpenMenu,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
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
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: hasHistory && !isDeloadWeek
                                    ? Colors.amber.withValues(alpha: 0.08)
                                    : primary.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: hasHistory && !isDeloadWeek
                                      ? Colors.amber.withValues(alpha: 0.3)
                                      : primary.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        hasHistory && !isDeloadWeek
                                            ? '🏆'
                                            : '✨',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          hasHistory
                                              ? (isDeloadWeek
                                              ? 'Прошлый раз: ${lastWeight != null ? "${lastWeight!.toStringAsFixed(lastWeight! % 1 == 0 ? 0 : 1)} кг" : ""}'
                                              '${lastWeight != null && lastReps != null ? " × " : ""}'
                                              '${lastReps != null ? "$lastReps ${isTimedEx ? "сек" : "повт."}" : ""} — сегодня разгрузка, сделай легче'
                                              : 'Прошлый раз: ${lastWeight != null ? "${lastWeight!.toStringAsFixed(lastWeight! % 1 == 0 ? 0 : 1)} кг" : ""}'
                                              '${lastWeight != null && lastReps != null ? " × " : ""}'
                                              '${lastReps != null ? "$lastReps ${isTimedEx ? "сек" : "повт."}" : ""}')
                                              : 'Новое упражнение',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: hasHistory && !isDeloadWeek
                                                ? Colors.amber[800]
                                                : primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (hasHistory) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      isDeloadWeek
                                          ? _deloadPhrases[(ex.name.hashCode.abs() +
                                          DateTime.now().day) %
                                          _deloadPhrases.length]
                                          : phrases[(ex.name.hashCode.abs() +
                                          DateTime.now().day) %
                                          phrases.length],
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: primary,
                                        height: 1.25,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          if (!isCardio) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (isHome && patternOf != null) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6C5CE7)
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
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
                                ] else if (isThisBase)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6C5CE7)
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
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
                                        borderRadius: BorderRadius.circular(4),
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
                  ),
                ),
                if (!isViewMode)
                  IconButton(
                    tooltip: 'Меню упражнения',
                    padding: const EdgeInsets.only(left: 2),
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    visualDensity: VisualDensity.compact,
                    splashRadius: 18,
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                      size: 20,
                    ),
                    onPressed: onOpenMenu,
                  ),
              ],
            ),
            // 👇 ОПИСАНИЕ: было maxLines: 2 + ellipsis
            if (ex.description.isNotEmpty && circleIndex == null) ...[
              const SizedBox(height: 8),
              Text(
                ex.description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  height: 1.35,
                ),
                softWrap: true,
                maxLines: 6,
                overflow: TextOverflow.visible,
              ),
            ],
            const SizedBox(height: 12),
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