import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/brutal_theme.dart';
import '../../../../core/widgets/brutal_widgets.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../providers/user_profile_provider.dart';

/// Form screen for editing the singleton local User Persona Profile.
class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key});

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _personaContextController = TextEditingController();

  bool _hasInitializedForm = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _personaContextController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (_isSaving) {
      return;
    }
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final saved = await ref
          .read(userProfileRepositoryProvider)
          .saveProfile(
            name: _nameController.text,
            personaContext: _personaContextController.text,
          );
      if (!mounted) {
        return;
      }
      _nameController.text = saved.name;
      _personaContextController.text = saved.personaContext;
      setState(() {
        _isSaving = false;
      });
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(context, strings.profileSavedSnackbar);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSaving = false;
      });
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.failedToSaveProfile(error),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileProvider);
    final strings = ref.watch(appStringsProvider);
    final tokens = context.brutal;

    if (!_hasInitializedForm) {
      if (profileAsync.isLoading) {
        return Scaffold(
          appBar: AppBar(title: Text(strings.userPersonaTitle)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      if (profileAsync.hasError) {
        return Scaffold(
          appBar: AppBar(title: Text(strings.userPersonaTitle)),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: BrutalSurface(
                shadowOffset: BrutalConstants.sLg,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    BrutalConstants.rBrutal - BrutalConstants.bStandard,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Container(
                        color: tokens.dangerRed,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.error_rounded,
                              size: 22,
                              color: tokens.onAccentInk,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                strings.unableToLoadProfile,
                                style: BrutalTypography.cardTitle(
                                  tokens.onAccentInk,
                                ).copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Center(
                          child: BrutalButton(
                            label: strings.retry,
                            icon: Icons.refresh_rounded,
                            variant: BrutalButtonVariant.secondary,
                            onPressed: () =>
                                ref.invalidate(userProfileProvider),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
      final profile = profileAsync.value;
      if (profile != null) {
        _hasInitializedForm = true;
        _nameController.text = profile.name;
        _personaContextController.text = profile.personaContext;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(strings.userPersonaTitle)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 4),
              child: BrutalSurface(
                color: tokens.accentBlue,
                shadowOffset: BrutalConstants.sMd,
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 22,
                      color: tokens.onAccentInk,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        strings.userPersonaInfo(AppConstants.defaultUserName),
                        style: BrutalTypography.bodyDefault(tokens.onAccentInk)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              key: const Key('profile_name_field'),
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              enabled: !_isSaving,
              decoration: InputDecoration(
                labelText: strings.profileNameLabel,
                hintText: strings.profileNameHint,
                prefixIcon: const Icon(Icons.person_rounded),
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              key: const Key('profile_persona_context_field'),
              controller: _personaContextController,
              minLines: 5,
              maxLines: 10,
              textCapitalization: TextCapitalization.sentences,
              enabled: !_isSaving,
              decoration: InputDecoration(
                labelText: strings.personaContextLabel,
                hintText: strings.personaContextHint,
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BrutalBottomBar(
        child: BrutalButton(
          key: const Key('profile_save_button'),
          label: _isSaving ? strings.saving : strings.saveProfile,
          icon: Icons.save_rounded,
          variant: BrutalButtonVariant.primary,
          isLoading: _isSaving,
          expand: true,
          onPressed: _isSaving ? null : _saveProfile,
        ),
      ),
    );
  }
}
