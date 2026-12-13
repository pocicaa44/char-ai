import 'app_language.dart';

/// Complete localized UI copy for `char ai` in English (`en`) and
/// Bahasa Indonesia (`id`).
class AppStrings {
  const AppStrings._(this.language);

  final AppLanguage language;

  bool get isIndonesian => language == AppLanguage.id;

  static const AppStrings en = AppStrings._(AppLanguage.en);
  static const AppStrings id = AppStrings._(AppLanguage.id);

  factory AppStrings.forLanguage(AppLanguage language) {
    return switch (language) {
      AppLanguage.id => id,
      AppLanguage.en => en,
    };
  }

  // Common
  String get appTitle => 'char ai';
  String get cancel => isIndonesian ? 'Batal' : 'Cancel';
  String get save => isIndonesian ? 'Simpan' : 'Save';
  String get saving => isIndonesian ? 'Menyimpan...' : 'Saving...';
  String get retry => isIndonesian ? 'Coba Lagi' : 'Retry';
  String get edit => isIndonesian ? 'Edit' : 'Edit';
  String get delete => isIndonesian ? 'Hapus' : 'Delete';
  String get settings => isIndonesian ? 'Pengaturan' : 'Settings';

  // Character List (Home)
  String get userPersonaTooltip =>
      isIndonesian ? 'Profil Persona Pengguna' : 'User Persona Profile';
  String get routerSettingsTooltip => isIndonesian ? 'Pengaturan' : 'Settings';
  String get setupBannerMessage => isIndonesian
      ? 'Atur URL API, API Key, dan Model Anda di Pengaturan untuk mulai mengobrol.'
      : 'Configure your API URL, API Key, and Model in Settings to start chatting.';
  String get couldNotLoadCharacters => isIndonesian
      ? 'Gagal memuat daftar karakter.'
      : 'Could not load characters.';
  String get noCharactersTitle =>
      isIndonesian ? 'Belum ada karakter' : 'No characters yet';
  String get noCharactersSubtitle => isIndonesian
      ? 'Buat karakter AI kustom pertamamu lengkap dengan kepribadian, skenario, bahasa, dan sapaan awal untuk mulai mengobrol.'
      : 'Create your first custom AI character with its own personality, scenario, language, and greeting to start chatting.';
  String get createCharacter =>
      isIndonesian ? 'Buat Karakter' : 'Create Character';
  String get newCharacter => isIndonesian ? 'Karakter Baru' : 'New Character';
  String get characterOptionsTooltip =>
      isIndonesian ? 'Opsi karakter' : 'Character options';
  String get tapToStartConversation => isIndonesian
      ? 'Ketuk untuk mulai percakapan'
      : 'Tap to start a conversation';
  String get deleteCharacterTitle =>
      isIndonesian ? 'Hapus Karakter?' : 'Delete Character?';
  String deleteCharacterConfirm(String name) => isIndonesian
      ? 'Yakin ingin menghapus "$name"? Karakter ini beserta seluruh riwayat chat-nya akan dihapus permanen dan tidak bisa dikembalikan.'
      : 'Are you sure you want to delete "$name"? This character and its entire chat history will be permanently deleted and cannot be undone.';
  String characterDeletedSnackbar(String name) => isIndonesian
      ? '"$name" dan riwayat chat-nya telah dihapus.'
      : '"$name" and its chat history deleted.';
  String failedToDeleteCharacter(Object error) => isIndonesian
      ? 'Gagal menghapus karakter: $error'
      : 'Failed to delete character: $error';

  // Import Character JSON
  String get importJson => isIndonesian ? 'Impor JSON' : 'Import JSON';
  String get importCharacterTitle =>
      isIndonesian ? 'Impor Karakter' : 'Import Character';
  String get chooseJsonFile =>
      isIndonesian ? 'Pilih file .json' : 'Choose .json file';
  String get downloadTemplate =>
      isIndonesian ? 'Unduh Template' : 'Download Template';
  String get downloadingTemplate => isIndonesian ? 'Menyimpan...' : 'Saving...';
  String get importAction => isIndonesian ? 'Impor' : 'Import';
  String get importingAction => isIndonesian ? 'Mengimpor...' : 'Importing...';
  String templateSavedNotice(String location) =>
      isIndonesian ? 'Tersimpan di $location' : 'Saved to $location';
  String characterImportedSnackbar(String name) =>
      isIndonesian ? '"$name" berhasil diimpor.' : '"$name" imported.';
  String get importInvalidExtensionError => isIndonesian
      ? 'Pilih file berformat .json.'
      : 'Please select a .json file.';
  String get importEmptyFileError => isIndonesian
      ? 'File yang dipilih kosong.'
      : 'The selected file is empty.';
  String get importFileTooLargeError => isIndonesian
      ? 'Ukuran file terlalu besar (maks 1 MB).'
      : 'File is too large (max 1 MB).';
  String get importInvalidUtf8Error => isIndonesian
      ? 'File tidak dapat dibaca sebagai teks.'
      : 'File could not be read as text.';
  String get importInvalidSyntaxError => isIndonesian
      ? 'Format JSON tidak valid. Periksa kurung, tanda kutip, dan koma.'
      : 'Invalid JSON format. Check brackets, quotes, and commas.';
  String get importRootNotObjectError => isIndonesian
      ? 'File JSON harus berisi satu objek karakter.'
      : 'JSON file must contain a single character object.';
  String importUnsupportedKeysError(List<String> keys) {
    final joined = keys.join(', ');
    if (isIndonesian) {
      return 'Field tidak didukung: $joined.';
    }
    return keys.length == 1
        ? 'Unsupported field: $joined.'
        : 'Unsupported fields: $joined.';
  }

  String importMissingRequiredFieldError(String fieldName) => isIndonesian
      ? 'Field wajib tidak ditemukan: $fieldName.'
      : 'Missing required field: $fieldName.';
  String get importEmptyNameError => isIndonesian
      ? 'Nama karakter tidak boleh kosong.'
      : 'Character name cannot be empty.';
  String importInvalidFieldTypeError(String fieldName) => isIndonesian
      ? 'Nilai "$fieldName" harus berupa teks.'
      : 'Field "$fieldName" must be text.';
  String importInvalidLanguageError(String value) => isIndonesian
      ? 'Bahasa "$value" tidak valid. Gunakan auto, en, atau id.'
      : 'Invalid language "$value". Use auto, en, or id.';
  String get importBusyError => isIndonesian
      ? 'Proses file lain masih berlangsung.'
      : 'Another file action is already open.';
  String get importPermissionDeniedError => isIndonesian
      ? 'Izin penyimpanan ditolak. Izinkan akses untuk menyimpan ke Downloads.'
      : 'Storage permission denied. Allow access to save to Downloads.';
  String get importPickerUnavailableError => isIndonesian
      ? 'Pemilih file tidak tersedia di perangkat ini.'
      : 'No file picker found on this device.';
  String get importReadFailedError => isIndonesian
      ? 'Gagal membaca file yang dipilih.'
      : 'Could not read the selected file.';
  String get importSaveTemplateFailedError => isIndonesian
      ? 'Gagal menyimpan template ke Downloads.'
      : 'Could not save template to Downloads.';
  String get importUnsupportedPlatformError => isIndonesian
      ? 'Impor file tidak didukung di perangkat ini.'
      : 'File import is not supported on this device.';
  String get importUnexpectedError => isIndonesian
      ? 'Gagal mengimpor karakter. Silakan coba lagi.'
      : 'Could not import character. Please try again.';

  // Character Editor
  String get editCharacter => isIndonesian ? 'Edit Karakter' : 'Edit Character';
  String get saveChanges => isIndonesian ? 'Simpan Perubahan' : 'Save Changes';
  String get identitySection => isIndonesian ? 'Identitas' : 'Identity';
  String get personaSection => isIndonesian
      ? 'Persona & Konteks Roleplay'
      : 'Persona & Roleplay Context';
  String get openingSection => isIndonesian
      ? 'Sapaan Awal & Contoh Dialog'
      : 'Opening & Dialogue Examples';
  String get characterPhotoChoose => isIndonesian ? 'Pilih Foto' : 'Add Photo';
  String get characterPhotoChange =>
      isIndonesian ? 'Ganti Foto' : 'Change Photo';
  String get characterPhotoRemove =>
      isIndonesian ? 'Hapus Foto' : 'Remove Photo';
  String get chooseFromGallery =>
      isIndonesian ? 'Pilih dari Galeri' : 'Choose from Gallery';
  String get takePhoto => isIndonesian ? 'Ambil Foto' : 'Take Photo';
  String get photoOptimizedHint => isIndonesian
      ? 'Foto profil dikompresi otomatis agar ringan.'
      : 'Profile photo is automatically compressed and optimized.';
  String failedToPickPhoto(Object error) => isIndonesian
      ? 'Gagal memuat foto: $error'
      : 'Failed to load photo: $error';
  String get nameLabel => isIndonesian ? 'Nama *' : 'Name *';
  String get nameHint => isIndonesian
      ? 'mis. Rina, Aria, Kapten Dimas'
      : 'e.g. Aria, Captain Vance';
  String get nameRequiredError => isIndonesian
      ? 'Nama karakter wajib diisi.'
      : 'Character name is required.';
  String get characterLanguageLabel =>
      isIndonesian ? 'Bahasa Karakter' : 'Character Language';
  String get characterLanguageHelper => isIndonesian
      ? 'Menentukan bahasa balasan karakter saat chat.'
      : 'Controls which language this character speaks in chat.';
  String get descriptionLabel => isIndonesian ? 'Deskripsi' : 'Description';
  String get descriptionHint => isIndonesian
      ? 'Ringkasan singkat penampilan, peran, dan latar belakang.'
      : 'Brief summary of appearance, role, and background.';
  String get personalityLabel => isIndonesian ? 'Kepribadian' : 'Personality';
  String get personalityHint => isIndonesian
      ? 'Sifat utama, kebiasaan, nilai, dan kecenderungan emosional.'
      : 'Core traits, quirks, values, and emotional tendencies.';
  String get scenarioLabel => isIndonesian ? 'Skenario' : 'Scenario';
  String get scenarioHint => isIndonesian
      ? 'Latar tempat, konteks cerita, dan bagaimana {{char}} bertemu {{user}}.'
      : 'Setting, world context, and how {{char}} and {{user}} meet.';
  String get speakingStyleLabel =>
      isIndonesian ? 'Gaya Bicara (Opsional)' : 'Speaking Style (Optional)';
  String get speakingStyleHint => isIndonesian
      ? 'Nada bicara, logat, pilihan kata (mis. santai pakai aku/kamu, hangat, jenaka, formal).'
      : 'Tone, cadence, slang, or verbal habits (e.g. warm, witty, formal).';
  String get firstMessageLabel =>
      isIndonesian ? 'Pesan Pertama' : 'First Message';
  String get firstMessageHint => isIndonesian
      ? 'Sapaan pembuka saat chat dimulai. Mendukung {{char}}, {{user}}, *miring*, dan **tebal**.'
      : 'Opening greeting sent when a chat begins. Supports {{char}}, {{user}}, *italic*, and **bold**.';
  String get exampleDialogueLabel =>
      isIndonesian ? 'Contoh Dialog' : 'Example Dialogue';
  String get exampleDialogueHint => isIndonesian
      ? '{{user}}: Lagi ngapain di sini sendirian?\n{{char}}: *tersenyum tipis* Lagi cari udara segar aja kok.'
      : '{{user}}: What brings you here?\n{{char}}: *smiles softly* Looking for someone worth talking to.';
  String get exampleDialogueHelper => isIndonesian
      ? 'Contoh dialog gaya SillyTavern membantu menjaga gaya bahasa karakter tetap alami.'
      : 'SillyTavern-style dialogue examples help anchor voice and formatting.';
  String failedToSaveCharacter(Object error) => isIndonesian
      ? 'Gagal menyimpan karakter: $error'
      : 'Failed to save character: $error';

  String characterLanguageLabelFor(CharacterLanguage lang) {
    return switch (lang) {
      CharacterLanguage.auto =>
        isIndonesian ? 'Ikuti Bahasa Aplikasi' : 'Follow App Language',
      CharacterLanguage.id => 'Bahasa Indonesia',
      CharacterLanguage.en => 'English',
    };
  }

  String characterLanguageShortBadge(CharacterLanguage lang) {
    return switch (lang) {
      CharacterLanguage.auto => '',
      CharacterLanguage.id => 'ID',
      CharacterLanguage.en => 'EN',
    };
  }

  // Chat Screen
  String get chatTitle => 'Chat';
  String get thinkingStatus =>
      isIndonesian ? 'Sedang berpikir...' : 'Thinking...';
  String get typingStatus => isIndonesian ? 'Sedang mengetik...' : 'Typing...';
  String get regenerateTooltip =>
      isIndonesian ? 'Buat ulang balasan terakhir' : 'Regenerate last response';
  String get chatOptionsTooltip => isIndonesian ? 'Opsi chat' : 'Chat options';
  String get memoryMenuTitle =>
      isIndonesian ? 'Memori Karakter' : 'Character Memory';
  String get resetChat => isIndonesian ? 'Reset Chat' : 'Reset Chat';
  String get resetChatTitle => isIndonesian ? 'Reset Chat?' : 'Reset Chat?';
  String resetChatConfirm(String characterName) => isIndonesian
      ? 'Semua pesan dengan $characterName akan dihapus permanen dan percakapan dimulai ulang dari sapaan awal.'
      : 'All messages with $characterName will be permanently cleared and the conversation will restart from the initial greeting.';
  String get resetAction => isIndonesian ? 'Reset' : 'Reset';
  String get characterUnavailable => isIndonesian
      ? 'Karakter sudah tidak tersedia.'
      : 'Character is no longer available.';
  String get backToCharacters =>
      isIndonesian ? 'Kembali ke Karakter' : 'Back to Characters';
  String get sendFirstMessagePrompt => isIndonesian
      ? 'Kirim pesan di bawah untuk memulai percakapan.'
      : 'Send a message below to start your conversation.';
  String messageInputHint(String characterName) => isIndonesian
      ? 'Kirim pesan ke $characterName...'
      : 'Message $characterName...';
  String get stopGeneratingTooltip =>
      isIndonesian ? 'Hentikan balasan' : 'Stop generating';
  String get sendMessageTooltip =>
      isIndonesian ? 'Kirim pesan' : 'Send message';
  String get dismissErrorTooltip =>
      isIndonesian ? 'Tutup pesan error' : 'Dismiss error';
  String get openSettings => isIndonesian ? 'Buka Pengaturan' : 'Open Settings';
  String get editMessageTitle => isIndonesian ? 'Edit Pesan' : 'Edit Message';
  String get editMessageHint => isIndonesian
      ? 'Tulis pesan yang diperbarui...'
      : 'Write your updated message...';
  String get editMessageTruncateWarning => isIndonesian
      ? 'Menyimpan akan menghapus pesan setelahnya dan membuat ulang balasan AI.'
      : 'Saving will remove subsequent messages and regenerate the AI reply.';
  String get saveAndSend => isIndonesian ? 'Simpan & Kirim' : 'Save & Send';

  // User Persona Profile Screen
  String get userPersonaTitle =>
      isIndonesian ? 'Persona Pengguna' : 'User Persona';
  String get unableToLoadProfile => isIndonesian
      ? 'Gagal memuat profil pengguna.'
      : 'Unable to load user profile.';
  String userPersonaInfo(String defaultUserName) => isIndonesian
      ? 'Nama dan konteks persona Anda akan dikirim ke setiap chat karakter dan menggantikan {{user}} secara otomatis. Kosongkan Nama untuk memakai "$defaultUserName".'
      : 'Your name and persona context are injected into every character chat and replace {{user}} placeholders automatically. Leave Name blank to use "$defaultUserName".';
  String get profileNameLabel => isIndonesian ? 'Nama' : 'Name';
  String get profileNameHint => isIndonesian
      ? 'mis. Budi (menggantikan {{user}})'
      : 'e.g. Alex (replaces {{user}})';
  String get personaContextLabel => isIndonesian
      ? 'Deskripsi Konteks Persona'
      : 'Persona Context Description';
  String get personaContextHint => isIndonesian
      ? 'Ceritakan tentang diri Anda agar karakter mengenal Anda (peran, sifat, kebiasaan, atau latar belakang).'
      : 'Describe yourself for characters to know (role, traits, preferences, or backstory).';
  String get saveProfile => isIndonesian ? 'Simpan Profil' : 'Save Profile';
  String get profileSavedSnackbar => isIndonesian
      ? 'Profil persona pengguna tersimpan.'
      : 'User persona profile saved.';
  String failedToSaveProfile(Object error) => isIndonesian
      ? 'Gagal menyimpan profil: $error'
      : 'Failed to save profile: $error';

  // Settings Screen
  String get settingsTitle => isIndonesian ? 'Pengaturan' : 'Settings';
  String get unableToLoadSettings =>
      isIndonesian ? 'Gagal memuat pengaturan.' : 'Unable to load settings.';
  String get languageSectionTitle =>
      isIndonesian ? 'Bahasa Aplikasi & Chat' : 'App & Chat Language';
  String get languageSectionSubtitle => isIndonesian
      ? 'Mengubah bahasa tampilan aplikasi serta bahasa default untuk karakter dengan mode "Ikuti Bahasa Aplikasi".'
      : 'Changes the app interface language and the default chat language for characters set to "Follow App Language".';
  String languageUpdatedSnackbar(String nativeName) => isIndonesian
      ? 'Bahasa diubah ke $nativeName.'
      : 'Language switched to $nativeName.';
  String get themeSectionTitle => isIndonesian ? 'Tema Aplikasi' : 'Theme';
  String get themeSectionSubtitle => isIndonesian
      ? 'Pilih tema terang Warm Paper, tema gelap Graphite Ink, atau ikuti sistem perangkat.'
      : 'Choose Warm Paper light mode, Graphite Ink dark mode, or follow your device system.';
  String get themeSystemLabel => isIndonesian ? 'Sistem' : 'System';
  String get themeLightLabel => isIndonesian ? 'Terang' : 'Light';
  String get themeDarkLabel => isIndonesian ? 'Gelap' : 'Dark';
  String themeUpdatedSnackbar(String label) =>
      isIndonesian ? 'Tema diubah ke $label.' : 'Theme switched to $label.';
  String get tokenCompressionSectionTitle =>
      isIndonesian ? 'Kompresi Token AI' : 'AI Token Compression';
  String get tokenCompressionSectionSubtitle => isIndonesian
      ? 'Menghemat pemakaian token prompt dan riwayat chat sambil tetap menjaga balasan alami seperti manusia.'
      : 'Reduces prompt and chat history token usage while keeping replies natural and human-like.';
  String get tokenCompressionOffLabel => isIndonesian ? 'Mati' : 'Off';
  String get tokenCompressionBalancedLabel =>
      isIndonesian ? 'Seimbang' : 'Balanced';
  String get tokenCompressionAggressiveLabel =>
      isIndonesian ? 'Maksimal' : 'Max';
  String tokenCompressionModeHint(String modeCode) {
    return switch (modeCode) {
      'off' =>
        isIndonesian
            ? 'Prompt penuh & hingga 20 pesan terbaru tanpa kompresi.'
            : 'Full prompt & up to 20 recent messages with no compression.',
      'aggressive' =>
        isIndonesian
            ? 'Hemat ~65–80% token · 6 pesan terbaru + memori selektif (2 fakta) · Gaya bicara tetap alami.'
            : 'Saves ~65–80% tokens · 6 recent turns + selective memory (2 facts) · Natural human style kept.',
      _ =>
        isIndonesian
            ? 'Hemat ~45–60% token · 8 pesan terbaru + memori selektif (3 fakta) · Gaya bicara tetap alami.'
            : 'Saves ~45–60% tokens · 8 recent turns + selective memory (3 facts) · Natural human style kept.',
    };
  }

  String tokenCompressionUpdatedSnackbar(String modeLabel) => isIndonesian
      ? 'Kompresi token diubah ke $modeLabel.'
      : 'Token compression set to $modeLabel.';

  // Long-Term Memory Settings
  String get longTermMemorySectionTitle =>
      isIndonesian ? 'Memori Jangka Panjang' : 'Long-Term Memory';
  String get longTermMemorySectionSubtitle => isIndonesian
      ? 'Mengekstrak fakta penting setiap 10 pesan, memadatkan ringkasan bertahap ke Memori Inti (≤150 token), dan hanya menyuntikkan 2–3 fakta relevan.'
      : 'Extracts permanent facts every 10 messages, compresses rolling summaries into Core Memory (≤150 tokens), and injects only 2–3 relevant facts.';
  String get longTermMemoryStatusOn =>
      isIndonesian ? 'Aktif · Hemat Token' : 'Active · Token-Optimized';
  String get longTermMemoryStatusOff => isIndonesian ? 'Nonaktif' : 'Disabled';
  String longTermMemoryUpdatedSnackbar(bool enabled) => isIndonesian
      ? (enabled
            ? 'Memori Jangka Panjang diaktifkan.'
            : 'Memori Jangka Panjang dinonaktifkan.')
      : (enabled ? 'Long-Term Memory enabled.' : 'Long-Term Memory disabled.');
  String get memoryModelIdLabel => isIndonesian
      ? 'Model Memori Latar Belakang (Opsional)'
      : 'Background Memory Model (Optional)';
  String get memoryModelIdHint => isIndonesian
      ? 'mis. gpt-4o-mini (kosong = pakai model utama)'
      : 'e.g. gpt-4o-mini (blank = use main model)';
  String get memoryModelIdHelper => isIndonesian
      ? 'Gunakan model murah/cepat (mini/flash) untuk ekstraksi fakta & ringkasan di latar belakang.'
      : 'Use a cheaper/faster tier model (mini/flash) for background fact extraction & summaries.';

  // Memory Inspector Screen
  String memoryScreenTitle(String characterName) =>
      isIndonesian ? 'Memori · $characterName' : 'Memory · $characterName';
  String get memoryDisabledBanner => isIndonesian
      ? 'Memori Jangka Panjang sedang nonaktif di Pengaturan. Aktifkan untuk ekstraksi dan injeksi otomatis.'
      : 'Long-Term Memory is turned off in Settings. Turn it on for automatic extraction and selective injection.';
  String get memoryStatusSection =>
      isIndonesian ? 'Status Memori' : 'Memory Status';
  String memoryProgressLabel(int unprocessed, int threshold) => isIndonesian
      ? '$unprocessed / $threshold pesan menuju pembaruan otomatis'
      : '$unprocessed / $threshold messages until next auto-update';
  String memoryReadyToSyncLabel(int unprocessed) => isIndonesian
      ? '$unprocessed pesan baru siap diekstrak'
      : '$unprocessed new messages ready to extract';
  String memoryFactsCountBadge(int count) =>
      isIndonesian ? '$count fakta' : '$count facts';
  String memorySummariesCountBadge(int count, int threshold) => isIndonesian
      ? '$count/$threshold ringkasan'
      : '$count/$threshold summaries';
  String get syncMemoryNow =>
      isIndonesian ? 'Perbarui Memori' : 'Sync Memory Now';
  String get syncingMemory => isIndonesian ? 'Memproses...' : 'Syncing...';
  String memorySyncedSnackbar(
    int factsAdded,
    bool summaryAdded,
    bool coreCompressed,
  ) {
    if (isIndonesian) {
      if (coreCompressed) {
        return 'Memori diperbarui (+$factsAdded fakta) & Memori Inti dipadatkan.';
      }
      if (factsAdded > 0 && summaryAdded) {
        return 'Memori diperbarui: +$factsAdded fakta & 1 ringkasan baru.';
      }
      if (factsAdded > 0) {
        return 'Memori diperbarui: +$factsAdded fakta baru.';
      }
      if (summaryAdded) {
        return 'Ringkasan percakapan diperbarui (tidak ada fakta permanen baru).';
      }
      return 'Memori sudah mutakhir.';
    }
    if (coreCompressed) {
      return 'Memory updated (+$factsAdded facts) & Core Memory compressed.';
    }
    if (factsAdded > 0 && summaryAdded) {
      return 'Memory updated: +$factsAdded facts & 1 new summary.';
    }
    if (factsAdded > 0) {
      return 'Memory updated: +$factsAdded new facts.';
    }
    if (summaryAdded) {
      return 'Rolling summary updated (no new permanent facts).';
    }
    return 'Memory is up to date.';
  }

  String get memoryNothingToSyncSnackbar => isIndonesian
      ? 'Butuh minimal 2 pesan baru yang belum diproses untuk mengekstrak memori.'
      : 'Need at least 2 unprocessed messages to extract memory.';
  String get memorySyncNeedsConfigSnackbar => isIndonesian
      ? 'Lengkapi URL API, API Key, dan Model di Pengaturan terlebih dahulu.'
      : 'Configure URL, API Key, and Model in Settings first.';
  String memorySyncFailedSnackbar(String error) => isIndonesian
      ? 'Gagal memperbarui memori: $error'
      : 'Failed to sync memory: $error';
  String get coreMemorySection =>
      isIndonesian ? 'Memori Inti (≤150 token)' : 'Core Memory (≤150 tokens)';
  String get coreMemoryEmptyHint => isIndonesian
      ? 'Belum ada Memori Inti. Dibentuk otomatis saat 4 ringkasan pendek digabung dan diperas.'
      : 'No Core Memory yet. Automatically synthesized once 4 rolling summaries are compressed.';
  String get rollingSummariesSection =>
      isIndonesian ? 'Ringkasan Bertahap' : 'Rolling Summaries';
  String get rollingSummariesEmptyHint => isIndonesian
      ? 'Belum ada ringkasan tertunda. Ringkasan singkat dibuat setiap 10 pesan.'
      : 'No pending rolling summaries. A short summary is generated every 10 messages.';
  String memoryTurnsRange(int start, int end) =>
      isIndonesian ? 'Pesan #$start–#$end' : 'Turns #$start–#$end';
  String get factBookSection => isIndonesian ? 'Buku Fakta' : 'Fact Book';
  String get factBookEmptyHint => isIndonesian
      ? 'Belum ada fakta permanen. Fakta diekstrak otomatis setiap 10 pesan, atau tambahkan manual di bawah.'
      : 'No permanent facts stored yet. Facts are extracted automatically every 10 messages, or add one below.';
  String get addFactHint => isIndonesian
      ? 'Tambah fakta singkat (mis. User suka kopi pahit)'
      : 'Add a short fact (e.g. User loves black coffee)';
  String get addFactTooltip => isIndonesian ? 'Tambah fakta' : 'Add fact';
  String get factAddedSnackbar => isIndonesian
      ? 'Fakta ditambahkan ke Buku Fakta.'
      : 'Fact added to Fact Book.';
  String get factDuplicateSnackbar => isIndonesian
      ? 'Fakta yang sama atau mirip sudah tersimpan.'
      : 'A matching or similar fact is already saved.';
  String get deleteFactTooltip => isIndonesian ? 'Hapus fakta' : 'Delete fact';
  String get clearMemoryAction =>
      isIndonesian ? 'Hapus Memori' : 'Clear Memory';
  String get clearMemoryTitle =>
      isIndonesian ? 'Hapus Memori Karakter?' : 'Clear Character Memory?';
  String clearMemoryConfirm(String characterName) => isIndonesian
      ? 'Ini akan menghapus Memori Inti, ringkasan bertahap, dan seluruh Buku Fakta untuk $characterName. Riwayat pesan chat tetap aman.'
      : 'This deletes Core Memory, rolling summaries, and all Fact Book entries for $characterName. Your chat messages will remain untouched.';
  String get memoryClearedSnackbar => isIndonesian
      ? 'Memori Jangka Panjang telah dibersihkan.'
      : 'Long-Term Memory cleared.';
  String get encryptedStorageTitle => isIndonesian
      ? 'Penyimpanan Key Terenkripsi Lokal'
      : 'Encrypted Local Key Storage';
  String get encryptedStorageBody => isIndonesian
      ? 'API Key Anda dienkripsi secara lokal menggunakan Android Keystore (flutter_secure_storage) dan tidak pernah disimpan di SQLite atau dikirim ke mana pun selain URL API yang Anda atur.'
      : 'Your API Key is encrypted locally using Android Keystore (flutter_secure_storage) and is never saved in SQLite or sent anywhere other than your configured API URL.';
  String get baseUrlLabel => isIndonesian ? 'URL API' : 'URL';
  String get baseUrlHelper => isIndonesian
      ? 'URL endpoint kompatibel OpenAI apa pun (mis. https://api.openai.com/v1)'
      : 'Any OpenAI-compatible API URL (e.g. https://api.openai.com/v1)';
  String get baseUrlRequiredError =>
      isIndonesian ? 'URL API wajib diisi.' : 'URL is required.';
  String get baseUrlInvalidError => isIndonesian
      ? 'Masukkan URL http:// atau https:// yang valid dengan host.'
      : 'Enter a valid http:// or https:// URL with a host.';
  String get apiKeyLabel => 'API Key';
  String get apiKeyHint =>
      isIndonesian ? 'Masukkan API Key Anda' : 'Enter your API Key';
  String get showApiKeyTooltip =>
      isIndonesian ? 'Tampilkan API Key' : 'Show API Key';
  String get hideApiKeyTooltip =>
      isIndonesian ? 'Sembunyikan API Key' : 'Hide API Key';
  String get modelIdLabel => 'Model';
  String get modelIdHelper => isIndonesian
      ? 'Nama model yang didukung penyedia API Anda (mis. gpt-4o-mini)'
      : 'Model identifier supported by your API provider (e.g. gpt-4o-mini)';
  String get modelIdRequiredError =>
      isIndonesian ? 'Model wajib diisi.' : 'Model is required.';
  String get resetDefaults =>
      isIndonesian ? 'Reset ke Default' : 'Reset to Defaults';
  String get clearApiKey => isIndonesian ? 'Hapus API Key' : 'Clear API Key';
  String get saveSettings =>
      isIndonesian ? 'Simpan Pengaturan' : 'Save Settings';
  String get settingsSavedSnackbar =>
      isIndonesian ? 'Pengaturan berhasil disimpan.' : 'Settings saved.';
  String failedToSaveSettings(Object error) => isIndonesian
      ? 'Gagal menyimpan pengaturan: $error'
      : 'Failed to save settings: $error';
  String get defaultsFilledSnackbar => isIndonesian
      ? 'URL dan Model default telah diisi. Ketuk Simpan Pengaturan untuk menerapkan.'
      : 'Default URL and Model filled. Tap Save Settings to apply.';
  String get apiKeyClearedSnackbar => isIndonesian
      ? 'API Key berhasil dihapus dari penyimpanan terenkripsi.'
      : 'API Key cleared from encrypted storage.';
  String failedToClearApiKey(Object error) => isIndonesian
      ? 'Gagal menghapus API Key: $error'
      : 'Failed to clear API Key: $error';
}
