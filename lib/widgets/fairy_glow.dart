import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';

/// Фея с мягким свечением по силуэту.
/// На тёмной теме — белый ореол, на светлой — обычная картинка.
/// Используется и пузырьком, и карточкой/экраном челленджа,
/// чтобы свечение выглядело одинаково во всех местах.
class GlowingFairy extends StatelessWidget {
  final String asset;
  final double size;
  final double glowRadius;

  const GlowingFairy({
    super.key,
    required this.asset,
    required this.size,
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
        // свечение: размытая белая копия силуэта под оригиналом
        ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: glowRadius,
            sigmaY: glowRadius,
          ),
          child: ColorFiltered(colorFilter: whiteFilter, child: base),
        ),
        // оригинал
        base,
      ],
    );
  }
}
