import 'package:flutter/material.dart';
import '../data/fairy_mood.dart';

class FairyImage extends StatelessWidget {
  final FairyMood mood;
  final double size;
  final BoxFit fit; // 👈 можно переопределить, если где-то нужен contain

  const FairyImage({
    super.key,
    required this.mood,
    this.size = 140,
    this.fit = BoxFit.cover, // 👈 cover: режем прозрачные бока по ширине
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      mood.seasonAsset, // Пытаемся загрузить сезонную
      width: size,
      height: size,
      fit: fit,
      alignment: Alignment.center,
      errorBuilder: (context, error, stackTrace) {
        return Image.asset(
          mood.asset, // Откат к базовой
          width: size,
          height: size,
          fit: fit,
          alignment: Alignment.center,
        );
      },
    );
  }
}