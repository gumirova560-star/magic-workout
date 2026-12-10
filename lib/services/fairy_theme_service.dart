import 'package:shared_preferences/shared_preferences.dart';

class FairyThemeService {
  static const String _prefKey = 'fairy_skin';
  static String _currentSkin = 'default';

  static String get currentSkin => _currentSkin;

  // Вызывать при старте приложения (например, в main.dart перед runApp)
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSkin = prefs.getString(_prefKey);

    if (savedSkin != null) {
      _currentSkin = savedSkin;
    } else {
      _currentSkin = _getAutoSeasonSkin();
    }
  }

  // Автоматическое определение сезона по месяцу
  static String _getAutoSeasonSkin() {
    final month = DateTime.now().month;
    if (month == 12 || month == 1 || month == 2) return 'winter';
    if (month >= 3 && month <= 5) return 'spring';
    if (month >= 6 && month <= 8) return 'summer';
    return 'autumn';
  }

  // Смена скина вручную (если добавите в настройки)
  static Future<void> setSkin(String skinName) async {
    _currentSkin = skinName;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, skinName);
  }

  // 👇 ГЛАВНЫЙ МЕТОД: Подмена пути для маскота
  static String getMascotAsset(String defaultAssetPath) {
    if (_currentSkin == 'default') return defaultAssetPath;

    // Из 'assets/fairy/fairy_happy.png' делает 'assets/fairy/fairy_happy_winter.png'
    return defaultAssetPath.replaceFirst('.png', '_$_currentSkin.png');
  }
}