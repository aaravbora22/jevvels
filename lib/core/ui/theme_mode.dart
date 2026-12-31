import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jevvels/core/ui/segments.dart';

/// The user's choice of light, dark or system, remembered on this phone.
class JevThemeMode extends ValueNotifier<ThemeMode> {
  JevThemeMode._() : super(ThemeMode.system);
  static final instance = JevThemeMode._();

  static const _key = 'theme_mode';

  /// Call before the first screen, so it never flashes the wrong colours.
  Future<void> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    value = ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
  }

  Future<void> choose(ThemeMode mode) async {
    value = mode;
    await (await SharedPreferences.getInstance()).setString(_key, mode.name);
  }
}

/// Light, dark or system switch.
class JevThemeModePicker extends StatelessWidget {
  const JevThemeModePicker({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: JevThemeMode.instance,
      builder: (context, mode, _) => JevSegments<ThemeMode>(
        segments: const [
          ButtonSegment(
            value: ThemeMode.light,
            icon: Icon(Icons.light_mode_outlined),
            label: Text('Light'),
          ),
          ButtonSegment(
            value: ThemeMode.dark,
            icon: Icon(Icons.dark_mode_outlined),
            label: Text('Dark'),
          ),
          ButtonSegment(
            value: ThemeMode.system,
            icon: Icon(Icons.phone_iphone),
            label: Text('System'),
          ),
        ],
        selected: mode,
        onSelected: JevThemeMode.instance.choose,
      ),
    );
  }
}
