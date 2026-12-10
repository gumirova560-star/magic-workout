import '../models/exercise.dart';

enum ExerciseType { base, isolation }

class ExerciseMeta {
  final String zone;
  final ExerciseType type;
  const ExerciseMeta(this.zone, this.type);
}

const Map<String, ExerciseMeta> kAbsoluteExerciseDictionary = {
  // ═══ ЯГОДИЦЫ ═══
  'Ягодичный мост': ExerciseMeta('glutes', ExerciseType.base),
  'Ягодичный мост со штангой': ExerciseMeta('glutes', ExerciseType.base),
  'Хип-траст': ExerciseMeta('glutes', ExerciseType.base),
  'Реверанс-выпад': ExerciseMeta('glutes', ExerciseType.base),
  'Зашагивания на платформу с гантелями': ExerciseMeta('glutes', ExerciseType.base),
  'Румынская тяга на одной ноге с гантелью': ExerciseMeta('glutes', ExerciseType.base),
  'Обратные выпады с собственным весом': ExerciseMeta('glutes', ExerciseType.base),
  'Отведение ноги в сторону стоя': ExerciseMeta('glutes', ExerciseType.isolation),
  'Отведение ноги назад в блоке': ExerciseMeta('glutes', ExerciseType.isolation),
  // комбо «в сторону и назад»: одно упражнение вместо двух махов
  'Отведение ноги в кроссовере (в сторону и назад)': ExerciseMeta('glutes', ExerciseType.isolation),
  'Отведение ноги в сторону и назад с резинкой': ExerciseMeta('glutes', ExerciseType.isolation),
  'Разведение ног в тренажёре': ExerciseMeta('glutes', ExerciseType.isolation),
  'Ягодичный мост на одной ноге': ExerciseMeta('glutes', ExerciseType.isolation),
  'Махи ногой назад (на четвереньках)': ExerciseMeta('glutes', ExerciseType.isolation),
  'Махи ногой в сторону (на четвереньках)': ExerciseMeta('glutes', ExerciseType.isolation),
  'Отведение ноги лежа на боку': ExerciseMeta('glutes', ExerciseType.isolation),
  'Ягодичный мост с резинкой (лёжа)': ExerciseMeta('glutes', ExerciseType.isolation),
  'Ходьба с резинкой (Monster Walk)': ExerciseMeta('glutes', ExerciseType.isolation),
  'Разгибание бедра в тренажёре': ExerciseMeta('glutes', ExerciseType.isolation),
  'Тяга ноги назад с нижнего блока': ExerciseMeta('glutes', ExerciseType.isolation),
  'Фрог-памп': ExerciseMeta('glutes', ExerciseType.isolation),
  'Отведение ноги в сторону с утяжелителями': ExerciseMeta('glutes', ExerciseType.isolation),
  'Махи ногой назад с утяжелителями': ExerciseMeta('glutes', ExerciseType.isolation),
  // 👇👇👇 НОВОЕ (дек 2025, волна 2) 👇👇👇
  'Боковые шаги с резинкой (Lateral Band Walk)': ExerciseMeta('glutes', ExerciseType.isolation),
  // 👆 КОНЕЦ НОВОГО

  // ═══ НОГИ ═══
  'Приседания со штангой': ExerciseMeta('legs', ExerciseType.base),
  'Приседания с гантелями': ExerciseMeta('legs', ExerciseType.base),
  'Приседания сумо': ExerciseMeta('legs', ExerciseType.base),
  'Выпады вперёд с гантелями': ExerciseMeta('legs', ExerciseType.base),
  'Болгарский выпад': ExerciseMeta('legs', ExerciseType.base),
  'Зашагивания на платформу': ExerciseMeta('legs', ExerciseType.base),
  'Приседания на одной ноге': ExerciseMeta('legs', ExerciseType.base),
  'Боковые выпады с гантелями': ExerciseMeta('legs', ExerciseType.base),
  'Жим ногами в тренажере (Leg Press)': ExerciseMeta('legs', ExerciseType.base),
  'Румынская тяга со штангой': ExerciseMeta('legs', ExerciseType.base),
  'Румынская тяга на одной ноге': ExerciseMeta('legs', ExerciseType.base),
  'Наклоны со штангой': ExerciseMeta('legs', ExerciseType.base),
  'Выпады назад с гантелями': ExerciseMeta('legs', ExerciseType.base),
  'Стульчик у стены': ExerciseMeta('legs', ExerciseType.isolation),
  'Боковые выпады с собственным весом': ExerciseMeta('legs', ExerciseType.base),
  'Приседания сумо с собственным весом': ExerciseMeta('legs', ExerciseType.base),
  'Гакк-приседания (Hack Squat)': ExerciseMeta('legs', ExerciseType.base),
  'Приседания в тренажере Смита': ExerciseMeta('legs', ExerciseType.base),
  'Выпады назад с утяжелителями': ExerciseMeta('legs', ExerciseType.base),
  'Подъёмы на носки с утяжелителями': ExerciseMeta('legs', ExerciseType.isolation),

  // Домашние варианты приседаний под резинку/без веса
  'Приседания с резинкой над коленями': ExerciseMeta('legs', ExerciseType.base),
  'Приседания плие': ExerciseMeta('legs', ExerciseType.base),
  'Приседания плие с резинкой': ExerciseMeta('legs', ExerciseType.base),
  'Приседания с паузой': ExerciseMeta('legs', ExerciseType.base),
  'Приседания на стул': ExerciseMeta('legs', ExerciseType.base),
  // 👇👇👇 НОВОЕ (дек 2025, волна 2) 👇👇👇
  'Становая тяга сумо': ExerciseMeta('legs', ExerciseType.base),
  'Румынская тяга с гантелями': ExerciseMeta('legs', ExerciseType.base),
  'Фронтальные приседания (Front Squat)': ExerciseMeta('legs', ExerciseType.base),
  'Приседания с прыжком': ExerciseMeta('legs', ExerciseType.base),
  'Сплит-приседания': ExerciseMeta('legs', ExerciseType.base),
  'Нордические сгибания (Nordic Curl)': ExerciseMeta('legs', ExerciseType.isolation),
  // 👆 КОНЕЦ НОВОГО

  'Подъёмы на носки стоя': ExerciseMeta('legs', ExerciseType.base),
  'Подъёмы на носки сидя': ExerciseMeta('legs', ExerciseType.base),
  'Подъемы на носки в тренажере Смита': ExerciseMeta('legs', ExerciseType.base),
  'Подъемы на носки стоя в тренажере': ExerciseMeta('legs', ExerciseType.isolation),
  'Разгибание ног в тренажёре': ExerciseMeta('legs', ExerciseType.isolation),
  'Сведение ног в тренажёре': ExerciseMeta('legs', ExerciseType.isolation),
  'Сгибание ног в тренажёре': ExerciseMeta('legs', ExerciseType.isolation),
  'Гиперэкстензия': ExerciseMeta('legs', ExerciseType.isolation),
  'Гиперэкстензия с весом': ExerciseMeta('legs', ExerciseType.isolation),
  'Подъёмы на носки на одной ноге': ExerciseMeta('legs', ExerciseType.isolation),
  'Подъёмы на носки с гантелями': ExerciseMeta('legs', ExerciseType.isolation),
  'Жим носками в тренажере': ExerciseMeta('legs', ExerciseType.isolation),
  'Подъемы на носки с гантелью (одна нога)': ExerciseMeta('legs', ExerciseType.isolation),
  'Сбор полотенца пальцами ног': ExerciseMeta('legs', ExerciseType.isolation),
  'Разгибание и сгибание пальцев ног': ExerciseMeta('legs', ExerciseType.isolation),
  'Подъём на носки с акцентом на большой палец': ExerciseMeta('legs', ExerciseType.isolation),
  'Балансировка на одной ноге': ExerciseMeta('legs', ExerciseType.isolation),
  'Ходьба на внешней стороне стопы': ExerciseMeta('legs', ExerciseType.isolation),
  'Мячик под стопой (ролл)': ExerciseMeta('legs', ExerciseType.isolation),
  'Разгибание одной ноги в тренажёре': ExerciseMeta('legs', ExerciseType.isolation),
  'Сгибание одной ноги в тренажёре': ExerciseMeta('legs', ExerciseType.isolation),
  'Подъем на носки с резинкой': ExerciseMeta('legs', ExerciseType.isolation),

  // ═══ ПРЕСС ═══
  'Скручивания': ExerciseMeta('abs', ExerciseType.base),
  'Обратные скручивания': ExerciseMeta('abs', ExerciseType.base),
  'Планка': ExerciseMeta('abs', ExerciseType.base),
  'Боковая планка': ExerciseMeta('abs', ExerciseType.base),
  'Велосипед': ExerciseMeta('abs', ExerciseType.isolation),
  'Подъём ног лёжа': ExerciseMeta('abs', ExerciseType.base),
  'Складной нож': ExerciseMeta('abs', ExerciseType.isolation),
  'Русский твист': ExerciseMeta('abs', ExerciseType.base),
  'Боковые скручивания': ExerciseMeta('abs', ExerciseType.isolation),
  'Наклоны в сторону с гантелью': ExerciseMeta('abs', ExerciseType.isolation),
  'Повороты корпуса с гантелью': ExerciseMeta('abs', ExerciseType.isolation),
  'Подъём ног в висе': ExerciseMeta('abs', ExerciseType.isolation),
  'Подъём ног в висе на турнике (согнутые)': ExerciseMeta('abs', ExerciseType.isolation),
  'Скручивания с резинкой': ExerciseMeta('abs', ExerciseType.isolation),
  'Планка с подъемом руки': ExerciseMeta('abs', ExerciseType.isolation),
  'Обратные скручивания с мячом': ExerciseMeta('abs', ExerciseType.isolation),
  'Боковая планка с подъемом таза': ExerciseMeta('abs', ExerciseType.isolation),
  'Dead Bug': ExerciseMeta('abs', ExerciseType.isolation),
  'Bird Dog': ExerciseMeta('abs', ExerciseType.isolation),
  'Вакуум живота': ExerciseMeta('abs', ExerciseType.isolation),
  // маятник — косые + пресс, изоляция без веса
  'Маятник': ExerciseMeta('abs', ExerciseType.isolation),
  // обратная планка — упражнение на кор, а не на спину
  'Обратная планка': ExerciseMeta('abs', ExerciseType.isolation),
  // 👇👇👇 НОВОЕ (дек 2025, волна 2) 👇👇👇
  'Ролик для пресса (Ab Wheel)': ExerciseMeta('abs', ExerciseType.base),
  // 👆 КОНЕЦ НОВОГО

  // ═══ РУКИ ═══
  'Подъём гантелей на бицепс': ExerciseMeta('arms', ExerciseType.base),
  'Подъём штанги на бицепс': ExerciseMeta('arms', ExerciseType.base),
  'Отжимания узким хватом': ExerciseMeta('arms', ExerciseType.base),
  'Французский жим лёжа': ExerciseMeta('arms', ExerciseType.base),
  'Жим штанги узким хватом': ExerciseMeta('arms', ExerciseType.base),
  'Молотковые сгибания': ExerciseMeta('arms', ExerciseType.isolation),
  'Концентрированный подъём': ExerciseMeta('arms', ExerciseType.isolation),
  'Разгибание руки из-за головы': ExerciseMeta('arms', ExerciseType.isolation),
  'Разгибание руки в наклоне': ExerciseMeta('arms', ExerciseType.isolation),
  'Разгибание рук на блоке': ExerciseMeta('arms', ExerciseType.isolation),
  'Подъем на бицепс на скамье Скотта': ExerciseMeta('arms', ExerciseType.isolation),
  'Разгибание рук на блоке с канатом': ExerciseMeta('arms', ExerciseType.isolation),
  'Отжимания от скамьи (трицепс)': ExerciseMeta('arms', ExerciseType.isolation),
  'Сгибание рук в тренажере (на бицепс)': ExerciseMeta('arms', ExerciseType.isolation),
  'Разгибание рук в тренажере (на трицепс)': ExerciseMeta('arms', ExerciseType.isolation),
  'Подъем на бицепс на нижнем блоке': ExerciseMeta('arms', ExerciseType.isolation),
  // 👇👇👇 НОВОЕ (дек 2025, волна 2) 👇👇👇
  'Обратные сгибания на бицепс (Reverse Curl)': ExerciseMeta('arms', ExerciseType.isolation),
  'Сгибания Зоттмана': ExerciseMeta('arms', ExerciseType.isolation),
  'Сгибание запястий со штангой': ExerciseMeta('arms', ExerciseType.isolation),
  'Разгибание запястий со штангой': ExerciseMeta('arms', ExerciseType.isolation),
  // 👆 КОНЕЦ НОВОГО

  // ═══ ПЛЕЧИ ═══
  'Жим гантелей сидя': ExerciseMeta('shoulders', ExerciseType.base),
  'Жим штанги стоя': ExerciseMeta('shoulders', ExerciseType.base),
  'Тяга штанги к подбородку': ExerciseMeta('shoulders', ExerciseType.base),
  'Жим Арнольда': ExerciseMeta('shoulders', ExerciseType.base),
  'Жим гантелей в тренажёре Смита': ExerciseMeta('shoulders', ExerciseType.base),
  'Жим в тренажере на плечи (Shoulder Press)': ExerciseMeta('shoulders', ExerciseType.base),
  'Разведения гантелей в стороны': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Махи гантелями перед собой': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Разведения в наклоне (задняя дельта)': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Разведения гантелей в наклоне (задняя дельта)': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Махи гантелью в наклоне (задняя дельта)': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Тяга гантелей к подбородку': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Обратные разведения в наклоне на скамье': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Махи гантелями в стороны сидя': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Разведения гантелей на заднюю дельту (лёжа на животе)': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Тяга резинки к лицу': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Обратная бабочка': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Обратная бабочка (Reverse Pec Deck)': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Махи в сторону на нижнем блоке': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Махи руками в стороны с утяжелителями': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Махи руками перед собой с утяжелителями': ExerciseMeta('shoulders', ExerciseType.isolation),
  'Разведения в наклоне с утяжелителями': ExerciseMeta('shoulders', ExerciseType.isolation),
  'YTW-разведения с утяжелителями': ExerciseMeta('shoulders', ExerciseType.isolation),

  // ═══ СПИНА ═══
  'Шраги с гантелями': ExerciseMeta('back', ExerciseType.base),
  'Шраги со штангой': ExerciseMeta('back', ExerciseType.base),
  'Подтягивания': ExerciseMeta('back', ExerciseType.base),
  'Тяга верхнего блока': ExerciseMeta('back', ExerciseType.base),
  'Тяга штанги в наклоне': ExerciseMeta('back', ExerciseType.base),
  'Тяга нижнего блока к поясу': ExerciseMeta('back', ExerciseType.base),
  'Тяга Т-грифа': ExerciseMeta('back', ExerciseType.base),
  'Тяга Т-грифа (T-Bar Row)': ExerciseMeta('back', ExerciseType.base),
  'Тяга штанги в наклоне обратным хватом': ExerciseMeta('back', ExerciseType.isolation),
  'Разведения в наклоне на трапеции': ExerciseMeta('back', ExerciseType.isolation),
  'Тяга гантели одной рукой': ExerciseMeta('back', ExerciseType.base),
  'Тяга гантели к поясу (в наклоне)': ExerciseMeta('back', ExerciseType.base),
  'Тяга резинки к поясу': ExerciseMeta('back', ExerciseType.isolation),
  'Пуловер с гантелью': ExerciseMeta('back', ExerciseType.isolation),
  'Пулловер на верхнем блоке': ExerciseMeta('back', ExerciseType.isolation),
  'Лодочка': ExerciseMeta('back', ExerciseType.isolation),

  // Тяги резинки — расширяют pull-пул для дома
  'Тяга резинки одной рукой': ExerciseMeta('back', ExerciseType.base),
  'Тяга резинки сверху': ExerciseMeta('back', ExerciseType.base),
  'Тяга резинки в наклоне': ExerciseMeta('back', ExerciseType.base),

  // ═══ ГРУДЬ ═══
  'Жим штанги лёжа': ExerciseMeta('chest', ExerciseType.base),
  'Жим гантелей лёжа': ExerciseMeta('chest', ExerciseType.base),
  'Отжимания от пола': ExerciseMeta('chest', ExerciseType.base),
  'Жим штанги на наклонной скамье': ExerciseMeta('chest', ExerciseType.base),
  'Жим в тренажере (Chest Press)': ExerciseMeta('chest', ExerciseType.base),
  'Отжимания на брусьях (акцент на грудь)': ExerciseMeta('chest', ExerciseType.base),
  'Жим штанги лежа в Смите': ExerciseMeta('chest', ExerciseType.base),
  'Разведения гантелей лёжа': ExerciseMeta('chest', ExerciseType.isolation),
  'Сведение рук в тренажёре': ExerciseMeta('chest', ExerciseType.isolation),
  'Жим гантелей лёжа на наклонной скамье': ExerciseMeta('chest', ExerciseType.base),
  'Отжимания от скамьи (обратные)': ExerciseMeta('chest', ExerciseType.isolation),
  'Сведение рук в кроссовере': ExerciseMeta('chest', ExerciseType.isolation),
  'Разведение гантелей лёжа на наклонной скамье': ExerciseMeta('chest', ExerciseType.isolation),
  'Отжимания с широкой постановкой': ExerciseMeta('chest', ExerciseType.base),
  'Жим гантелей сидя (для верха груди)': ExerciseMeta('chest', ExerciseType.isolation),
};

// нормализация ё/е — словарь не зависит от написания «тренажёр/тренажере»
ExerciseMeta? _lookupMeta(String name) {
  String norm(String s) => s.toLowerCase().replaceAll('ё', 'е').trim();
  final n = norm(name);
  for (final entry in kAbsoluteExerciseDictionary.entries) {
    if (norm(entry.key) == n) return entry.value;
  }
  return null;
}

String getExerciseZone(Exercise ex) {
  final meta = _lookupMeta(ex.name);
  if (meta != null) return meta.zone;

  final g = ex.muscleGroups;
  if (g.contains('glutes')) return 'glutes';
  if (g.contains('quads') || g.contains('hamstrings') || g.contains('calves') || g.contains('feet') || g.contains('adductors')) return 'legs';
  if (g.contains('lower_back')) return 'back';
  if (g.contains('chest')) return 'chest';
  if (g.contains('back') || g.contains('lats') || g.contains('traps')) return 'back';
  if (g.contains('abs') || g.contains('core') || g.contains('obliques')) return 'abs';
  if (g.contains('shoulders') || g.contains('rotator_cuff')) return 'shoulders';
  if (g.contains('biceps') || g.contains('triceps') || g.contains('forearms') || g.contains('arms')) return 'arms';
  if (g.contains('cardio')) return 'cardio';
  return 'other';
}

bool isBaseExercise(Exercise ex) {
  final meta = _lookupMeta(ex.name);
  return meta?.type == ExerciseType.base;
}

String getZoneLabel(String zoneCode) {
  const map = {
    'glutes': 'Ягодицы', 'legs': 'Ноги', 'abs': 'Пресс', 'chest': 'Грудь',
    'back': 'Спина', 'arms': 'Руки', 'shoulders': 'Плечи', 'cardio': 'Кардио', 'other': 'Прочее',
    'quads': 'Квадрицепс', 'hamstrings': 'Бицепс бедра', 'calves': 'Голень', 'feet': 'Стопы',
    'adductors': 'Приводящие', 'lower_back': 'Поясница', 'lats': 'Широчайшие', 'traps': 'Трапеции',
    'biceps': 'Бицепс', 'triceps': 'Трицепс', 'forearms': 'Предплечья', 'core': 'Кор', 'obliques': 'Косые',
    'full_body': 'Всё тело', 'rotator_cuff': 'Манжета плеча',
  };
  return map[zoneCode] ?? zoneCode;
}

// ═════════════════════════════════════════════════════════════
//  СЕМЕЙСТВА УПРАЖНЕНИЙ (ДЛЯ ЗАЩИТЫ ОТ ДУБЛИКАТОВ)
// ═════════════════════════════════════════════════════════════
String getExerciseFamily(String name) {
  final lower = name.toLowerCase();

  // 👇👇👇 НОВОЕ (дек 2025, волна 2) — до общих веток приседаний/сгибаний 👇👇👇
  if (lower.contains('становая тяга')) return 'hinge'; // сумо; румынская ловится ниже существующей веткой
  if (lower.contains('боковые шаги')) return 'hip_abduction'; // одна семья с Monster Walk
  if (lower.contains('нордические')) return 'leg_curl';
  if (lower.contains('прыжком')) return 'squat_jump'; // до общего 'приседания'
  if (lower.contains('сплит')) return 'lunge'; // до общего 'приседания'
  if (lower.contains('ролик')) return 'ab_wheel';
  if (lower.contains('зоттман') || lower.contains('обратные сгибания')) return 'bicep_curl';
  if (lower.contains('запястий')) return 'wrist_curl'; // сгибание и разгибание — одна семья
  // 👆 КОНЕЦ НОВОГО

  // Отдельные семейства для домашних тяг резинкой —
  // до общего правила back_row_horizontal, иначе слипнутся
  // с «Тягой резинки к поясу» и не попадут в один день друг с другом
  if (lower.contains('тяга резинки одной рукой')) return 'band_row_single_arm';
  if (lower.contains('тяга резинки сверху')) return 'back_row_vertical';
  if (lower.contains('тяга резинки в наклоне')) return 'band_row_bent_over';

  // Маятник — перекаты коленями в стороны, семейство косых;
  // до общего правила crunch_side
  if (lower.contains('маятник')) return 'pendulum';

  // 👇 ИЗМЕНЕНО: ЕДИНАЯ семья отведений «hip_abduction».
  // Раньше комбо жило в отдельной 'hip_abduction_combo', а «назад» и
  // «в сторону» — в двух раздельных; из-за этого в одном дне могли
  // оказаться два-три отведения (комбо = половина бокового + половина
  // заднего). Теперь любое отведение (в сторону, назад, комбо,
  // кроссовер, резинка, тренажёр, Monster Walk) — одна семья,
  // в дне максимум одно из них.
  // Раннее правило 'в сторону и назад' удалено как избыточное:
  // оба комбо ловятся ветками ниже.
  // Ягодицы: Мосты
  if (lower.contains('ягодичный мост') || lower.contains('хип-траст') || lower.contains('hip thrust') || lower.contains('фрог-памп')) return 'glute_bridge';
  // Ягодицы: Отведения (назад)
  if (lower.contains('отведение ноги назад') || lower.contains('тяга ноги назад') || lower.contains('махи ногой назад')) return 'hip_abduction';
  // Ягодицы: Отведения (в сторону и все остальные варианты)
  if (lower.contains('отведение ноги в сторону') || lower.contains('отведение ноги в кроссовере') || lower.contains('разведение ног') || lower.contains('разгибание бедра') || lower.contains('махи ногой в сторону') || lower.contains('отведение ноги лежа') || lower.contains('ходьба с резинкой')) return 'hip_abduction';

  // Новые ягодичные
  if (lower.contains('реверанс')) return 'curtsy_lunge';
  if (lower.contains('зашагивания')) return 'step_up';
  if (lower.contains('румынская тяга на одной ноге')) return 'single_leg_hinge';

  // Ноги: Разгибание
  if (lower.contains('разгибание ног') || lower.contains('разгибание одной ноги')) return 'leg_extension';
  // Ноги: Сгибание
  if (lower.contains('сгибание ног') || lower.contains('сгибание одной ноги')) return 'leg_curl';
  // сведение ног (приводящие)
  if (lower.contains('сведение ног')) return 'adduction';
  // Голень: Подъёмы на носки
  if (lower.contains('носки') || lower.contains('жим носками')) return 'calf_raise';
  // Ноги: Приседания и Жим ногами
  // Плие — отдельное семейство: обе версии (с резинкой и без)
  // не встречаются друг с другом в одном дне,
  // но могут соседствовать с обычными приседаниями
  if (lower.contains('плие')) return 'squat_plie';
  if (lower.contains('приседания') || lower.contains('жим ногами') || lower.contains('гакк-приседания')) return 'squat';

  // Ноги: Выпады
  if (lower.contains('выпады') || lower.contains('болгарский')) return 'lunge';
  // Ноги: Румынская тяга и наклоны
  if (lower.contains('румынская тяга') || lower.contains('наклоны со штангой')) return 'hinge';

  // Спина: Тяги горизонтальные
  if ((lower.contains('тяга штанги в наклоне') || lower.contains('тяга гантели') || lower.contains('тяга нижнего блока') || lower.contains('тяга резинки к поясу') || lower.contains('тяга т-грифа')) && !lower.contains('подбородку')) return 'back_row_horizontal';

  // Спина: Тяги вертикальные
  if (lower.contains('подтягивания') || lower.contains('тяга верхнего блока')) return 'back_row_vertical';
  // Спина: Шраги
  if (lower.contains('шраги') || lower.contains('разведения в наклоне на трапеции')) return 'shrug';
  // Спина: Поясница (Лодочка = «супермен» из сид-данных)
  if (lower.contains('гиперэкстензия') || lower.contains('лодочка')) return 'lower_back';
  // Спина: Пулловеры
  if (lower.contains('пуловер') || lower.contains('пулловер')) return 'pullover';

  // Плечевые жимы — ПЕРЕД грудными
  if (lower.contains('жим гантелей сидя') ||
      lower.contains('жим штанги стоя') ||
      lower.contains('жим арнольда') ||
      lower.contains('жим гантелей в тренажёре') ||
      lower.contains('жим гантелей в тренажере') ||
      lower.contains('жим в тренажере на плечи') ||
      lower.contains('жим в тренажёре на плечи')) {
    return 'shoulder_press';
  }

  // Грудь: Жимы
  if (lower.contains('жим штанги') || lower.contains('жим гантелей') || lower.contains('жим в тренажере') || lower.contains('жим в тренажёре')) return 'bench_press';
  // Грудь: Разведения/Сведения
  if (lower.contains('сведение рук') ||
      (lower.contains('бабочка') && !lower.contains('обратная бабочка')) ||
      ((lower.contains('разведения гантелей') || lower.contains('разведение гантелей')) &&
          !lower.contains('в стороны') && !lower.contains('заднюю дельту') && !lower.contains('дельт'))) return 'chest_fly';
  // Грудь: Отжимания
  if (lower.contains('отжимания')) return 'pushup';

  // Плечи: Средняя дельта
  if (lower.contains('махи руками в стороны')) return 'shoulder_side';
  if (lower.contains('махи руками перед собой')) return 'shoulder_front';
  if (lower.contains('разведения гантелей в стороны') || lower.contains('махи гантелями в стороны сидя') || lower.contains('махи в сторону на нижнем блоке')) return 'shoulder_side';
  // Плечи: Передняя дельта
  if (lower.contains('махи гантелями перед собой')) return 'shoulder_front';
  // Плечи: Задняя дельта
  if (lower.contains('разведения в наклоне') || lower.contains('махи гантелью в наклоне') || lower.contains('обратные разведения') || lower.contains('разведения гантелей на заднюю дельту') || lower.contains('тяга резинки к лицу') || lower.contains('обратная бабочка')) return 'shoulder_rear';
  // Плечи: Тяга к подбородку
  if (lower.contains('тяга штанги к подбородку') || lower.contains('тяга гантелей к подбородку')) return 'upright_row';

  // Руки: Бицепс
  if (lower.contains('подъём гантелей на бицепс') || lower.contains('подъём штанги на бицепс') || lower.contains('молотковые сгибания') || lower.contains('концентрированный подъём') || lower.contains('подъем на бицепс') || lower.contains('сгибание рук в тренажере')) return 'bicep_curl';
  // Руки: Трицепс
  if (lower.contains('французский жим') || lower.contains('разгибание руки') || lower.contains('разгибание рук на блоке') || lower.contains('отжимания от скамьи (трицепс)') || lower.contains('отжимания узким хватом') || lower.contains('жим штанги узким хватом') || lower.contains('разгибание рук в тренажере')) return 'tricep_extension';

  // Пресс: Планки — ВСЕ варианты, включая «Обратную планку»
  // единая семья — планки больше не встречаются друг с другом ни в одном дне
  if (lower.contains('планка')) return 'plank';
  if (lower.contains('подъём ног') || lower.contains('подъем ног')) return 'leg_raise';
  // Русский твист и скручивания с резинкой — близкие движения
  // на косые с разным сопротивлением, в один день не ставим.
  // Правило ДО общих правил скручиваний, иначе резинку словит ветка
  // crunch_standard, а твист — crunch_side
  if (lower.contains('русский твист') ||
      lower.contains('скручивания с резинкой')) {
    return 'abs_rotation_band';
  }
  // Пресс: Скручивания (стандартные)
  if (lower.contains('скручивания') && !lower.contains('боковые') && !lower.contains('обратные')) return 'crunch_standard';
  // Пресс: Обратные скручивания
  if (lower.contains('обратные скручивания')) return 'crunch_reverse';
  // Пресс: Косые
  if (lower.contains('боковые скручивания') || lower.contains('наклоны в сторону') || lower.contains('повороты корпуса') || lower.contains('русский твист')) return 'crunch_side';

  // YTW-вариант
  if (lower.contains('ytw')) return 'ytw';

  // Если ничего не подошло — уникальное семейство (по имени)
  return name.toLowerCase();
}

// ═══ РЕЖИМ ВЕСА ═══
// 0 — поле веса не нужно (статика, кардио, собственный вес),
// 1 — опционально (утяжелители, резинка, гиперэкстензия без веса),
// 2 — обязательно (снаряд или тренажёр).

const Set<String> _timedNames = {
  'Планка', 'Боковая планка', 'Планка с подъемом руки',
  'Боковая планка с подъемом таза',
  'Стульчик у стены', 'Балансировка на одной ноге',
  'Ходьба на внешней стороне стопы', 'Мячик под стопой (ролл)',
  'Сбор полотенца пальцами ног', 'Вакуум живота', 'Лодочка',
  'Обратная планка',
};

const Set<String> _optionalWeightNames = {
  'Махи ногой назад (на четвереньках)',
  'Махи ногой в сторону (на четвереньках)',
  'Отведение ноги в сторону стоя',
  'Отведение ноги лежа на боку',
  // новое имя комбо вместо старого
  'Отведение ноги в сторону и назад с резинкой',
  'Ходьба с резинкой (Monster Walk)',
  'Подъём ног лёжа',
  'Подъём ног в висе',
  'Подъём ног в висе на турнике (согнутые)',
  'Bird Dog', // 👈 ДОБАВЛЕНО ДЛЯ ОПЦИОНАЛЬНОГО ВЕСА
  // 👇👇👇 НОВОЕ (дек 2025, волна 2) 👇👇👇
  'Сплит-приседания', // работает и без гантелей — вес опционален
  // 👆 КОНЕЦ НОВОГО
};

const Set<String> _weightEquipment = {
  'barbell', 'dumbbells', 'machine', 'cable',
  'ankle_weights',
};

int weightModeFor(Exercise e) {
  final n = e.name.toLowerCase();
  if (_timedNames.contains(e.name)) return 0;
  const cardioWords = [
    'бег', 'дорожк', 'скакалк', 'велотренаж', 'эллипс', 'гребл',
    'степпер', 'кардио', 'берпи', 'скалолаз', 'джеки', 'канат',
    'бой с тенью',
  ];
  if (cardioWords.any(n.contains)) return 0;
  if (n.contains('с утяжелител')) return 2;
  if (_optionalWeightNames.contains(e.name)) return 1;
  if (n.contains('гиперэкстензия') && !n.contains('с весом')) return 1;
  return e.equipment.any(_weightEquipment.contains) ? 2 : 0;
}

// ═════════════════════════════════════════════════════════════
//  ЕДИНАЯ КЛАССИФИКАЦИЯ (миграция v20)
// ═════════════════════════════════════════════════════════════
bool isCardioExercise(Exercise e) {
  final lower = e.name.toLowerCase();
  if (lower.contains('бег') ||
      lower.contains('дорожк') ||
      lower.contains('скакалк') ||
      lower.contains('эллипс') ||
      lower.contains('велотренаж') ||
      lower.contains('велоэргометр') ||
      lower.contains('гребл') ||
      lower.contains('степпер') ||
      lower.contains('кардио')) {
    return true;
  }
  if (lower.contains('скалолаз')) return true;
  if (lower.contains('канат') &&
      (lower.contains('махи') ||
          lower.contains('волны') ||
          lower.contains('бэтл'))) {
    return true;
  }
  const coreGroups = ['abs', 'core', 'obliques'];
  if (e.muscleGroups.any((m) => coreGroups.contains(m))) return false;
  return e.muscleGroups.contains('cardio');
}

String typeOf(Exercise e) {
  if (e.exType != null) return e.exType!;
  if (isCardioExercise(e)) return 'cardio';
  return isBaseExercise(e) ? 'base' : 'isolation';
}

bool isCardioOf(Exercise e) => typeOf(e) == 'cardio';

String familyOf(Exercise e) => e.family ?? getExerciseFamily(e.name);

int weightModeOf(Exercise e) => e.weightMode ?? weightModeFor(e);

// ═════════════════════════════════════════════════════════════
//  ПРОТИВОПОКАЗАНИЯ (миграция v21, фолбэк v21.2)
// ═════════════════════════════════════════════════════════════
const Map<String, List<String>> kContraindications = {
  'knees': [
    'Приседания со штангой', 'Приседания с гантелями',
    'Приседания сумо', 'Приседания сумо с собственным весом',
    'Гакк-приседания (Hack Squat)', 'Приседания в тренажере Смита',
    'Выпады вперёд с гантелями', 'Выпады назад с гантелями',
    'Выпады назад с утяжелителями',
    'Реверанс-выпад', 'Болгарский выпад',
    'Боковые выпады с гантелями', 'Боковые выпады с собственным весом',
    'Обратные выпады с собственным весом',
    'Зашагивания на платформу', 'Зашагивания на платформу с гантелями',
    'Стульчик у стены', 'Прыжки на тумбу', 'Скакалка',
    'Прыжки Джеки (Jumping Jacks)', 'Берпи',
    'Скалолаз (Mountain Climbers)',
    'Бег на месте с высоким подниманием колен',
    // перекаты коленями при ограничении на колени не даём
    'Маятник',
    // 👇👇👇 НОВОЕ (дек 2025, волна 2) 👇👇👇
    'Фронтальные приседания (Front Squat)',
    'Приседания с прыжком',
    'Сплит-приседания',
    // 👆 КОНЕЦ НОВОГО
  ],
  'back': [
    'Приседания со штангой', 'Приседания в тренажере Смита',
    'Гакк-приседания (Hack Squat)', 'Наклоны со штангой',
    'Румынская тяга со штангой', 'Румынская тяга на одной ноге',
    'Румынская тяга на одной ноге с гантелью',
    'Тяга штанги в наклоне', 'Тяга штанги в наклоне обратным хватом',
    'Тяга Т-грифа (T-Bar Row)', 'Тяга гантели одной рукой',
    'Тяга гантели к поясу (в наклоне)', 'Гиперэкстензия с весом',
    // 👇👇👇 НОВОЕ (дек 2025, волна 2) 👇👇👇
    'Становая тяга сумо',
    'Румынская тяга с гантелями',
    'Ролик для пресса (Ab Wheel)',
    // 👆 КОНЕЦ НОВОГО
  ],
  'shoulders': [
    'Жим гантелей сидя', 'Жим гантелей сидя (для верха груди)',
    'Жим штанги стоя', 'Жим Арнольда',
    'Жим гантелей в тренажёре Смита', 'Жим в тренажере на плечи (Shoulder Press)',
    'Тяга штанги к подбородку', 'Тяга гантелей к подбородку',
    'Отжимания на брусьях (акцент на грудь)',
    'Французский жим лёжа', 'Разгибание руки из-за головы',
    'Гребной тренажер',
    'YTW-разведения с утяжелителями',
  ],
  'neck': [],
};

const Map<String, List<String>> kLimitationZones = {
  'knees': ['legs', 'glutes'],
  'back': ['back', 'lower_back'],
  'shoulders': ['shoulders'],
  'neck': [],
};

List<String> contraindicationsFor(String exerciseName) {
  final res = <String>[];
  kContraindications.forEach((code, names) {
    if (names.contains(exerciseName)) res.add(code);
  });
  return res;
}

bool exerciseBlockedByLimitations(Exercise e, List<String> limitations) {
  if (limitations.isEmpty) return false;
  final blocked = limitations.map((l) => l.toLowerCase().trim()).toSet();
  final fieldCodes =
  e.contraindications.map((c) => c.toLowerCase().trim()).toSet();
  if (fieldCodes.any(blocked.contains)) return true;
  for (final lim in blocked) {
    if (kContraindications[lim]?.contains(e.name) ?? false) return true;
  }
  return false;
}

List<String> zonesBlockedByLimitations(List<String> limitations) {
  final zones = <String>{};
  for (final lim in limitations) {
    zones.addAll(kLimitationZones[lim.toLowerCase().trim()] ?? const <String>[]);
  }
  return zones.toList();
}

// ═══ ЕДИНАЯ ПРОВЕРКА ДЛЯ ЭКРАНОВ (правка 8) ═══
const Map<String, List<String>> kZoneExpand = {
  'legs': ['quads', 'hamstrings', 'legs', 'calves', 'feet', 'adductors'], // 👈 НОВОЕ: adductors (волна 2)
  'glutes': ['glutes', 'hamstrings'],
  'abs': ['abs', 'obliques', 'core'],
  'chest': ['chest'],
  'back': ['back', 'lats', 'traps', 'lower_back'],
  'arms': ['arms', 'biceps', 'triceps', 'forearms'],
  'shoulders': ['shoulders', 'traps'],
};

bool exerciseViolatesLimitations(Exercise e, List<String> limitations) {
  if (limitations.isEmpty) return false;
  if (exerciseBlockedByLimitations(e, limitations)) return true;
  final blockedZones = zonesBlockedByLimitations(limitations).toSet();
  for (final m in e.muscleGroups) {
    if (blockedZones.contains(m)) return true;
    for (final zone in blockedZones) {
      if ((kZoneExpand[zone] ?? const <String>[]).contains(m)) return true;
    }
  }
  return false;
}
// ═══ КОНЕЦ ФАЙЛА base_exercises.dart ═══
