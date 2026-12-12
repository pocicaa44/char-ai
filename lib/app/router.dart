import 'package:material_ui/material_ui.dart';

import '../core/theme/brutal_theme.dart';
import '../core/widgets/brutal_widgets.dart';
import '../features/characters/domain/character_model.dart';
import '../features/characters/presentation/screens/character_editor_screen.dart';
import '../features/characters/presentation/screens/character_list_screen.dart';
import '../features/chat/presentation/screens/chat_screen.dart';
import '../features/memory/presentation/screens/memory_screen.dart';
import '../features/profile/presentation/screens/user_profile_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';

/// Named route identifiers for `char_ai`.
abstract final class AppRoutes {
  static const String home = '/';
  static const String characterEdit = '/character/edit';
  static const String chat = '/chat';
  static const String memory = '/chat/memory';
  static const String profile = '/profile';
  static const String settings = '/settings';
}

/// Typed navigation arguments for [AppRoutes.chat].
class ChatRouteArgs {
  const ChatRouteArgs({required this.characterId});

  final String characterId;
}

/// Typed navigation arguments for [AppRoutes.memory].
class MemoryRouteArgs {
  const MemoryRouteArgs({
    required this.characterId,
    required this.chatId,
    required this.characterName,
  });

  final String characterId;
  final String chatId;
  final String characterName;
}

/// Centralized route generator and typed navigation helpers for `char_ai`.
abstract final class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings routeSettings) {
    switch (routeSettings.name) {
      case AppRoutes.home:
        return MaterialPageRoute<void>(
          settings: routeSettings,
          builder: (_) => const CharacterListScreen(),
        );
      case AppRoutes.characterEdit:
        final args = routeSettings.arguments;
        final character = args is CharacterModel ? args : null;
        return MaterialPageRoute<bool?>(
          settings: routeSettings,
          builder: (_) => CharacterEditorScreen(character: character),
        );
      case AppRoutes.chat:
        final characterId = _extractCharacterId(routeSettings.arguments);
        if (characterId == null || characterId.trim().isEmpty) {
          return _notFoundRoute(
            routeSettings,
            'Missing character ID for chat.',
          );
        }
        return MaterialPageRoute<void>(
          settings: routeSettings,
          builder: (_) => ChatScreen(characterId: characterId),
        );
      case AppRoutes.memory:
        final args = routeSettings.arguments;
        if (args is! MemoryRouteArgs ||
            args.characterId.trim().isEmpty ||
            args.chatId.trim().isEmpty) {
          return _notFoundRoute(
            routeSettings,
            'Missing chat session for memory inspector.',
          );
        }
        return MaterialPageRoute<void>(
          settings: routeSettings,
          builder: (_) => MemoryScreen(
            characterId: args.characterId,
            chatId: args.chatId,
            characterName: args.characterName,
          ),
        );
      case AppRoutes.profile:
        return MaterialPageRoute<void>(
          settings: routeSettings,
          builder: (_) => const UserProfileScreen(),
        );
      case AppRoutes.settings:
        return MaterialPageRoute<void>(
          settings: routeSettings,
          builder: (_) => const SettingsScreen(),
        );
      default:
        return _notFoundRoute(
          routeSettings,
          'Unknown route: ${routeSettings.name}',
        );
    }
  }

  /// Opens the Character Editor in create mode.
  static Future<bool?> openCharacterCreate(BuildContext context) {
    return Navigator.of(context).pushNamed<bool?>(AppRoutes.characterEdit);
  }

  /// Opens the Character Editor in edit mode for [character].
  static Future<bool?> openCharacterEdit(
    BuildContext context,
    CharacterModel character,
  ) {
    return Navigator.of(context)
        .pushNamed<bool?>(AppRoutes.characterEdit, arguments: character);
  }

  /// Opens the persistent Chat screen for [characterId].
  static Future<void> openChat(BuildContext context, String characterId) {
    return Navigator.of(context).pushNamed<void>(
      AppRoutes.chat,
      arguments: ChatRouteArgs(characterId: characterId),
    );
  }

  /// Opens the Long-Term Memory Inspector screen for a character chat session.
  static Future<void> openMemory(
    BuildContext context, {
    required String characterId,
    required String chatId,
    required String characterName,
  }) {
    return Navigator.of(context).pushNamed<void>(
      AppRoutes.memory,
      arguments: MemoryRouteArgs(
        characterId: characterId,
        chatId: chatId,
        characterName: characterName,
      ),
    );
  }

  /// Opens the singleton User Persona Profile screen.
  static Future<void> openProfile(BuildContext context) {
    return Navigator.of(context).pushNamed<void>(AppRoutes.profile);
  }

  /// Opens the Settings screen.
  static Future<void> openSettings(BuildContext context) {
    return Navigator.of(context).pushNamed<void>(AppRoutes.settings);
  }

  static String? _extractCharacterId(Object? arguments) {
    if (arguments is ChatRouteArgs) {
      return arguments.characterId;
    }
    if (arguments is String) {
      return arguments;
    }
    if (arguments is CharacterModel) {
      return arguments.id;
    }
    return null;
  }

  static Route<void> _notFoundRoute(RouteSettings settings, String message) {
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (context) {
        final tokens = context.brutal;
        return Scaffold(
          appBar: AppBar(title: const Text('Page Not Found')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: BrutalSurface(
                padding: const EdgeInsets.all(20),
                shadowOffset: BrutalConstants.sLg,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: BrutalTypography.bodyDefault(tokens.inkPrimary),
                    ),
                    const SizedBox(height: 16),
                    BrutalButton(
                      label: 'Go Back',
                      variant: BrutalButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
