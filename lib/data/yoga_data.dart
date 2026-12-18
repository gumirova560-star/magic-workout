import '../models/yoga_session.dart';

/// База йога-сессий.
/// 7 готовых сессий + шаги к ним.
///
/// ⚠️ Шаги ссылаются на йога-позы по ИМЕНИ (stretchName).
/// При первой инициализации базы код найдёт ID позы по имени
/// и создаст запись YogaStep с правильным stretchId.
///
/// Длительность сессий вычисляется из шагов
/// (с учётом bothSides и rounds), а не пишется вручную.
///
/// 👇 Все шаги сессии имеют ОДИНАКОВОЕ число кругов (rounds = 2):
/// интерливинг проходит по всем позам сессии разом —
/// гора → кошка-корова → ... → шавасана → гора → кошка-корова → ...

// ═══════════════════════════════════════════════════════════
//  7 ЙОГА-СЕССИЙ
// ═══════════════════════════════════════════════════════════

List<YogaSession> getYogaSessionsData() {
  final steps = getYogaStepsData();

  return [
    YogaSession(
      name: 'Йога для спины',
      focus: 'back',
      durationMinutes: sessionDurationMinutes(steps[0]),
      description:
          'Мягкая практика для снятия напряжения в спине. Особенно полезна после сидячей работы.',
    ),

    YogaSession(
      name: 'Йога для гибкости',
      focus: 'flexibility',
      durationMinutes: sessionDurationMinutes(steps[1]),
      description:
          'Растяжка всего тела для улучшения подвижности и гибкости. Подходит для среднего уровня.',
    ),

    YogaSession(
      name: 'Йога для расслабления',
      focus: 'relax',
      durationMinutes: sessionDurationMinutes(steps[2]),
      description:
          'Спокойная практика для снятия стресса и восстановления. Можно делать в любое время.',
    ),

    YogaSession(
      name: 'Йога для ягодиц и бёдер',
      focus: 'glutes',
      durationMinutes: sessionDurationMinutes(steps[3]),
      description:
          'Раскрытие тазобедренных суставов и глубокая растяжка ягодиц. Хорошо после дня ног.',
    ),

    YogaSession(
      name: 'Утренняя йога',
      focus: 'morning',
      durationMinutes: sessionDurationMinutes(steps[4]),
      description:
          'Бодрящая короткая практика для пробуждения тела и ума.',
    ),

    YogaSession(
      name: 'Йога для пресса и кора',
      focus: 'core',
      durationMinutes: sessionDurationMinutes(steps[5]),
      description:
          'Укрепление мышц кора и пресса через статические позы.',
    ),

    YogaSession(
      name: 'Йога перед сном',
      focus: 'relax',
      durationMinutes: sessionDurationMinutes(steps[6]),
      description:
          'Спокойная практика для расслабления и подготовки ко сну.',
    ),
  ];
}

// ═══════════════════════════════════════════════════════════
//  ШАГИ ДЛЯ КАЖДОЙ СЕССИИ
// ═══════════════════════════════════════════════════════════

/// Шаги, сгруппированные по индексу сессии в getYogaSessionsData().
/// [stretchName] — точное имя йога-позы из stretches_data.dart.
///
/// 👇 Во всех сессиях каждый шаг имеет rounds = 2 — вся сессия
/// является одним чередующимся кругом. Длительности подобраны так,
/// чтобы вычисляемая длительность совпадала с целевой:
/// 25 / 30 / 20 / 25 / 15 / 20 / 15 минут.
List<List<YogaStepData>> getYogaStepsData() {
  return [
    // ═══ 0. Йога для спины — 2 круга × 750 сек = 1500 сек = 25 мин ═══
    [
      const YogaStepData('Кошка-корова', 90, false, 'Разминка для спины', 2),
      const YogaStepData('Поза сфинкса', 90, false, 'Мягкий прогиб', 2),
      const YogaStepData('Поза кобры', 90, false, 'Укрепляет спину', 2),
      const YogaStepData('Скручивание сидя', 60, true, 'По 60 сек на сторону', 2),
      const YogaStepData('Наклон вперёд сидя', 90, false, 'Растяжка задней цепи', 2),
      const YogaStepData('Поза ребёнка', 90, false, 'Отдых между блоками', 2),
      const YogaStepData('Поза трупа', 180, false, 'Релаксация. Дышите спокойно', 2),
    ],

    // ═══ 1. Йога для гибкости — 2 круга × 900 сек = 1800 сек = 30 мин ═══
    [
      const YogaStepData('Поза горы', 90, false, 'Настройка', 2),
      const YogaStepData('Кошка-корова', 90, false, 'Разогрев', 2),
      const YogaStepData('Собака мордой вниз', 120, false, 'Растяжка задней цепи', 2),
      const YogaStepData('Поза вытянутого угла', 45, true, 'Раскрытие бёдер', 2),
      const YogaStepData('Поза бабочки', 120, false, 'Внутренняя поверхность бедра', 2),
      const YogaStepData('Поза верблюда', 90, false, 'Раскрытие груди', 2),
      const YogaStepData('Поза голубя', 60, true, 'По 60 сек на сторону', 2),
      const YogaStepData('Наклон вперёд сидя', 90, false, 'Растяжка', 2),
      const YogaStepData('Поза трупа', 90, false, 'Отдых между кругами', 2),
    ],

    // ═══ 2. Йога для расслабления — 2 круга × 600 сек = 1200 сек = 20 мин ═══
    [
      const YogaStepData('Поза горы', 30, false, 'Настройка', 2),
      const YogaStepData('Скручивание сидя', 30, true, 'По 30 сек на сторону', 2),
      const YogaStepData('Поза счастливого ребёнка', 60, false, 'Расслабление', 2),
      const YogaStepData('Поза бабочки лёжа', 60, false, 'Раскрытие бёдер', 2),
      const YogaStepData('Ноги вверх на стене', 120, false, 'Инверсия. Снимает усталость ног', 2),
      const YogaStepData('Поза ребёнка', 60, false, 'Отдых. Дышите глубоко', 2),
      const YogaStepData('Полное йоговское дыхание', 90, false, 'Дышите животом, медленно и плавно', 2),
      const YogaStepData('Поза трупа', 120, false, 'Релаксация', 2),
    ],

    // ═══ 3. Йога для ягодиц и бёдер — 2 круга × 750 сек = 1500 сек = 25 мин ═══
    [
      const YogaStepData('Кошка-корова', 90, false, 'Разогрев', 2),
      const YogaStepData('Поза голубя', 60, true, 'По 60 сек на сторону', 2),
      const YogaStepData('Поза ящерицы', 45, true, 'По 45 сек на сторону', 2),
      const YogaStepData('Поза лягушки', 90, false, 'Глубокая растяжка', 2),
      const YogaStepData('Поза бабочки', 120, false, 'Внутренняя поверхность бедра', 2),
      const YogaStepData('Поза воина II', 45, true, 'По 45 сек на сторону', 2),
      const YogaStepData('Поза счастливого ребёнка', 90, false, 'Завершение круга', 2),
      const YogaStepData('Поза трупа', 60, false, 'Отдых между кругами', 2),
    ],

    // ═══ 4. Утренняя йога — 2 круга × 450 сек = 900 сек = 15 мин ═══
    [
      const YogaStepData('Поза горы', 30, false, 'Настройка', 2),
      const YogaStepData('Капалабхати (дыхание огня)', 30, false, 'Бодрящее дыхание', 2),
      const YogaStepData('Кошка-корова', 90, false, 'Пробуждение спины', 2),
      const YogaStepData('Собака мордой вниз', 60, false, 'Бодрящая растяжка', 2),
      const YogaStepData('Поза воина I', 45, true, 'По 45 сек на сторону', 2),
      const YogaStepData('Поза дерева', 45, true, 'Баланс, по 45 сек на сторону', 2),
      const YogaStepData('Наклон вперёд стоя', 30, false, 'Растяжка', 2),
      const YogaStepData('Поза горы', 30, false, 'Завершение круга', 2),
    ],

    // ═══ 5. Йога для пресса и кора — 2 круга × 600 сек = 1200 сек = 20 мин ═══
    [
      const YogaStepData('Кошка-корова', 60, false, 'Разогрев', 2),
      const YogaStepData('Планка йога', 75, false, 'Кор', 2),
      const YogaStepData('Боковая планка йога', 30, true, 'По 30 сек на сторону', 2),
      const YogaStepData('Поза лодки', 45, false, 'Пресс', 2),
      const YogaStepData('Поза моста', 60, false, 'Спина и кор', 2),
      const YogaStepData('Поза кобры', 30, false, 'Прогиб после силовых', 2),
      const YogaStepData('Поза ребёнка', 90, false, 'Отдых между кругами', 2),
      const YogaStepData('Поза трупа', 180, false, 'Релаксация', 2),
    ],

    // ═══ 6. Йога перед сном — 2 круга × 450 сек = 900 сек = 15 мин ═══
    [
      const YogaStepData('Скручивание сидя', 30, true, 'По 30 сек на сторону', 2),
      const YogaStepData('Поза счастливого ребёнка', 60, false, 'Расслабление', 2),
      const YogaStepData('Поза бабочки лёжа', 60, false, 'Раскрытие бёдер', 2),
      const YogaStepData('Ноги вверх на стене', 90, false, 'Снятие усталости', 2),
      const YogaStepData('Поза трупа', 90, false, 'Расслабление всего тела', 2),
      const YogaStepData('Дыхание 4-7-8', 90, false, 'Вдох 4, задержка 7, выдох 8. Усыпляет', 2),
    ],
  ];
}

// ═══════════════════════════════════════════════════════════
//  РАЗВОРАЧИВАНИЕ КРУГОВ (интерливинг)
// ═══════════════════════════════════════════════════════════

/// Разворачивает шаги с rounds в плоский список — ПОКРУГОВО.
/// Круг прокатывается по всем шагам сессии целиком:
/// гора → кошка-корова → ... → шавасана → гора → кошка-корова → ...
/// Первый круг — с обычными notes, повторы — с пометкой.
/// Вызывать ПЕРЕД записью шагов в базу.
List<YogaStepData> expandRounds(List<YogaStepData> steps) {
  final result = <YogaStepData>[];

  List<YogaStepData> expandGroup(List<YogaStepData> group) {
    final expanded = <YogaStepData>[];
    final maxRounds =
        group.fold<int>(0, (m, s) => s.rounds > m ? s.rounds : m);
    for (var r = 1; r <= maxRounds; r++) {
      for (final s in group) {
        if (s.rounds < r) continue;
        final note = r == 1
            ? s.notes
            : '${s.notes ?? ''} · круг $r из ${s.rounds}';
        expanded.add(YogaStepData(
          s.stretchName,
          s.durationSeconds,
          s.bothSides,
          note,
          1,
        ));
        if (s.bothSides) {
          expanded.add(YogaStepData(
            s.stretchName,
            s.durationSeconds,
            s.bothSides,
            note,
            1,
          ));
        }
      }
    }
    return expanded;
  }

  var i = 0;
  while (i < steps.length) {
    var j = i + 1;
    while (j < steps.length && steps[j].rounds == steps[i].rounds) {
      j++;
    }
    result.addAll(expandGroup(steps.sublist(i, j)));
    i = j;
  }
  return result;
}

// ═══════════════════════════════════════════════════════════
//  ВЫЧИСЛЕНИЕ ДЛИТЕЛЬНОСТИ
// ═══════════════════════════════════════════════════════════

/// Сумма длительности шагов сессии с учётом bothSides (×2) и rounds.
int computeSessionDurationSeconds(List<YogaStepData> steps) {
  var total = 0;
  for (final s in steps) {
    total += s.durationSeconds * (s.bothSides ? 2 : 1) * s.rounds;
  }
  return total;
}

/// Округляем вверх: лучше «8 мин», чем «7 мин» и сюрприз в конце.
int sessionDurationMinutes(List<YogaStepData> steps) =>
    (computeSessionDurationSeconds(steps) / 60).ceil();

// ═══════════════════════════════════════════════════════════
//  ВСПОМОГАТЕЛЬНЫЙ КЛАСС
// ═══════════════════════════════════════════════════════════

/// Промежуточное описание шага йога-сессии.
/// Ссылается на йога-позу по ИМЕНИ (а не по ID).
/// При инициализации базы код преобразует это в YogaStep.
class YogaStepData {
  final String stretchName; // точное имя из stretches_data.dart
  final int durationSeconds;
  final bool bothSides;
  final String? notes;
  final int rounds; // сколько раз повторить шаг

  const YogaStepData(
    this.stretchName,
    this.durationSeconds,
    this.bothSides, [
    this.notes,
    this.rounds = 1,
  ]);
}
