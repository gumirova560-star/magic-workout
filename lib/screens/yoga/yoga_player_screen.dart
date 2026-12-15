import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/fairy_mood.dart';
import '../../data/exercise_images.dart'; // 👈 импорт картинок феи
import '../../models/stretch.dart';
import '../../models/yoga_session.dart';
import '../../models/workout_day.dart';
import '../../services/database_helper.dart';
import '../../services/fairy_reaction_service.dart';
import '../../services/energy_service.dart'; // 👈 ЭНЕРГИЯ ЗА ЙОГУ

class YogaPlayerScreen extends StatefulWidget {
  final YogaSession session;
  final int? profileId;

  const YogaPlayerScreen({
    super.key,
    required this.session,
    this.profileId,
  });

  @override
  State<YogaPlayerScreen> createState() => _YogaPlayerScreenState();
}

class _YogaPlayerScreenState extends State<YogaPlayerScreen> {
  List<YogaStep> _steps = [];
  Map<int, Stretch> _stretchMap = {};
  bool _loading = true;

  int _currentIndex = 0;
  int _remaining = 0;
  bool _playing = false;
  Timer? _timer;
  bool _finished = false;
  bool _saved = false;

  // ═══ Для сохранения ═══
  int? _workoutDayId;
  DateTime? _startedAt;

  @override
  void initState() {
    super.initState();
    _loadSteps();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadSteps() async {
    setState(() => _loading = true);
    final steps =
    await DatabaseHelper.instance.getYogaSteps(widget.session.id!);

    final map = <int, Stretch>{};
    for (final step in steps) {
      final st = await DatabaseHelper.instance.getStretchById(step.stretchId);
      if (st != null) map[step.stretchId] = st;
    }

    setState(() {
      _steps = steps;
      _stretchMap = map;
      _loading = false;
      if (steps.isNotEmpty) {
        _remaining = steps.first.durationSeconds;
      }
    });
  }

  // ═══════════════════════════════════════════════════════════
  //  СОХРАНЕНИЕ В WORKOUT DAY
  // ═══════════════════════════════════════════════════════════

  Future<int?> _getActiveProfileId() async {
    if (widget.profileId != null) return widget.profileId;
    final profiles = await DatabaseHelper.instance.getProfiles();
    return profiles.isNotEmpty ? profiles.first.id : null;
  }

  Future<void> _saveToHistory() async {
    if (_saved) return;
    _saved = true;

    try {
      final profileId = await _getActiveProfileId();
      if (profileId == null) return;

      final startedAt = _startedAt ??
          DateTime.now().subtract(
            Duration(seconds: widget.session.durationMinutes * 60),
          );
      final minutes = DateTime.now().difference(startedAt).inMinutes;

      final day = WorkoutDay(
        profileId: profileId,
        name: widget.session.name,
        type: 'yoga',
        date: DateTime.now(),
        status: 'completed',
        durationMinutes: minutes > 0 ? minutes : 1,
        startedAt: startedAt,
        completedAt: DateTime.now(),
      );

      _workoutDayId = await DatabaseHelper.instance.createWorkoutDay(day);

      // ═══ ЭНЕРГИЯ ЗА ЙОГУ: +15⚡ один раз в календарный день ═══
      await EnergyService.grantYogaBonus(profileId);

      // ═══ Реакция феи + уведомляем слушателей ═══
      await FairyReactionService().setActiveProfile(
        profileId,
        null,
      );

      FairyReactionService().trigger(
        'workout_completed',
        mood: FairyMood.party,
      );
    } catch (e) {
      debugPrint('❌ Ошибка сохранения йоги: $e');
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  ТАЙМЕР
  // ═══════════════════════════════════════════════════════════

  void _startTimer() {
    _timer?.cancel();
    setState(() => _playing = true);

    _startedAt ??= DateTime.now();

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remaining > 1) {
        setState(() => _remaining--);
      } else {
        _nextStep();
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _playing = false);
  }

  void _nextStep() {
    if (_currentIndex >= _steps.length - 1) {
      _timer?.cancel();
      setState(() {
        _playing = false;
        _finished = true;
      });
      _saveToHistory();
      return;
    }

    setState(() {
      _currentIndex++;
      _remaining = _steps[_currentIndex].durationSeconds;
    });
    _startTimer();
  }

  void _prevStep() {
    if (_currentIndex <= 0) return;
    _timer?.cancel();
    setState(() {
      _currentIndex--;
      _remaining = _steps[_currentIndex].durationSeconds;
      _playing = false;
    });
  }

  void _finishEarly() {
    _timer?.cancel();
    setState(() {
      _playing = false;
      _finished = true;
    });
    _saveToHistory();
  }

  String _format(int total) {
    final m = total ~/ 60;
    final s = total % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  // 👇 Картинка асаны внутри круга таймера (увеличенная)
  Widget _buildPoseImage(Stretch? stretch, Color color) {
    if (stretch != null) {
      final paths = getFairyImagesByExerciseName(stretch.name);
      if (paths.isNotEmpty) {
        return SizedBox(
          height: 120, // 👈 было 88 — увеличили размер картинки
          child: Transform.scale(
            scale: 1.15, // 👈 дополнительно приближаем фею
            child: FairyExerciseImage(
              assets: paths,
              height: 120,
              interval: const Duration(milliseconds: 1500),
            ),
          ),
        );
      }
    }
    return Icon(
      Icons.self_improvement_rounded,
      size: 48, // 👈 запасная иконка тоже крупнее
      color: color.withValues(alpha: 0.6),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  BUILD
  // ═══════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.session.name),
      ),
      body: SafeArea(
        top: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _steps.isEmpty
            ? _buildEmpty(context)
            : _finished
            ? _buildFinished(context)
            : LayoutBuilder(
          builder: (context, constraints) {
            // 👇 Защита от overflow на невысоких экранах / в вебе
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: IntrinsicHeight(
                  child: _buildPlayer(context, theme),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPlayer(BuildContext context, ThemeData theme) {
    final step = _steps[_currentIndex];
    final stretch = _stretchMap[step.stretchId];
    final total = step.durationSeconds;
    final progress = total > 0 ? (total - _remaining) / total : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '${_currentIndex + 1} / ${_steps.length}',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LinearProgressIndicator(
                  value: (_currentIndex + 1) / _steps.length,
                  backgroundColor:
                  theme.colorScheme.primary.withValues(alpha: 0.15),
                  color: theme.colorScheme.primary,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),

          const Spacer(),

          // ═══ Круговой таймер (увеличен, чтобы вместить большую картинку) ═══
          SizedBox(
            width: 230, // 👈 было 210
            height: 230,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 230,
                  height: 230,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 10,
                    backgroundColor:
                    theme.colorScheme.primary.withValues(alpha: 0.15),
                    color: theme.colorScheme.primary,
                    strokeCap: StrokeCap.round,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildPoseImage(stretch, theme.colorScheme.primary),
                    const SizedBox(height: 2),
                    Text(
                      _format(_remaining),
                      style: const TextStyle(
                        fontSize: 30, // 👈 было 34, чтобы всё влезало
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          if (stretch != null) ...[
            Text(
              stretch.name,
              style: theme.textTheme.displaySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '${stretch.durationLabel}${stretch.bothSides ? " · 2 стороны" : ""}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            if (step.notes != null && step.notes!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  step.notes!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],

          const Spacer(),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                onPressed: _currentIndex > 0 ? _prevStep : null,
                icon: const Icon(Icons.skip_previous_rounded, size: 34),
                color: _currentIndex > 0
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurface.withValues(alpha: 0.2),
              ),

              GestureDetector(
                onTap: _playing ? _pauseTimer : _startTimer,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6C5CE7), Color(0xFFA29BFE)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6C5CE7).withValues(alpha: 0.3),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Icon(
                    _playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ),

              IconButton(
                onPressed: _nextStep,
                icon: const Icon(Icons.skip_next_rounded, size: 34),
                color: theme.colorScheme.onSurface,
              ),
            ],
          ),

          const SizedBox(height: 8),

          TextButton.icon(
            onPressed: _finishEarly,
            icon: const Icon(Icons.stop_rounded),
            label: const Text('Завершить'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.self_improvement_rounded,
              size: 80,
              color: theme.colorScheme.primary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text('Сессия пуста', style: theme.textTheme.displaySmall),
            const SizedBox(height: 8),
            Text(
              'В этой практике ещё нет упражнений',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinished(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF00B894), Color(0xFF55EFC4)],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00B894).withValues(alpha: 0.3),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 64,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Практика завершена!',
              style: theme.textTheme.displaySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Отличная работа 🧘',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.done_rounded),
              label: const Text('Готово'),
            ),
          ],
        ),
      ),
    );
  }
}