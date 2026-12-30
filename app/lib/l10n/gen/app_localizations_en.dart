import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionBack => 'Back';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionRestore => 'Restore';

  @override
  String get actionView => 'View';

  @override
  String get actionUndo => 'Undo';

  @override
  String get actionCreate => 'Create';

  @override
  String get actionRename => 'Rename';

  @override
  String get actionDetails => 'Details';

  @override
  String get actionUpdate => 'Update';

  @override
  String get actionTryAgain => 'Try again';

  @override
  String get actionOk => 'OK';

  @override
  String get actionStartOver => 'Start over';

  @override
  String get actionClose => 'Close';

  @override
  String get commonFolder => 'Folder';

  @override
  String get commonFile => 'File';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String foldersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String get bootstrapOpeningSemantics => 'Opening your vault';

  @override
  String get bootstrapUnlocking => 'Unlocking your vault';

  @override
  String get storageOpenFailureTitle => 'Orbit could not open app storage';

  @override
  String get storageOpenFailureBody => 'Free up a little space or restart the app, then try again.';

  @override
  String get shareAddFailed => 'Could not add that file.';

  @override
  String get addedToTransfers => 'Added to Transfers';

  @override
  String get bootstrapFailureTitle => 'Orbit could not open your vault';

  @override
  String get bootstrapRetrySemantics => 'Retry opening the vault';

  @override
  String get bootstrapStartOverSemantics => 'Start over and remove local access';

  @override
  String get bootstrapStartOverRemoveSemantics => 'Remove local access and start over';

  @override
  String get startOverTitle => 'Start over?';

  @override
  String get startOverDetailNoSession => 'This removes the saved key and Telegram session data on this device. Vault files stay until you restore a phrase or clear app storage.';

  @override
  String get startOverDetailWithSession => 'This deletes this vault’s local data, the saved key, and Telegram session data on this device. You can restore it later with your recovery phrase.';

  @override
  String get bootstrapFailureKeyRead => 'The saved vault key could not be read.';

  @override
  String get bootstrapFailureVaultRead => 'The vault files could not be read. Try again.';

  @override
  String get bootstrapFailureTelegramNotReady => 'Telegram is not ready. Try again.';

  @override
  String get bootstrapFailureGeneric => 'Something went wrong while opening the vault.';

  @override
  String get bootstrapFailureVaultFolderMissing => 'The local vault folder could not be found.';

  @override
  String get bootstrapFailureResetFailed => 'The local vault could not be reset.';

  @override
  String get bootstrapFailureVaultNotFoundTelegram => 'No backup was found for this phrase in your Telegram channels. Check the phrase and the Telegram account, then tap Retry. Start over creates a new vault.';

  @override
  String get bootstrapFailureVaultNotFoundLocal => 'No vault data was found on this device for this phrase. If this vault was backed up to Telegram, choose Start over, connect Telegram first, then restore.';

  @override
  String get tabLibrary => 'Library';

  @override
  String get tabRecent => 'Recent';

  @override
  String get tabSettings => 'Settings';

  @override
  String updateBannerTitle(String version) {
    return 'Orbit $version is available';
  }

  @override
  String get updateBannerDismissTooltip => 'Dismiss update';

  @override
  String get transfersPillHint => 'Opens Transfers';

  @override
  String transfersPillLabel(int count, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return 'Uploading $_temp0 · $percent%';
  }

  @override
  String get settingsAppearanceSection => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeFollowingPhone => 'Following this phone. Choose Light or Dark to override.';

  @override
  String get themeDarkOn => 'Dark colors are on for Orbit.';

  @override
  String get themeLightOn => 'Light colors are on for Orbit.';

  @override
  String get themeSaveFailed => 'Could not save the appearance.';

  @override
  String get settingsDynamicColorTitle => 'Dynamic color';

  @override
  String get settingsDynamicColorSubtitle => 'Match your wallpaper colors on Android 12 and newer.';

  @override
  String get settingsDynamicColorSemantics => 'Dynamic color from wallpaper';

  @override
  String get settingsLanguageSection => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languageHindi => 'हिन्दी';

  @override
  String get languageSaveFailed => 'Could not save the language.';

  @override
  String get settingsSecuritySection => 'Security';

  @override
  String get recoveryPhraseTitle => 'Recovery phrase';

  @override
  String get settingsRecoveryPhraseSubtitle => 'Show or copy the 24 words that restore this vault.';

  @override
  String get settingsLocalIndexTitle => 'Local index';

  @override
  String get settingsLocalIndexSubtitle => 'Names, sizes, and folders sit in an encrypted SQLCipher database on this phone. File contents stay sealed.';

  @override
  String get settingsBackupSection => 'Backup';

  @override
  String get settingsBackupWifiTitle => 'Wi-Fi only';

  @override
  String get settingsBackupWifiSubtitle => 'Upload only while connected to Wi-Fi.';

  @override
  String get settingsBackupWifiSemantics => 'Wi-Fi only uploads';

  @override
  String get settingsBackupChargingTitle => 'Charging only';

  @override
  String get settingsBackupChargingSubtitle => 'Upload only while charging.';

  @override
  String get settingsBackupChargingSemantics => 'Charging only uploads';

  @override
  String get settingsBackupCameraTitle => 'Camera folder';

  @override
  String get settingsBackupCameraNotSet => 'Not set';

  @override
  String get settingsBackupCameraRemove => 'Remove';

  @override
  String get settingsTelegramBackupTitle => 'Back up to Telegram';

  @override
  String get settingsTelegramBackupSubtitle => 'Store encrypted files in your own private channel. Same recovery phrase.';

  @override
  String get settingsTelegramConnectedTitle => 'Telegram backup connected';

  @override
  String get settingsTelegramConnectedSubtitle => 'Encrypted files are stored in your own private Telegram channel.';

  @override
  String get settingsTelegramConfirmTitle => 'Back up to Telegram?';

  @override
  String get settingsTelegramConfirmBody => 'You will sign in with your phone. Orbit will create a private channel, upload your encrypted files, and keep the same recovery phrase.';

  @override
  String get settingsTelegramConfirmAction => 'Continue';

  @override
  String get settingsTelegramProgressTitle => 'Backing up to Telegram';

  @override
  String get settingsTelegramProgressBody => 'Keep the app open while encrypted files upload.';

  @override
  String get settingsTelegramProgressPreparing => 'Preparing your backup...';

  @override
  String settingsTelegramProgressCount(int done, int total) {
    return '$done of $total encrypted parts';
  }

  @override
  String get settingsTelegramMigrateFailed => 'Could not back up to Telegram. Your vault is still local on this phone. Check your connection and try again.';

  @override
  String get settingsDataSection => 'Data';

  @override
  String get settingsTrashTitle => 'Trash';

  @override
  String get settingsTrashSubtitle => 'Restore items or delete them permanently.';

  @override
  String get transfersTitle => 'Transfers';

  @override
  String get settingsTransfersSubtitle => 'See uploads, pause or cancel them, and check completed files.';

  @override
  String get settingsExportTitle => 'Export decrypted';

  @override
  String get settingsExportSubtitleProgress => 'Writing files to the folder you chose...';

  @override
  String get settingsExportSubtitle => 'Write every file as plaintext into a folder you pick.';

  @override
  String get settingsVaultSection => 'Vault';

  @override
  String get settingsHealthTitle => 'Health';

  @override
  String get settingsHealthSubtitle => 'Verify that stored parts still decrypt.';

  @override
  String get settingsAboutSection => 'About';

  @override
  String get settingsUpdatesTitle => 'App updates';

  @override
  String get settingsWhereFilesTitle => 'Where files live';

  @override
  String get settingsWhereFilesSubtitle => 'Local vaults stay on this phone. Connect Telegram during setup or in Settings to store encrypted files in your own channel.';

  @override
  String get settingsDesignGalleryTitle => 'Design gallery';

  @override
  String get settingsDesignGallerySubtitle => 'Colour, type, buttons, chips, tiles, and states.';

  @override
  String get settingsSourceCodeTitle => 'Source code';

  @override
  String get settingsMitTitle => 'MIT license';

  @override
  String get settingsMitSubtitle => 'Orbit is released under the MIT license. The full text ships in the source repository.';

  @override
  String get settingsTelegramApiTitle => 'Telegram API';

  @override
  String get settingsTelegramApiSubtitle => 'Telegram sign-in uses the Telegram API. Orbit is not affiliated with or endorsed by Telegram.';

  @override
  String get settingsSourceCopied => 'Source link copied.';

  @override
  String get folderPickerFailed => 'Could not open the folder picker.';

  @override
  String exportFailedCount(int exported, String path) {
    return 'Exported $exported files to $path.';
  }

  @override
  String exportFailedPartial(int exported, int failed) {
    return 'Exported $exported files. $failed could not be written.';
  }

  @override
  String get exportVaultFailed => 'Could not export the vault.';

  @override
  String get cameraFolderSaveFailed => 'Could not save the camera folder.';

  @override
  String get updateStatusCheck => 'Check for updates';

  @override
  String get updateStatusChecking => 'Checking...';

  @override
  String get updateStatusUpToDate => 'You\'re on the latest version';

  @override
  String get updateStatusAvailableGeneric => 'Update available';

  @override
  String updateStatusAvailableVersion(String version) {
    return 'Update to $version available';
  }

  @override
  String get updateStatusDownloading => 'Downloading update...';

  @override
  String get updateStatusDownloaded => 'Update downloaded';

  @override
  String get updateStatusAwaitingPermission => 'Allow app installs to continue';

  @override
  String get updateStatusInstalling => 'Opening installer...';

  @override
  String get updateStatusError => 'Couldn\'t check for updates. Tap to retry.';

  @override
  String get updateSheetTitle => 'Update Orbit';

  @override
  String get updateWhatsNew => 'What\'s new';

  @override
  String get updateHighlightsFallback => 'Bug fixes and performance improvements.';

  @override
  String updateVersionOnly(String version) {
    return 'Version $version';
  }

  @override
  String updateVersionFrom(String current, String version) {
    return 'Version $current → $version';
  }

  @override
  String get updateChecking => 'Checking for updates...';

  @override
  String get updateUpToDate => 'You\'re on the latest version.';

  @override
  String get updateCheckFailed => 'Couldn\'t check for updates.';

  @override
  String get updateCheckPrompt => 'Check for the latest Orbit release.';

  @override
  String get updateReadyToInstall => 'The update is ready to install.';

  @override
  String get updateInstall => 'Install';

  @override
  String get updatePermissionMessage => 'Allow Orbit to install apps in the next screen, then return here. Installation continues automatically.';

  @override
  String get updatePermissionSettings => 'Open permission settings';

  @override
  String get updateInstalling => 'Opening the system installer...';

  @override
  String get updateErrorFallback => 'Couldn\'t update Orbit.';

  @override
  String updateDownloading(String received) {
    return 'Downloading... $received';
  }

  @override
  String updateDownloadProgress(int percent, String received, String total) {
    return '$percent% · $received of $total';
  }

  @override
  String get recoveryNoKey => 'No vault key is stored on this device.';

  @override
  String get recoveryReadFailed => 'Could not read the vault key. Try again.';

  @override
  String get recoveryReading => 'Reading...';

  @override
  String get recoveryShowButton => 'Show recovery phrase';

  @override
  String get recoveryNeedWords => 'You need these words to open the vault on another phone. Orbit cannot reset them for you.';

  @override
  String get recoveryCopied => 'Copied recovery phrase';

  @override
  String get recoveryCopy => 'Copy recovery phrase';

  @override
  String get recoveryHide => 'Hide recovery phrase';

  @override
  String get recoveryWarning => 'Anyone with these 24 words can read your vault. Keep them private and never share them.';

  @override
  String get onboardingCreateFailed => 'Could not create the vault. Try again.';

  @override
  String get onboardingPhraseReadFailed => 'That phrase could not be read. Try again.';

  @override
  String get onboardingSaveKeyFailed => 'Could not save the vault key. Try again.';

  @override
  String get restoreErrorWrongWordCount => 'A recovery phrase has 24 words. Check the count and try again.';

  @override
  String get restoreErrorUnknownWord => 'One of those words is not in the recovery word list.';

  @override
  String get restoreErrorBadChecksum => 'Those words do not form a valid recovery phrase.';

  @override
  String get welcomeTagline => 'Save your files privately in your own Telegram account. Everything stays encrypted.';

  @override
  String get welcomeNoAccount => 'No Orbit account. No Orbit server.';

  @override
  String get welcomeCreateVault => 'Create vault';

  @override
  String get welcomeCreatingVault => 'Creating vault...';

  @override
  String get welcomeRestoreVault => 'Restore vault';

  @override
  String get welcomeTelegramSignIn => 'Sign in with Telegram';

  @override
  String get restoreBackTooltip => 'Back to welcome';

  @override
  String get restoreTitle => 'Restore a vault';

  @override
  String get restoreSubtitle => 'Enter the 24 word recovery phrase you saved when you created this vault.';

  @override
  String get restorePhraseHelper => '24 words, separated by spaces.';

  @override
  String get restoringVault => 'Restoring vault...';

  @override
  String get restoreTelegramConnectedDetail => 'Telegram account connected. Restore to open your vault.';

  @override
  String get restoreTelegramConnectDetail => 'Saved in a Telegram channel? Connect the same account first, then enter your phrase.';

  @override
  String get restoreTelegramConnected => 'Telegram connected';

  @override
  String get restoreTelegramConnect => 'Connect Telegram account';

  @override
  String get telegramConfirmTitle => 'You\'re connected';

  @override
  String get telegramCreateVault => 'Create new vault';

  @override
  String get telegramCreatingVault => 'Creating vault...';

  @override
  String get telegramCreateVaultHelper => 'Start fresh.';

  @override
  String get telegramRestoreExisting => 'Restore existing vault';

  @override
  String get telegramRestoreExistingHelper => 'Use your 24-word recovery phrase.';

  @override
  String get telegramFilledFromClipboard => 'Filled from clipboard.';

  @override
  String get telegramBrowserFailed => 'Could not open a browser. Visit my.telegram.org/apps';

  @override
  String get telegramCouldNotContinue => 'Could not connect to Telegram. Try again.';

  @override
  String get telegramEnterApiId => 'Enter a valid API ID.';

  @override
  String get telegramEnterApiHash => 'Enter your API hash.';

  @override
  String get telegramMissingCredentials => 'Sign-in could not start. Try again.';

  @override
  String get telegramSaveCredentialsFailed => 'Could not save your Telegram sign-in. Try again.';

  @override
  String get telegramEnterPhone => 'Enter your phone number.';

  @override
  String get telegramEnterCode => 'Enter the code Telegram sent.';

  @override
  String get telegramCodeResent => 'Code sent again. Check Telegram.';

  @override
  String get telegramEnterPassword => 'Enter your password.';

  @override
  String get telegramOtherDeviceTitle => 'Sign in another way';

  @override
  String get telegramOtherDeviceMessage => 'QR sign-in is not supported yet. Go back and sign in with a phone code.';

  @override
  String get telegramRegistrationTitle => 'Registration needed';

  @override
  String get telegramRegistrationMessage => 'Telegram asked you to register this number. This version cannot finish registration. Go back and try another number.';

  @override
  String get telegramFinishingSignIn => 'Finishing sign-in...';

  @override
  String get telegramSignInEndedTitle => 'Telegram sign-in ended';

  @override
  String get telegramSignInEndedMessage => 'This sign-in attempt ended. Go back and try again.';

  @override
  String get telegramConnecting => 'Connecting to Telegram...';

  @override
  String get telegramCredentialsSubtitle => 'Enter your own Telegram app details to continue.';

  @override
  String get telegramLegalDisclosure => 'Orbit is not affiliated with Telegram.';

  @override
  String get telegramOpenApiPage => 'Open my.telegram.org';

  @override
  String get telegramApiSteps => '1. Sign in in the browser.\n2. Open API development tools and create an app.\n3. Copy the API ID, then the API hash. Orbit fills the boxes when you return.';

  @override
  String get telegramApiIdLabel => 'API ID';

  @override
  String get telegramApiHashLabel => 'API Hash';

  @override
  String get telegramApiFreeNote => 'Get these free at my.telegram.org for your own app';

  @override
  String get telegramContinue => 'Continue';

  @override
  String get telegramPhoneTitle => 'Enter your phone number';

  @override
  String get telegramPhoneSubtitle => 'Telegram sends a code to this number.';

  @override
  String get telegramPhoneLabel => 'Phone number';

  @override
  String get telegramCountryCode => 'Country code';

  @override
  String get telegramCountrySearch => 'Search country or code';

  @override
  String get telegramSendCode => 'Send code';

  @override
  String get telegramCodeTitle => 'Enter the code';

  @override
  String get telegramCodeSubtitle => 'Type the code Telegram sent you.';

  @override
  String get telegramCodeLabel => 'Code';

  @override
  String get telegramResendCode => 'Resend code';

  @override
  String get telegramVerifyCode => 'Verify code';

  @override
  String get telegramPasswordTitle => 'Enter your password';

  @override
  String get telegramPasswordSubtitle => 'Your account has a two-step password.';

  @override
  String telegramPasswordHint(String hint) {
    return 'Hint: $hint';
  }

  @override
  String get telegramPasswordLabel => 'Password';

  @override
  String get telegramSignInButton => 'Sign in';

  @override
  String get telegramConnectingButton => 'Connecting...';

  @override
  String get libraryImportTooltip => 'Import file';

  @override
  String get libraryImport => 'Import';

  @override
  String get libraryLoadMoreFailed => 'Could not load more. Tap to retry.';

  @override
  String get libraryOptionsTooltip => 'Library options';

  @override
  String get libraryNewFolder => 'New folder';

  @override
  String get libraryRewindThisFolder => 'Rewind this folder';

  @override
  String get librarySearchTooltip => 'Search';

  @override
  String get librarySearchPlaceholder => 'Search files';

  @override
  String get libraryEncryptedOnPhone => 'Encrypted on this phone';

  @override
  String libraryEncryptedSemantics(String files, String folders) {
    return 'Encrypted on this phone, $files, $folders. Opens Health.';
  }

  @override
  String libraryCategorySemantics(String label, String count, String page) {
    return '$label, $count. Opens the $page page.';
  }

  @override
  String get homeCategoriesTitle => 'Categories';

  @override
  String get homeViewAll => 'See all';

  @override
  String get homeCategoryApps => 'Apps';

  @override
  String get homeCollectionsTitle => 'Collections';

  @override
  String get homeSafeFolder => 'Safe folder';

  @override
  String get homeSafeFolderSoon => 'Safe folder is coming soon';

  @override
  String get libraryShowListTooltip => 'Show list';

  @override
  String get libraryShowGridTooltip => 'Show grid';

  @override
  String get libraryVaultOpenFailed => 'Could not open the saved vault.';

  @override
  String get libraryLoadFailed => 'Could not load the library.';

  @override
  String get libraryEmptyTitle => 'Nothing here yet';

  @override
  String get libraryEmptyBody => 'Tap Import to add files. They are encrypted on this phone before they are stored, so your folder stays private to this device.';

  @override
  String libraryMoreActionsTooltip(String name) {
    return 'More actions for $name';
  }

  @override
  String get librarySaveCopy => 'Save a copy';

  @override
  String get libraryRenameNameLabel => 'Name';

  @override
  String get libraryRenamed => 'Renamed.';

  @override
  String get libraryRenameFailed => 'Could not rename that item.';

  @override
  String get librarySaveCopyDialogTitle => 'Save a copy to';

  @override
  String librarySaved(String name) {
    return 'Saved $name.';
  }

  @override
  String get librarySaveFailed => 'Could not save that file.';

  @override
  String get libraryFilePickerFailed => 'Could not open the file picker.';

  @override
  String get libraryCouldNotReadFile => 'Could not read that file.';

  @override
  String libraryAddedFiles(int added) {
    return 'Added $added files to Transfers';
  }

  @override
  String libraryAddedSomeFiles(int added, int total) {
    return 'Added $added of $total files to Transfers';
  }

  @override
  String get libraryFolderNameLabel => 'Folder name';

  @override
  String get libraryFolderCreated => 'Folder created.';

  @override
  String get libraryFolderCreateFailed => 'Could not create the folder.';

  @override
  String get movedToTrash => 'Moved to Trash.';

  @override
  String get libraryDeleteFailed => 'Could not delete that item.';

  @override
  String libraryRestored(String name) {
    return 'Restored $name.';
  }

  @override
  String get libraryRestoreFailed => 'Could not restore that item.';

  @override
  String get detailsType => 'Type';

  @override
  String get detailsSize => 'Size';

  @override
  String get detailsLocation => 'Location';

  @override
  String get detailsModified => 'Modified';

  @override
  String get detailsStored => 'Stored';

  @override
  String get detailsEncryptedBeforeStorage => 'Encrypted before storage';

  @override
  String detailsFileType(String type) {
    return '$type file';
  }

  @override
  String get categoryLoadFailedTitle => 'Could not load files';

  @override
  String get categoryLoadFailedBody => 'The library could not be read on this phone. Try again.';

  @override
  String get categoryBackToLibrary => 'Back to library';

  @override
  String get categoryEmptyBody => 'Files in this category show up here, newest first, across all your folders.';

  @override
  String get categoryEmptyImages => 'No images yet';

  @override
  String get categoryEmptyVideos => 'No videos yet';

  @override
  String get categoryEmptyAudio => 'No audio yet';

  @override
  String get categoryEmptyDocuments => 'No documents yet';

  @override
  String get categoryEmptyOther => 'No other files yet';

  @override
  String get categoryEmptyAll => 'No files yet';

  @override
  String get categoryToday => 'Today';

  @override
  String get categoryYesterday => 'Yesterday';

  @override
  String get recentEarlier => 'Earlier';

  @override
  String daysAgo(int days) {
    return '$days days ago';
  }

  @override
  String get monthJan => 'Jan';

  @override
  String get monthFeb => 'Feb';

  @override
  String get monthMar => 'Mar';

  @override
  String get monthApr => 'Apr';

  @override
  String get monthMay => 'May';

  @override
  String get monthJun => 'Jun';

  @override
  String get monthJul => 'Jul';

  @override
  String get monthAug => 'Aug';

  @override
  String get monthSep => 'Sep';

  @override
  String get monthOct => 'Oct';

  @override
  String get monthNov => 'Nov';

  @override
  String get monthDec => 'Dec';

  @override
  String get weekdayMonShort => 'Mon';

  @override
  String get weekdayTueShort => 'Tue';

  @override
  String get weekdayWedShort => 'Wed';

  @override
  String get weekdayThuShort => 'Thu';

  @override
  String get weekdayFriShort => 'Fri';

  @override
  String get weekdaySatShort => 'Sat';

  @override
  String get weekdaySunShort => 'Sun';

  @override
  String get recentLoadFailed => 'Could not load recent files.';

  @override
  String get recentEmptyTitle => 'No recent files';

  @override
  String get recentEmptyBody => 'Every file you import lands here, newest first, across all your folders.';

  @override
  String get recentBrowseLibrary => 'Browse Library';

  @override
  String get searchHint => 'Search names';

  @override
  String get searchClearTooltip => 'Clear search';

  @override
  String get searchEmptyTitle => 'Search your vault';

  @override
  String get searchEmptyBody => 'Type a name to search. Matching stays on this phone.';

  @override
  String get searchRecent => 'Recent searches';

  @override
  String get searchSuggestionsTitle => 'You might be looking for';

  @override
  String get searchFiltersTitle => 'Filters';

  @override
  String get searchByNameOnly => 'Search by name only';

  @override
  String get utilitiesTitle => 'Utilities';

  @override
  String get searchFailedTitle => 'Could not search.';

  @override
  String get searchFailedBody => 'Try again in a moment.';

  @override
  String get searchNoMatchesTitle => 'No matches.';

  @override
  String get searchNoMatchesBody => 'Try a shorter prefix or another name.';

  @override
  String get trashLoadFailed => 'Could not load Trash.';

  @override
  String get trashEmptyTitle => 'Trash is empty.';

  @override
  String get trashEmptyBody => 'Deleted files wait here until you restore or remove them permanently.';

  @override
  String get trashPurge => 'Purge';

  @override
  String get trashDeleteConfirmTitle => 'Delete permanently?';

  @override
  String get deleteConfirmTitle => 'Move to Trash?';

  @override
  String get deleteConfirmAction => 'Move to Trash';

  @override
  String deleteConfirmSingleBody(String name) {
    return '$name will be moved to Trash. You can restore it later.';
  }

  @override
  String deleteConfirmManyBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items will be moved to Trash. You can restore them later.',
      one: '1 item will be moved to Trash. You can restore it later.',
    );
    return '$_temp0';
  }

  @override
  String get exportConfirmTitle => 'Export decrypted files?';

  @override
  String get exportConfirmBody => 'Every file will be written as plaintext into the folder you pick. That decrypted copy stays outside the vault until you delete it.';

  @override
  String get exportConfirmAction => 'Choose folder';

  @override
  String get cameraFolderRemoveConfirmTitle => 'Remove camera folder?';

  @override
  String cameraFolderRemoveConfirmBody(String path) {
    return '$path will stop importing automatically.';
  }

  @override
  String get cancelUploadConfirmTitle => 'Cancel upload?';

  @override
  String cancelUploadConfirmBody(String name) {
    return '$name will stop uploading and unfinished transfer data will be discarded.';
  }

  @override
  String trashDeleteConfirmBody(String name) {
    return '$name and everything inside it will be removed. This cannot be undone.';
  }

  @override
  String trashDeleted(String name) {
    return 'Deleted $name.';
  }

  @override
  String get trashPurgeFailed => 'Could not purge that item.';

  @override
  String get rewindTitle => 'Rewind';

  @override
  String get rewindLoadFailed => 'Could not load history.';

  @override
  String get rewindEmptyTitle => 'No history yet.';

  @override
  String get rewindEmptyBody => 'Changes to this folder will appear here once you make them.';

  @override
  String get rewindNothingAtTime => 'Nothing in this folder at this time.';

  @override
  String get rewindRestoreName => 'Restore name';

  @override
  String get rewindDeleted => 'Deleted';

  @override
  String rewindRenamedTo(String name) {
    return 'Renamed to $name.';
  }

  @override
  String get rewindRenameFailed => 'Could not rename that item.';

  @override
  String get healthRepairNone => 'No parts could be repaired. Parity may be missing or damaged.';

  @override
  String get healthRepairedOne => 'Repaired 1 part from parity.';

  @override
  String healthRepairedMany(int count) {
    return 'Repaired $count parts from parity.';
  }

  @override
  String get healthRepairFailed => 'Repair could not finish. Try again.';

  @override
  String get healthUnknownFile => 'Unknown file';

  @override
  String get healthScanningButton => 'Scanning...';

  @override
  String get healthScanAgain => 'Scan again';

  @override
  String get healthPartsChecked => 'Parts checked';

  @override
  String get healthMissing => 'Missing';

  @override
  String get healthUnreadable => 'Unreadable';

  @override
  String get healthMissingStatus => 'Missing';

  @override
  String get healthUnreadableStatus => 'Unreadable';

  @override
  String get healthIssuesSection => 'Issues';

  @override
  String get healthParityInfo => 'Orbit stores parity for multi-part files. Repair rebuilds a missing part from surviving parts and parity. If parity is missing or too many parts are gone, Orbit says so and changes nothing.';

  @override
  String get healthRepairing => 'Repairing...';

  @override
  String get healthRepairButton => 'Repair missing parts';

  @override
  String get healthStatusFailed => 'The scan could not finish. Try again.';

  @override
  String get healthStatusChecking => 'Checking stored parts...';

  @override
  String get healthStatusNotChecked => 'Not checked yet.';

  @override
  String get healthStatusNothingToCheck => 'Nothing to check yet.';

  @override
  String get healthStatusAllIntact => 'All checked parts are intact.';

  @override
  String get healthStatusOneNeedsAttention => '1 part needs attention.';

  @override
  String healthStatusManyNeedAttention(int count) {
    return '$count parts need attention.';
  }

  @override
  String get healthLastCheckedReading => 'Reading local ciphertext only.';

  @override
  String get healthLastCheckedImportThenScan => 'Import a file, then scan again.';

  @override
  String healthLastChecked(String time) {
    return 'Last checked $time';
  }

  @override
  String get healthRingSemanticsNoParts => 'Vault health, no parts checked';

  @override
  String healthRingSemanticsPercent(int percent) {
    return 'Vault health, $percent percent verified';
  }

  @override
  String get healthVerified => 'verified';

  @override
  String healthPartStatus(int number, String status) {
    return 'Part $number · $status';
  }

  @override
  String healthPartStatusWithDetail(int number, String status, String detail) {
    return 'Part $number · $status · $detail';
  }

  @override
  String get viewerOpenFailed => 'Could not open this file.';

  @override
  String get viewerOpeningFile => 'Opening file';

  @override
  String get viewerShowImageFailed => 'Could not show this image.';

  @override
  String get viewerReadFileFailed => 'Could not read this file.';

  @override
  String get viewerReadingDocument => 'Reading document';

  @override
  String get viewerPreviousImage => 'Previous image';

  @override
  String get viewerNextImage => 'Next image';

  @override
  String get viewerDoubleTapZoom => 'Double tap to zoom';

  @override
  String get viewerResetZoom => 'Reset zoom';

  @override
  String viewerPageIndicator(int current, int total) {
    return '$current of $total';
  }

  @override
  String viewerPageSemantics(int current, int total, String name) {
    return 'Image $current of $total, $name';
  }

  @override
  String get viewerDeleteFailed => 'Could not delete that file.';

  @override
  String get viewerRestoreFailed => 'Could not restore that file.';

  @override
  String transfersActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active',
      one: '1 active',
    );
    return '$_temp0';
  }

  @override
  String get transfersLoadFailed => 'Could not load transfers.';

  @override
  String get transfersEmptyTitle => 'Nothing in transit';

  @override
  String get transfersEmptyBody => 'Files you import appear here. Uploads run while Orbit is open and keep their place if you leave this screen.';

  @override
  String get transfersBrowseLibrary => 'Browse library';

  @override
  String get transfersActionUnavailable => 'That action is not available right now.';

  @override
  String get transfersCompletedSection => 'Completed';

  @override
  String get transfersPreparing => 'Preparing';

  @override
  String get transfersStateUploading => 'Uploading';

  @override
  String get transfersStateWaiting => 'Waiting';

  @override
  String get transfersStatePaused => 'Paused';

  @override
  String get transfersStateFailed => 'Failed';

  @override
  String get transfersStateComplete => 'Complete';

  @override
  String get transfersStateCancelled => 'Cancelled';

  @override
  String get transfersEstimating => 'Estimating';

  @override
  String transfersSpeedLeft(String speed, String eta) {
    return '$speed · $eta left';
  }

  @override
  String transfersPartsProgress(int done, int total) {
    return '$done of $total parts';
  }

  @override
  String transfersBytesProgress(String done, String total) {
    return '$done of $total';
  }

  @override
  String get transfersPausing => 'Pausing…';

  @override
  String get transfersResuming => 'Resuming…';

  @override
  String get transfersCancelling => 'Cancelling…';

  @override
  String get transfersRetrying => 'Retrying…';

  @override
  String get transfersPrioritizing => 'Prioritizing…';

  @override
  String get transferPause => 'Pause';

  @override
  String get transferResume => 'Resume';

  @override
  String get transferPrioritize => 'Prioritize';

  @override
  String transferCancelSemantics(String name) {
    return 'Cancel upload of $name';
  }

  @override
  String transferPauseSemantics(String name) {
    return 'Pause upload of $name';
  }

  @override
  String transferPrioritizeSemantics(String name) {
    return 'Prioritize upload of $name';
  }

  @override
  String transferResumeSemantics(String name) {
    return 'Resume upload of $name';
  }

  @override
  String transferRetrySemantics(String name) {
    return 'Retry upload of $name';
  }

  @override
  String get filterAll => 'All';

  @override
  String get filterImages => 'Images';

  @override
  String get filterVideos => 'Videos';

  @override
  String get filterAudio => 'Audio';

  @override
  String get filterDocuments => 'Documents';

  @override
  String get filterOther => 'Other';

  @override
  String get settingsOcrTitle => 'On-device OCR';

  @override
  String get settingsOcrSubtitle => 'Recognize text in photos and PDFs on this phone. Text and tags stay in your encrypted database and nothing is sent to a server.';

  @override
  String get settingsOcrSemantics => 'On-device OCR';

  @override
  String get settingsOcrSaveFailed => 'Could not save the OCR setting.';

  @override
  String get settingsResilienceSection => 'Resilience';

  @override
  String get settingsResilientTitle => 'Resilient mode';

  @override
  String get settingsResilientSubtitle => 'Stores encrypted parity shards in a second private Telegram channel so missing parts can be rebuilt. Available for Telegram-backed vaults. Reopen the vault to apply.';

  @override
  String get settingsResilientSemantics => 'Resilient mode';

  @override
  String get settingsResilientSaveFailed => 'Could not save the Resilient mode setting.';

  @override
  String get viewerOcrTooltip => 'Recognize text';

  @override
  String get ocrSheetTitle => 'On-device OCR';

  @override
  String get ocrNotice => 'Runs on this phone. Recognized text and tags stay in your encrypted vault database.';

  @override
  String get ocrScanning => 'Reading text on this device...';

  @override
  String get ocrUnavailable => 'On-device OCR is not available on this device.';

  @override
  String get ocrFailed => 'Could not read text from this file.';

  @override
  String get ocrEmpty => 'No text found in this file.';

  @override
  String get ocrBusy => 'OCR is already running.';

  @override
  String get ocrRecognizedText => 'Recognized text';

  @override
  String get ocrTagsLabel => 'Tags';

  @override
  String get ocrTagFieldHint => 'Add a tag';

  @override
  String get ocrTagAddTooltip => 'Add tag';

  @override
  String ocrRemoveTagSemantics(String tag) {
    return 'Remove tag $tag';
  }

  @override
  String get ocrScanAgain => 'Scan again';

  @override
  String get ocrSaveFailed => 'Could not save tags on this phone.';

  @override
  String get ocrSave => 'Save';

  @override
  String get ocrSaved => 'Saved on this phone.';

  @override
  String get actionMove => 'Move';

  @override
  String get actionCopy => 'Copy';

  @override
  String get actionShare => 'Share';

  @override
  String get actionOpen => 'Open';

  @override
  String get actionOpenWith => 'Open with';

  @override
  String get actionHistory => 'History';

  @override
  String get actionFavorite => 'Favorite';

  @override
  String get actionHide => 'Archive';

  @override
  String get actionCompress => 'Compress';

  @override
  String get actionSelectAll => 'Select all';

  @override
  String get actionClearAll => 'Clear all';

  @override
  String get actionCloseSelection => 'Close selection';

  @override
  String get actionUnlock => 'Unlock';

  @override
  String get actionGo => 'Go';

  @override
  String get actionDone => 'Done';

  @override
  String get actionClear => 'Clear';

  @override
  String selectionCount(int count) {
    return '$count selected';
  }

  @override
  String commonVaultPath(String path) {
    return 'Vault / $path';
  }

  @override
  String libraryLocationPath(String path) {
    return 'Library / $path';
  }

  @override
  String get detailsCreated => 'Created';

  @override
  String get sidebarQuickAccess => 'QUICK ACCESS';

  @override
  String get favoritesTitle => 'Favorites';

  @override
  String get sidebarCategories => 'Categories';

  @override
  String get hiddenItemsTitle => 'Archive';

  @override
  String get storageTitle => 'Storage';

  @override
  String get sidebarRecentFolders => 'Recent folders';

  @override
  String hiddenItemShown(String name) {
    return '$name is back in the library.';
  }

  @override
  String get hiddenUnhideFailed => 'Could not restore that item from Archive.';

  @override
  String get hiddenEmptyTitle => 'Archive is empty';

  @override
  String get hiddenEmptyBody => 'Items you move to Archive from the library are listed here.';

  @override
  String get favoritesEmptyTitle => 'No favorites yet';

  @override
  String get favoritesEmptyBody => 'Star files and folders to find them here.';

  @override
  String get hiddenUnhideButton => 'Unarchive';

  @override
  String get hiddenItemSubtitle => 'Archived';

  @override
  String get libraryHideFromLibrary => 'Move to Archive';

  @override
  String get historyOpFolderCreated => 'Folder created';

  @override
  String get historyOpVersionAdded => 'Version added';

  @override
  String get historyOpFileAdded => 'File added';

  @override
  String historyOpAdded(String name) {
    return 'Added $name';
  }

  @override
  String get historyOpRenamed => 'Renamed';

  @override
  String historyOpRenamedTo(String name) {
    return 'Renamed to $name';
  }

  @override
  String get historyOpMoved => 'Moved';

  @override
  String get historyOpMovedToTrashLower => 'Moved to trash';

  @override
  String get historyOpMovedToTrash => 'Moved to Trash';

  @override
  String get historyOpRestored => 'Restored';

  @override
  String get historyOpRestoredFromTrash => 'Restored from Trash';

  @override
  String get historyOpPermanentlyDeleted => 'Permanently deleted';

  @override
  String get historyOpDeletedPermanently => 'Deleted permanently';

  @override
  String get historyOpCreatedFolder => 'Created folder';

  @override
  String get historyOpImportedFile => 'Imported file';

  @override
  String get historyLoadFailedTitle => 'Could not load history';

  @override
  String get historyEmptyTitle => 'No history yet';

  @override
  String get historyEmptyBody => 'Changes to this item will show up here.';

  @override
  String get favoriteRemove => 'Remove from favorites';

  @override
  String get favoriteAdd => 'Add to favorites';

  @override
  String get favoriteRemoveShort => 'Remove favorite';

  @override
  String get libraryBrowseArchive => 'Browse archive';

  @override
  String get batchRenameTitle => 'Batch rename';

  @override
  String batchSelected(int count) {
    return '$count items selected';
  }

  @override
  String get batchPrefixLabel => 'Prefix';

  @override
  String get batchSuffixLabel => 'Suffix';

  @override
  String get batchAddNumbering => 'Add numbering';

  @override
  String get batchStartAtLabel => 'Start at';

  @override
  String batchRenamedMany(int count) {
    return 'Renamed $count items.';
  }

  @override
  String get batchRenameFailed => 'Could not rename those items.';

  @override
  String movedCountToTrash(int count) {
    return 'Moved $count items to Trash.';
  }

  @override
  String restoredCountItems(int count) {
    return 'Restored $count items.';
  }

  @override
  String get hiddenFromLibrary => 'Moved to Archive.';

  @override
  String hiddenCountItems(int count) {
    return 'Moved $count items to Archive.';
  }

  @override
  String get libraryHideFailed => 'Could not move that item to Archive.';

  @override
  String get favoriteAdded => 'Added to favorites.';

  @override
  String get favoriteRemoved => 'Removed from favorites.';

  @override
  String get favoriteUpdateFailed => 'Could not update favorites.';

  @override
  String get shareOutsideTitle => 'Share outside Orbit?';

  @override
  String shareCountTitle(int count) {
    return 'Share $count files?';
  }

  @override
  String shareCountOutsideTitle(int count) {
    return 'Share $count files outside Orbit?';
  }

  @override
  String get openOutsideTitle => 'Open outside Orbit?';

  @override
  String get outboundConfirmBody => 'Orbit will decrypt a plaintext copy into a temporary folder so another app can read it. That plaintext leaves Orbit\'s encryption while it exists outside the vault.';

  @override
  String get recentShareConfirmBody => 'This decrypts a plaintext copy into Orbit temporary app storage where other apps can read it. The copy stays on this phone.';

  @override
  String get shareSelectFiles => 'Select files to share.';

  @override
  String get shareUnavailable => 'Sharing is not available right now.';

  @override
  String get shareFilesFailed => 'Could not share those files.';

  @override
  String get openFileNoApp => 'No app can open that file.';

  @override
  String get openFileFailed => 'Could not open that file.';

  @override
  String get shareFileFailed => 'Could not share that file.';

  @override
  String get compressProgressSingle => 'Compressing…';

  @override
  String compressProgressMany(int count) {
    return 'Compressing $count items…';
  }

  @override
  String compressCreated(String name) {
    return 'Created $name.';
  }

  @override
  String get compressFailed => 'Could not create the ZIP archive.';

  @override
  String libraryMovedToFolder(String name) {
    return 'Moved to $name.';
  }

  @override
  String get libraryMoveFailed => 'Could not move that item.';

  @override
  String get libraryFolderUnavailable => 'That folder is no longer available.';

  @override
  String get pickerMoveToTitle => 'Move to';

  @override
  String get pickerCopyToTitle => 'Copy to';

  @override
  String get pickerMoveHere => 'Move here';

  @override
  String get pickerCopyHere => 'Copy here';

  @override
  String get pickerNoFolders => 'No folders here';

  @override
  String get pickerLoadFailed => 'Could not load folders.';

  @override
  String pickerMovedOne(String destination) {
    return 'Moved 1 item to $destination.';
  }

  @override
  String pickerMovedMany(int count, String destination) {
    return 'Moved $count items to $destination.';
  }

  @override
  String pickerCopiedOne(String destination) {
    return 'Copied 1 item to $destination.';
  }

  @override
  String pickerCopiedMany(int count, String destination) {
    return 'Copied $count items to $destination.';
  }

  @override
  String get pickerMoveFailed => 'Could not move those items.';

  @override
  String get pickerCopyFailed => 'Could not copy those items.';

  @override
  String get archiveEmptyTitle => 'Empty archive';

  @override
  String get archiveEmptyBody => 'This ZIP file has no entries to extract.';

  @override
  String get archiveExtractionComplete => 'Extraction complete';

  @override
  String archiveMoreErrors(int count) {
    return '+$count more';
  }

  @override
  String get archiveOpenLibrary => 'Open library';

  @override
  String get archiveOpenFailedTitle => 'Could not open archive';

  @override
  String get archiveReadFailed => 'Could not read this archive.';

  @override
  String archiveExtractingProgress(int done, int total) {
    return 'Extracting $done/$total';
  }

  @override
  String get archiveExtracting => 'Extracting…';

  @override
  String get archiveExtractAll => 'Extract all';

  @override
  String archiveEntriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$_temp0';
  }

  @override
  String archiveExtractedSummary(String files, String folders) {
    return 'Extracted $files and $folders.';
  }

  @override
  String archiveSkippedSummary(String entries) {
    return 'Skipped $entries.';
  }

  @override
  String archiveMoreErrorsInline(int count) {
    return ' (+$count more)';
  }

  @override
  String get storageEmptyTitle => 'No storage used yet';

  @override
  String get storageEmptyBody => 'Files you add will show up here with sizes, folders, and duplicates.';

  @override
  String get storageLoadFailed => 'Could not load storage details.';

  @override
  String get storageStoredInVault => 'Stored in your vault';

  @override
  String get storageInTrash => 'In Trash';

  @override
  String get storageInTrashSubtitle => 'Deleted files held until Trash is emptied.';

  @override
  String get storageByCategory => 'By category';

  @override
  String get storageByFolder => 'By folder';

  @override
  String get storageNoLiveFolders => 'No live folders yet.';

  @override
  String get storageVaultRoot => 'Vault root';

  @override
  String get storageLargestFiles => 'Largest files';

  @override
  String get storageNoFiles => 'No files yet.';

  @override
  String get storageDuplicates => 'Duplicates';

  @override
  String get storageNoDuplicates => 'No duplicate files.';

  @override
  String storageCopiesEach(int count, String size) {
    return '$count copies · $size each';
  }

  @override
  String storageReclaim(String size) {
    return 'Reclaim $size';
  }

  @override
  String get tagsRenameTitle => 'Rename tag';

  @override
  String get tagsTagNameLabel => 'Tag name';

  @override
  String get tagsNameEmpty => 'Tag name cannot be empty.';

  @override
  String get tagsRenamed => 'Tag renamed.';

  @override
  String get tagsNothingToRename => 'Nothing to rename.';

  @override
  String get tagsRenameFailed => 'Could not rename that tag.';

  @override
  String get tagsDeleteConfirmTitle => 'Delete tag?';

  @override
  String tagsDeleteConfirmBody(String files) {
    return 'Remove this tag from $files? The files stay in your vault.';
  }

  @override
  String get tagsDeleted => 'Tag deleted.';

  @override
  String get tagsDeleteFailed => 'Could not delete that tag.';

  @override
  String tagsFilesSheetTitle(String tag) {
    return 'Files tagged \"$tag\"';
  }

  @override
  String get tagsFilesLoadFailed => 'Could not load files for this tag.';

  @override
  String get tagsFilesEmpty => 'No files found for this tag.';

  @override
  String get tagsSearchHint => 'Search tags';

  @override
  String get tagsLoadFailed => 'Could not load tags.';

  @override
  String get tagsEmptyTitle => 'No tags yet';

  @override
  String get tagsEmptyBody => 'Tags created by OCR or added to files show up here.';

  @override
  String get tagsNoMatchesTitle => 'No matching tags';

  @override
  String get tagsNoMatchesBody => 'Try a shorter search.';

  @override
  String get tagsDeleteTooltip => 'Delete tag';

  @override
  String get searchThisFolder => 'This folder';

  @override
  String get searchDateAny => 'Any date';

  @override
  String get searchDateWeek => 'This week';

  @override
  String get searchSizeAny => 'Any size';

  @override
  String get searchSizeSmall => 'Small';

  @override
  String get searchSizeLarge => 'Large';

  @override
  String searchResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get searchFirstResultsHint => 'Showing first 200 results';

  @override
  String get trashEmptyAction => 'Empty trash';

  @override
  String get trashEmptyConfirmTitle => 'Empty trash?';

  @override
  String trashEmptyConfirmBody(String items) {
    return 'Permanently delete $items? This cannot be undone.';
  }

  @override
  String trashPurgeSelectedBody(int count) {
    return 'Permanently delete $count items? This cannot be undone.';
  }

  @override
  String get trashEmptied => 'Trash emptied.';

  @override
  String get trashEmptyFailed => 'Could not empty Trash.';

  @override
  String trashDeletedCount(int count) {
    return 'Deleted $count items.';
  }

  @override
  String get viewerActionsSyncNote => 'Changes sync to your encrypted vault.';

  @override
  String get viewerDetailsFormat => 'Format';

  @override
  String get viewerDetailsUnavailable => 'Unavailable';

  @override
  String get viewerDetailsReading => 'Reading…';

  @override
  String get viewerDetailsDimensions => 'Dimensions';

  @override
  String get viewerSettingsTitle => 'Viewer settings';

  @override
  String viewerThumbnailSemantics(int current, int total, String name) {
    return 'Show image $current of $total, $name';
  }

  @override
  String get viewerSettingsTooltip => 'Viewer settings';

  @override
  String get viewerFilmstripTitle => 'Thumbnail strip';

  @override
  String get viewerFilmstripBody => 'Show nearby thumbnails above the actions.';

  @override
  String get viewerAutoplayTitle => 'Autoplay videos';

  @override
  String get viewerAutoplayBody => 'Start videos as soon as they open.';

  @override
  String get viewerLoopTitle => 'Loop videos';

  @override
  String get viewerLoopBody => 'Restart a video when it ends.';

  @override
  String get viewerSettingsSaveFailed => 'Could not save viewer settings.';

  @override
  String get viewerFileStillSafeInVault => 'The file is still safe in your vault.';

  @override
  String get viewerNoMatches => 'No matches';

  @override
  String get findPreviousMatch => 'Previous match';

  @override
  String get findNextMatch => 'Next match';

  @override
  String get viewerRotateTooltip => 'Rotate';

  @override
  String get viewerMoreTooltip => 'More';

  @override
  String get viewerOpenAsPlaintextTitle => 'Open as plaintext?';

  @override
  String get viewerShareAsPlaintextTitle => 'Share as plaintext?';

  @override
  String viewerPlaintextDialogBody(String name) {
    return '\"$name\" will be decrypted to a temporary plaintext copy in orbit-tmp so another app can use it.';
  }

  @override
  String get documentDecreaseTextSize => 'Decrease text size';

  @override
  String get documentIncreaseTextSize => 'Increase text size';

  @override
  String get documentResetTextSize => 'Reset text size';

  @override
  String get documentFindInDocument => 'Find in document';

  @override
  String get documentCloseFind => 'Close find';

  @override
  String get pdfOnlyWebEmailLinks => 'Only web and email links can be opened.';

  @override
  String get pdfOpenExternalLinkTitle => 'Open external link?';

  @override
  String get pdfOpenLinkFailed => 'Could not open link.';

  @override
  String get pdfOutline => 'Outline';

  @override
  String get pdfCloseOutline => 'Close outline';

  @override
  String get pdfUntitled => 'Untitled';

  @override
  String get pdfSearchPrompt => 'Type to search this document';

  @override
  String get pdfSearching => 'Searching...';

  @override
  String pdfSearchingFound(int count) {
    return 'Searching... $count found';
  }

  @override
  String get pdfOpening => 'Opening PDF';

  @override
  String get pdfOpenFailedTitle => 'Could not open this PDF.';

  @override
  String get pdfPasswordNeededBody => 'This PDF needs a password to open. The file is still safe in your vault.';

  @override
  String get pdfSearchHint => 'Search in document';

  @override
  String get pdfCloseSearch => 'Close search';

  @override
  String get pdfPreviousPage => 'Previous page';

  @override
  String get pdfNextPage => 'Next page';

  @override
  String get pdfGoToPage => 'Go to page';

  @override
  String pdfPageIndicator(int page, int pages) {
    return 'Page $page of $pages';
  }

  @override
  String get pdfDayMode => 'Day mode';

  @override
  String get pdfNightMode => 'Night mode';

  @override
  String get pdfPasswordRequired => 'Password required';

  @override
  String get pdfPasswordWrong => 'That password did not work. Try again.';

  @override
  String get pdfPasswordProtected => 'This PDF is password protected.';

  @override
  String get pdfShowPassword => 'Show password';

  @override
  String get pdfHidePassword => 'Hide password';

  @override
  String pdfPageRangeError(int count) {
    return 'Enter a page from 1 to $count.';
  }

  @override
  String get pdfPageNumberLabel => 'Page number';

  @override
  String get mediaNoFurtherDetails => 'No further details.';

  @override
  String get mediaPlaybackFailed => 'Playback failed.';

  @override
  String get mediaBackgroundStopped => 'Background playback stopped';

  @override
  String get mediaPlayingInBackground => 'Playing in background';

  @override
  String get mediaBackgroundUnavailable => 'Background playback unavailable';

  @override
  String get mediaTracksTitle => 'Audio and subtitles';

  @override
  String get mediaSubtitles => 'Subtitles';

  @override
  String get mediaTracksOff => 'Off';

  @override
  String get mediaNoEmbeddedTracks => 'No embedded tracks.';

  @override
  String get mediaPlaybackDetails => 'Playback details';

  @override
  String get mediaOpening => 'Opening media';

  @override
  String get mediaCannotPlay => 'This phone cannot play this file.';

  @override
  String get mediaUnlockControls => 'Unlock controls';

  @override
  String get mediaLockControls => 'Lock controls';

  @override
  String get mediaBack10Seconds => 'Back 10 seconds';

  @override
  String get mediaForward10Seconds => 'Forward 10 seconds';

  @override
  String get mediaMute => 'Mute';

  @override
  String get mediaUnmute => 'Unmute';

  @override
  String get mediaPictureInPicture => 'Picture in picture';

  @override
  String get mediaExitFullscreen => 'Exit fullscreen';

  @override
  String get mediaFullscreen => 'Fullscreen';

  @override
  String get mediaReplay => 'Replay';

  @override
  String get mediaPlay => 'Play';

  @override
  String get mediaStopBackground => 'Stop background playback';

  @override
  String get mediaPlayInBackground => 'Play in background';

  @override
  String get mediaPlaybackSpeed => 'Playback speed';

  @override
  String get mediaFitContain => 'Contain';

  @override
  String get mediaFitCover => 'Cover';

  @override
  String get mediaFitFill => 'Fill';

  @override
  String mediaFitHint(String fit) {
    return 'Fit: $fit';
  }

  @override
  String mediaVideoFitTooltip(String fit) {
    return 'Video fit: $fit';
  }

  @override
  String mediaVolumeHint(int percent) {
    return 'Volume $percent%';
  }

  @override
  String mediaBrightnessHint(int percent) {
    return 'Brightness $percent%';
  }

  @override
  String get mediaOrientationTooltip => 'Screen orientation';

  @override
  String get mediaOrientationAuto => 'Auto rotate';

  @override
  String get mediaOrientationPortrait => 'Portrait';

  @override
  String get mediaOrientationLandscape => 'Landscape';

  @override
  String mediaOrientationHint(String mode) {
    return 'Orientation: $mode';
  }

  @override
  String get lockUnlockTitle => 'Unlock Orbit';

  @override
  String get lockSubtitle => 'Orbit is locked';

  @override
  String get lockDescription => 'Verify your screen lock to open your vault.';

  @override
  String get lockScreenBody => 'Verify your screen lock to access your vault.';

  @override
  String get lockAuthCanceled => 'Authentication canceled. Try again.';

  @override
  String get settingsAppLockSaveFailed => 'Could not save app lock settings.';

  @override
  String get settingsAppLockNoScreenLock => 'Set a screen lock on your phone first.';

  @override
  String get settingsAppLockEnableTitle => 'Enable app lock';

  @override
  String get settingsAppLockConfirmSubtitle => 'Confirm your screen lock';

  @override
  String get settingsAppLockConfirmDescription => 'Orbit will require your screen lock to open.';

  @override
  String get settingsAppLockVerifyFailed => 'Could not verify your screen lock.';

  @override
  String get settingsAppLockTitle => 'App lock';

  @override
  String get settingsAppLockSubtitle => 'Require your screen lock to open Orbit';

  @override
  String get settingsBlockScreenshotsTitle => 'Block screenshots';

  @override
  String get settingsBlockScreenshotsSubtitle => 'Hide Orbit in screenshots and recent apps';

  @override
  String get settingsLockAfter => 'Lock after';

  @override
  String get settingsLockImmediately => 'Immediately';

  @override
  String get settingsLockOneMinute => '1 minute';

  @override
  String get settingsLockFiveMinutes => '5 minutes';

  @override
  String get settingsDataPrivacySection => 'Data & privacy';

  @override
  String get settingsColorSchemeLabel => 'Color scheme';

  @override
  String get settingsAccentLabel => 'Accent';

  @override
  String get settingsAccentOrbitBlue => 'Orbit blue';

  @override
  String get settingsAccentDynamic => 'Dynamic';

  @override
  String get settingsOpenSourceSection => 'Open source & legal';

  @override
  String get settingsSecurityLockOn => 'On';

  @override
  String get settingsSecurityLockOff => 'Off';

  @override
  String get settingsBackupStatusConnected => 'Telegram';

  @override
  String get settingsBackupStatusWifi => 'Wi-Fi';

  @override
  String get settingsBackupStatusLocal => 'Local';

  @override
  String get settingsOcrShortSubtitle => 'Recognize text in photos and PDFs on this phone. Nothing leaves your device.';

  @override
  String settingsVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get librarySortTooltip => 'Sort';

  @override
  String get librarySortDate => 'Date';

  @override
  String get librarySortAscending => 'Ascending';

  @override
  String get librarySortDescending => 'Descending';

  @override
  String get librarySortFoldersFirst => 'Folders first';

  @override
  String get libraryFilterTooltip => 'Filter by type';

  @override
  String get libraryDragToMoveHint => 'Drag to a folder to move';

  @override
  String get shareFoldersUnsupported => 'Folders cannot be shared.';

  @override
  String get shareLimitExceeded => 'You can share up to 50 files at a time.';

  @override
  String get shareOrbitFilesTitle => 'Share Orbit files';

  @override
  String get sharePrepareFailed => 'Could not prepare that file to share.';

  @override
  String trashDeletedOn(String date) {
    return 'Deleted $date';
  }

  @override
  String get homeFoldersTitle => 'Folders';

  @override
  String get welcomeSlide2Title => 'Your cloud. Zero middlemen.';

  @override
  String get welcomeSlide2Body => 'Files live in your own private Telegram channel, encrypted before they ever leave your phone.';

  @override
  String get welcomeSlide3Title => 'Only you hold the key';

  @override
  String get welcomeSlide3Body => 'Save your 24 words once to open your vault on any phone. Nobody else can reset them.';

  @override
  String welcomeSlideIndicator(int current, int total) {
    return 'Slide $current of $total';
  }

  @override
  String transfersSummaryLive(int active, int total) {
    return '$active/$total live';
  }

  @override
  String transfersSummaryQueued(int count) {
    return '$count queued';
  }

  @override
  String transfersSummaryIssue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count issues',
      one: '1 issue',
    );
    return '$_temp0';
  }

  @override
  String transfersSummaryDone(int count) {
    return '$count done';
  }

  @override
  String get tabMedia => 'Media';

  @override
  String get mediaNotAdded => 'Not added';

  @override
  String mediaTimeLeft(String time) {
    return '$time left';
  }

  @override
  String get mediaNotInChannels => 'Not in your channels';

  @override
  String get mediaVersions => 'Versions';

  @override
  String mediaSeason(int number) {
    return 'Season $number';
  }

  @override
  String get mediaChannels => 'Channels';

  @override
  String get mediaKindMovies => 'Movies';

  @override
  String get mediaKindTv => 'TV shows';

  @override
  String get mediaAddChannel => 'Add channel or group';

  @override
  String get mediaRemove => 'Remove';

  @override
  String get mediaRemoveChannelTitle => 'Remove this channel?';

  @override
  String get mediaRemoveChannelBody => 'Its titles leave your Media library. Nothing changes in Telegram.';

  @override
  String mediaFileCount(int count) {
    return '$count videos';
  }

  @override
  String get mediaTelegramProblem => 'Could not read from Telegram. Showing what was saved. Pull down to try again.';

  @override
  String get mediaNeedToken => 'Posters and titles need a TMDB key. Open Media settings and choose TMDB key to add yours.';

  @override
  String get mediaBadToken => 'TMDB rejected the key. Tap the key icon to enter it again.';

  @override
  String get mediaOffline => 'Could not reach TMDB. Showing what was saved. Pull down to try again.';

  @override
  String get mediaTokenTitle => 'TMDB key';

  @override
  String get mediaTokenLabel => 'API key or read access token';

  @override
  String get mediaCancel => 'Cancel';

  @override
  String get mediaSave => 'Save';

  @override
  String get mediaEmptyTitle => 'No channels yet';

  @override
  String get mediaEmptyBody => 'Pick a channel or group you have joined to build your library.';

  @override
  String get mediaTrendingMovies => 'Trending Movies';

  @override
  String get mediaTrendingSeries => 'Trending Series';

  @override
  String get mediaPopularMovies => 'Popular Movies';

  @override
  String get mediaPopularSeries => 'Popular Series';

  @override
  String get mediaRecentlyAdded => 'Recently Added';

  @override
  String get mediaFixMatch => 'Fix match';

  @override
  String get mediaSearchTitle => 'Search by title';

  @override
  String get mediaNoResults => 'Nothing found. Try fewer words.';

  @override
  String get mediaNeedEpisode => 'Enter the season and episode first.';

  @override
  String get mediaSeasonField => 'Season';

  @override
  String get mediaEpisodeField => 'Episode';

  @override
  String get mediaNextEpisode => 'Next episode';

  @override
  String mediaNextIn(int seconds) {
    return 'Next episode in ${seconds}s';
  }

  @override
  String get mediaUpNext => 'Up next';

  @override
  String get mediaWatched => 'Watched';

  @override
  String get mediaMarkWatched => 'Mark as watched';

  @override
  String get mediaMarkUnwatched => 'Mark as not watched';

  @override
  String get mediaSearch => 'Search movies and shows';

  @override
  String get mediaSearchPublic => 'Search public channels';

  @override
  String get mediaYourFiles => 'Your files';

  @override
  String get mediaInChannels => 'In your channels';

  @override
  String get mediaForReview => 'For review';

  @override
  String get mediaSubtitleDelay => 'Subtitle delay';

  @override
  String get mediaSubtitleSize => 'Subtitle size';

  @override
  String get mediaSubtitlePosition => 'Subtitle height';

  @override
  String mediaStepLess(String setting) {
    return 'Less: $setting';
  }

  @override
  String mediaStepMore(String setting) {
    return 'More: $setting';
  }

  @override
  String get mediaFindSubtitles => 'Find more subtitles';

  @override
  String get mediaSubtitlesNone => 'No subtitles were found for this title.';

  @override
  String get mediaSubtitlesFailed => 'Could not load those subtitles.';

  @override
  String get mediaSkipIntro => 'Skip intro';

  @override
  String get mediaSkipRecap => 'Skip recap';

  @override
  String get mediaCast => 'Cast';

  @override
  String get mediaTrailers => 'Trailers';

  @override
  String mediaMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get simklIntro => 'Simkl keeps your watched list in one place. Create a free app at simkl.com/settings/developer, choose the type for TV, devices and command line, and paste its client ID here.';

  @override
  String get simklClientId => 'Client ID';

  @override
  String get simklConnect => 'Connect';

  @override
  String get simklEnterCode => 'Enter this code at simkl.com/pin. This page finishes by itself once you do.';

  @override
  String get simklOpenPage => 'Open simkl.com';

  @override
  String get simklConnected => 'Connected to Simkl';

  @override
  String get simklHow => 'Marks you make here are sent to Simkl, and what you watched elsewhere is marked here each time Media refreshes. Removing a mark at Simkl does not remove it here.';

  @override
  String get simklSyncNow => 'Sync now';

  @override
  String get simklDisconnect => 'Disconnect';

  @override
  String simklSynced(int count) {
    return 'Synced. New watched marks: $count';
  }

  @override
  String get simklFailed => 'Could not reach Simkl. Try again.';

  @override
  String get simklBadClient => 'Simkl did not accept that client ID. Check it and that the app type is TV, devices and command line.';

  @override
  String get simklCodeExpired => 'That code ran out. Connect again for a new one.';

  @override
  String get simklAttribution => 'Watched history syncs with Simkl.';

  @override
  String get mediaSync => 'Watched list sync';

  @override
  String get traktIntro => 'Trakt keeps your watched list in one place. Create a free API app at app.trakt.tv/settings/apps and paste its client ID here. Add the client secret too if Trakt asks for it.';

  @override
  String get traktSecret => 'Client secret (optional)';

  @override
  String get traktEnterCode => 'Enter this code on the Trakt page below. This page finishes by itself once you do.';

  @override
  String get traktOpenPage => 'Open Trakt';

  @override
  String get traktConnected => 'Connected to Trakt';

  @override
  String get traktHow => 'Marks you make here are sent to Trakt, and what you watched elsewhere is marked here each time Media refreshes. Removing a mark at Trakt does not remove it here.';

  @override
  String get traktFailed => 'Could not reach Trakt. Try again.';

  @override
  String get traktBadClient => 'Trakt did not accept those app details. Check the client ID, and add the client secret if you left it out.';

  @override
  String get traktAttribution => 'Orbit Media uses Trakt but is not endorsed or certified by Trakt.';

  @override
  String get mdblistIntro => 'MDBList keeps your watched list and adds ratings from IMDb, Rotten Tomatoes and others to title pages. Copy your free API key from Preferences, then API, at mdblist.com and paste it here.';

  @override
  String get mdblistKey => 'API key';

  @override
  String get mdblistConnected => 'Connected to MDBList';

  @override
  String get mdblistHow => 'Marks you make here are sent to MDBList, and what you watched elsewhere is marked here each time Media refreshes. Removing a mark at MDBList does not remove it here. Title pages show ratings from other sites.';

  @override
  String get mdblistFailed => 'Could not reach MDBList. Try again.';

  @override
  String get mdblistBadKey => 'MDBList did not accept that API key. Check it and try again.';

  @override
  String get mdblistAttribution => 'Data via MDBList';

  @override
  String get musicTitle => 'Music';

  @override
  String get musicSources => 'Music channels';

  @override
  String get musicEmpty => 'Add a channel or group that posts songs to start your music library.';

  @override
  String get musicSongs => 'Songs';

  @override
  String get musicAlbums => 'Albums';

  @override
  String get musicArtists => 'Artists';

  @override
  String get musicLiked => 'Liked';

  @override
  String get musicShuffle => 'Shuffle';

  @override
  String get musicPlay => 'Play';

  @override
  String get musicPause => 'Pause';

  @override
  String get musicNext => 'Next song';

  @override
  String get musicPrevious => 'Previous song';

  @override
  String get musicRepeat => 'Repeat';

  @override
  String get musicLike => 'Like';

  @override
  String get musicUnlike => 'Remove like';

  @override
  String get musicUnknownArtist => 'Unknown artist';

  @override
  String musicSongCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String get musicSearch => 'Search songs';

  @override
  String get musicNoSongs => 'No songs here yet.';

  @override
  String get musicCannotPlay => 'This song could not be played.';

  @override
  String get musicRemoveSourceBody => 'Its songs leave your music library. Nothing changes in Telegram.';

  @override
  String get musicAttribution => 'Album details from MusicBrainz and the Cover Art Archive';

  @override
  String get musicNowPlaying => 'Now Playing';

  @override
  String get musicQueue => 'Queue';

  @override
  String get musicHome => 'Home';

  @override
  String get musicPlaylists => 'Playlists';

  @override
  String get musicYourMix => 'Your\nMix';

  @override
  String get musicDailyMix => 'DAILY MIX';

  @override
  String get musicBasedOnHistory => 'Based on History';

  @override
  String get musicSeeAll => 'See all';

  @override
  String get musicRecentlyPlayed => 'Recently Played';

  @override
  String get musicNewPlaylist => 'New playlist';

  @override
  String get musicPlaylistName => 'Playlist name';

  @override
  String get musicCreate => 'Create';

  @override
  String get musicImport => 'Import';

  @override
  String get musicImportTitle => 'Import from Spotify or YouTube';

  @override
  String get musicImportBody => 'Paste a playlist link. Songs you already have in your music channels are added to a new playlist.';

  @override
  String get musicImportHint => 'Playlist link';

  @override
  String get musicImportBadLink => 'That is not a Spotify or YouTube playlist link.';

  @override
  String get musicImportFailed => 'Could not read that playlist. Check that it is public and try again.';

  @override
  String get musicImportMissing => 'Not in your library';

  @override
  String get musicAddToPlaylist => 'Add to playlist';

  @override
  String get musicRemoveFromPlaylist => 'Remove from playlist';

  @override
  String get musicRename => 'Rename';

  @override
  String get musicDeletePlaylist => 'Delete playlist';

  @override
  String get musicNoPlaylists => 'No playlists yet.';

  @override
  String get musicLyrics => 'Lyrics';

  @override
  String get musicNoLyrics => 'No lyrics found for this song.';

  @override
  String get musicLyricsAttribution => 'Lyrics from LRCLIB';

  @override
  String get musicDone => 'Done';

  @override
  String musicImportResult(int found, int total) {
    return 'Found $found of $total songs in your library';
  }

  @override
  String musicAddedTo(String name) {
    return 'Added to $name';
  }

  @override
  String musicAlreadyIn(String name) {
    return 'Already in $name';
  }

  @override
  String musicReadingTags(int done, int total) {
    return 'Reading song details: $done of $total';
  }

  @override
  String get musicAccounts => 'Accounts';

  @override
  String get musicYtMusic => 'YouTube Music';

  @override
  String get musicYtBody => 'Sign in to bring your YouTube Music playlists and liked songs into Orbit. They are matched to the songs in your music channels; nothing is played from YouTube.';

  @override
  String get musicYtPrivacy => 'You sign in on Google\'s own page; Orbit never sees your password. The sign-in is kept encrypted on this phone and sent only to YouTube.';

  @override
  String get musicYtConnect => 'Sign in with Google';

  @override
  String get musicYtConnected => 'Connected';

  @override
  String get musicYtSyncNow => 'Sync Library Now';

  @override
  String get musicYtDisconnect => 'Disconnect';

  @override
  String get musicYtSignedOut => 'YouTube Music signed you out. Sign in again.';

  @override
  String get musicYtFailed => 'Could not reach YouTube Music. Try again.';

  @override
  String get musicYtLiked => 'Liked on YouTube Music';

  @override
  String musicYtSynced(int playlists, int found, int total) {
    return '$playlists playlists synced. $found of $total songs are in your library.';
  }

  @override
  String get musicFromYouTube => 'From YouTube Music';

  @override
  String get musicStartRadio => 'Start radio';

  @override
  String get musicRadioFailed => 'Could not start a radio for this song.';

  @override
  String get musicSyncNotification => 'Orbit is syncing music';

  @override
  String get mediaContinueWatching => 'Continue watching';

  @override
  String get mediaSeeAll => 'See all';

  @override
  String get mediaWatchlist => 'Watchlist';

  @override
  String get mediaTrailer => 'Trailer';

  @override
  String get mediaMovie => 'Movie';

  @override
  String get mediaSeries => 'Series';

  @override
  String get mediaSeriesTab => 'Series';

  @override
  String get mediaNothingHere => 'Nothing here yet.';

  @override
  String mediaContinueEpisode(int season, int episode) {
    return 'Continue S$season E$episode';
  }

  @override
  String mediaPlayEpisode(int season, int episode) {
    return 'Play S$season E$episode';
  }

  @override
  String get liveTitle => 'Live TV';

  @override
  String get liveSources => 'Sources';

  @override
  String get liveAddSource => 'Add a source';

  @override
  String get liveEmpty => 'Add the link to an add-on manifest or a playlist, or choose a playlist file, to watch live channels here.';

  @override
  String get liveLinkLabel => 'Manifest or playlist link';

  @override
  String get liveAdd => 'Add';

  @override
  String get liveChooseFile => 'Choose a file';

  @override
  String get liveFileHint => 'Files can be M3U playlists or JSON channel lists.';

  @override
  String get liveUnreadable => 'That is not a manifest or playlist this app can read.';

  @override
  String get liveNeedsLink => 'That file is an add-on manifest. Paste the link it came from instead.';

  @override
  String get liveOffline => 'Could not reach that source. Check the link and your connection.';

  @override
  String get liveNoStream => 'This channel has no stream the app can play right now.';

  @override
  String get liveFavourites => 'Favourites';

  @override
  String get liveAll => 'All';

  @override
  String get liveMore => 'More';

  @override
  String get liveChooseStream => 'Choose a stream';

  @override
  String get liveRefresh => 'Read again';

  @override
  String get liveNothing => 'Nothing here right now.';

  @override
  String get liveSearch => 'Search channels';

  @override
  String get liveFavourite => 'Favourite';

  @override
  String liveChannelCount(int count) {
    return '$count channels';
  }

  @override
  String liveCatalogCount(int count) {
    return '$count lists';
  }

  @override
  String liveStreamOf(int index, int total) {
    return 'Stream $index of $total';
  }

  @override
  String get liveNextStream => 'Next stream';

  @override
  String get liveEverything => 'Everything';

  @override
  String get addonFindStreams => 'Find streams';

  @override
  String get addonNone => 'No add-on has this yet.';

  @override
  String get addonNoAddons => 'Add an add-on that finds movies and shows to stream what your channels don\'t have.';

  @override
  String get addonManage => 'Add-ons';

  @override
  String addonOthers(int count) {
    return '$count torrent offers were left out; Orbit plays direct links only.';
  }

  @override
  String get addonNoId => 'This title has no IMDb id, which add-ons need.';

  @override
  String get addonDownloaded => 'Downloaded';

  @override
  String get addonDownload => 'Download';

  @override
  String get downloadsTitle => 'Downloads';

  @override
  String get downloadsEmpty => 'Nothing downloaded yet. Use the download button next to a stream.';

  @override
  String get downloadsNotification => 'Downloading';

  @override
  String get downloadQueued => 'Waiting';

  @override
  String get downloadFailed => 'Stopped. Tap to carry on.';

  @override
  String get downloadNotAFile => 'This stream comes in pieces and can\'t be kept. Try another one.';

  @override
  String get downloadStarted => 'Download started';

  @override
  String get downloadRemove => 'Remove';

  @override
  String get calendarTitle => 'Calendar';

  @override
  String get calendarEmpty => 'Nothing coming up for your shows and watchlist.';

  @override
  String get calendarOffline => 'Could not load the calendar. Try again.';

  @override
  String get calendarToday => 'Today';

  @override
  String get calendarTomorrow => 'Tomorrow';

  @override
  String get calendarRecent => 'Recently aired';

  @override
  String calendarEpisode(int season, int episode) {
    return 'S$season E$episode';
  }

  @override
  String get calendarMovie => 'Movie release';

  @override
  String get discoverTitle => 'Discover';

  @override
  String get discoverEmpty => 'Add an add-on with movie or series lists to browse them here.';

  @override
  String get discoverNotFound => 'Couldn\'t match this title on TMDB.';

  @override
  String get addonBestFirst => 'Best picture first';

  @override
  String get addonAutoPlay => 'Play the first stream straight away';

  @override
  String get collectionsTitle => 'Collections';

  @override
  String get collectionsEmpty => 'Rows you add here show on the Media page.';

  @override
  String get collectionAdd => 'Add a collection';

  @override
  String get collectionAddon => 'Add-on list';

  @override
  String get collectionSeries => 'Film series';

  @override
  String get collectionStudio => 'Studio';

  @override
  String get collectionGenre => 'Genre';

  @override
  String get collectionList => 'TMDB list';

  @override
  String get collectionListHint => 'List number or link';

  @override
  String get collectionMoveUp => 'Move up';

  @override
  String get profilesTitle => 'Profiles';

  @override
  String get profileMain => 'Main';

  @override
  String get profileAdd => 'Add a profile';

  @override
  String get profileRename => 'Rename';

  @override
  String get profileSetPin => 'Set a PIN (leave empty for none)';

  @override
  String get profilePin => 'Enter the PIN';

  @override
  String get profileWrongPin => 'That PIN is not right.';

  @override
  String get profileWatching => 'Watching now';

  @override
  String get profileLocked => 'PIN';

  @override
  String get profilesNote => 'Each profile has its own watched marks, watchlist and Continue watching. Simkl, Trakt and MDBList sync with the main profile only.';

  @override
  String get navWatchListen => 'Watch and listen';

  @override
  String get mediaAudioDelay => 'Audio delay';

  @override
  String get mediaSubtitleColour => 'Subtitle colour';

  @override
  String get mediaSubtitleBackdrop => 'Subtitle background';

  @override
  String get mediaColourWhite => 'White';

  @override
  String get mediaColourYellow => 'Yellow';

  @override
  String get mediaColourCyan => 'Cyan';

  @override
  String get mediaColourGreen => 'Green';

  @override
  String get mediaBackdropNone => 'None';

  @override
  String get mediaBackdropDim => 'Dimmed';

  @override
  String get mediaBackdropSolid => 'Solid';

  @override
  String get mediaSubtitleSync => 'Sync to a line';

  @override
  String get mediaSubtitleSyncHint => 'Tap the line being spoken right now.';

  @override
  String get playerOptionsTitle => 'Playback';

  @override
  String get playerAutoNext => 'Play the next episode automatically';

  @override
  String get playerCountdown => 'Seconds before the next episode';

  @override
  String get playerSkipIntro => 'Skip intros automatically';

  @override
  String get playerSkipRecap => 'Skip recaps automatically';

  @override
  String get playerSkipNote => 'Only where someone has timed the intro or recap.';

  @override
  String get playerBuffer => 'Loading ahead';

  @override
  String get playerBufferLow => 'Little';

  @override
  String get playerBufferNormal => 'Normal';

  @override
  String get playerBufferHigh => 'A lot';

  @override
  String get playerAudioLanguage => 'Audio language';

  @override
  String get playerSubtitleLanguage => 'Subtitles on by themselves';

  @override
  String get playerLanguageNone => 'Off';

  @override
  String get playerLanguageFile => 'As in the file';

  @override
  String get playerNextVideoNote => 'Language and loading choices apply from the next video.';

  @override
  String get serversTitle => 'Servers';

  @override
  String get serverAdd => 'Add a server';

  @override
  String get serverAddress => 'Server address';

  @override
  String get serverUser => 'User name';

  @override
  String get serverPassword => 'Password';

  @override
  String get serverPlexToken => 'X-Plex-Token';

  @override
  String get serverPasswordNote => 'For example http://192.168.1.20:8096. The password is used once to sign in and is not kept. The server\'s access token is kept on this device, encrypted.';

  @override
  String get serverPlexNote => 'For example http://192.168.1.20:32400. The token is kept on this device, encrypted. Plex shows it under Get Info, View XML, at the end of the address.';

  @override
  String get serverBadAddress => 'That is not a web address. Start it with http:// or https://.';

  @override
  String get serverRefused => 'The server refused the sign-in.';

  @override
  String get serverOffline => 'Could not reach the server.';

  @override
  String get serverEmpty => 'Nothing here.';

  @override
  String get serverNoFile => 'The server gave no file for this.';

  @override
  String get debridTitle => 'Debrid';

  @override
  String get debridAbout => 'A debrid account turns the torrent offers of your add-ons into direct links Orbit can play. The key is kept on this device, encrypted, and is sent to that service only.';

  @override
  String get debridKeyLabel => 'API key';

  @override
  String get debridConnect => 'Connect';

  @override
  String get debridDisconnect => 'Disconnect';

  @override
  String debridConnected(String name) {
    return 'Connected as $name.';
  }

  @override
  String debridUsing(String service) {
    return 'Using $service';
  }

  @override
  String get debridNotSet => 'Not set up';

  @override
  String get debridBadKey => 'The service refused the key.';

  @override
  String get debridNotReady => 'Your debrid service does not have this one ready to play.';

  @override
  String get debridNoFile => 'Nothing in this torrent can be played.';

  @override
  String get debridOffline => 'Could not reach the debrid service.';

  @override
  String get layoutTitle => 'Layout';

  @override
  String get layoutPosterSize => 'Poster size';

  @override
  String get layoutSmall => 'Small';

  @override
  String get layoutMedium => 'Medium';

  @override
  String get layoutLarge => 'Large';

  @override
  String get layoutThemeNote => 'Colours and the dark or light theme follow Orbit\'s own Appearance settings.';

  @override
  String get noticeToggle => 'New episode notifications';

  @override
  String get noticeOn => 'Orbit will tell you about new episodes when it is opened.';

  @override
  String get noticeOff => 'New episode notifications are off.';

  @override
  String noticeNewEpisode(String episode) {
    return 'New episode: $episode';
  }

  @override
  String get partyTitle => 'Watch party';

  @override
  String get partyAbout => 'Watch together through a Telegram group. The host\'s Orbit posts one message in the group and keeps it up to date; the others\' players follow it. Everyone needs the channel the video is in. Only the host controls play, pause and seeking.';

  @override
  String get partyHost => 'Host';

  @override
  String get partyJoin => 'Join';

  @override
  String get partyLeave => 'Leave the party';

  @override
  String partyHosting(String group) {
    return 'Hosting in $group';
  }

  @override
  String get partyHostNote => 'Play a movie or episode from your library now. The group sees a message from you with what is playing.';

  @override
  String partyWith(String group) {
    return 'Watch party · $group';
  }

  @override
  String get partyNone => 'No party is running in this group.';

  @override
  String partyMissing(String title) {
    return 'The party is watching \"$title\", which is not in your library. Add the channel it is in first.';
  }

  @override
  String get partyNoGroups => 'You are in no Telegram groups to party in.';

  @override
  String get partyEnded => 'The host ended the party';

  @override
  String get partyNotSent => 'Could not post to the group';

  @override
  String get settingsTitle => 'Media settings';

  @override
  String get settingsLibrary => 'Library';

  @override
  String get settingsSources => 'Sources';

  @override
  String get settingsAccounts => 'Accounts and sync';

  @override
  String get settingsWatching => 'Watching';

  @override
  String get settingsHomeLayout => 'Home layout';

  @override
  String get settingsEpisodes => 'Episodes';

  @override
  String get settingsLanguages => 'Languages and loading';

  @override
  String get layoutRows => 'Rows on the home';

  @override
  String get layoutPosters => 'Posters';

  @override
  String get channelsYours => 'Your channels';

  @override
  String get sourcesYours => 'Your sources';

  @override
  String get sourcesStreams => 'Streams';

  @override
  String get collectionsYours => 'Your rows';

  @override
  String mediaEpisodeNumber(int number) {
    return 'Episode $number';
  }

  @override
  String get addonStreamsShort => 'Streams';

  @override
  String get downloadsBusy => 'Downloading';

  @override
  String get downloadsKept => 'On this device';

  @override
  String get personNothing => 'Nothing else listed for this person.';

  @override
  String get settingsApp => 'App';

  @override
  String get settingsUpToDate => 'Up to date';

  @override
  String get settingsUpdateFailed => 'Could not check';

  @override
  String get changes057 => 'Live TV, Discover, Calendar, Downloads and cast pages redrawn\nUpdates and this list in Media settings\nEmpty pages say what to do next';

  @override
  String get changes056 => 'Title page redrawn in black, with Play on its own row\nEpisodes named instead of showing file names\nChannels, Sources, Collections and Profiles regrouped';

  @override
  String get changes055 => 'One Media settings page instead of a long row of buttons\nPlayback and Layout pages redrawn';

  @override
  String get changes054 => 'Watch party through a Telegram group\nNew episode notifications\nHome rows and poster size can be chosen';

  @override
  String get changes053 => 'Jellyfin, Emby and Plex servers\nReal-Debrid and Premiumize for torrent offers';

  @override
  String get changes052 => 'Next episode by itself, skipping intros and recaps\nPreferred audio and subtitle languages\nAudio delay and subtitle colours';

  @override
  String get changes051 => 'Black theme for Media and Music\nMedia, Live TV and Music in the side drawer';

  @override
  String get changes050 => 'Brought in Orbit 0.33.4, with the side drawer';

  @override
  String get usenetTitle => 'Usenet';

  @override
  String get usenetProvider => 'Provider';

  @override
  String get usenetProviderNote => 'The news server you pay for. Your password is kept encrypted on this device and sent to that server only.';

  @override
  String get usenetHost => 'Server address';

  @override
  String get usenetPort => 'Port';

  @override
  String get usenetUser => 'User name';

  @override
  String get usenetPassword => 'Password';

  @override
  String get usenetConnections => 'Connections';

  @override
  String get usenetTls => 'Secure connection (TLS)';

  @override
  String usenetLines(int count) {
    return '$count connections';
  }

  @override
  String get usenetConnected => 'Signed in to the provider.';

  @override
  String get usenetIndexer => 'Indexer';

  @override
  String get usenetIndexerNote => 'A Newznab indexer finds releases for a movie or episode. Use the address and API key from your indexer account.';

  @override
  String get usenetIndexerAddress => 'Indexer address';

  @override
  String get usenetIndexerAdd => 'Add indexer';

  @override
  String get usenetIndexerAdded => 'The indexer answered.';

  @override
  String get usenetBadAccount => 'The name, password or key was refused.';

  @override
  String get usenetOffline => 'Could not reach the server.';

  @override
  String get usenetMissing => 'Parts of this release are gone from the provider. Try another one.';

  @override
  String get usenetPacked => 'This release is compressed or locked with a password and cannot be played directly.';

  @override
  String get usenetNoFile => 'Nothing in this release can be played.';

  @override
  String get torrentDirect => 'Play torrents directly';

  @override
  String get torrentDirectNote => 'Without a debrid account. Others sharing the torrent can see your IP address.';

  @override
  String get torrentLabel => 'Torrent';

  @override
  String get torrentNoPeers => 'Nobody answered for this torrent. Try another one.';

  @override
  String get torrentNoFile => 'Nothing in this torrent can be played.';

  @override
  String get torrentUnavailable => 'Torrents cannot be played on this device.';

  @override
  String get changes058 => 'Torrents can play directly, without a debrid account\nUsenet playback with your own provider and indexer';

  @override
  String get navSearch => 'Search';

  @override
  String get navMe => 'Me';

  @override
  String get heroNew => 'New in your channels';

  @override
  String get discoverTrending => 'Trending';

  @override
  String get discoverPopular => 'Popular';

  @override
  String get discoverEverything => 'Everything';

  @override
  String get discoverOwned => 'In your channels';

  @override
  String get discoverShow => 'Show';

  @override
  String get discoverList => 'List';

  @override
  String get discoverFrom => 'From';

  @override
  String get discoverDimmed => 'Dimmed titles are not in your channels.';

  @override
  String get sortNewest => 'Newest first';

  @override
  String get sortName => 'A to Z';

  @override
  String get sortBy => 'Sort by';

  @override
  String get heroAlbum => 'Album';

  @override
  String get heroNewMusic => 'New in your music';

  @override
  String get changes059 => 'Media and Music have a banner, a bottom bar and Search, Discover and Library pages\nNow playing sits above the bar on every Music page';

  @override
  String get storageAdd => 'Add storage';

  @override
  String get storageNetwork => 'Network';

  @override
  String get storageCloud => 'Cloud';

  @override
  String get storageConnected => 'Connected';

  @override
  String get storageNote => 'Your sign-ins stay on this phone, in Orbit\'s encrypted settings, and go only to the storage they belong to. Orbit only reads files; it never changes or deletes them.';

  @override
  String get storageSmb => 'SMB share';

  @override
  String get storageWebdav => 'WebDAV / Alist';

  @override
  String get storageSynology => 'Synology NAS';

  @override
  String get storageName => 'Name (optional)';

  @override
  String get storageAddress => 'Address, such as https://nas.example:5006/dav';

  @override
  String get storageNasAddress => 'Address, such as https://nas.example:5001';

  @override
  String get storageHost => 'Computer or NAS address';

  @override
  String get storageShare => 'Share name';

  @override
  String get storageDomain => 'Domain (optional)';

  @override
  String get storageInsecure => 'Allow a self-signed certificate';

  @override
  String get storageInsecureNote => 'Only for a NAS on your own network.';

  @override
  String get storageClientId => 'Client ID';

  @override
  String get storageClientSecret => 'Client secret';

  @override
  String get storageAppKey => 'App key';

  @override
  String get storageKeyGoogle => 'Google sign-in needs a key from a Google Cloud project: an OAuth client of type Desktop app, with the Drive API turned on. It is entered once.';

  @override
  String get storageKeyOnedrive => 'OneDrive sign-in needs the client ID of an app registered in Microsoft Entra, with public client flows allowed. It is entered once.';

  @override
  String get storageSignIn => 'Sign in';

  @override
  String get storageOpenPage => 'Open sign-in page';

  @override
  String storageDeviceCode(String code) {
    return 'Type this code on the sign-in page: $code';
  }

  @override
  String get storageWaiting => 'Waiting for you to finish signing in…';

  @override
  String get storageAddFolder => 'Add this folder';

  @override
  String get storageAddAs => 'Add this folder as';

  @override
  String storageAdded(String name) {
    return '$name was added. Orbit is reading it now.';
  }

  @override
  String get storageEmptyFolder => 'Nothing in this folder.';

  @override
  String storageFolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders in the library',
      one: '1 folder in the library',
      zero: 'No folders added yet',
    );
    return '$_temp0';
  }

  @override
  String get storageOffline => 'Could not reach the storage. Check the address and your connection.';

  @override
  String get storageDenied => 'The sign-in was not accepted.';

  @override
  String get storageNotFound => 'That folder or file is not there.';

  @override
  String get storageNeedsKey => 'Add the sign-in key first.';

  @override
  String get storageExpired => 'The sign-in ran out. Connect the storage again.';

  @override
  String get changes060 => 'Storage: connect an SMB share, WebDAV or Alist, a Synology NAS, Dropbox, OneDrive or Google Drive\nAdd folders from a storage as Movies, Series or Music';

  @override
  String get storageSoon => 'Coming soon';

  @override
  String get storageNoBrowser => 'The sign-in page could not be opened. Check that a web browser is installed.';

  @override
  String get playerWatching => 'While watching';

  @override
  String get playerAutoPip => 'Small window when you leave the app';

  @override
  String get playerAutoSubtitles => 'Find subtitles automatically';

  @override
  String get playerAutoSubtitlesNote => 'Subtitles are looked up when you chose a subtitle language, or when the sound is in another language than your audio language, and the video has none of its own.';

  @override
  String mediaSubtitlesAdded(String language) {
    return '$language subtitles added';
  }

  @override
  String get changes061 => 'Picture-in-picture when you leave a playing video, and subtitles found automatically';

  @override
  String mediaAudioSwitched(String language) {
    return 'Audio switched to $language';
  }

  @override
  String get changes063 => 'New look for the video player: a round play button in the middle of the picture, the time and small round buttons just above a thicker seek bar, and a ring for volume and brightness. Player settings now have a speed page with a slider, loop, a sleep timer, skip silence, volume boost and an equalizer.';

  @override
  String get mediaPlayerSettings => 'Player settings';

  @override
  String get mediaSectionPlayback => 'Playback';

  @override
  String get mediaSectionSound => 'Sound and captions';

  @override
  String get mediaSectionDisplay => 'Display';

  @override
  String get mediaSectionControls => 'Controls';

  @override
  String get mediaLoop => 'Loop';

  @override
  String get mediaSleepTimer => 'Sleep timer';

  @override
  String get mediaSettingOff => 'Off';

  @override
  String mediaSleepMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get mediaSleepDone => 'Sleep timer paused the video';

  @override
  String get mediaSkipSilence => 'Skip silence';

  @override
  String get mediaVolumeBoost => 'Volume boost';

  @override
  String mediaBoostDb(int db) {
    return '+$db dB';
  }

  @override
  String get mediaEqualizer => 'Equalizer';

  @override
  String get mediaAbout => 'About';

  @override
  String get changes064 => 'The player page looks new: the video sits at the top with its buttons on the picture (back, subtitles, sleep timer, settings, previous and next, quality, fullscreen), and the title, watched and watchlist buttons, what\'s next, the story and the cast sit underneath.';

  @override
  String get mediaSaveFrame => 'Save this frame';

  @override
  String get mediaFrameSaved => 'Saved to Pictures';

  @override
  String get mediaFrameFailed => 'Could not save this frame';

  @override
  String get mediaStableVolume => 'Stable volume';

  @override
  String get mediaAmbient => 'Ambient glow';

  @override
  String get mediaStats => 'Stats';

  @override
  String get changes065 => 'Live TV and add-on streams now use the new player. Player settings gain Save this frame, Stable volume, Ambient glow and Stats; tap the time to see what is left.';

  @override
  String get playerLook => 'Player look';

  @override
  String get playerIdleProgress => 'Progress line while buttons are hidden';

  @override
  String get playerSeekSpaced => 'Gap at the ends of the seek bar';

  @override
  String get playerSeekInset => 'Fullscreen seek bar margin';

  @override
  String get playerSeekInsetNone => 'None';

  @override
  String get playerSeekInsetWide => 'Wide';

  @override
  String get playerHudStyle => 'Volume and brightness read-out';

  @override
  String get playerHudRing => 'Ring';

  @override
  String get playerHudBar => 'Bar';

  @override
  String get playerHudNumber => 'Number only';

  @override
  String get playerSpeedPill => 'Show speed on the picture';

  @override
  String get changes066 => 'Player look options in Media settings, Playback: a progress line while the buttons are hidden, seek bar margins, the style of the volume and brightness read-out, and the speed on the picture.';

  @override
  String get playerScrubStyle => 'While seeking, show';

  @override
  String get playerScrubTime => 'Time only';

  @override
  String get playerScrubFrame => 'One picture';

  @override
  String get playerScrubStrip => 'Picture strip';

  @override
  String get playerFrameStep => 'Frame-by-frame buttons';

  @override
  String get changes067 => 'While seeking, the player can show a picture of where you are going, or a strip of pictures. Frame-by-frame buttons can be turned on in Media settings, Playback.';
}
