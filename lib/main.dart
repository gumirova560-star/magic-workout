import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // 👈 rootBundle
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_strategy/url_strategy.dart';

// ИМПОРТЫ ДЛЯ FIREBASE
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

import 'services/data_initializer.dart';
import 'services/theme_service.dart';
import 'services/database_helper.dart';
import 'services/fairy_reaction_service.dart';
import 'services/notification_service.dart';
import 'services/fairy_theme_service.dart'; // 👈 ДОБАВЛЕН ИМПОРТ СЕРВИСА СКИНОВ
import 'theme/app_theme.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profiles/profile_edit_screen.dart';

// ═══ ПРЕДЗАГРУЗКА КАРТИНОК ═══
// Глобальный кэш прегретых картинок. Ключ — логическое имя,
// значение — готовый MemoryImage. Наполняется в main() до runApp,
// читается в любом месте приложения: preloadedImages['garden_icon'].
final preloadedImages = <String, ImageProvider>{};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setPathUrlStrategy();

  // 👇 Прогреваем иконку сада ДО запуска UI —
  // скачивание стартует до Firebase и БД, поэтому к первому кадру
  // файл уже в памяти, и иконка не «догоняет» интерфейс в Safari.
  // 👇 Формат обновлён на .webp (все ассеты переведены с png на webp).
  try {
    final iconBytes = await rootBundle.load('assets/flowers/garden_icon.webp');
    preloadedImages['garden_icon'] =
        MemoryImage(iconBytes.buffer.asUint8List());
  } catch (e) {
    debugPrint('Предзагрузка иконки сада не удалась: $e');
  }

  // 👇 ИНИЦИАЛИЗАЦИЯ FIREBASE — на ВСЕХ платформах.
  // Было: условие с !kIsWeb исключало веб, из-за чего на
  // github.io Firebase оставался неинициализированным и любая
  // фича с обращением к нему падала с [core/not-initialized].
  // DefaultFirebaseOptions.currentPlatform сам выберет конфиг
  // под текущую платформу (android / ios / web),
  // а try/catch подстрахует платформы без конфига.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase не инициализирован: $e');
  }

  // 👇 ИНИЦИАЛИЗАЦИЯ УВЕДОМЛЕНИЙ
  await NotificationService.init();

  // Инициализируем БД до запуска приложения
  await DataInitializer.initialize();

  // 👇 ИНИЦИАЛИЗАЦИЯ СЕЗОННЫХ СКИНОВ ФЕИ
  await FairyThemeService.init();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _loading = true;
  bool _showOnboarding = false;
  bool _needsProfile = false;

  @override
  void initState() {
    super.initState();
    _init();

    // Слушаем события смены профиля, чтобы вовремя переключать экраны
    FairyReactionService().addProfileListener(_checkState);
  }

  @override
  void dispose() {
    FairyReactionService().removeProfileListener(_checkState);
    super.dispose();
  }

  Future<void> _init() async {
    final mode = await ThemeService.loadThemeMode();

    final prefs = await SharedPreferences.getInstance();
    final done = prefs.getBool('fairy_onboarding_done') ?? false;

    final profiles = await DatabaseHelper.instance.getProfiles();
    final hasProfile = profiles.isNotEmpty;

    // 👇 СТАВИМ ЕЖЕДНЕВНОЕ НАПОМИНАНИЕ НА 18:00
    // try/catch: если планирование упадёт (например, снова капризнет
    // система уведомлений), приложение обязано открыться, а не висеть
    // на крутилке до бесконечности.
    try {
      await NotificationService.scheduleDailyReminder(
        id: 100,
        title: 'Твоя Фея скучает! 🌸',
        body: 'Пора на тренировку или забери награду за сегодняшний челлендж.',
        hour: 18,
        minute: 0,
      );
    } catch (e) {
      debugPrint('Не удалось запланировать напоминание: $e');
    }

    if (!mounted) return;
    setState(() {
      _themeMode = mode;
      _showOnboarding = !done;
      _needsProfile = !hasProfile;
      _loading = false;
    });
  }

  Future<void> _checkState() async {
    final profiles = await DatabaseHelper.instance.getProfiles();
    if (!mounted) return;

    setState(() {
      _needsProfile = profiles.isEmpty;
    });
  }

  void _finishOnboarding() {
    setState(() => _showOnboarding = false);
    _checkState(); // проверяем профиль после онбординга
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Magic Workout',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ru', 'RU'),
        Locale('en', 'US'),
      ],
      locale: const Locale('ru', 'RU'),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        child: _buildHome(),
      ),
    );
  }

  Widget _buildHome() {
    // Пока идёт инициализация — показываем загрузку,
    // чтобы MainScreen не монтировался со «случайными» дефолтами.
    if (_loading) {
      return const Scaffold(
        key: ValueKey('loading'),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Порядок проверки важен: онбординг старше требования профиля
    if (_showOnboarding) {
      return OnboardingScreen(
        key: ValueKey('onboarding'),
        onFinish: _finishOnboarding,
      );
    }

    if (_needsProfile) {
      return const ProfileEditScreen(key: ValueKey('profile_edit'));
    }

    return const MainScreen(key: ValueKey('main_screen'));
  }
}
// ═══ КОНЕЦ ФАЙЛА main.dart ═══
