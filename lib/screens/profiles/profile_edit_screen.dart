import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/user_profile.dart';
import '../../services/database_helper.dart';
import '../../services/energy_service.dart';
import '../../services/fairy_reaction_service.dart';
import '../../data/fairy_mood.dart';
import '../../services/workout_generator.dart';
import '../main_screen.dart';

class ProfileEditScreen extends StatefulWidget {
  final UserProfile? profile;

  const ProfileEditScreen({super.key, this.profile});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  late TextEditingController _ageController;
  late TextEditingController _heightController;
  late TextEditingController _weightController;

  String _gender = 'female';
  int _age = 30;
  double _height = 170;
  double _weight = 65;
  String _level = 'beginner';
  String _goal = 'tone';
  String _equipment = 'gym'; // gym | home
  final Set<String> _homeEquipment = {};
  int _daysPerWeek = 3;
  List<int> _selectedWeekdays = [];
  int _sessionMinutes = 45;
  String? _timeRangeLabel = '45-60 мин';
  String? _bodyType;

  bool _focusAutoFilled = false;

  final Set<String> _focusAreas = {};
  final Set<String> _limitations = {};

  // 👇 Дом — всегда 2 зоны (как у новичка). Зал — 2/3 по уровню.
  int get _maxFocusAreas {
    if (_equipment == 'home') return 2;
    return _level == 'beginner' ? 2 : 3;
  }

  bool get _weekdaysComplete => _selectedWeekdays.length == _daysPerWeek;

  // 👇 склонение слова «день»
  String _daysWord(int n) {
    if (n % 10 == 1 && n % 100 != 11) return 'день';
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod10 >= 2 && mod10 <= 4 && !(mod100 >= 12 && mod100 <= 14)) {
      return 'дня';
    }
    return 'дней';
  }

  // 👇 Имя для дружелюбных текстов. Если поле пустое — «подруга» / «друг».
  String get _displayName {
    final n = _nameController.text.trim();
    if (n.isNotEmpty) return n;
    return _gender == 'female' ? 'подруга' : 'друг';
  }

  String _effectiveEquipment(UserProfile p) {
    switch (p.equipment) {
      case 'gym':
      case 'mixed':
        return 'gym';
      case 'home':
      case 'dumbbells':
      case 'bodyweight':
      default:
        return 'home';
    }
  }

  static const _homeEquipmentOptions = <(String, String, IconData)>[
    ('dumbbells', 'Гантели', Icons.sports_gymnastics_rounded),
    ('barbell', 'Штанга', Icons.fitness_center_rounded),
    ('resistance_band', 'Резинка', Icons.cable_rounded),
    ('ball', 'Мяч / фитбол', Icons.sports_soccer_rounded),
    ('jump_rope', 'Скакалка', Icons.timeline_rounded),
    ('pull_up_bar', 'Турник / брусья', Icons.horizontal_rule_rounded),
    ('bench', 'Скамья', Icons.chair_rounded),
    ('ankle_weights', 'Утяжелители', Icons.monitor_weight_rounded),
    ('treadmill', 'Дорожка', Icons.directions_run_rounded),
    ('elliptical', 'Эллипс', Icons.air_rounded),
    ('bike', 'Велотренажёр', Icons.pedal_bike_rounded),
    ('rower', 'Гребной тренажёр', Icons.rowing_rounded),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.profile != null) {
      final p = widget.profile!;
      _nameController.text = p.name;
      _gender = p.gender;
      _age = p.age;
      _height = p.height;
      _weight = p.weight;
      _level = p.level;
      _goal = p.goal;
      switch (p.equipment) {
        case 'gym':
        case 'mixed':
          _equipment = 'gym';
          break;
        case 'home':
          _equipment = 'home';
          _homeEquipment.addAll(p.homeEquipment);
          break;
        case 'dumbbells':
          _equipment = 'home';
          _homeEquipment.addAll(['dumbbells', 'resistance_band']);
          break;
        case 'bodyweight':
        default:
          _equipment = 'home';
          break;
      }
      _daysPerWeek = p.daysPerWeek;
      _selectedWeekdays = List<int>.from(p.trainingWeekdays.take(_daysPerWeek));
      _sessionMinutes = p.sessionMinutes;
      _timeRangeLabel = p.timeRangeLabel ?? '45-60 мин';
      _focusAreas.addAll(p.focusAreas.take(_maxFocusAreas));
      _limitations.addAll(p.limitations);
      _bodyType = p.bodyType;
      // 👇 страховка на случай старых данных: мужчинам postpartum не нужен
      if (_gender == 'male') {
        _limitations.remove('postpartum');
      }
    }

    _ageController = TextEditingController(text: _age.toString());
    _heightController = TextEditingController(text: _height.toInt().toString());
    _weightController = TextEditingController(
        text: _weight.toStringAsFixed(_weight % 1 == 0 ? 0 : 1));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_weekdaysComplete) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          _selectedWeekdays.length < _daysPerWeek
              ? 'Добавь ещё ${_daysPerWeek - _selectedWeekdays.length} ${_daysWord(_daysPerWeek - _selectedWeekdays.length)} — выбрано ${_selectedWeekdays.length} из $_daysPerWeek'
              : 'Выбрано больше дней (${_selectedWeekdays.length}), чем тренировок ($_daysPerWeek). Убери лишние',
        ),
        backgroundColor: Colors.deepPurple,
      ));
      return;
    }

    if (_focusAreas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Выберите хотя бы одну фокусную зону')));
      return;
    }

    final finalFocusAreas = _focusAreas.take(_maxFocusAreas).toList();

    var finalGoal = _goal;
    if (_equipment == 'home' &&
        (finalGoal == 'strength' || finalGoal == 'gain_mass')) {
      finalGoal = 'tone';
    }

    // 👇 страховка: мужчине postpartum не сохраняем
    final finalLimitations = _limitations.toList();
    if (_gender == 'male') {
      finalLimitations.remove('postpartum');
    }

    final equipmentChanged = widget.profile != null &&
        _effectiveEquipment(widget.profile!) != _equipment;

    final profile = UserProfile(
      id: widget.profile?.id,
      name: _nameController.text.trim(),
      gender: _gender,
      age: _age,
      height: _height,
      weight: _weight,
      level: _level,
      goal: finalGoal,
      focusAreas: finalFocusAreas,
      limitations: finalLimitations, // 👈 используем очищенный список
      equipment: _equipment,
      homeEquipment: _equipment == 'home'
          ? _homeEquipment.toList()
          : <String>[],
      daysPerWeek: _daysPerWeek,
      trainingWeekdays: _selectedWeekdays,
      sessionMinutes: _sessionMinutes,
      timeRangeLabel: _timeRangeLabel,
      createdAt: widget.profile?.createdAt,
      bodyType: _bodyType,
      avatarPath: widget.profile?.avatarPath,
      beforePhotoPath: widget.profile?.beforePhotoPath,
      beforeSidePath: widget.profile?.beforeSidePath,
      beforeBackPath: widget.profile?.beforeBackPath,
    );

    try {
      if (widget.profile == null) {
        final newId = await DatabaseHelper.instance.addProfile(profile);
        await EnergyService.grantWelcomeBonus(newId);

        FairyReactionService().sayOnNext(
          'Профиль создан! Тебе начислено 30 единиц жизненной энергии. '
              'Загляни в Сад Феи и посади свой первый цветок 🌱',
          mood: FairyMood.party,
        );
      } else {
        await DatabaseHelper.instance.updateProfile(profile);

        if (equipmentChanged) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Место тренировок изменилось — обновляем план...'),
              duration: Duration(seconds: 2),
            ));
          }
          await DatabaseHelper.instance
              .deleteUnfinishedWorkoutDays(profile.id!);
          await WorkoutGenerator.generateMonthPlan(profile);
        }
      }

      if (!mounted) return;

      if (widget.profile == null) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainScreen()),
              (route) => false,
        );
      } else {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.profile != null;

    return Scaffold(
      appBar: AppBar(
          title: Text(isEdit ? 'Редактировать' : 'Создать профиль')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'Имя профиля',
                  hintText: 'Я, Жена, Муж...',
                  prefixIcon: Icon(Icons.person_rounded)),
              validator: (v) => v?.isEmpty ?? true ? 'Введите имя' : null,
            ),
            const SizedBox(height: 24),

            _sectionTitle('Пол'),
            Row(
              children: [
                Expanded(
                    child: _choiceButton(
                        label: 'Женский',
                        icon: Icons.female_rounded,
                        isSelected: _gender == 'female',
                        onTap: () => setState(() => _gender = 'female'))),
                const SizedBox(width: 12),
                Expanded(
                    child: _choiceButton(
                        label: 'Мужской',
                        icon: Icons.male_rounded,
                        isSelected: _gender == 'male',
                        // 👇 при смене на мужской снимаем postpartum
                        onTap: () => setState(() {
                          _gender = 'male';
                          _limitations.remove('postpartum');
                        }))),
              ],
            ),
            const SizedBox(height: 24),

            _sectionTitle('Параметры'),
            _buildHybridSlider(
              label: 'Возраст',
              controller: _ageController,
              value: _age.toDouble(),
              min: 14, max: 90, divisions: 76, unit: 'лет',
              onChanged: (v) {
                setState(() => _age = v.toInt());
                _ageController.text = _age.toString();
              },
              onTextChanged: (text) {
                final parsed = int.tryParse(text);
                if (parsed != null && parsed >= 14 && parsed <= 90) {
                  setState(() => _age = parsed);
                }
              },
            ),
            _buildHybridSlider(
              label: 'Рост',
              controller: _heightController,
              value: _height,
              min: 130, max: 220, divisions: 90, unit: 'см',
              onChanged: (v) {
                setState(() => _height = v);
                _heightController.text = _height.toInt().toString();
              },
              onTextChanged: (text) {
                final parsed = double.tryParse(text);
                if (parsed != null && parsed >= 130 && parsed <= 220) {
                  setState(() => _height = parsed);
                }
              },
            ),
            _buildHybridSlider(
              label: 'Вес',
              controller: _weightController,
              value: _weight,
              min: 35, max: 200, divisions: 165, unit: 'кг',
              onChanged: (v) {
                setState(() => _weight = v);
                _weightController.text =
                    _weight.toStringAsFixed(_weight % 1 == 0 ? 0 : 1);
              },
              onTextChanged: (text) {
                final parsed = double.tryParse(text);
                if (parsed != null && parsed >= 35 && parsed <= 200) {
                  setState(() => _weight = parsed);
                }
              },
            ),
            const SizedBox(height: 24),

            _sectionTitle('Уровень подготовки'),
            ..._buildOptions(
              options: const [
                ('beginner', 'Новичок', Icons.looks_one_rounded),
                ('intermediate', 'Средний', Icons.looks_two_rounded),
                ('advanced', 'Продвинутый', Icons.looks_3_rounded),
              ],
              selected: _level,
              onSelected: (v) => setState(() {
                _level = v;
                if (_focusAreas.length > _maxFocusAreas) {
                  final list = _focusAreas.toList();
                  _focusAreas.clear();
                  _focusAreas.addAll(list.take(_maxFocusAreas));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(
                          'Для этого уровня доступно не более $_maxFocusAreas фокусных зон')));
                }
                if (_focusAutoFilled && _bodyType != null) {
                  final Map<String, List<String>> bodyTypeZones = {
                    'pear': ['glutes', 'shoulders', 'legs'],
                    'apple': ['abs', 'legs', 'back'],
                    'hourglass': ['glutes', 'abs', 'legs'],
                    'rectangle': ['glutes', 'shoulders', 'legs'],
                    'inverted_triangle': ['glutes', 'legs', 'abs'],
                  };
                  if (bodyTypeZones.containsKey(_bodyType)) {
                    _focusAreas.clear();
                    _focusAreas.addAll(
                        bodyTypeZones[_bodyType]!.take(_maxFocusAreas));
                  }
                }
              }),
            ),
            const SizedBox(height: 24),

            _sectionTitle('Где тренируешься?'),
            Row(
              children: [
                Expanded(
                  child: _choiceButton(
                    label: 'Тренажёрный зал',
                    icon: Icons.fitness_center_rounded,
                    isSelected: _equipment == 'gym',
                    onTap: () => setState(() {
                      _equipment = 'gym';
                      _homeEquipment.clear();
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _choiceButton(
                    label: 'Дом',
                    icon: Icons.home_rounded,
                    isSelected: _equipment == 'home',
                    onTap: () {
                      final hadTooMany = _focusAreas.length > 2;
                      final hadHeavyGoal =
                          _goal == 'strength' || _goal == 'gain_mass';
                      setState(() {
                        _equipment = 'home';
                        if (hadTooMany) {
                          final list = _focusAreas.toList();
                          _focusAreas.clear();
                          _focusAreas.addAll(list.take(2));
                        }
                        if (hadHeavyGoal) _goal = 'tone';
                      });
                      if (hadTooMany) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Для дома доступно не более 2 фокусных зон')),
                        );
                      }
                      if (hadHeavyGoal) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text(
                                'Сила и масса недоступны для домашних тренировок — цель изменена на «Тонус»')));
                      }
                    },
                  ),
                ),
              ],
            ),

            if (_equipment == 'home') ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _homeEquipment.isEmpty
                                ? 'Ничего не отмечено — план будет только на своём теле'
                                : 'Отмечено: ${_homeEquipment.length} шт.',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8, runSpacing: 8,
                      children: _homeEquipmentOptions.map((opt) {
                        final (code, label, icon) = opt;
                        final isSelected = _homeEquipment.contains(code);
                        return FilterChip(
                          avatar: Icon(
                            icon,
                            size: 16,
                            color: isSelected
                                ? Colors.white
                                : Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6),
                          ),
                          label: Text(
                            label,
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurface,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                          selected: isSelected,
                          onSelected: (v) => setState(() {
                            if (v) {
                              _homeEquipment.add(code);
                            } else {
                              _homeEquipment.remove(code);
                            }
                          }),
                          backgroundColor:
                          Theme.of(context).colorScheme.surface,
                          selectedColor:
                          Theme.of(context).colorScheme.primary,
                          checkmarkColor: Colors.white,
                          side: BorderSide(
                            color: isSelected
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.3),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),

            _sectionTitle('Тип фигуры'),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 20, color: Colors.amber.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(
                          'Тип фигуры — это генетика. Тренировки не изменят её на 100%, но помогут подчеркнуть достоинства и создать гармоничные пропорции.',
                          style: TextStyle(
                              fontSize: 12, color: Colors.amber.shade900))),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ..._buildBodyTypeOptions(),
            const SizedBox(height: 24),

            _sectionTitle('Фокусные зоны (макс. $_maxFocusAreas)'),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: [
                _focusChip('glutes', 'Ягодицы'),
                _focusChip('legs', 'Ноги'),
                _focusChip('abs', 'Пресс'),
                _focusChip('chest', 'Грудь'),
                _focusChip('back', 'Спина'),
                _focusChip('arms', 'Руки'),
                _focusChip('shoulders', 'Плечи'),
                _focusChip('cardio', 'Кардио-день',
                    isDisabled: _daysPerWeek < 3),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                          _focusAreas.isEmpty
                              ? Icons.info_outline_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(
                            _focusAreas.isEmpty
                                ? 'Для уровня «${_getLevelLabel(_level)}» доступно до $_maxFocusAreas зон.'
                                : 'Для уровня «${_getLevelLabel(_level)}» выбрано ${_focusAreas.length} из $_maxFocusAreas: ${_focusAreas.map(_getZoneLabel).join(', ')}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary),
                          )),
                    ],
                  ),
                  if (_focusAutoFilled) ...[
                    const SizedBox(height: 6),
                    Text(
                        'Зоны подобраны по типу фигуры «${_getBodyTypeLabel(_bodyType)}». Ты можешь их подтвердить или выбрать вручную.',
                        style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.8))),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                            child: OutlinedButton(
                                onPressed: () =>
                                    setState(() => _focusAutoFilled = false),
                                child: const Text('Подтвердить',
                                    style: TextStyle(fontSize: 13)))),
                        const SizedBox(width: 8),
                        Expanded(
                            child: TextButton(
                                onPressed: () => setState(() {
                                  _focusAreas.clear();
                                  _focusAutoFilled = false;
                                }),
                                child: const Text('Выбрать вручную',
                                    style: TextStyle(fontSize: 13)))),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            _sectionTitle('Цель'),
            ..._buildOptions(
              options: _equipment == 'home'
                  ? const [
                ('lose_weight', 'Похудеть', Icons.trending_down_rounded),
                ('tone', 'Тонус', Icons.favorite_rounded),
              ]
                  : const [
                ('lose_weight', 'Похудеть', Icons.trending_down_rounded),
                ('gain_mass', 'Набрать массу', Icons.trending_up_rounded),
                ('tone', 'Тонус', Icons.favorite_rounded),
                ('strength', 'Сила', Icons.bolt_rounded),
              ],
              selected: _goal,
              onSelected: (v) => setState(() => _goal = v),
            ),
            const SizedBox(height: 24),

            // ═══ ОГРАНИЧЕНИЯ / ТРАВМЫ ═══
            _sectionTitle('Ограничения / травмы'),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: [
                _chip('back', 'Спина', _limitations),
                _chip('knees', 'Колени', _limitations),
                _chip('shoulders', 'Плечи', _limitations),
                _chip('neck', 'Шея', _limitations),
                // 👇 для мужчин неактивен
                _chip(
                  'postpartum',
                  'После родов',
                  _limitations,
                  isDisabled: _gender == 'male',
                ),
              ],
            ),
            if (_limitations.contains('postpartum')) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        size: 18, color: Colors.amber),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$_displayName, бережный режим: исключим прыжки, скручивания на пресс и тяжёлые осевые нагрузки со штангой. '
                            'Начинай тренировки только после разрешения врача (обычно через 6–8 недель; после кесарева — по показаниям).',
                        style: const TextStyle(fontSize: 12, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),

            _sectionTitle('Дней в неделю'),
            _buildSlider(
              label: 'Тренировок',
              value: _daysPerWeek.toDouble(),
              min: 2, max: 6, divisions: 4, unit: 'дн',
              onChanged: (v) => setState(() {
                _daysPerWeek = v.toInt();
                if (_daysPerWeek < 3) _focusAreas.remove('cardio');
                if (_selectedWeekdays.length > _daysPerWeek) {
                  _selectedWeekdays =
                      _selectedWeekdays.take(_daysPerWeek).toList();
                }
              }),
            ),
            const SizedBox(height: 24),

            _sectionTitle('Дни тренировок'),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _weekdaysComplete
                      ? Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.3)
                      : Theme.of(context)
                      .colorScheme
                      .error
                      .withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _weekdaysComplete
                            ? Icons.check_circle_outline_rounded
                            : Icons.info_outline_rounded,
                        size: 18,
                        color: _weekdaysComplete
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _weekdaysComplete
                              ? 'Выбрано ${_selectedWeekdays.length} из $_daysPerWeek. Не сможете в день — перенесёте тренировку прямо из плана'
                              : _selectedWeekdays.isEmpty
                              ? 'Выберите $_daysPerWeek ${_daysWord(_daysPerWeek)} — план ляжет именно на них'
                              : 'Добавь ещё ${_daysPerWeek - _selectedWeekdays.length} ${_daysWord(_daysPerWeek - _selectedWeekdays.length)} — выбрано ${_selectedWeekdays.length} из $_daysPerWeek',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _weekdaysComplete
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8, runSpacing: 8,
                    children: List.generate(7, (i) => _weekdayChip(i + 1)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            _sectionTitle('Время тренировки'),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: [
                _timeChip('45-60 мин', 45),
                _timeChip('60-75 мин', 60),
                _timeChip('75-90 мин', 75),
                _timeChip('90+ мин', 90),
              ],
            ),
            const SizedBox(height: 32),

            ElevatedButton.icon(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: _weekdaysComplete
                    ? null
                    : Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.4),
              ),
              icon: const Icon(Icons.check_rounded),
              label: Text(isEdit ? 'Сохранить' : 'Создать профиль'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _weekdayChip(int weekday) {
    final theme = Theme.of(context);
    const names = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    final isSelected = _selectedWeekdays.contains(weekday);
    final isMax = _selectedWeekdays.length >= _daysPerWeek;

    return FilterChip(
      label: Text(
        names[weekday - 1],
        style: TextStyle(
          color: (!isSelected && isMax)
              ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
              : isSelected
              ? Colors.white
              : theme.colorScheme.onSurface,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: isSelected,
      onSelected: (v) => setState(() {
        if (v) {
          if (isMax) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(
                    'Вы тренируетесь $_daysPerWeek ${_daysWord(_daysPerWeek)} в неделю — выберите столько же дней')));
            return;
          }
          _selectedWeekdays.add(weekday);
          _selectedWeekdays.sort();
        } else {
          _selectedWeekdays.remove(weekday);
        }
      }),
      backgroundColor: theme.colorScheme.surface,
      selectedColor: theme.colorScheme.primary,
      checkmarkColor: Colors.white,
      side: BorderSide(
        color: isSelected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurface.withValues(alpha: 0.3),
      ),
    );
  }

  Widget _timeChip(String label, int minutes) {
    final theme = Theme.of(context);
    final isSelected = _timeRangeLabel == label;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: isSelected ? Colors.white : theme.colorScheme.onSurface,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: isSelected,
      onSelected: (v) {
        if (v) {
          setState(() {
            _timeRangeLabel = label;
            _sessionMinutes = minutes;
          });
        }
      },
      backgroundColor: theme.colorScheme.surface,
      selectedColor: theme.colorScheme.primary,
      checkmarkColor: Colors.white,
      side: BorderSide(
        color: isSelected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurface.withValues(alpha: 0.3),
      ),
    );
  }

  Widget _focusChip(String code, String label, {bool isDisabled = false}) {
    final theme = Theme.of(context);
    final isSelected = _focusAreas.contains(code);
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          color: isDisabled
              ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
              : isSelected
              ? Colors.white
              : theme.colorScheme.onSurface,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: isSelected,
      onSelected: isDisabled
          ? null
          : (v) {
        setState(() {
          if (v) {
            if (_focusAreas.length >= _maxFocusAreas) {
              final msg = _equipment == 'home'
                  ? 'Для дома доступно не более 2 фокусных зон'
                  : 'Для этого уровня можно выбрать не больше $_maxFocusAreas зон';
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(msg)));
              return;
            }
            _focusAreas.add(code);
          } else {
            _focusAreas.remove(code);
          }
          _focusAutoFilled = false;
        });
      },
      backgroundColor: theme.colorScheme.surface,
      selectedColor: theme.colorScheme.primary,
      checkmarkColor: Colors.white,
      side: BorderSide(
        color: isSelected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurface.withValues(alpha: 0.3),
      ),
    );
  }

  List<Widget> _buildBodyTypeOptions() {
    final types = [
      ('pear', 'Груша',
      'Узкие плечи, широкие бедра. Акцент: плечи (для баланса) и ягодицы.'),
      ('apple', 'Яблоко',
      'Широкие плечи и бедра, акцент в животе. Акцент: пресс, ноги, спина.'),
      ('hourglass', 'Песочные часы',
      'Сбалансированные плечи и бедра, талия. Акцент: ягодицы, пресс.'),
      ('rectangle', 'Прямоугольник',
      'Плечи = бедра, талия слабо выражена. Акцент: ягодицы, плечи.'),
      ('inverted_triangle', 'Перевернутый треугольник',
      'Широкие плечи, узкие бедра. Акцент: ягодицы, ноги.'),
    ];

    return types.map((t) {
      final (code, label, desc) = t;
      final isSelected = _bodyType == code;
      final theme = Theme.of(context);

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GestureDetector(
          onTap: () => setState(() {
            _bodyType = code;
            final Map<String, List<String>> bodyTypeZones = {
              'pear': ['glutes', 'shoulders', 'legs'],
              'apple': ['abs', 'legs', 'back'],
              'hourglass': ['glutes', 'abs', 'legs'],
              'rectangle': ['glutes', 'shoulders', 'legs'],
              'inverted_triangle': ['glutes', 'legs', 'abs'],
            };
            if (bodyTypeZones.containsKey(code)) {
              _focusAreas.clear();
              _focusAreas.addAll(
                  bodyTypeZones[code]!.take(_maxFocusAreas));
              _focusAutoFilled = true;
            }
          }),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.colorScheme.primary.withValues(alpha: 0.12)
                  : theme.colorScheme.surface,
              border: Border.all(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface.withValues(alpha: 0.1),
                  width: isSelected ? 2 : 1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                    isSelected
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    color: isSelected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withValues(alpha: 0.4)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurface)),
                      const SizedBox(height: 2),
                      Text(desc,
                          style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text,
          style:
          const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
    );
  }

  Widget _choiceButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.15)
              : theme.colorScheme.surface,
          border: Border.all(
              color: isSelected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurface.withValues(alpha: 0.15),
              width: isSelected ? 2 : 1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.6)),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    fontWeight:
                    isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface)),
          ],
        ),
      ),
    );
  }

  Widget _buildHybridSlider({
    required String label,
    required TextEditingController controller,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String unit,
    required ValueChanged<double> onChanged,
    required ValueChanged<String> onTextChanged,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: theme.textTheme.bodyLarge),
              SizedBox(
                width: 80, height: 36,
                child: TextField(
                  controller: controller,
                  keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
                  ],
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary),
                  decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 4),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8))),
                  onChanged: onTextChanged,
                ),
              ),
              Text(unit,
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.6))),
            ],
          ),
          Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String unit,
    required ValueChanged<double> onChanged,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(label, style: theme.textTheme.bodyLarge),
            Text('${value.toInt()} $unit',
                style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary)),
          ]),
          Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged),
        ],
      ),
    );
  }

  List<Widget> _buildOptions({
    required List<(String, String, IconData)> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    return options.map((opt) {
      final (value, label, icon) = opt;
      final isSelected = selected == value;
      final theme = Theme.of(context);

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GestureDetector(
          onTap: () => onSelected(value),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.colorScheme.primary.withValues(alpha: 0.12)
                  : theme.colorScheme.surface,
              border: Border.all(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface.withValues(alpha: 0.1),
                  width: isSelected ? 2 : 1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(icon,
                    color: isSelected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                const SizedBox(width: 12),
                Text(label,
                    style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: isSelected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurface)),
                const Spacer(),
                if (isSelected)
                  Icon(Icons.check_circle_rounded,
                      color: theme.colorScheme.primary),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  // 👇 добавлен isDisabled
  Widget _chip(String value, String label, Set<String> collection,
      {bool isDisabled = false}) {
    final theme = Theme.of(context);
    final isSelected = collection.contains(value);
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          color: isDisabled
              ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
              : isSelected
              ? Colors.white
              : theme.colorScheme.onSurface,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: isSelected,
      onSelected: isDisabled
          ? null
          : (v) => setState(() {
        if (v) {
          collection.add(value);
        } else {
          collection.remove(value);
        }
      }),
      backgroundColor: theme.colorScheme.surface,
      selectedColor: theme.colorScheme.primary,
      checkmarkColor: Colors.white,
      side: BorderSide(
        color: isSelected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurface
            .withValues(alpha: isDisabled ? 0.15 : 0.3),
      ),
    );
  }

  String _getZoneLabel(String code) {
    const labels = {
      'glutes': 'Ягодицы', 'legs': 'Ноги', 'abs': 'Пресс', 'chest': 'Грудь',
      'back': 'Спина', 'arms': 'Руки', 'shoulders': 'Плечи', 'cardio': 'Кардио',
    };
    return labels[code] ?? code;
  }

  String _getLevelLabel(String level) {
    const labels = {
      'beginner': 'Новичок',
      'intermediate': 'Средний',
      'advanced': 'Продвинутый',
    };
    return labels[level] ?? level;
  }

  String _getBodyTypeLabel(String? type) {
    if (type == null) return 'не выбран';
    const labels = {
      'pear': 'Груша',
      'apple': 'Яблоко',
      'hourglass': 'Песочные часы',
      'rectangle': 'Прямоугольник',
      'inverted_triangle': 'Перевернутый треугольник',
    };
    return labels[type] ?? type;
  }
}
// ═══ КОНЕЦ ФАЙЛА profile_edit_screen.dart ═══