import 'package:flutter/material.dart';

import '../main.dart' show preloadedImages;
import '../data/fairy_mood.dart';
import '../models/user_profile.dart';
import '../services/database_helper.dart';
import 'energy_badge.dart';
import '../screens/garden/garden_screen.dart';
import '../screens/trainer/trainer_screen.dart';

/// Единый ряд кнопок в шапке: энергия, Сад Феи, Шпаргалка.
/// Используется в AppBar.actions всех главных экранов.
class HeaderActionsRow extends StatefulWidget {
  final VoidCallback? onGardenClosed;

  const HeaderActionsRow({super.key, this.onGardenClosed});

  @override
  State<HeaderActionsRow> createState() => _HeaderActionsRowState();
}

class _HeaderActionsRowState extends State<HeaderActionsRow> {
  UserProfile? _profile;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profiles = await DatabaseHelper.instance.getProfiles();
    if (!mounted) return;
    setState(() => _profile = profiles.isEmpty ? null : profiles.first);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_profile?.id != null)
          EnergyBadge(profileId: _profile!.id!),

        // 👇 Сад Феи — иконка из прегретого кэша,
        // чтобы в Safari не появлялась с задержкой
        IconButton(
          tooltip: 'Сад Феи',
          icon: Image(
            image: preloadedImages['garden_icon'] ??
                const AssetImage('assets/flowers/garden_icon.png'),
            width: 32,
            height: 32,
            fit: BoxFit.contain,
          ),
          onPressed: _profile == null
              ? null
              : () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => GardenScreen(profileId: _profile!.id!),
              ),
            ).then((_) => widget.onGardenClosed?.call());
          },
        ),

        IconButton(
          tooltip: 'Шпаргалка от Феи',
          icon: Image.asset(
            FairyMood.wink.asset,
            width: 32,
            height: 32,
            fit: BoxFit.contain,
          ),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TrainerScreen(profile: _profile),
              ),
            );
          },
        ),
      ],
    );
  }
}
// ═══ КОНЕЦ ФАЙЛА header_actions_row.dart ═══
