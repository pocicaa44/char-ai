import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/brutal_theme.dart';
import '../features/settings/presentation/providers/settings_provider.dart';
import 'router.dart';

/// Root application shell for `Char AI`.
///
/// Launches directly into the local character list with zero authentication and
/// adaptive Neobrutalist light ("Warm Paper") / dark ("Graphite Ink") themes
/// controllable via user-selectable `system` | `light` | `dark` mode.
class CharAiApp extends ConsumerWidget {
  const CharAiApp({super.key});

  static final ThemeData _lightTheme = BrutalTheme.build(Brightness.light);
  static final ThemeData _darkTheme = BrutalTheme.build(Brightness.dark);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeModeProvider);

    return MaterialApp(
      title: 'Char AI',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: themeMode,
      initialRoute: AppRoutes.home,
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}
