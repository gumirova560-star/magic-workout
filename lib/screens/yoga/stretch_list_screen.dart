import 'package:flutter/material.dart';
import '../../models/stretch.dart';
import '../../services/database_helper.dart';
import 'stretch_practice_screen.dart';
import '../exercise/stretch_detail_screen.dart';

class StretchListScreen extends StatefulWidget {
  const StretchListScreen({super.key});

  @override
  State<StretchListScreen> createState() => _StretchListScreenState();
}

class _StretchListScreenState extends State<StretchListScreen> {
  List<Stretch> _all = [];
  List<Stretch> _filtered = [];
  bool _loading = true;
  String _filter = 'all';
  final Set<int> _selectedIds = {};

  // 👇 НОВОЕ: поиск
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final all = await DatabaseHelper.instance.getStretches();
    if (!mounted) return;
    setState(() {
      _all = all;
      _loading = false;
      _applyFilters();
    });
  }

  // 👇 ОБЪЕДИНЁННАЯ ФИЛЬТРАЦИЯ (категория + поиск)
  void _applyFilters() {
    setState(() {
      final query = _searchQuery.trim().toLowerCase();
      _filtered = _all.where((s) {
        if (_filter != 'all' && s.category != _filter) return false;
        if (query.isNotEmpty) {
          final nameMatch = s.name.toLowerCase().contains(query);
          final groupRu = _groupLabel(s.muscleGroup).toLowerCase();
          final groupCode = s.muscleGroup.toLowerCase();
          return nameMatch || groupRu.contains(query) || groupCode.contains(query);
        }
        return true;
      }).toList();
    });
  }

  void _applyFilter(String filter) {
    _filter = filter;
    _applyFilters();
  }

  void _onSearchChanged(String value) {
    _searchQuery = value;
    _applyFilters();
  }

  void _clearSearch() {
    _searchController.clear();
    _searchQuery = '';
    _applyFilters();
  }

  void _toggleSelect(Stretch stretch) {
    final id = stretch.id;
    if (id == null) return;
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _startSingle(Stretch stretch) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StretchPracticeScreen(stretches: [stretch]),
      ),
    );
  }

  void _startSeries() {
    final selected = _all.where((s) {
      final id = s.id;
      return id != null && _selectedIds.contains(id);
    }).toList();
    if (selected.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StretchPracticeScreen(stretches: selected),
      ),
    );
  }

  String _groupLabel(String code) {
    const map = {
      'glutes': 'ягодицы',
      'abs': 'пресс',
      'obliques': 'косые',
      'arms': 'руки',
      'biceps': 'бицепс',
      'triceps': 'трицепс',
      'shoulders': 'плечи',
      'legs': 'ноги',
      'quads': 'бёдра',
      'hamstrings': 'задняя поверхность',
      'calves': 'голень',
      'back': 'спина',
      'lats': 'широчайшие',
      'traps': 'трапеции',
      'lower_back': 'поясница',
      'chest': 'грудь',
      'core': 'кор',
      'adductors': 'внутренняя поверхность',
      'neck': 'шея',
      'forearms': 'предплечья',
      'full_body': 'всё тело',
      'breathing': 'дыхание',
    };
    return map[code] ?? code;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Свободная практика'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          // ═══ Поиск ═══
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Найти позу или растяжку...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _clearSearch,
                )
                    : null,
                filled: true,
                fillColor: theme.colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),

          // ═══ Фильтры ═══
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _filterChip('all', 'Все'),
                const SizedBox(width: 8),
                _filterChip('classic', 'Растяжка'),
                const SizedBox(width: 8),
                _filterChip('yoga', 'Йога'),
              ],
            ),
          ),

          // ═══ Список / Пустое состояние ═══
          Expanded(
            child: _filtered.isEmpty
                ? _buildEmptyState(theme)
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _filtered.length,
              itemBuilder: (_, i) =>
                  _buildStretchCard(context, _filtered[i]),
            ),
          ),
        ],
      ),
      floatingActionButton: _selectedIds.isEmpty
          ? null
          : FloatingActionButton.extended(
        onPressed: _startSeries,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text('Начать (${_selectedIds.length})'),
        backgroundColor: const Color(0xFF00B894),
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 56,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
            ),
            const SizedBox(height: 16),
            Text(
              'Ничего не нашлось',
              style: theme.textTheme.headlineMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Попробуйте изменить запрос или сбросить фильтр',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final isActive = _filter == value;
    return FilterChip(
      selected: isActive,
      onSelected: (_) => _applyFilter(value),
      label: Text(label),
    );
  }

  Widget _buildStretchCard(BuildContext context, Stretch stretch) {
    final theme = Theme.of(context);
    final isYoga = stretch.category == 'yoga';
    final color =
    isYoga ? const Color(0xFF00B894) : const Color(0xFF6C5CE7);
    final id = stretch.id;
    final isSelected = id != null && _selectedIds.contains(id);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          // ═══ Чекбокс — отдельная зона тапа ═══
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Checkbox(
              value: isSelected,
              onChanged: (_) => _toggleSelect(stretch),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              activeColor: color,
            ),
          ),

          // ═══ Строка — тап = пуск ═══
          Expanded(
            child: InkWell(
              onTap: () => _startSingle(stretch),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: 12, horizontal: 4),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [color, color.withValues(alpha: 0.6)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isYoga
                            ? Icons.self_improvement_rounded
                            : Icons.accessibility_new_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  stretch.name,
                                  style: theme.textTheme.headlineMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              // ⚠️ Иконка «подробнее»
                              InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          StretchDetailScreen(
                                            stretch: stretch,
                                          ),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.info_outline_rounded,
                                    size: 18,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _groupLabel(stretch.muscleGroup),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isYoga ? 'Йога' : 'Растяжка',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${stretch.durationSeconds} сек',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
// ═══ ФАЙЛ stretch_list_screen.dart ЗАВЕРШЁН ═══