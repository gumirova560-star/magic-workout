import 'package:flutter/material.dart';
import '../data/fairy_mood.dart';

class FairyImage extends StatelessWidget {
  final FairyMood mood;
  final double size;

  const FairyImage({super.key, required this.mood, this.size = 140});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      mood.seasonAsset, // Пытаемся загрузить сезонную
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Image.asset(
          mood.asset, // Откат к базовой
          width: size,
          height: size,
          fit: BoxFit.contain,
        );
      },
    );
  }
}