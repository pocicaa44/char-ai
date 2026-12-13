import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/brutal_theme.dart';
import '../../../../core/widgets/brutal_widgets.dart';
import '../../../characters/presentation/widgets/character_avatar.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../domain/chat_models.dart';
import '../providers/chat_controller.dart';
import '../widgets/message_bubble.dart';

enum _ChatMenuAction { openMemory, editCharacter, resetChat, openSettings }

/// Real-time streaming conversation screen for a single AI character.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.characterId});

  final String characterId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  bool _scrollScheduled = false;

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    if (_scrollScheduled) {
      return;
    }
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final maxExtent = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          maxExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(maxExtent);
      }
    });
  }

  Future<void> _handleSend() async {
    final text = _textController.text;
    if (text.trim().isEmpty) {
      return;
    }

    final sent = await ref
        .read(chatControllerProvider(widget.characterId).notifier)
        .sendMessage(text);
    if (sent && mounted) {
      _textController.clear();
      _scrollToBottom();
    }
  }

  Future<void> _showEditMessageDialog(ChatMessageModel message) async {
    if (!message.isUser) {
      return;
    }
    final currentState = ref.read(chatControllerProvider(widget.characterId));
    if (currentState.isStreaming || currentState.isInitializing) {
      return;
    }

    HapticFeedback.selectionClick();
    final strings = ref.read(appStringsProvider);
    final updatedText = await showDialog<String>(
      context: context,
      builder: (dialogContext) =>
          _EditMessageDialog(initialText: message.content, strings: strings),
    );

    if (updatedText == null || !mounted) {
      return;
    }

    final updated = await ref
        .read(chatControllerProvider(widget.characterId).notifier)
        .editUserMessageAndRegenerate(
          messageId: message.id,
          newContent: updatedText,
        );
    if (updated && mounted) {
      _scrollToBottom();
    }
  }

  Future<void> _confirmAndResetChat() async {
    final strings = ref.read(appStringsProvider);
    final characterName =
        ref.read(chatControllerProvider(widget.characterId)).character?.name ??
        (strings.isIndonesian ? 'karakter ini' : 'this character');

    final tokens = context.brutal;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return BrutalDialog(
          title: strings.resetChatTitle,
          content: strings.resetChatConfirm(characterName),
          accentHeaderColor: tokens.dangerRed,
          actions: <Widget>[
            BrutalButton(
              label: strings.cancel,
              variant: BrutalButtonVariant.surface,
              haptic: BrutalHaptic.selection,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            BrutalButton(
              key: const Key('confirm_reset_chat_button'),
              label: strings.resetAction,
              variant: BrutalButtonVariant.danger,
              haptic: BrutalHaptic.medium,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      await ref
          .read(chatControllerProvider(widget.characterId).notifier)
          .resetChat();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = chatControllerProvider(widget.characterId);
    final controller = ref.read(provider.notifier);
    final strings = ref.watch(appStringsProvider);

    // Watch only structural fields so incremental streaming token chunks do
    // NOT rebuild the entire Scaffold, AppBar, persisted MessageBubbles, or
    // composer TextField.
    final isInitializing = ref.watch(provider.select((s) => s.isInitializing));
    final character = ref.watch(provider.select((s) => s.character));
    final session = ref.watch(provider.select((s) => s.session));
    final hasSession = session != null;
    final messages = ref.watch(provider.select((s) => s.messages));
    final isStreaming = ref.watch(provider.select((s) => s.isStreaming));
    final errorMessage = ref.watch(provider.select((s) => s.errorMessage));
    final shouldOfferSettings = ref.watch(
      provider.select((s) => s.shouldOfferSettings),
    );

    ref.listen<({int count, bool isStreaming, int streamLen})>(
      provider.select(
        (s) => (
          count: s.messages.length,
          isStreaming: s.isStreaming,
          streamLen: s.streamingText.length,
        ),
      ),
      (previous, next) {
        final messageCountChanged = (previous?.count ?? 0) != next.count;
        final streamingChanged =
            (previous?.streamLen ?? 0) != next.streamLen ||
            (previous?.isStreaming ?? false) != next.isStreaming;
        if (messageCountChanged || streamingChanged) {
          _scrollToBottom(animate: !streamingChanged);
        }
      },
    );

    final tokens = context.brutal;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: character == null
            ? Text(strings.chatTitle)
            : _ChatAppBarTitle(
                characterId: widget.characterId,
                characterName: character.name,
                characterAvatarPath: character.avatarPath,
                strings: strings,
              ),
        actions: <Widget>[
          _ChatRegenerateButton(
            characterId: widget.characterId,
            tooltip: strings.regenerateTooltip,
            onPressed: controller.regenerateLastResponse,
          ),
          PopupMenuButton<_ChatMenuAction>(
            key: const Key('chat_menu_button'),
            tooltip: strings.chatOptionsTooltip,
            icon: Icon(Icons.more_vert_rounded, color: tokens.inkPrimary),
            onSelected: (action) async {
              switch (action) {
                case _ChatMenuAction.openMemory:
                  if (character != null && session != null) {
                    await AppRouter.openMemory(
                      context,
                      characterId: character.id,
                      chatId: session.id,
                      characterName: character.name,
                    );
                  }
                case _ChatMenuAction.editCharacter:
                  if (character != null) {
                    await AppRouter.openCharacterEdit(context, character);
                  }
                case _ChatMenuAction.resetChat:
                  await _confirmAndResetChat();
                case _ChatMenuAction.openSettings:
                  await AppRouter.openSettings(context);
              }
            },
            itemBuilder: (context) => <PopupMenuEntry<_ChatMenuAction>>[
              if (character != null && hasSession)
                PopupMenuItem<_ChatMenuAction>(
                  key: const Key('chat_menu_memory'),
                  value: _ChatMenuAction.openMemory,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.psychology_rounded,
                        size: 20,
                        color: tokens.inkPrimary,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          strings.memoryMenuTitle,
                          overflow: TextOverflow.ellipsis,
                          style: BrutalTypography.bodyDefault(tokens.inkPrimary)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              if (character != null)
                PopupMenuItem<_ChatMenuAction>(
                  key: const Key('chat_menu_edit_character'),
                  value: _ChatMenuAction.editCharacter,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.edit_rounded,
                        size: 20,
                        color: tokens.inkPrimary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        strings.editCharacter,
                        style: BrutalTypography.bodyDefault(tokens.inkPrimary)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              if (character != null && hasSession)
                PopupMenuItem<_ChatMenuAction>(
                  key: const Key('chat_menu_reset_chat'),
                  value: _ChatMenuAction.resetChat,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.restart_alt_rounded,
                        size: 20,
                        color: tokens.errorText,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        strings.resetChat,
                        style: BrutalTypography.bodyDefault(tokens.errorText)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              PopupMenuItem<_ChatMenuAction>(
                key: const Key('chat_menu_settings'),
                value: _ChatMenuAction.openSettings,
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.settings_rounded,
                      size: 20,
                      color: tokens.inkPrimary,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      strings.settingsTitle,
                      style: BrutalTypography.bodyDefault(tokens.inkPrimary)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: isInitializing
          ? const Center(child: CircularProgressIndicator())
          : character == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: BrutalSurface(
                  shadowOffset: BrutalConstants.sLg,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.person_off_rounded,
                        size: 48,
                        color: tokens.inkPrimary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        errorMessage ?? strings.characterUnavailable,
                        textAlign: TextAlign.center,
                        style: BrutalTypography.cardTitle(tokens.inkPrimary),
                      ),
                      const SizedBox(height: 18),
                      BrutalButton(
                        label: strings.backToCharacters,
                        icon: Icons.arrow_back_rounded,
                        variant: BrutalButtonVariant.secondary,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Column(
              children: <Widget>[
                if (errorMessage != null)
                  _ChatErrorBanner(
                    strings: strings,
                    message: errorMessage,
                    showSettingsButton: shouldOfferSettings,
                    onRetry: () {
                      final currentState = ref.read(provider);
                      final hasDraft = _textController.text.trim().isNotEmpty;
                      if (currentState.isMissingConfigError && hasDraft) {
                        _handleSend();
                      } else if (currentState.canRegenerate) {
                        controller.regenerateLastResponse();
                      } else if (hasDraft) {
                        _handleSend();
                      } else {
                        controller.clearError();
                        _focusNode.requestFocus();
                      }
                    },
                    onOpenSettings: () async {
                      await AppRouter.openSettings(context);
                      if (mounted) {
                        controller.clearError();
                      }
                    },
                    onDismiss: controller.clearError,
                  ),
                Expanded(
                  child: messages.isEmpty && !isStreaming
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: BrutalSurface(
                              shadowOffset: BrutalConstants.sLg,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 24,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  CharacterAvatar(
                                    name: character.name,
                                    avatarPath: character.avatarPath,
                                    radius: 36,
                                    shadowOffset: BrutalConstants.sMd,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    character.name,
                                    textAlign: TextAlign.center,
                                    style: BrutalTypography.appBarTitle(
                                      tokens.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    strings.sendFirstMessagePrompt,
                                    textAlign: TextAlign.center,
                                    style: BrutalTypography.bodyDefault(
                                      tokens.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          addAutomaticKeepAlives: false,
                          scrollCacheExtent: const ScrollCacheExtent.pixels(
                            600,
                          ),
                          itemCount: messages.length + (isStreaming ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index < messages.length) {
                              final message = messages[index];
                              return MessageBubble(
                                key: ValueKey<String>('msg_${message.id}'),
                                role: message.role,
                                content: message.content,
                                characterName: character.name,
                                characterAvatarPath: character.avatarPath,
                                onLongPress: message.isUser && !isStreaming
                                    ? () => _showEditMessageDialog(message)
                                    : null,
                              );
                            }
                            return _ChatStreamingBubble(
                              characterId: widget.characterId,
                              characterName: character.name,
                              characterAvatarPath: character.avatarPath,
                            );
                          },
                        ),
                ),
                BrutalBottomBar(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('chat_input_field'),
                          controller: _textController,
                          focusNode: _focusNode,
                          minLines: 1,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.newline,
                          enabled: !isStreaming,
                          decoration: InputDecoration(
                            hintText: strings.messageInputHint(character.name),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isStreaming)
                        BrutalIconButton(
                          key: const Key('chat_stop_button'),
                          tooltip: strings.stopGeneratingTooltip,
                          fillColor: tokens.dangerRed,
                          iconColor: tokens.onAccentInk,
                          haptic: BrutalHaptic.medium,
                          boxSize: 44,
                          iconSize: 22,
                          onPressed: controller.stopStreaming,
                          icon: Icons.stop_rounded,
                        )
                      else
                        BrutalIconButton(
                          key: const Key('chat_send_button'),
                          tooltip: strings.sendMessageTooltip,
                          fillColor: tokens.accentYellow,
                          iconColor: tokens.onAccentInk,
                          haptic: BrutalHaptic.light,
                          boxSize: 44,
                          iconSize: 21,
                          onPressed: _handleSend,
                          icon: Icons.send_rounded,
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _ChatAppBarTitle extends ConsumerWidget {
  const _ChatAppBarTitle({
    required this.characterId,
    required this.characterName,
    required this.characterAvatarPath,
    required this.strings,
  });

  final String characterId;
  final String characterName;
  final String? characterAvatarPath;
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = chatControllerProvider(characterId);
    final status = ref.watch(
      provider.select(
        (s) => (
          isStreaming: s.isStreaming,
          isAwaitingFirstToken: s.isAwaitingFirstToken,
        ),
      ),
    );
    final tokens = context.brutal;

    return Row(
      children: <Widget>[
        CharacterAvatar(
          name: characterName,
          avatarPath: characterAvatarPath,
          radius: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                characterName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BrutalTypography.cardTitle(tokens.inkPrimary)
                    .copyWith(fontWeight: FontWeight.w800),
              ),
              if (status.isStreaming) ...<Widget>[
                const SizedBox(height: 2),
                BrutalBadge(
                  label: status.isAwaitingFirstToken
                      ? strings.thinkingStatus
                      : strings.typingStatus,
                  fillColor: status.isAwaitingFirstToken
                      ? tokens.accentYellow
                      : tokens.accentGreen,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ChatRegenerateButton extends ConsumerWidget {
  const _ChatRegenerateButton({
    required this.characterId,
    required this.tooltip,
    required this.onPressed,
  });

  final String characterId;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canRegenerate = ref.watch(
      chatControllerProvider(characterId).select((s) => s.canRegenerate),
    );

    return BrutalIconButton(
      key: const Key('chat_regenerate_button'),
      tooltip: tooltip,
      onPressed: canRegenerate ? onPressed : null,
      icon: Icons.refresh_rounded,
    );
  }
}

class _ChatStreamingBubble extends ConsumerWidget {
  const _ChatStreamingBubble({
    required this.characterId,
    required this.characterName,
    required this.characterAvatarPath,
  });

  final String characterId;
  final String characterName;
  final String? characterAvatarPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = chatControllerProvider(characterId);
    final streaming = ref.watch(
      provider.select(
        (s) => (
          streamingText: s.streamingText,
          isAwaitingFirstToken: s.isAwaitingFirstToken,
        ),
      ),
    );

    return MessageBubble(
      key: const Key('chat_streaming_bubble'),
      role: ChatRole.assistant,
      content: streaming.streamingText,
      characterName: characterName,
      characterAvatarPath: characterAvatarPath,
      isStreaming: true,
      isAwaitingFirstToken: streaming.isAwaitingFirstToken,
    );
  }
}

class _EditMessageDialog extends StatefulWidget {
  const _EditMessageDialog({required this.initialText, required this.strings});

  final String initialText;
  final AppStrings strings;

  @override
  State<_EditMessageDialog> createState() => _EditMessageDialogState();
}

class _EditMessageDialogState extends State<_EditMessageDialog> {
  late final TextEditingController _controller;
  late final String _originalTrimmed;

  @override
  void initState() {
    super.initState();
    _originalTrimmed = widget.initialText.trim();
    _controller = TextEditingController(text: widget.initialText)
      ..selection = TextSelection.collapsed(offset: widget.initialText.length);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final innerRadius = BorderRadius.circular(
      BrutalConstants.rBrutal - BrutalConstants.bHeavy,
    );

    return Dialog(
      key: const Key('edit_message_dialog'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.only(right: 6, bottom: 6),
        child: BrutalSurface(
          borderWidth: BrutalConstants.bHeavy,
          shadowOffset: BrutalConstants.sLg,
          child: ClipRRect(
            borderRadius: innerRadius,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                  decoration: BoxDecoration(
                    color: tokens.accentYellow,
                    border: Border(
                      bottom: BorderSide(
                        color: tokens.inkBorder,
                        width: BrutalConstants.bStandard,
                      ),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.edit_rounded,
                        size: 20,
                        color: tokens.onAccentInk,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.strings.editMessageTitle,
                          style: BrutalTypography.cardTitle(tokens.onAccentInk)
                              .copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TextField(
                          key: const Key('edit_message_text_field'),
                          controller: _controller,
                          autofocus: true,
                          minLines: 2,
                          maxLines: 6,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.newline,
                          decoration: InputDecoration(
                            hintText: widget.strings.editMessageHint,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.strings.editMessageTruncateWarning,
                          style: BrutalTypography.captionMeta(tokens.inkMuted),
                        ),
                        const SizedBox(height: 18),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _controller,
                          builder: (context, value, _) {
                            final trimmed = value.text.trim();
                            final canSave =
                                trimmed.isNotEmpty &&
                                trimmed != _originalTrimmed;
                            return Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.end,
                              children: <Widget>[
                                BrutalButton(
                                  key: const Key('edit_message_cancel_button'),
                                  label: widget.strings.cancel,
                                  variant: BrutalButtonVariant.surface,
                                  haptic: BrutalHaptic.selection,
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                                BrutalButton(
                                  key: const Key('edit_message_save_button'),
                                  label: widget.strings.saveAndSend,
                                  icon: Icons.send_rounded,
                                  variant: BrutalButtonVariant.primary,
                                  onPressed: canSave
                                      ? () => Navigator.of(context).pop(trimmed)
                                      : null,
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatErrorBanner extends StatelessWidget {
  const _ChatErrorBanner({
    required this.strings,
    required this.message,
    required this.showSettingsButton,
    required this.onRetry,
    required this.onOpenSettings,
    required this.onDismiss,
  });

  final AppStrings strings;
  final String message;
  final bool showSettingsButton;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;

    return Container(
      key: const Key('chat_error_banner'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
      decoration: BoxDecoration(
        color: tokens.dangerRed,
        border: Border(
          bottom: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bHeavy,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.error_rounded,
                  size: 20,
                  color: tokens.onAccentInk,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: BrutalTypography.captionMeta(tokens.onAccentInk)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                key: const Key('chat_dismiss_error_button'),
                tooltip: strings.dismissErrorTooltip,
                color: tokens.onAccentInk,
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              BrutalButton(
                key: const Key('chat_retry_button'),
                label: strings.retry,
                icon: Icons.refresh_rounded,
                variant: BrutalButtonVariant.surface,
                compact: true,
                onPressed: onRetry,
              ),
              if (showSettingsButton)
                BrutalButton(
                  key: const Key('chat_open_settings_button'),
                  label: strings.openSettings,
                  icon: Icons.settings_rounded,
                  variant: BrutalButtonVariant.primary,
                  compact: true,
                  onPressed: onOpenSettings,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
