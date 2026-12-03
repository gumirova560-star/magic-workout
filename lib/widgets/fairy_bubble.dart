import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../data/fairy_mood.dart';
import '../data/fairy_phrases.dart';
import '../services/fairy_reaction_service.dart';
import '../services/database_helper.dart';

class FairyBubble extends StatefulWidget {
  final String screenKey;

  const FairyBubble({super.key, required this.screenKey});

  @override
  State<FairyBubble> createState() => _FairyBubbleState();
}

class _FairyBubbleState extends State<FairyBubble> {
  String _text = '';
  FairyMood _mood = FairyMood.happy;
  bool _visible = false;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _initFairy();
    FairyReactionService().addEventListener(_onFairyEvent);
  }

  @override
  void didUpdateWidget(covariant FairyBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.screenKey != widget.screenKey) {
      _hideTimer?.cancel();
      setState(() { _visible = false; _text = ''; });
      _initFairy();
    }
  }

  Future<void> _initFairy() async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    String name = 'друг';
    String? gender;
    int? profileId;

    try {
      await FairyReactionService().loadActiveProfile();
      name = FairyReactionService().profileName ?? 'друг';
      gender = FairyReactionService().profileGender;
      profileId = FairyReactionService().activeProfileId;
    } catch (_) {}

    if (FairyReactionService().takePending(_show)) return;

    if (widget.screenKey == 'workout' && profileId != null) {
      final allDays = await DatabaseHelper.instance.getWorkoutDays(
        profileId: profileId,
        limit: 100,
      );
      final hasMonthPlan = allDays.any((d) => d.weekNumber != null);

      if (!hasMonthPlan) {
        _show('Профиль готов, $name! 🎉 Составим план?', FairyMood.think);
        return;
      }
    }

    final phrases = FairyPhrases.forScreenWithMood(
      widget.screenKey, name: name, gender: gender,
    );

    if (phrases.isNotEmpty) {
      final randomIndex = DateTime.now().millisecondsSinceEpoch % phrases.length;
      final selected = phrases[randomIndex];
      _show(selected.text, selected.mood);
    }
  }

  void _show(String text, FairyMood mood) {
    if (!mounted) return;
    setState(() { _text = text; _mood = mood; _visible = true; });
    _scheduleHide();
  }

  void _onFairyEvent(String message, FairyMood mood) {
    if (!mounted) return;
    _show(message, mood);
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    FairyReactionService().removeEventListener(_onFairyEvent);
    super.dispose();
  }

  // ═══ ИЗМЕНЕНО: контур по силуэту + свечение, как у облачка ═══
  // Слои снизу вверх:
  // 1. размытая белая копия — мягкий ореол (аналог BoxShadow у рамки)
  // 2. N смещённых белых копий — плотный белый контур (аналог Border.all)
  // 3. сама фея
  Widget _outlinedSprite(String asset, {
    required double size,
    double outlineWidth = 1.5,
    double glowRadius = 10,
    int samples = 16,
  }) {
    const whiteFilter = ColorFilter.matrix([
      0, 0, 0, 0, 255, // R → белый
      0, 0, 0, 0, 255, // G → белый
      0, 0, 0, 0, 255, // B → белый
      0, 0, 0, 1, 0,   // альфа сохраняем
    ]);

    final base = Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 1. свечение: размытая белая копия силуэта
        ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: glowRadius,
            sigmaY: glowRadius,
          ),
          child: ColorFiltered(colorFilter: whiteFilter, child: base),
        ),
        // 2. контур: смещённые белые копии по кругу
        for (int i = 0; i < samples; i++)
          Transform.translate(
            offset: Offset(
              math.cos(2 * math.pi * i / samples) * outlineWidth,
              math.sin(2 * math.pi * i / samples) * outlineWidth,
            ),
            child: ColorFiltered(colorFilter: whiteFilter, child: base),
          ),
        // 3. оригинал
        base,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible || _text.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isYoga = widget.screenKey == 'yoga' || _mood == FairyMood.yoga;
    final isDark = theme.brightness == Brightness.dark;

    return Positioned(
      top: isYoga ? null : 100,
      bottom: isYoga ? 250 : null,
      right: 20,
      child: GestureDetector(
        onTap: () => setState(() => _visible = false),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                  if (isDark) ...[
                    const BoxShadow(color: Colors.white, blurRadius: 5, spreadRadius: -2),
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.6),
                      blurRadius: 10,
                      spreadRadius: -1,
                    ),
                  ],
                ],
                border: isDark
                    ? Border.all(color: Colors.white, width: 1.5)
                    : null,
              ),
              child: Text(
                _text,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // 👇 ИЗМЕНЕНО: фея 160 px (было 80), с контуром и свечением
            // на тёмной теме; на светлой — как раньше
            if (isDark)
              _outlinedSprite(
                _mood.asset,
                size: 160,
                outlineWidth: 1.5,
                glowRadius: 10,
              )
            else
              Image.asset(
                _mood.asset,
                width: 160,
                height: 160,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.auto_awesome,
                  size: 40,
                  color: Colors.purple,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
