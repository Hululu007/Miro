import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/reel_theme.dart';
import '../core/theme/theme_controller.dart';
import 'reel_shell.dart';

/// 放映室 ReelLog 根组件
class ReelLogApp extends ConsumerWidget {
  const ReelLogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceControllerProvider);

    return MaterialApp(
      title: '放映室 ReelLog',
      debugShowCheckedModeBanner: false,
      themeMode: appearance.themeMode,
      theme: ReelTheme.build(
        themeType: appearance.themeType,
        brightness: Brightness.light,
      ),
      darkTheme: ReelTheme.build(
        themeType: appearance.themeType,
        brightness: Brightness.dark,
      ),
      home: const ReelShell(),
    );
  }
}
