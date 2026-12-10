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

  // 👇 Выносим загрузку картинки в отдельный метод, чтобы не дублировать код
  Widget _buildFairyImage() {
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        // 👇 ЛОГИКА ОТКАТА: если сезонной картинки нет,
        // убираем из названия _winter, _summer, _spring или _autumn
        final fallbackPath = asset.replaceFirst(
            RegExp(r'_(winter|summer|spring|autumn)\.png$'),
            '.png'
        );

        // Если путь изменился (то есть мы пытались загрузить сезонную версию)
        if (fallbackPath != asset) {
          return Image.asset(
            fallbackPath, // 👈 Грузим базовую (fairy_happy.png)
            width: size,
            height: size,
            fit: BoxFit.contain,
            // Если и базовой нет — показываем иконку
            errorBuilder: (_, __, ___) => const Icon(Icons.auto_awesome, size: 40, color: Colors.purple),
          );
        }

        // Если путь не изменился (базовой тоже нет) — показываем иконку
        return const Icon(Icons.auto_awesome, size: 40, color: Colors.purple);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 👇 Создаем виджет картинки один раз
    final base = _buildFairyImage();

    if (!isDark) {
      return base;
    }

    const whiteFilter = ColorFilter.matrix([
      0, 0, 0, 0, 255, // R → белый
      0, 0, 0, 0, 255, // G → белый
      0, 0, 0, 0, 255, // B → белый
      0, 0, 0, 1, 0,   // альфа сохраняем
    ]);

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