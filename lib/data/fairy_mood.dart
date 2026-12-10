import '../../services/fairy_theme_service.dart'; // 👈 Импорт сервиса (проверьте путь, если папки лежат иначе)


import 'exercise_images.dart';
/// Эмоции феи — определяют, какую картинку показывать.
enum FairyMood {
  happy,   // 😊 обычная фраза
  wink,    // 😉 мотивация, старт тренировки
  think,   // 🤔 совет
  party,   // 🎉 рекорд, завершение
  sleepy,  // 😴 comeback, ночь
  yoga,    // 🧘‍♀️ фея в позе лотоса (для экрана Йоги)
}

extension FairyMoodAsset on FairyMood {

  /// 👇 БАЗОВЫЙ ПУТЬ (Спортивная/обычная одежда)
  /// Используется везде, где переодевать фею не нужно (например, упражнения)
  /// Расширение (.webp) добавляет единый хелпер fairyAsset —
  /// точка смены формата одна на весь проект.
  String get asset {
    switch (this) {
      case FairyMood.happy:
        return fairyAsset('fairy_happy');
      case FairyMood.wink:
        return fairyAsset('fairy_wink');
      case FairyMood.think:
        return fairyAsset('fairy_think');
      case FairyMood.party:
        return fairyAsset('fairy_party');
      case FairyMood.sleepy:
        return fairyAsset('fairy_sleepy');
      case FairyMood.yoga:
        return fairyAsset('fairy_yoga');
    }
  }

  /// 👇 СЕЗОННЫЙ ПУТЬ (Автоматически подставляет суффикс сезона: _winter, _summer и т.д.)
  /// Используется для маскота (приветствие, шпаргалка, пузыри).
  /// ⚠️ fairy_theme_service.dart должен собирать суффикс БЕЗ привязки
  /// к строке ".png" — см. правку в самом сервисе.
  String get seasonAsset {
    return FairyThemeService.getMascotAsset(asset);
  }
}
// ═══ КОНЕЦ ФАЙЛА fairy_mood.dart ═══
