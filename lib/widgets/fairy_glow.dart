import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';

/// Фея с белой обводкой по силуэту и мягким свечением.
/// На тёмной теме — контур + ореол, на светлой — обычная картинка.
/// Используется и пузырьком, и карточкой/экраном челленджа,
/// чтобы свечение выглядело одинаково во всех местах.
class GlowingFairy extends StatelessWidget {
  final String asset;
  final double size;
  final double outlineWidth;
  final double glowRadius;

  const GlowingFairy({
    super.key,
    required this.asset,
    required this.size,
    this.outlineWidth = 1.5,
    this.glowRadius = 10,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!isDark) {
      return Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
        const Icon(Icons.auto_awesome, size: 40, color: Colors.purple),
      );
    }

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
        for (int i = 0; i < 16; i++)
          Transform.translate(
            offset: Offset(
              math.cos(2 * math.pi * i / 16) * outlineWidth,
              math.sin(2 * math.pi * i / 16) * outlineWidth,
            ),
            child: ColorFiltered(colorFilter: whiteFilter, child: base),
          ),
        // 3. оригинал
        base,
      ],
    );
  }
}
