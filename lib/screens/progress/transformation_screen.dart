import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/user_profile.dart';
import '../../models/transformation_photo.dart';
import '../../models/body_measurement.dart';
import '../../services/database_helper.dart';

class TransformationScreen extends StatefulWidget {
  final UserProfile profile;

  const TransformationScreen({super.key, required this.profile});

  @override
  State<TransformationScreen> createState() => _TransformationScreenState();
}

class _TransformationScreenState extends State<TransformationScreen> {
  final ImagePicker _picker = ImagePicker();
  List<TransformationPhoto> _photos = [];
  Map<int, BodyMeasurement> _measurements = {}; // ключ: месяц (0 = «До»)
  late UserProfile _profile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    final freshProfile = await DatabaseHelper.instance.getProfileById(_profile.id!);
    final photos = await DatabaseHelper.instance.getTransformationPhotos(_profile.id!);
    final measurements = await DatabaseHelper.instance.getAllMeasurements(_profile.id!);

    setState(() {
      if (freshProfile != null) _profile = freshProfile;
      _photos = photos;
      _measurements = measurements;
      _loading = false;
    });
  }

  Future<void> _pickImage({
    required String type, // 'before' | 'after'
    int month = 1,
    String angle = 'front',
  }) async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );
    if (image == null) return;

    final bytes = await image.readAsBytes();
    final base64String = base64Encode(bytes);

    if (type == 'before') {
      // Обновляем профиль (сохраняем фото "До")
      UserProfile updated = _profile;
      if (angle == 'front') updated = _profile.copyWith(beforePhotoPath: base64String);
      if (angle == 'side') updated = _profile.copyWith(beforeSidePath: base64String);
      if (angle == 'back') updated = _profile.copyWith(beforeBackPath: base64String);

      await DatabaseHelper.instance.updateProfile(updated);
      _profile = updated;
    } else {
      // Добавляем фото "После"
      final existing = _photos.where((p) => p.monthNumber == month && p.angle == angle).toList();
      for (var p in existing) {
        if (p.id != null) await DatabaseHelper.instance.deleteTransformationPhoto(p.id!);
      }

      final newPhoto = TransformationPhoto(
        profileId: _profile.id!,
        imagePath: base64String,
        monthNumber: month,
        angle: angle,
        createdAt: DateTime.now(),
      );
      await DatabaseHelper.instance.addTransformationPhoto(newPhoto);
    }

    _loadPhotos();
  }

  void _showFullScreenImage(String base64String, String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
            title: Text(title, style: const TextStyle(color: Colors.white)),
          ),
          body: Center(
            child: InteractiveViewer(
              panEnabled: true,
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.memory(base64Decode(base64String), fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  // ═══ Шторка создания нового месяца: 3 фото + замеры ═══
  Future<void> _showMonthEditor(int month) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _MonthEditorSheet(
        month: month,
        profileId: _profile.id!,
        picker: _picker,
      ),
    );
    _loadPhotos();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final Map<int, List<TransformationPhoto>> photosByMonth = {};
    for (var p in _photos) {
      photosByMonth.putIfAbsent(p.monthNumber, () => []).add(p);
    }
    // Месяцы — из фото И из замеров (месяц может существовать без фото)
    final monthSet = <int>{
      ...photosByMonth.keys,
      ..._measurements.keys.where((m) => m > 0),
    };
    final sortedMonths = monthSet.toList()..sort();

    return Scaffold(
      appBar: AppBar(title: const Text('Моя трансформация')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Твой прогресс', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Делай фото с трёх ракурсов и записывай замеры — так прогресс виднее.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 24),

          // ═══ Блок "До" с 3 ракурсами ═══
          Text('Начало пути (До)', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildBeforeSlot(theme, 'front', 'Спереди', _profile.beforePhotoPath),
              const SizedBox(width: 8),
              _buildBeforeSlot(theme, 'side', 'Сбоку', _profile.beforeSidePath),
              const SizedBox(width: 8),
              _buildBeforeSlot(theme, 'back', 'Сзади', _profile.beforeBackPath),
            ],
          ),
          const SizedBox(height: 16),
          MeasurementFields(
            profileId: _profile.id!,
            monthNumber: 0,
            title: 'Замеры «До»',
            initial: _measurements[0],
          ),

          const SizedBox(height: 32),
          Text('История по месяцам', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 16),

          ...sortedMonths.map((month) {
            return _buildMonthCard(theme, month, photosByMonth[month] ?? []);
          }),

          if (sortedMonths.isEmpty || sortedMonths.last < 12)
            _buildAddMonthButton(context, sortedMonths.isEmpty ? 1 : sortedMonths.last + 1),
        ],
      ),
    );
  }

  Widget _buildBeforeSlot(ThemeData theme, String angle, String label, String? base64) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (base64 != null && base64.isNotEmpty) {
            _showFullScreenImage(base64, 'Фото «До» · $label');
          } else {
            _pickImage(type: 'before', angle: angle);
          }
        },
        child: AspectRatio(
          aspectRatio: 0.75,
          child: Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.3), width: 1.5),
              image: base64 != null && base64.isNotEmpty
                  ? DecorationImage(
                image: MemoryImage(base64Decode(base64)),
                fit: BoxFit.contain,
              )
                  : null,
            ),
            child: base64 == null || base64.isEmpty
                ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, color: theme.colorScheme.primary),
                const SizedBox(height: 4),
                Text(label, style: TextStyle(fontSize: 10, color: theme.colorScheme.primary)),
              ],
            )
                : Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(10.5)),
                ),
                child: Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 10)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthCard(ThemeData theme, int month, List<TransformationPhoto> photos) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Месяц $month', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildAfterSlot(theme, month, 'front', 'Спереди', photos),
                const SizedBox(width: 8),
                _buildAfterSlot(theme, month, 'side', 'Сбоку', photos),
                const SizedBox(width: 8),
                _buildAfterSlot(theme, month, 'back', 'Сзади', photos),
              ],
            ),
            const SizedBox(height: 16),
            MeasurementFields(
              key: ValueKey('measurements_$month'),
              profileId: _profile.id!,
              monthNumber: month,
              title: 'Замеры месяца',
              initial: _measurements[month],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAfterSlot(ThemeData theme, int month, String angle, String label, List<TransformationPhoto> photos) {
    final photo = photos.where((p) => p.angle == angle).firstOrNull;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (photo != null) {
            _showFullScreenImage(photo.imagePath, 'Месяц $month · $label');
          } else {
            _pickImage(type: 'after', month: month, angle: angle);
          }
        },
        child: AspectRatio(
          aspectRatio: 0.75,
          child: Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: photo != null ? theme.colorScheme.primary.withValues(alpha: 0.5) : theme.colorScheme.onSurface.withValues(alpha: 0.1),
                width: 1.5,
              ),
              image: photo != null
                  ? DecorationImage(
                image: MemoryImage(base64Decode(photo.imagePath)),
                fit: BoxFit.contain,
              )
                  : null,
            ),
            child: photo == null
                ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, color: theme.colorScheme.primary.withValues(alpha: 0.5)),
                const SizedBox(height: 4),
                Text(label, style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
              ],
            )
                : Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(10.5)),
                ),
                child: Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 10)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddMonthButton(BuildContext context, int nextMonth) {
    return OutlinedButton.icon(
      onPressed: () => _showMonthEditor(nextMonth),
      icon: const Icon(Icons.calendar_month_rounded),
      label: Text('Добавить месяц $nextMonth'),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  ШТОРКА НОВОГО МЕСЯЦА: 3 ракурса фото + все замеры
// ═══════════════════════════════════════════════════════════════

class _MonthEditorSheet extends StatefulWidget {
  final int month;
  final int profileId;
  final ImagePicker picker;

  const _MonthEditorSheet({
    required this.month,
    required this.profileId,
    required this.picker,
  });

  @override
  State<_MonthEditorSheet> createState() => _MonthEditorSheetState();
}

class _MonthEditorSheetState extends State<_MonthEditorSheet> {
  final GlobalKey<MeasurementFieldsState> _measurementsKey =
  GlobalKey<MeasurementFieldsState>();

  final Map<String, Uint8List?> _previews = {
    'front': null,
    'side': null,
    'back': null,
  };
  bool _saving = false;

  Future<void> _pick(String angle) async {
    final XFile? image = await widget.picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );
    if (image == null) return;
    final bytes = await image.readAsBytes();
    setState(() => _previews[angle] = bytes);
  }

  Future<void> _saveMonth() async {
    final hasPhotos = _previews.values.any((b) => b != null);
    final fieldsState = _measurementsKey.currentState;
    final hasMeasurements = fieldsState?.hasAnyValue ?? false;

    if (!hasPhotos && !hasMeasurements) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Добавьте фото или заполните хотя бы один замер'),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    // 1. Сохраняем замеры (если заполнены)
    if (hasMeasurements) {
      await fieldsState!.save();
    }

    // 2. Сохраняем фото
    for (final entry in _previews.entries) {
      final bytes = entry.value;
      if (bytes == null) continue;

      final all = await DatabaseHelper.instance.getTransformationPhotos(widget.profileId);
      final existing = all.where(
            (p) => p.monthNumber == widget.month && p.angle == entry.key,
      );
      for (final p in existing) {
        if (p.id != null) await DatabaseHelper.instance.deleteTransformationPhoto(p.id!);
      }

      await DatabaseHelper.instance.addTransformationPhoto(TransformationPhoto(
        profileId: widget.profileId,
        imagePath: base64Encode(bytes),
        monthNumber: widget.month,
        angle: entry.key,
        createdAt: DateTime.now(),
      ));
    }

    if (!mounted) return;
    Navigator.pop(context);
  }

  Widget _slot(String angle, String label) {
    final theme = Theme.of(context);
    final bytes = _previews[angle];

    return Expanded(
      child: GestureDetector(
        onTap: () => _pick(angle),
        child: AspectRatio(
          aspectRatio: 0.75,
          child: Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: bytes != null
                    ? theme.colorScheme.primary.withValues(alpha: 0.5)
                    : theme.colorScheme.onSurface.withValues(alpha: 0.2),
                width: 1.5,
              ),
              image: bytes != null
                  ? DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover)
                  : null,
            ),
            child: bytes == null
                ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, size: 22,
                    color: theme.colorScheme.primary.withValues(alpha: 0.7)),
                const SizedBox(height: 4),
                Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 10,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
              ],
            )
                : Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(11.5)),
                ),
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 10)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Месяц ${widget.month}', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Фото с трёх ракурсов и замеры — можно заполнить частично.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _slot('front', 'Спереди'),
                  const SizedBox(width: 8),
                  _slot('side', 'Сбоку'),
                  const SizedBox(width: 8),
                  _slot('back', 'Сзади'),
                ],
              ),
              const SizedBox(height: 16),
              MeasurementFields(
                key: _measurementsKey,
                profileId: widget.profileId,
                monthNumber: widget.month,
                title: 'Замеры месяца',
                showSaveButton: false,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _saveMonth,
                  icon: _saving
                      ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Сохранить месяц'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  БЛОК ЗАМЕРОВ — группы полей с подсказками, как мерить
// ═══════════════════════════════════════════════════════════════

class MeasurementFields extends StatefulWidget {
  final int profileId;
  final int monthNumber;
  final String title;
  final BodyMeasurement? initial;
  final bool showSaveButton;

  const MeasurementFields({
    super.key,
    required this.profileId,
    required this.monthNumber,
    required this.title,
    this.initial,
    this.showSaveButton = true,
  });

  @override
  State<MeasurementFields> createState() => MeasurementFieldsState();
}

class MeasurementFieldsState extends State<MeasurementFields> {
  late final Map<String, TextEditingController> _controllers;
  bool _expanded = false;
  bool _saving = false;
  bool _saved = false;

  static const String _cm = ' см';

  /// Группы замеров: заголовок → (ключ, подпись, подсказка как мерить)
  static const List<(String, List<(String, String, String)>)> _groups = [
    ('Тело', [
      ('weight', 'Вес, кг', 'Утром натощак, после туалета, без одежды'),
      ('neck', 'Шея,$_cm', 'Под кадыком, лента горизонтально, без натяжения'),
      ('chest', 'Грудь,$_cm', 'По самым выступающим точкам груди, лента параллельно полу'),
      ('waist', 'Талия,$_cm', 'На уровне пупка, живот расслаблен, не втягивать'),
      ('hips', 'Бёдра,$_cm', 'По самым выступающим точкам ягодиц'),
    ]),
    ('Руки', [
      ('armLeft', 'Левая рука,$_cm', 'Бицепс: самая широкая точка, рука расслаблена'),
      ('armRight', 'Правая рука,$_cm', 'Бицепс: самая широкая точка, рука расслаблена'),
    ]),
    ('Бёдра', [
      ('thighLeft', 'Левое бедро,$_cm', 'Самая широкая часть бедра, стоя'),
      ('thighRight', 'Правое бедро,$_cm', 'Самая широкая часть бедра, стоя'),
    ]),
    ('Голени', [
      ('calfLeft', 'Левая голень,$_cm', 'Икра: самая широкая точка, стоя'),
      ('calfRight', 'Правая голень,$_cm', 'Икра: самая широкая точка, стоя'),
    ]),
  ];

  @override
  void initState() {
    super.initState();
    final m = widget.initial;
    _controllers = {
      'weight': TextEditingController(text: _fmt(m?.weight)),
      'neck': TextEditingController(text: _fmt(m?.neck)),
      'chest': TextEditingController(text: _fmt(m?.chest)),
      'waist': TextEditingController(text: _fmt(m?.waist)),
      'hips': TextEditingController(text: _fmt(m?.hips)),
      'armLeft': TextEditingController(text: _fmt(m?.armLeft)),
      'armRight': TextEditingController(text: _fmt(m?.armRight)),
      'thighLeft': TextEditingController(text: _fmt(m?.thighLeft)),
      'thighRight': TextEditingController(text: _fmt(m?.thighRight)),
      'calfLeft': TextEditingController(text: _fmt(m?.calfLeft)),
      'calfRight': TextEditingController(text: _fmt(m?.calfRight)),
    };
    // Блок раскрыт сразу, если замеров ещё нет — чтобы пользователь их заметил
    _expanded = m == null;
  }

  String _fmt(double? v) => v == null ? '' : _trimZero(v);

  static String _trimZero(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  double? _parse(String text) {
    final normalized = text.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  bool get hasAnyValue =>
      _controllers.values.any((c) => c.text.trim().isNotEmpty);

  /// Сохраняет замеры. Вызывается и внутренней кнопкой,
  /// и шторкой нового месяца (через GlobalKey).
  Future<void> save() async {
    if (_saving) return;
    setState(() { _saving = true; _saved = false; });

    final m = BodyMeasurement(
      id: widget.initial?.id,
      profileId: widget.profileId,
      monthNumber: widget.monthNumber,
      weight: _parse(_controllers['weight']!.text),
      neck: _parse(_controllers['neck']!.text),
      chest: _parse(_controllers['chest']!.text),
      waist: _parse(_controllers['waist']!.text),
      hips: _parse(_controllers['hips']!.text),
      armLeft: _parse(_controllers['armLeft']!.text),
      armRight: _parse(_controllers['armRight']!.text),
      thighLeft: _parse(_controllers['thighLeft']!.text),
      thighRight: _parse(_controllers['thighRight']!.text),
      calfLeft: _parse(_controllers['calfLeft']!.text),
      calfRight: _parse(_controllers['calfRight']!.text),
      createdAt: widget.initial?.createdAt ?? DateTime.now(),
    );

    await DatabaseHelper.instance.saveMeasurement(m);

    if (!mounted) return;
    setState(() { _saving = false; _saved = true; });

    if (widget.showSaveButton) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Замеры сохранены 💪')),
      );
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(String key, String label, String tip) {
    return TextField(
      controller: _controllers[key],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        helperText: tip,
        helperMaxLines: 3,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  /// Поля группами по два в строке. Без GridView: каждая строка
  /// подстраивается по высоте под подсказку — текст не обрезается.
  Widget _buildFieldRows(List<(String, String, String)> fields) {
    final rows = <Widget>[];
    for (int i = 0; i < fields.length; i += 2) {
      final isLastOdd = i + 1 >= fields.length;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _field(fields[i].$1, fields[i].$2, fields[i].$3)),
            const SizedBox(width: 8),
            Expanded(
              child: isLastOdd
                  ? const SizedBox() // нечётное поле — вторая ячейка пустая
                  : _field(fields[i + 1].$1, fields[i + 1].$2, fields[i + 1].$3),
            ),
          ],
        ),
      );
      rows.add(const SizedBox(height: 8));
    }
    return Column(children: rows);
  }

  Widget _groupHeader(String text, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Row(
        children: [
          Icon(Icons.straighten_rounded,
              size: 13, color: theme.colorScheme.primary),
          const SizedBox(width: 5),
          Text(
            text,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.2),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                Icon(Icons.straighten_rounded,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(widget.title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
                if (!hasAnyValue)
                  Text('нет данных',
                      style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.4))),
                Icon(_expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded),
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 4),
            Text(
              'Как мерить — подсказка под каждым полем',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
            for (final (groupTitle, fields) in _groups) ...[
              _groupHeader(groupTitle, theme),
              _buildFieldRows(fields),
            ],
            if (widget.showSaveButton) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ? null : save,
                  icon: _saving
                      ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: Text(_saved ? 'Сохранено' : 'Сохранить замеры'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
// ═══ КОНЕЦ ФАЙЛА transformation_screen.dart ═══
