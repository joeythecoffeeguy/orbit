import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('hi')
  ];

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get actionBack;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get actionRestore;

  /// No description provided for @actionView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get actionView;

  /// No description provided for @actionUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get actionUndo;

  /// No description provided for @actionCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get actionCreate;

  /// No description provided for @actionRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get actionRename;

  /// No description provided for @actionDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get actionDetails;

  /// No description provided for @actionUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get actionUpdate;

  /// No description provided for @actionTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionTryAgain;

  /// No description provided for @actionOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get actionOk;

  /// No description provided for @actionStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get actionStartOver;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @commonFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get commonFolder;

  /// No description provided for @commonFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get commonFile;

  /// No description provided for @itemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemsCount(int count);

  /// No description provided for @filesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String filesCount(int count);

  /// No description provided for @foldersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder} other{{count} folders}}'**
  String foldersCount(int count);

  /// No description provided for @bootstrapOpeningSemantics.
  ///
  /// In en, this message translates to:
  /// **'Opening your vault'**
  String get bootstrapOpeningSemantics;

  /// No description provided for @bootstrapUnlocking.
  ///
  /// In en, this message translates to:
  /// **'Unlocking your vault'**
  String get bootstrapUnlocking;

  /// No description provided for @storageOpenFailureTitle.
  ///
  /// In en, this message translates to:
  /// **'Orbit could not open app storage'**
  String get storageOpenFailureTitle;

  /// No description provided for @storageOpenFailureBody.
  ///
  /// In en, this message translates to:
  /// **'Free up a little space or restart the app, then try again.'**
  String get storageOpenFailureBody;

  /// No description provided for @shareAddFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not add that file.'**
  String get shareAddFailed;

  /// No description provided for @addedToTransfers.
  ///
  /// In en, this message translates to:
  /// **'Added to Transfers'**
  String get addedToTransfers;

  /// No description provided for @bootstrapFailureTitle.
  ///
  /// In en, this message translates to:
  /// **'Orbit could not open your vault'**
  String get bootstrapFailureTitle;

  /// No description provided for @bootstrapRetrySemantics.
  ///
  /// In en, this message translates to:
  /// **'Retry opening the vault'**
  String get bootstrapRetrySemantics;

  /// No description provided for @bootstrapStartOverSemantics.
  ///
  /// In en, this message translates to:
  /// **'Start over and remove local access'**
  String get bootstrapStartOverSemantics;

  /// No description provided for @bootstrapStartOverRemoveSemantics.
  ///
  /// In en, this message translates to:
  /// **'Remove local access and start over'**
  String get bootstrapStartOverRemoveSemantics;

  /// No description provided for @startOverTitle.
  ///
  /// In en, this message translates to:
  /// **'Start over?'**
  String get startOverTitle;

  /// No description provided for @startOverDetailNoSession.
  ///
  /// In en, this message translates to:
  /// **'This removes the saved key and Telegram session data on this device. Vault files stay until you restore a phrase or clear app storage.'**
  String get startOverDetailNoSession;

  /// No description provided for @startOverDetailWithSession.
  ///
  /// In en, this message translates to:
  /// **'This deletes this vault’s local data, the saved key, and Telegram session data on this device. You can restore it later with your recovery phrase.'**
  String get startOverDetailWithSession;

  /// No description provided for @bootstrapFailureKeyRead.
  ///
  /// In en, this message translates to:
  /// **'The saved vault key could not be read.'**
  String get bootstrapFailureKeyRead;

  /// No description provided for @bootstrapFailureVaultRead.
  ///
  /// In en, this message translates to:
  /// **'The vault files could not be read. Try again.'**
  String get bootstrapFailureVaultRead;

  /// No description provided for @bootstrapFailureTelegramNotReady.
  ///
  /// In en, this message translates to:
  /// **'Telegram is not ready. Try again.'**
  String get bootstrapFailureTelegramNotReady;

  /// No description provided for @bootstrapFailureGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while opening the vault.'**
  String get bootstrapFailureGeneric;

  /// No description provided for @bootstrapFailureVaultFolderMissing.
  ///
  /// In en, this message translates to:
  /// **'The local vault folder could not be found.'**
  String get bootstrapFailureVaultFolderMissing;

  /// No description provided for @bootstrapFailureResetFailed.
  ///
  /// In en, this message translates to:
  /// **'The local vault could not be reset.'**
  String get bootstrapFailureResetFailed;

  /// No description provided for @bootstrapFailureVaultNotFoundTelegram.
  ///
  /// In en, this message translates to:
  /// **'No backup was found for this phrase in your Telegram channels. Check the phrase and the Telegram account, then tap Retry. Start over creates a new vault.'**
  String get bootstrapFailureVaultNotFoundTelegram;

  /// No description provided for @bootstrapFailureVaultNotFoundLocal.
  ///
  /// In en, this message translates to:
  /// **'No vault data was found on this device for this phrase. If this vault was backed up to Telegram, choose Start over, connect Telegram first, then restore.'**
  String get bootstrapFailureVaultNotFoundLocal;

  /// No description provided for @tabLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tabLibrary;

  /// No description provided for @tabRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get tabRecent;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @updateBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Orbit {version} is available'**
  String updateBannerTitle(String version);

  /// No description provided for @updateBannerDismissTooltip.
  ///
  /// In en, this message translates to:
  /// **'Dismiss update'**
  String get updateBannerDismissTooltip;

  /// No description provided for @transfersPillHint.
  ///
  /// In en, this message translates to:
  /// **'Opens Transfers'**
  String get transfersPillHint;

  /// No description provided for @transfersPillLabel.
  ///
  /// In en, this message translates to:
  /// **'Uploading {count, plural, =1{1 file} other{{count} files}} · {percent}%'**
  String transfersPillLabel(int count, int percent);

  /// No description provided for @settingsAppearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearanceSection;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeFollowingPhone.
  ///
  /// In en, this message translates to:
  /// **'Following this phone. Choose Light or Dark to override.'**
  String get themeFollowingPhone;

  /// No description provided for @themeDarkOn.
  ///
  /// In en, this message translates to:
  /// **'Dark colors are on for Orbit.'**
  String get themeDarkOn;

  /// No description provided for @themeLightOn.
  ///
  /// In en, this message translates to:
  /// **'Light colors are on for Orbit.'**
  String get themeLightOn;

  /// No description provided for @themeSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the appearance.'**
  String get themeSaveFailed;

  /// No description provided for @settingsDynamicColorTitle.
  ///
  /// In en, this message translates to:
  /// **'Dynamic color'**
  String get settingsDynamicColorTitle;

  /// No description provided for @settingsDynamicColorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Match your wallpaper colors on Android 12 and newer.'**
  String get settingsDynamicColorSubtitle;

  /// No description provided for @settingsDynamicColorSemantics.
  ///
  /// In en, this message translates to:
  /// **'Dynamic color from wallpaper'**
  String get settingsDynamicColorSemantics;

  /// No description provided for @settingsLanguageSection.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageSection;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Español'**
  String get languageSpanish;

  /// No description provided for @languageHindi.
  ///
  /// In en, this message translates to:
  /// **'हिन्दी'**
  String get languageHindi;

  /// No description provided for @languageSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the language.'**
  String get languageSaveFailed;

  /// No description provided for @settingsSecuritySection.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSecuritySection;

  /// No description provided for @recoveryPhraseTitle.
  ///
  /// In en, this message translates to:
  /// **'Recovery phrase'**
  String get recoveryPhraseTitle;

  /// No description provided for @settingsRecoveryPhraseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show or copy the 24 words that restore this vault.'**
  String get settingsRecoveryPhraseSubtitle;

  /// No description provided for @settingsLocalIndexTitle.
  ///
  /// In en, this message translates to:
  /// **'Local index'**
  String get settingsLocalIndexTitle;

  /// No description provided for @settingsLocalIndexSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Names, sizes, and folders sit in an encrypted SQLCipher database on this phone. File contents stay sealed.'**
  String get settingsLocalIndexSubtitle;

  /// No description provided for @settingsBackupSection.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get settingsBackupSection;

  /// No description provided for @settingsBackupWifiTitle.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi only'**
  String get settingsBackupWifiTitle;

  /// No description provided for @settingsBackupWifiSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upload only while connected to Wi-Fi.'**
  String get settingsBackupWifiSubtitle;

  /// No description provided for @settingsBackupWifiSemantics.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi only uploads'**
  String get settingsBackupWifiSemantics;

  /// No description provided for @settingsBackupChargingTitle.
  ///
  /// In en, this message translates to:
  /// **'Charging only'**
  String get settingsBackupChargingTitle;

  /// No description provided for @settingsBackupChargingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upload only while charging.'**
  String get settingsBackupChargingSubtitle;

  /// No description provided for @settingsBackupChargingSemantics.
  ///
  /// In en, this message translates to:
  /// **'Charging only uploads'**
  String get settingsBackupChargingSemantics;

  /// No description provided for @settingsBackupCameraTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera folder'**
  String get settingsBackupCameraTitle;

  /// No description provided for @settingsBackupCameraNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsBackupCameraNotSet;

  /// No description provided for @settingsBackupCameraRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get settingsBackupCameraRemove;

  /// No description provided for @settingsTelegramBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Back up to Telegram'**
  String get settingsTelegramBackupTitle;

  /// No description provided for @settingsTelegramBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Store encrypted files in your own private channel. Same recovery phrase.'**
  String get settingsTelegramBackupSubtitle;

  /// No description provided for @settingsTelegramConnectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Telegram backup connected'**
  String get settingsTelegramConnectedTitle;

  /// No description provided for @settingsTelegramConnectedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted files are stored in your own private Telegram channel.'**
  String get settingsTelegramConnectedSubtitle;

  /// No description provided for @settingsTelegramConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Back up to Telegram?'**
  String get settingsTelegramConfirmTitle;

  /// No description provided for @settingsTelegramConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You will sign in with your phone. Orbit will create a private channel, upload your encrypted files, and keep the same recovery phrase.'**
  String get settingsTelegramConfirmBody;

  /// No description provided for @settingsTelegramConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get settingsTelegramConfirmAction;

  /// No description provided for @settingsTelegramProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Backing up to Telegram'**
  String get settingsTelegramProgressTitle;

  /// No description provided for @settingsTelegramProgressBody.
  ///
  /// In en, this message translates to:
  /// **'Keep the app open while encrypted files upload.'**
  String get settingsTelegramProgressBody;

  /// No description provided for @settingsTelegramProgressPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing your backup...'**
  String get settingsTelegramProgressPreparing;

  /// No description provided for @settingsTelegramProgressCount.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} encrypted parts'**
  String settingsTelegramProgressCount(int done, int total);

  /// No description provided for @settingsTelegramMigrateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not back up to Telegram. Your vault is still local on this phone. Check your connection and try again.'**
  String get settingsTelegramMigrateFailed;

  /// No description provided for @settingsDataSection.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get settingsDataSection;

  /// No description provided for @settingsTrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get settingsTrashTitle;

  /// No description provided for @settingsTrashSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Restore items or delete them permanently.'**
  String get settingsTrashSubtitle;

  /// No description provided for @transfersTitle.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get transfersTitle;

  /// No description provided for @settingsTransfersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See uploads, pause or cancel them, and check completed files.'**
  String get settingsTransfersSubtitle;

  /// No description provided for @settingsExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export decrypted'**
  String get settingsExportTitle;

  /// No description provided for @settingsExportSubtitleProgress.
  ///
  /// In en, this message translates to:
  /// **'Writing files to the folder you chose...'**
  String get settingsExportSubtitleProgress;

  /// No description provided for @settingsExportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Write every file as plaintext into a folder you pick.'**
  String get settingsExportSubtitle;

  /// No description provided for @settingsVaultSection.
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get settingsVaultSection;

  /// No description provided for @settingsHealthTitle.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get settingsHealthTitle;

  /// No description provided for @settingsHealthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Verify that stored parts still decrypt.'**
  String get settingsHealthSubtitle;

  /// No description provided for @settingsAboutSection.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAboutSection;

  /// No description provided for @settingsUpdatesTitle.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get settingsUpdatesTitle;

  /// No description provided for @settingsWhereFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Where files live'**
  String get settingsWhereFilesTitle;

  /// No description provided for @settingsWhereFilesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local vaults stay on this phone. Connect Telegram during setup or in Settings to store encrypted files in your own channel.'**
  String get settingsWhereFilesSubtitle;

  /// No description provided for @settingsDesignGalleryTitle.
  ///
  /// In en, this message translates to:
  /// **'Design gallery'**
  String get settingsDesignGalleryTitle;

  /// No description provided for @settingsDesignGallerySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Colour, type, buttons, chips, tiles, and states.'**
  String get settingsDesignGallerySubtitle;

  /// No description provided for @settingsSourceCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get settingsSourceCodeTitle;

  /// No description provided for @settingsMitTitle.
  ///
  /// In en, this message translates to:
  /// **'MIT license'**
  String get settingsMitTitle;

  /// No description provided for @settingsMitSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Orbit is released under the MIT license. The full text ships in the source repository.'**
  String get settingsMitSubtitle;

  /// No description provided for @settingsTelegramApiTitle.
  ///
  /// In en, this message translates to:
  /// **'Telegram API'**
  String get settingsTelegramApiTitle;

  /// No description provided for @settingsTelegramApiSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Telegram sign-in uses the Telegram API. Orbit is not affiliated with or endorsed by Telegram.'**
  String get settingsTelegramApiSubtitle;

  /// No description provided for @settingsSourceCopied.
  ///
  /// In en, this message translates to:
  /// **'Source link copied.'**
  String get settingsSourceCopied;

  /// No description provided for @folderPickerFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the folder picker.'**
  String get folderPickerFailed;

  /// No description provided for @exportFailedCount.
  ///
  /// In en, this message translates to:
  /// **'Exported {exported} files to {path}.'**
  String exportFailedCount(int exported, String path);

  /// No description provided for @exportFailedPartial.
  ///
  /// In en, this message translates to:
  /// **'Exported {exported} files. {failed} could not be written.'**
  String exportFailedPartial(int exported, int failed);

  /// No description provided for @exportVaultFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the vault.'**
  String get exportVaultFailed;

  /// No description provided for @cameraFolderSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the camera folder.'**
  String get cameraFolderSaveFailed;

  /// No description provided for @updateStatusCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updateStatusCheck;

  /// No description provided for @updateStatusChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking...'**
  String get updateStatusChecking;

  /// No description provided for @updateStatusUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the latest version'**
  String get updateStatusUpToDate;

  /// No description provided for @updateStatusAvailableGeneric.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateStatusAvailableGeneric;

  /// No description provided for @updateStatusAvailableVersion.
  ///
  /// In en, this message translates to:
  /// **'Update to {version} available'**
  String updateStatusAvailableVersion(String version);

  /// No description provided for @updateStatusDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading update...'**
  String get updateStatusDownloading;

  /// No description provided for @updateStatusDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Update downloaded'**
  String get updateStatusDownloaded;

  /// No description provided for @updateStatusAwaitingPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow app installs to continue'**
  String get updateStatusAwaitingPermission;

  /// No description provided for @updateStatusInstalling.
  ///
  /// In en, this message translates to:
  /// **'Opening installer...'**
  String get updateStatusInstalling;

  /// No description provided for @updateStatusError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check for updates. Tap to retry.'**
  String get updateStatusError;

  /// No description provided for @updateSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Update Orbit'**
  String get updateSheetTitle;

  /// No description provided for @updateWhatsNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get updateWhatsNew;

  /// No description provided for @updateHighlightsFallback.
  ///
  /// In en, this message translates to:
  /// **'Bug fixes and performance improvements.'**
  String get updateHighlightsFallback;

  /// No description provided for @updateVersionOnly.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String updateVersionOnly(String version);

  /// No description provided for @updateVersionFrom.
  ///
  /// In en, this message translates to:
  /// **'Version {current} → {version}'**
  String updateVersionFrom(String current, String version);

  /// No description provided for @updateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates...'**
  String get updateChecking;

  /// No description provided for @updateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the latest version.'**
  String get updateUpToDate;

  /// No description provided for @updateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check for updates.'**
  String get updateCheckFailed;

  /// No description provided for @updateCheckPrompt.
  ///
  /// In en, this message translates to:
  /// **'Check for the latest Orbit release.'**
  String get updateCheckPrompt;

  /// No description provided for @updateReadyToInstall.
  ///
  /// In en, this message translates to:
  /// **'The update is ready to install.'**
  String get updateReadyToInstall;

  /// No description provided for @updateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get updateInstall;

  /// No description provided for @updatePermissionMessage.
  ///
  /// In en, this message translates to:
  /// **'Allow Orbit to install apps in the next screen, then return here. Installation continues automatically.'**
  String get updatePermissionMessage;

  /// No description provided for @updatePermissionSettings.
  ///
  /// In en, this message translates to:
  /// **'Open permission settings'**
  String get updatePermissionSettings;

  /// No description provided for @updateInstalling.
  ///
  /// In en, this message translates to:
  /// **'Opening the system installer...'**
  String get updateInstalling;

  /// No description provided for @updateErrorFallback.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update Orbit.'**
  String get updateErrorFallback;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading... {received}'**
  String updateDownloading(String received);

  /// No description provided for @updateDownloadProgress.
  ///
  /// In en, this message translates to:
  /// **'{percent}% · {received} of {total}'**
  String updateDownloadProgress(int percent, String received, String total);

  /// No description provided for @recoveryNoKey.
  ///
  /// In en, this message translates to:
  /// **'No vault key is stored on this device.'**
  String get recoveryNoKey;

  /// No description provided for @recoveryReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the vault key. Try again.'**
  String get recoveryReadFailed;

  /// No description provided for @recoveryReading.
  ///
  /// In en, this message translates to:
  /// **'Reading...'**
  String get recoveryReading;

  /// No description provided for @recoveryShowButton.
  ///
  /// In en, this message translates to:
  /// **'Show recovery phrase'**
  String get recoveryShowButton;

  /// No description provided for @recoveryNeedWords.
  ///
  /// In en, this message translates to:
  /// **'You need these words to open the vault on another phone. Orbit cannot reset them for you.'**
  String get recoveryNeedWords;

  /// No description provided for @recoveryCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied recovery phrase'**
  String get recoveryCopied;

  /// No description provided for @recoveryCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy recovery phrase'**
  String get recoveryCopy;

  /// No description provided for @recoveryHide.
  ///
  /// In en, this message translates to:
  /// **'Hide recovery phrase'**
  String get recoveryHide;

  /// No description provided for @recoveryWarning.
  ///
  /// In en, this message translates to:
  /// **'Anyone with these 24 words can read your vault. Keep them private and never share them.'**
  String get recoveryWarning;

  /// No description provided for @onboardingCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the vault. Try again.'**
  String get onboardingCreateFailed;

  /// No description provided for @onboardingPhraseReadFailed.
  ///
  /// In en, this message translates to:
  /// **'That phrase could not be read. Try again.'**
  String get onboardingPhraseReadFailed;

  /// No description provided for @onboardingSaveKeyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the vault key. Try again.'**
  String get onboardingSaveKeyFailed;

  /// No description provided for @restoreErrorWrongWordCount.
  ///
  /// In en, this message translates to:
  /// **'A recovery phrase has 24 words. Check the count and try again.'**
  String get restoreErrorWrongWordCount;

  /// No description provided for @restoreErrorUnknownWord.
  ///
  /// In en, this message translates to:
  /// **'One of those words is not in the recovery word list.'**
  String get restoreErrorUnknownWord;

  /// No description provided for @restoreErrorBadChecksum.
  ///
  /// In en, this message translates to:
  /// **'Those words do not form a valid recovery phrase.'**
  String get restoreErrorBadChecksum;

  /// No description provided for @welcomeTagline.
  ///
  /// In en, this message translates to:
  /// **'Save your files privately in your own Telegram account. Everything stays encrypted.'**
  String get welcomeTagline;

  /// No description provided for @welcomeNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No Orbit account. No Orbit server.'**
  String get welcomeNoAccount;

  /// No description provided for @welcomeCreateVault.
  ///
  /// In en, this message translates to:
  /// **'Create vault'**
  String get welcomeCreateVault;

  /// No description provided for @welcomeCreatingVault.
  ///
  /// In en, this message translates to:
  /// **'Creating vault...'**
  String get welcomeCreatingVault;

  /// No description provided for @welcomeRestoreVault.
  ///
  /// In en, this message translates to:
  /// **'Restore vault'**
  String get welcomeRestoreVault;

  /// No description provided for @welcomeTelegramSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Telegram'**
  String get welcomeTelegramSignIn;

  /// No description provided for @restoreBackTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back to welcome'**
  String get restoreBackTooltip;

  /// No description provided for @restoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore a vault'**
  String get restoreTitle;

  /// No description provided for @restoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the 24 word recovery phrase you saved when you created this vault.'**
  String get restoreSubtitle;

  /// No description provided for @restorePhraseHelper.
  ///
  /// In en, this message translates to:
  /// **'24 words, separated by spaces.'**
  String get restorePhraseHelper;

  /// No description provided for @restoringVault.
  ///
  /// In en, this message translates to:
  /// **'Restoring vault...'**
  String get restoringVault;

  /// No description provided for @restoreTelegramConnectedDetail.
  ///
  /// In en, this message translates to:
  /// **'Telegram account connected. Restore to open your vault.'**
  String get restoreTelegramConnectedDetail;

  /// No description provided for @restoreTelegramConnectDetail.
  ///
  /// In en, this message translates to:
  /// **'Saved in a Telegram channel? Connect the same account first, then enter your phrase.'**
  String get restoreTelegramConnectDetail;

  /// No description provided for @restoreTelegramConnected.
  ///
  /// In en, this message translates to:
  /// **'Telegram connected'**
  String get restoreTelegramConnected;

  /// No description provided for @restoreTelegramConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect Telegram account'**
  String get restoreTelegramConnect;

  /// No description provided for @telegramConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re connected'**
  String get telegramConfirmTitle;

  /// No description provided for @telegramCreateVault.
  ///
  /// In en, this message translates to:
  /// **'Create new vault'**
  String get telegramCreateVault;

  /// No description provided for @telegramCreatingVault.
  ///
  /// In en, this message translates to:
  /// **'Creating vault...'**
  String get telegramCreatingVault;

  /// No description provided for @telegramCreateVaultHelper.
  ///
  /// In en, this message translates to:
  /// **'Start fresh.'**
  String get telegramCreateVaultHelper;

  /// No description provided for @telegramRestoreExisting.
  ///
  /// In en, this message translates to:
  /// **'Restore existing vault'**
  String get telegramRestoreExisting;

  /// No description provided for @telegramRestoreExistingHelper.
  ///
  /// In en, this message translates to:
  /// **'Use your 24-word recovery phrase.'**
  String get telegramRestoreExistingHelper;

  /// No description provided for @telegramFilledFromClipboard.
  ///
  /// In en, this message translates to:
  /// **'Filled from clipboard.'**
  String get telegramFilledFromClipboard;

  /// No description provided for @telegramBrowserFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open a browser. Visit my.telegram.org/apps'**
  String get telegramBrowserFailed;

  /// No description provided for @telegramCouldNotContinue.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to Telegram. Try again.'**
  String get telegramCouldNotContinue;

  /// No description provided for @telegramEnterApiId.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid API ID.'**
  String get telegramEnterApiId;

  /// No description provided for @telegramEnterApiHash.
  ///
  /// In en, this message translates to:
  /// **'Enter your API hash.'**
  String get telegramEnterApiHash;

  /// No description provided for @telegramMissingCredentials.
  ///
  /// In en, this message translates to:
  /// **'Sign-in could not start. Try again.'**
  String get telegramMissingCredentials;

  /// No description provided for @telegramSaveCredentialsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your Telegram sign-in. Try again.'**
  String get telegramSaveCredentialsFailed;

  /// No description provided for @telegramEnterPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number.'**
  String get telegramEnterPhone;

  /// No description provided for @telegramEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the code Telegram sent.'**
  String get telegramEnterCode;

  /// No description provided for @telegramCodeResent.
  ///
  /// In en, this message translates to:
  /// **'Code sent again. Check Telegram.'**
  String get telegramCodeResent;

  /// No description provided for @telegramEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get telegramEnterPassword;

  /// No description provided for @telegramOtherDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in another way'**
  String get telegramOtherDeviceTitle;

  /// No description provided for @telegramOtherDeviceMessage.
  ///
  /// In en, this message translates to:
  /// **'QR sign-in is not supported yet. Go back and sign in with a phone code.'**
  String get telegramOtherDeviceMessage;

  /// No description provided for @telegramRegistrationTitle.
  ///
  /// In en, this message translates to:
  /// **'Registration needed'**
  String get telegramRegistrationTitle;

  /// No description provided for @telegramRegistrationMessage.
  ///
  /// In en, this message translates to:
  /// **'Telegram asked you to register this number. This version cannot finish registration. Go back and try another number.'**
  String get telegramRegistrationMessage;

  /// No description provided for @telegramFinishingSignIn.
  ///
  /// In en, this message translates to:
  /// **'Finishing sign-in...'**
  String get telegramFinishingSignIn;

  /// No description provided for @telegramSignInEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'Telegram sign-in ended'**
  String get telegramSignInEndedTitle;

  /// No description provided for @telegramSignInEndedMessage.
  ///
  /// In en, this message translates to:
  /// **'This sign-in attempt ended. Go back and try again.'**
  String get telegramSignInEndedMessage;

  /// No description provided for @telegramConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to Telegram...'**
  String get telegramConnecting;

  /// No description provided for @telegramCredentialsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your own Telegram app details to continue.'**
  String get telegramCredentialsSubtitle;

  /// No description provided for @telegramLegalDisclosure.
  ///
  /// In en, this message translates to:
  /// **'Orbit is not affiliated with Telegram.'**
  String get telegramLegalDisclosure;

  /// No description provided for @telegramOpenApiPage.
  ///
  /// In en, this message translates to:
  /// **'Open my.telegram.org'**
  String get telegramOpenApiPage;

  /// No description provided for @telegramApiSteps.
  ///
  /// In en, this message translates to:
  /// **'1. Sign in in the browser.\n2. Open API development tools and create an app.\n3. Copy the API ID, then the API hash. Orbit fills the boxes when you return.'**
  String get telegramApiSteps;

  /// No description provided for @telegramApiIdLabel.
  ///
  /// In en, this message translates to:
  /// **'API ID'**
  String get telegramApiIdLabel;

  /// No description provided for @telegramApiHashLabel.
  ///
  /// In en, this message translates to:
  /// **'API Hash'**
  String get telegramApiHashLabel;

  /// No description provided for @telegramApiFreeNote.
  ///
  /// In en, this message translates to:
  /// **'Get these free at my.telegram.org for your own app'**
  String get telegramApiFreeNote;

  /// No description provided for @telegramContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get telegramContinue;

  /// No description provided for @telegramPhoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number'**
  String get telegramPhoneTitle;

  /// No description provided for @telegramPhoneSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Telegram sends a code to this number.'**
  String get telegramPhoneSubtitle;

  /// No description provided for @telegramPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get telegramPhoneLabel;

  /// No description provided for @telegramCountryCode.
  ///
  /// In en, this message translates to:
  /// **'Country code'**
  String get telegramCountryCode;

  /// No description provided for @telegramCountrySearch.
  ///
  /// In en, this message translates to:
  /// **'Search country or code'**
  String get telegramCountrySearch;

  /// No description provided for @telegramSendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get telegramSendCode;

  /// No description provided for @telegramCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get telegramCodeTitle;

  /// No description provided for @telegramCodeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Type the code Telegram sent you.'**
  String get telegramCodeSubtitle;

  /// No description provided for @telegramCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get telegramCodeLabel;

  /// No description provided for @telegramResendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get telegramResendCode;

  /// No description provided for @telegramVerifyCode.
  ///
  /// In en, this message translates to:
  /// **'Verify code'**
  String get telegramVerifyCode;

  /// No description provided for @telegramPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get telegramPasswordTitle;

  /// No description provided for @telegramPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your account has a two-step password.'**
  String get telegramPasswordSubtitle;

  /// No description provided for @telegramPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Hint: {hint}'**
  String telegramPasswordHint(String hint);

  /// No description provided for @telegramPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get telegramPasswordLabel;

  /// No description provided for @telegramSignInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get telegramSignInButton;

  /// No description provided for @telegramConnectingButton.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get telegramConnectingButton;

  /// No description provided for @libraryImportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import file'**
  String get libraryImportTooltip;

  /// No description provided for @libraryImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get libraryImport;

  /// No description provided for @libraryLoadMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load more. Tap to retry.'**
  String get libraryLoadMoreFailed;

  /// No description provided for @libraryOptionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Library options'**
  String get libraryOptionsTooltip;

  /// No description provided for @libraryNewFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get libraryNewFolder;

  /// No description provided for @libraryRewindThisFolder.
  ///
  /// In en, this message translates to:
  /// **'Rewind this folder'**
  String get libraryRewindThisFolder;

  /// No description provided for @librarySearchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get librarySearchTooltip;

  /// No description provided for @librarySearchPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search files'**
  String get librarySearchPlaceholder;

  /// No description provided for @libraryEncryptedOnPhone.
  ///
  /// In en, this message translates to:
  /// **'Encrypted on this phone'**
  String get libraryEncryptedOnPhone;

  /// No description provided for @libraryEncryptedSemantics.
  ///
  /// In en, this message translates to:
  /// **'Encrypted on this phone, {files}, {folders}. Opens Health.'**
  String libraryEncryptedSemantics(String files, String folders);

  /// No description provided for @libraryCategorySemantics.
  ///
  /// In en, this message translates to:
  /// **'{label}, {count}. Opens the {page} page.'**
  String libraryCategorySemantics(String label, String count, String page);

  /// No description provided for @homeCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get homeCategoriesTitle;

  /// No description provided for @homeViewAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get homeViewAll;

  /// No description provided for @homeCategoryApps.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get homeCategoryApps;

  /// No description provided for @homeCollectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get homeCollectionsTitle;

  /// No description provided for @homeSafeFolder.
  ///
  /// In en, this message translates to:
  /// **'Safe folder'**
  String get homeSafeFolder;

  /// No description provided for @homeSafeFolderSoon.
  ///
  /// In en, this message translates to:
  /// **'Safe folder is coming soon'**
  String get homeSafeFolderSoon;

  /// No description provided for @libraryShowListTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show list'**
  String get libraryShowListTooltip;

  /// No description provided for @libraryShowGridTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show grid'**
  String get libraryShowGridTooltip;

  /// No description provided for @libraryVaultOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the saved vault.'**
  String get libraryVaultOpenFailed;

  /// No description provided for @libraryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the library.'**
  String get libraryLoadFailed;

  /// No description provided for @libraryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get libraryEmptyTitle;

  /// No description provided for @libraryEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Tap Import to add files. They are encrypted on this phone before they are stored, so your folder stays private to this device.'**
  String get libraryEmptyBody;

  /// No description provided for @libraryMoreActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'More actions for {name}'**
  String libraryMoreActionsTooltip(String name);

  /// No description provided for @librarySaveCopy.
  ///
  /// In en, this message translates to:
  /// **'Save a copy'**
  String get librarySaveCopy;

  /// No description provided for @libraryRenameNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get libraryRenameNameLabel;

  /// No description provided for @libraryRenamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed.'**
  String get libraryRenamed;

  /// No description provided for @libraryRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not rename that item.'**
  String get libraryRenameFailed;

  /// No description provided for @librarySaveCopyDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Save a copy to'**
  String get librarySaveCopyDialogTitle;

  /// No description provided for @librarySaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {name}.'**
  String librarySaved(String name);

  /// No description provided for @librarySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save that file.'**
  String get librarySaveFailed;

  /// No description provided for @libraryFilePickerFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file picker.'**
  String get libraryFilePickerFailed;

  /// No description provided for @libraryCouldNotReadFile.
  ///
  /// In en, this message translates to:
  /// **'Could not read that file.'**
  String get libraryCouldNotReadFile;

  /// No description provided for @libraryAddedFiles.
  ///
  /// In en, this message translates to:
  /// **'Added {added} files to Transfers'**
  String libraryAddedFiles(int added);

  /// No description provided for @libraryAddedSomeFiles.
  ///
  /// In en, this message translates to:
  /// **'Added {added} of {total} files to Transfers'**
  String libraryAddedSomeFiles(int added, int total);

  /// No description provided for @libraryFolderNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get libraryFolderNameLabel;

  /// No description provided for @libraryFolderCreated.
  ///
  /// In en, this message translates to:
  /// **'Folder created.'**
  String get libraryFolderCreated;

  /// No description provided for @libraryFolderCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the folder.'**
  String get libraryFolderCreateFailed;

  /// No description provided for @movedToTrash.
  ///
  /// In en, this message translates to:
  /// **'Moved to Trash.'**
  String get movedToTrash;

  /// No description provided for @libraryDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete that item.'**
  String get libraryDeleteFailed;

  /// No description provided for @libraryRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored {name}.'**
  String libraryRestored(String name);

  /// No description provided for @libraryRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore that item.'**
  String get libraryRestoreFailed;

  /// No description provided for @detailsType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get detailsType;

  /// No description provided for @detailsSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get detailsSize;

  /// No description provided for @detailsLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get detailsLocation;

  /// No description provided for @detailsModified.
  ///
  /// In en, this message translates to:
  /// **'Modified'**
  String get detailsModified;

  /// No description provided for @detailsStored.
  ///
  /// In en, this message translates to:
  /// **'Stored'**
  String get detailsStored;

  /// No description provided for @detailsEncryptedBeforeStorage.
  ///
  /// In en, this message translates to:
  /// **'Encrypted before storage'**
  String get detailsEncryptedBeforeStorage;

  /// No description provided for @detailsFileType.
  ///
  /// In en, this message translates to:
  /// **'{type} file'**
  String detailsFileType(String type);

  /// No description provided for @categoryLoadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load files'**
  String get categoryLoadFailedTitle;

  /// No description provided for @categoryLoadFailedBody.
  ///
  /// In en, this message translates to:
  /// **'The library could not be read on this phone. Try again.'**
  String get categoryLoadFailedBody;

  /// No description provided for @categoryBackToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Back to library'**
  String get categoryBackToLibrary;

  /// No description provided for @categoryEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Files in this category show up here, newest first, across all your folders.'**
  String get categoryEmptyBody;

  /// No description provided for @categoryEmptyImages.
  ///
  /// In en, this message translates to:
  /// **'No images yet'**
  String get categoryEmptyImages;

  /// No description provided for @categoryEmptyVideos.
  ///
  /// In en, this message translates to:
  /// **'No videos yet'**
  String get categoryEmptyVideos;

  /// No description provided for @categoryEmptyAudio.
  ///
  /// In en, this message translates to:
  /// **'No audio yet'**
  String get categoryEmptyAudio;

  /// No description provided for @categoryEmptyDocuments.
  ///
  /// In en, this message translates to:
  /// **'No documents yet'**
  String get categoryEmptyDocuments;

  /// No description provided for @categoryEmptyOther.
  ///
  /// In en, this message translates to:
  /// **'No other files yet'**
  String get categoryEmptyOther;

  /// No description provided for @categoryEmptyAll.
  ///
  /// In en, this message translates to:
  /// **'No files yet'**
  String get categoryEmptyAll;

  /// No description provided for @categoryToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get categoryToday;

  /// No description provided for @categoryYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get categoryYesterday;

  /// No description provided for @recentEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get recentEarlier;

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days} days ago'**
  String daysAgo(int days);

  /// No description provided for @monthJan.
  ///
  /// In en, this message translates to:
  /// **'Jan'**
  String get monthJan;

  /// No description provided for @monthFeb.
  ///
  /// In en, this message translates to:
  /// **'Feb'**
  String get monthFeb;

  /// No description provided for @monthMar.
  ///
  /// In en, this message translates to:
  /// **'Mar'**
  String get monthMar;

  /// No description provided for @monthApr.
  ///
  /// In en, this message translates to:
  /// **'Apr'**
  String get monthApr;

  /// No description provided for @monthMay.
  ///
  /// In en, this message translates to:
  /// **'May'**
  String get monthMay;

  /// No description provided for @monthJun.
  ///
  /// In en, this message translates to:
  /// **'Jun'**
  String get monthJun;

  /// No description provided for @monthJul.
  ///
  /// In en, this message translates to:
  /// **'Jul'**
  String get monthJul;

  /// No description provided for @monthAug.
  ///
  /// In en, this message translates to:
  /// **'Aug'**
  String get monthAug;

  /// No description provided for @monthSep.
  ///
  /// In en, this message translates to:
  /// **'Sep'**
  String get monthSep;

  /// No description provided for @monthOct.
  ///
  /// In en, this message translates to:
  /// **'Oct'**
  String get monthOct;

  /// No description provided for @monthNov.
  ///
  /// In en, this message translates to:
  /// **'Nov'**
  String get monthNov;

  /// No description provided for @monthDec.
  ///
  /// In en, this message translates to:
  /// **'Dec'**
  String get monthDec;

  /// No description provided for @weekdayMonShort.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get weekdayMonShort;

  /// No description provided for @weekdayTueShort.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get weekdayTueShort;

  /// No description provided for @weekdayWedShort.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get weekdayWedShort;

  /// No description provided for @weekdayThuShort.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get weekdayThuShort;

  /// No description provided for @weekdayFriShort.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get weekdayFriShort;

  /// No description provided for @weekdaySatShort.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get weekdaySatShort;

  /// No description provided for @weekdaySunShort.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get weekdaySunShort;

  /// No description provided for @recentLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load recent files.'**
  String get recentLoadFailed;

  /// No description provided for @recentEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No recent files'**
  String get recentEmptyTitle;

  /// No description provided for @recentEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Every file you import lands here, newest first, across all your folders.'**
  String get recentEmptyBody;

  /// No description provided for @recentBrowseLibrary.
  ///
  /// In en, this message translates to:
  /// **'Browse Library'**
  String get recentBrowseLibrary;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search names'**
  String get searchHint;

  /// No description provided for @searchClearTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get searchClearTooltip;

  /// No description provided for @searchEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Search your vault'**
  String get searchEmptyTitle;

  /// No description provided for @searchEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Type a name to search. Matching stays on this phone.'**
  String get searchEmptyBody;

  /// No description provided for @searchRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecent;

  /// No description provided for @searchSuggestionsTitle.
  ///
  /// In en, this message translates to:
  /// **'You might be looking for'**
  String get searchSuggestionsTitle;

  /// No description provided for @searchFiltersTitle.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get searchFiltersTitle;

  /// No description provided for @searchByNameOnly.
  ///
  /// In en, this message translates to:
  /// **'Search by name only'**
  String get searchByNameOnly;

  /// No description provided for @utilitiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get utilitiesTitle;

  /// No description provided for @searchFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not search.'**
  String get searchFailedTitle;

  /// No description provided for @searchFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Try again in a moment.'**
  String get searchFailedBody;

  /// No description provided for @searchNoMatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches.'**
  String get searchNoMatchesTitle;

  /// No description provided for @searchNoMatchesBody.
  ///
  /// In en, this message translates to:
  /// **'Try a shorter prefix or another name.'**
  String get searchNoMatchesBody;

  /// No description provided for @trashLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load Trash.'**
  String get trashLoadFailed;

  /// No description provided for @trashEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Trash is empty.'**
  String get trashEmptyTitle;

  /// No description provided for @trashEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Deleted files wait here until you restore or remove them permanently.'**
  String get trashEmptyBody;

  /// No description provided for @trashPurge.
  ///
  /// In en, this message translates to:
  /// **'Purge'**
  String get trashPurge;

  /// No description provided for @trashDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently?'**
  String get trashDeleteConfirmTitle;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to Trash?'**
  String get deleteConfirmTitle;

  /// No description provided for @deleteConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Move to Trash'**
  String get deleteConfirmAction;

  /// No description provided for @deleteConfirmSingleBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will be moved to Trash. You can restore it later.'**
  String deleteConfirmSingleBody(String name);

  /// No description provided for @deleteConfirmManyBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item will be moved to Trash. You can restore it later.} other{{count} items will be moved to Trash. You can restore them later.}}'**
  String deleteConfirmManyBody(int count);

  /// No description provided for @exportConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Export decrypted files?'**
  String get exportConfirmTitle;

  /// No description provided for @exportConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Every file will be written as plaintext into the folder you pick. That decrypted copy stays outside the vault until you delete it.'**
  String get exportConfirmBody;

  /// No description provided for @exportConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get exportConfirmAction;

  /// No description provided for @cameraFolderRemoveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove camera folder?'**
  String get cameraFolderRemoveConfirmTitle;

  /// No description provided for @cameraFolderRemoveConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'{path} will stop importing automatically.'**
  String cameraFolderRemoveConfirmBody(String path);

  /// No description provided for @cancelUploadConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel upload?'**
  String get cancelUploadConfirmTitle;

  /// No description provided for @cancelUploadConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will stop uploading and unfinished transfer data will be discarded.'**
  String cancelUploadConfirmBody(String name);

  /// No description provided for @trashDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'{name} and everything inside it will be removed. This cannot be undone.'**
  String trashDeleteConfirmBody(String name);

  /// No description provided for @trashDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted {name}.'**
  String trashDeleted(String name);

  /// No description provided for @trashPurgeFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not purge that item.'**
  String get trashPurgeFailed;

  /// No description provided for @rewindTitle.
  ///
  /// In en, this message translates to:
  /// **'Rewind'**
  String get rewindTitle;

  /// No description provided for @rewindLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load history.'**
  String get rewindLoadFailed;

  /// No description provided for @rewindEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No history yet.'**
  String get rewindEmptyTitle;

  /// No description provided for @rewindEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Changes to this folder will appear here once you make them.'**
  String get rewindEmptyBody;

  /// No description provided for @rewindNothingAtTime.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this folder at this time.'**
  String get rewindNothingAtTime;

  /// No description provided for @rewindRestoreName.
  ///
  /// In en, this message translates to:
  /// **'Restore name'**
  String get rewindRestoreName;

  /// No description provided for @rewindDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get rewindDeleted;

  /// No description provided for @rewindRenamedTo.
  ///
  /// In en, this message translates to:
  /// **'Renamed to {name}.'**
  String rewindRenamedTo(String name);

  /// No description provided for @rewindRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not rename that item.'**
  String get rewindRenameFailed;

  /// No description provided for @healthRepairNone.
  ///
  /// In en, this message translates to:
  /// **'No parts could be repaired. Parity may be missing or damaged.'**
  String get healthRepairNone;

  /// No description provided for @healthRepairedOne.
  ///
  /// In en, this message translates to:
  /// **'Repaired 1 part from parity.'**
  String get healthRepairedOne;

  /// No description provided for @healthRepairedMany.
  ///
  /// In en, this message translates to:
  /// **'Repaired {count} parts from parity.'**
  String healthRepairedMany(int count);

  /// No description provided for @healthRepairFailed.
  ///
  /// In en, this message translates to:
  /// **'Repair could not finish. Try again.'**
  String get healthRepairFailed;

  /// No description provided for @healthUnknownFile.
  ///
  /// In en, this message translates to:
  /// **'Unknown file'**
  String get healthUnknownFile;

  /// No description provided for @healthScanningButton.
  ///
  /// In en, this message translates to:
  /// **'Scanning...'**
  String get healthScanningButton;

  /// No description provided for @healthScanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get healthScanAgain;

  /// No description provided for @healthPartsChecked.
  ///
  /// In en, this message translates to:
  /// **'Parts checked'**
  String get healthPartsChecked;

  /// No description provided for @healthMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get healthMissing;

  /// No description provided for @healthUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Unreadable'**
  String get healthUnreadable;

  /// No description provided for @healthMissingStatus.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get healthMissingStatus;

  /// No description provided for @healthUnreadableStatus.
  ///
  /// In en, this message translates to:
  /// **'Unreadable'**
  String get healthUnreadableStatus;

  /// No description provided for @healthIssuesSection.
  ///
  /// In en, this message translates to:
  /// **'Issues'**
  String get healthIssuesSection;

  /// No description provided for @healthParityInfo.
  ///
  /// In en, this message translates to:
  /// **'Orbit stores parity for multi-part files. Repair rebuilds a missing part from surviving parts and parity. If parity is missing or too many parts are gone, Orbit says so and changes nothing.'**
  String get healthParityInfo;

  /// No description provided for @healthRepairing.
  ///
  /// In en, this message translates to:
  /// **'Repairing...'**
  String get healthRepairing;

  /// No description provided for @healthRepairButton.
  ///
  /// In en, this message translates to:
  /// **'Repair missing parts'**
  String get healthRepairButton;

  /// No description provided for @healthStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'The scan could not finish. Try again.'**
  String get healthStatusFailed;

  /// No description provided for @healthStatusChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking stored parts...'**
  String get healthStatusChecking;

  /// No description provided for @healthStatusNotChecked.
  ///
  /// In en, this message translates to:
  /// **'Not checked yet.'**
  String get healthStatusNotChecked;

  /// No description provided for @healthStatusNothingToCheck.
  ///
  /// In en, this message translates to:
  /// **'Nothing to check yet.'**
  String get healthStatusNothingToCheck;

  /// No description provided for @healthStatusAllIntact.
  ///
  /// In en, this message translates to:
  /// **'All checked parts are intact.'**
  String get healthStatusAllIntact;

  /// No description provided for @healthStatusOneNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'1 part needs attention.'**
  String get healthStatusOneNeedsAttention;

  /// No description provided for @healthStatusManyNeedAttention.
  ///
  /// In en, this message translates to:
  /// **'{count} parts need attention.'**
  String healthStatusManyNeedAttention(int count);

  /// No description provided for @healthLastCheckedReading.
  ///
  /// In en, this message translates to:
  /// **'Reading local ciphertext only.'**
  String get healthLastCheckedReading;

  /// No description provided for @healthLastCheckedImportThenScan.
  ///
  /// In en, this message translates to:
  /// **'Import a file, then scan again.'**
  String get healthLastCheckedImportThenScan;

  /// No description provided for @healthLastChecked.
  ///
  /// In en, this message translates to:
  /// **'Last checked {time}'**
  String healthLastChecked(String time);

  /// No description provided for @healthRingSemanticsNoParts.
  ///
  /// In en, this message translates to:
  /// **'Vault health, no parts checked'**
  String get healthRingSemanticsNoParts;

  /// No description provided for @healthRingSemanticsPercent.
  ///
  /// In en, this message translates to:
  /// **'Vault health, {percent} percent verified'**
  String healthRingSemanticsPercent(int percent);

  /// No description provided for @healthVerified.
  ///
  /// In en, this message translates to:
  /// **'verified'**
  String get healthVerified;

  /// No description provided for @healthPartStatus.
  ///
  /// In en, this message translates to:
  /// **'Part {number} · {status}'**
  String healthPartStatus(int number, String status);

  /// No description provided for @healthPartStatusWithDetail.
  ///
  /// In en, this message translates to:
  /// **'Part {number} · {status} · {detail}'**
  String healthPartStatusWithDetail(int number, String status, String detail);

  /// No description provided for @viewerOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open this file.'**
  String get viewerOpenFailed;

  /// No description provided for @viewerOpeningFile.
  ///
  /// In en, this message translates to:
  /// **'Opening file'**
  String get viewerOpeningFile;

  /// No description provided for @viewerShowImageFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not show this image.'**
  String get viewerShowImageFailed;

  /// No description provided for @viewerReadFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read this file.'**
  String get viewerReadFileFailed;

  /// No description provided for @viewerReadingDocument.
  ///
  /// In en, this message translates to:
  /// **'Reading document'**
  String get viewerReadingDocument;

  /// No description provided for @viewerPreviousImage.
  ///
  /// In en, this message translates to:
  /// **'Previous image'**
  String get viewerPreviousImage;

  /// No description provided for @viewerNextImage.
  ///
  /// In en, this message translates to:
  /// **'Next image'**
  String get viewerNextImage;

  /// No description provided for @viewerDoubleTapZoom.
  ///
  /// In en, this message translates to:
  /// **'Double tap to zoom'**
  String get viewerDoubleTapZoom;

  /// No description provided for @viewerResetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset zoom'**
  String get viewerResetZoom;

  /// No description provided for @viewerPageIndicator.
  ///
  /// In en, this message translates to:
  /// **'{current} of {total}'**
  String viewerPageIndicator(int current, int total);

  /// No description provided for @viewerPageSemantics.
  ///
  /// In en, this message translates to:
  /// **'Image {current} of {total}, {name}'**
  String viewerPageSemantics(int current, int total, String name);

  /// No description provided for @viewerDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete that file.'**
  String get viewerDeleteFailed;

  /// No description provided for @viewerRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore that file.'**
  String get viewerRestoreFailed;

  /// No description provided for @transfersActiveCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 active} other{{count} active}}'**
  String transfersActiveCount(int count);

  /// No description provided for @transfersLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load transfers.'**
  String get transfersLoadFailed;

  /// No description provided for @transfersEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing in transit'**
  String get transfersEmptyTitle;

  /// No description provided for @transfersEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Files you import appear here. Uploads run while Orbit is open and keep their place if you leave this screen.'**
  String get transfersEmptyBody;

  /// No description provided for @transfersBrowseLibrary.
  ///
  /// In en, this message translates to:
  /// **'Browse library'**
  String get transfersBrowseLibrary;

  /// No description provided for @transfersActionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'That action is not available right now.'**
  String get transfersActionUnavailable;

  /// No description provided for @transfersCompletedSection.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get transfersCompletedSection;

  /// No description provided for @transfersPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing'**
  String get transfersPreparing;

  /// No description provided for @transfersStateUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get transfersStateUploading;

  /// No description provided for @transfersStateWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get transfersStateWaiting;

  /// No description provided for @transfersStatePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get transfersStatePaused;

  /// No description provided for @transfersStateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get transfersStateFailed;

  /// No description provided for @transfersStateComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get transfersStateComplete;

  /// No description provided for @transfersStateCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get transfersStateCancelled;

  /// No description provided for @transfersEstimating.
  ///
  /// In en, this message translates to:
  /// **'Estimating'**
  String get transfersEstimating;

  /// No description provided for @transfersSpeedLeft.
  ///
  /// In en, this message translates to:
  /// **'{speed} · {eta} left'**
  String transfersSpeedLeft(String speed, String eta);

  /// No description provided for @transfersPartsProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} parts'**
  String transfersPartsProgress(int done, int total);

  /// No description provided for @transfersBytesProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String transfersBytesProgress(String done, String total);

  /// No description provided for @transfersPausing.
  ///
  /// In en, this message translates to:
  /// **'Pausing…'**
  String get transfersPausing;

  /// No description provided for @transfersResuming.
  ///
  /// In en, this message translates to:
  /// **'Resuming…'**
  String get transfersResuming;

  /// No description provided for @transfersCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling…'**
  String get transfersCancelling;

  /// No description provided for @transfersRetrying.
  ///
  /// In en, this message translates to:
  /// **'Retrying…'**
  String get transfersRetrying;

  /// No description provided for @transfersPrioritizing.
  ///
  /// In en, this message translates to:
  /// **'Prioritizing…'**
  String get transfersPrioritizing;

  /// No description provided for @transferPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get transferPause;

  /// No description provided for @transferResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get transferResume;

  /// No description provided for @transferPrioritize.
  ///
  /// In en, this message translates to:
  /// **'Prioritize'**
  String get transferPrioritize;

  /// No description provided for @transferCancelSemantics.
  ///
  /// In en, this message translates to:
  /// **'Cancel upload of {name}'**
  String transferCancelSemantics(String name);

  /// No description provided for @transferPauseSemantics.
  ///
  /// In en, this message translates to:
  /// **'Pause upload of {name}'**
  String transferPauseSemantics(String name);

  /// No description provided for @transferPrioritizeSemantics.
  ///
  /// In en, this message translates to:
  /// **'Prioritize upload of {name}'**
  String transferPrioritizeSemantics(String name);

  /// No description provided for @transferResumeSemantics.
  ///
  /// In en, this message translates to:
  /// **'Resume upload of {name}'**
  String transferResumeSemantics(String name);

  /// No description provided for @transferRetrySemantics.
  ///
  /// In en, this message translates to:
  /// **'Retry upload of {name}'**
  String transferRetrySemantics(String name);

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get filterImages;

  /// No description provided for @filterVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get filterVideos;

  /// No description provided for @filterAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get filterAudio;

  /// No description provided for @filterDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get filterDocuments;

  /// No description provided for @filterOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get filterOther;

  /// No description provided for @settingsOcrTitle.
  ///
  /// In en, this message translates to:
  /// **'On-device OCR'**
  String get settingsOcrTitle;

  /// No description provided for @settingsOcrSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Recognize text in photos and PDFs on this phone. Text and tags stay in your encrypted database and nothing is sent to a server.'**
  String get settingsOcrSubtitle;

  /// No description provided for @settingsOcrSemantics.
  ///
  /// In en, this message translates to:
  /// **'On-device OCR'**
  String get settingsOcrSemantics;

  /// No description provided for @settingsOcrSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the OCR setting.'**
  String get settingsOcrSaveFailed;

  /// No description provided for @settingsResilienceSection.
  ///
  /// In en, this message translates to:
  /// **'Resilience'**
  String get settingsResilienceSection;

  /// No description provided for @settingsResilientTitle.
  ///
  /// In en, this message translates to:
  /// **'Resilient mode'**
  String get settingsResilientTitle;

  /// No description provided for @settingsResilientSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stores encrypted parity shards in a second private Telegram channel so missing parts can be rebuilt. Available for Telegram-backed vaults. Reopen the vault to apply.'**
  String get settingsResilientSubtitle;

  /// No description provided for @settingsResilientSemantics.
  ///
  /// In en, this message translates to:
  /// **'Resilient mode'**
  String get settingsResilientSemantics;

  /// No description provided for @settingsResilientSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the Resilient mode setting.'**
  String get settingsResilientSaveFailed;

  /// No description provided for @viewerOcrTooltip.
  ///
  /// In en, this message translates to:
  /// **'Recognize text'**
  String get viewerOcrTooltip;

  /// No description provided for @ocrSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'On-device OCR'**
  String get ocrSheetTitle;

  /// No description provided for @ocrNotice.
  ///
  /// In en, this message translates to:
  /// **'Runs on this phone. Recognized text and tags stay in your encrypted vault database.'**
  String get ocrNotice;

  /// No description provided for @ocrScanning.
  ///
  /// In en, this message translates to:
  /// **'Reading text on this device...'**
  String get ocrScanning;

  /// No description provided for @ocrUnavailable.
  ///
  /// In en, this message translates to:
  /// **'On-device OCR is not available on this device.'**
  String get ocrUnavailable;

  /// No description provided for @ocrFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read text from this file.'**
  String get ocrFailed;

  /// No description provided for @ocrEmpty.
  ///
  /// In en, this message translates to:
  /// **'No text found in this file.'**
  String get ocrEmpty;

  /// No description provided for @ocrBusy.
  ///
  /// In en, this message translates to:
  /// **'OCR is already running.'**
  String get ocrBusy;

  /// No description provided for @ocrRecognizedText.
  ///
  /// In en, this message translates to:
  /// **'Recognized text'**
  String get ocrRecognizedText;

  /// No description provided for @ocrTagsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get ocrTagsLabel;

  /// No description provided for @ocrTagFieldHint.
  ///
  /// In en, this message translates to:
  /// **'Add a tag'**
  String get ocrTagFieldHint;

  /// No description provided for @ocrTagAddTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add tag'**
  String get ocrTagAddTooltip;

  /// No description provided for @ocrRemoveTagSemantics.
  ///
  /// In en, this message translates to:
  /// **'Remove tag {tag}'**
  String ocrRemoveTagSemantics(String tag);

  /// No description provided for @ocrScanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get ocrScanAgain;

  /// No description provided for @ocrSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save tags on this phone.'**
  String get ocrSaveFailed;

  /// No description provided for @ocrSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get ocrSave;

  /// No description provided for @ocrSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone.'**
  String get ocrSaved;

  /// No description provided for @actionMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get actionMove;

  /// No description provided for @actionCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get actionCopy;

  /// No description provided for @actionShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get actionShare;

  /// No description provided for @actionOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get actionOpen;

  /// No description provided for @actionOpenWith.
  ///
  /// In en, this message translates to:
  /// **'Open with'**
  String get actionOpenWith;

  /// No description provided for @actionHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get actionHistory;

  /// No description provided for @actionFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get actionFavorite;

  /// No description provided for @actionHide.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get actionHide;

  /// No description provided for @actionCompress.
  ///
  /// In en, this message translates to:
  /// **'Compress'**
  String get actionCompress;

  /// No description provided for @actionSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get actionSelectAll;

  /// No description provided for @actionClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get actionClearAll;

  /// No description provided for @actionCloseSelection.
  ///
  /// In en, this message translates to:
  /// **'Close selection'**
  String get actionCloseSelection;

  /// No description provided for @actionUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get actionUnlock;

  /// No description provided for @actionGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get actionGo;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @actionClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get actionClear;

  /// No description provided for @selectionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectionCount(int count);

  /// No description provided for @commonVaultPath.
  ///
  /// In en, this message translates to:
  /// **'Vault / {path}'**
  String commonVaultPath(String path);

  /// No description provided for @libraryLocationPath.
  ///
  /// In en, this message translates to:
  /// **'Library / {path}'**
  String libraryLocationPath(String path);

  /// No description provided for @detailsCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get detailsCreated;

  /// No description provided for @sidebarQuickAccess.
  ///
  /// In en, this message translates to:
  /// **'QUICK ACCESS'**
  String get sidebarQuickAccess;

  /// No description provided for @favoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favoritesTitle;

  /// No description provided for @sidebarCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get sidebarCategories;

  /// No description provided for @hiddenItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get hiddenItemsTitle;

  /// No description provided for @storageTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storageTitle;

  /// No description provided for @sidebarRecentFolders.
  ///
  /// In en, this message translates to:
  /// **'Recent folders'**
  String get sidebarRecentFolders;

  /// No description provided for @hiddenItemShown.
  ///
  /// In en, this message translates to:
  /// **'{name} is back in the library.'**
  String hiddenItemShown(String name);

  /// No description provided for @hiddenUnhideFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore that item from Archive.'**
  String get hiddenUnhideFailed;

  /// No description provided for @hiddenEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive is empty'**
  String get hiddenEmptyTitle;

  /// No description provided for @hiddenEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Items you move to Archive from the library are listed here.'**
  String get hiddenEmptyBody;

  /// No description provided for @favoritesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get favoritesEmptyTitle;

  /// No description provided for @favoritesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Star files and folders to find them here.'**
  String get favoritesEmptyBody;

  /// No description provided for @hiddenUnhideButton.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get hiddenUnhideButton;

  /// No description provided for @hiddenItemSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get hiddenItemSubtitle;

  /// No description provided for @libraryHideFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Move to Archive'**
  String get libraryHideFromLibrary;

  /// No description provided for @historyOpFolderCreated.
  ///
  /// In en, this message translates to:
  /// **'Folder created'**
  String get historyOpFolderCreated;

  /// No description provided for @historyOpVersionAdded.
  ///
  /// In en, this message translates to:
  /// **'Version added'**
  String get historyOpVersionAdded;

  /// No description provided for @historyOpFileAdded.
  ///
  /// In en, this message translates to:
  /// **'File added'**
  String get historyOpFileAdded;

  /// No description provided for @historyOpAdded.
  ///
  /// In en, this message translates to:
  /// **'Added {name}'**
  String historyOpAdded(String name);

  /// No description provided for @historyOpRenamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed'**
  String get historyOpRenamed;

  /// No description provided for @historyOpRenamedTo.
  ///
  /// In en, this message translates to:
  /// **'Renamed to {name}'**
  String historyOpRenamedTo(String name);

  /// No description provided for @historyOpMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved'**
  String get historyOpMoved;

  /// No description provided for @historyOpMovedToTrashLower.
  ///
  /// In en, this message translates to:
  /// **'Moved to trash'**
  String get historyOpMovedToTrashLower;

  /// No description provided for @historyOpMovedToTrash.
  ///
  /// In en, this message translates to:
  /// **'Moved to Trash'**
  String get historyOpMovedToTrash;

  /// No description provided for @historyOpRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get historyOpRestored;

  /// No description provided for @historyOpRestoredFromTrash.
  ///
  /// In en, this message translates to:
  /// **'Restored from Trash'**
  String get historyOpRestoredFromTrash;

  /// No description provided for @historyOpPermanentlyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Permanently deleted'**
  String get historyOpPermanentlyDeleted;

  /// No description provided for @historyOpDeletedPermanently.
  ///
  /// In en, this message translates to:
  /// **'Deleted permanently'**
  String get historyOpDeletedPermanently;

  /// No description provided for @historyOpCreatedFolder.
  ///
  /// In en, this message translates to:
  /// **'Created folder'**
  String get historyOpCreatedFolder;

  /// No description provided for @historyOpImportedFile.
  ///
  /// In en, this message translates to:
  /// **'Imported file'**
  String get historyOpImportedFile;

  /// No description provided for @historyLoadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load history'**
  String get historyLoadFailedTitle;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No history yet'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Changes to this item will show up here.'**
  String get historyEmptyBody;

  /// No description provided for @favoriteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get favoriteRemove;

  /// No description provided for @favoriteAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get favoriteAdd;

  /// No description provided for @favoriteRemoveShort.
  ///
  /// In en, this message translates to:
  /// **'Remove favorite'**
  String get favoriteRemoveShort;

  /// No description provided for @libraryBrowseArchive.
  ///
  /// In en, this message translates to:
  /// **'Browse archive'**
  String get libraryBrowseArchive;

  /// No description provided for @batchRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Batch rename'**
  String get batchRenameTitle;

  /// No description provided for @batchSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} items selected'**
  String batchSelected(int count);

  /// No description provided for @batchPrefixLabel.
  ///
  /// In en, this message translates to:
  /// **'Prefix'**
  String get batchPrefixLabel;

  /// No description provided for @batchSuffixLabel.
  ///
  /// In en, this message translates to:
  /// **'Suffix'**
  String get batchSuffixLabel;

  /// No description provided for @batchAddNumbering.
  ///
  /// In en, this message translates to:
  /// **'Add numbering'**
  String get batchAddNumbering;

  /// No description provided for @batchStartAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Start at'**
  String get batchStartAtLabel;

  /// No description provided for @batchRenamedMany.
  ///
  /// In en, this message translates to:
  /// **'Renamed {count} items.'**
  String batchRenamedMany(int count);

  /// No description provided for @batchRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not rename those items.'**
  String get batchRenameFailed;

  /// No description provided for @movedCountToTrash.
  ///
  /// In en, this message translates to:
  /// **'Moved {count} items to Trash.'**
  String movedCountToTrash(int count);

  /// No description provided for @restoredCountItems.
  ///
  /// In en, this message translates to:
  /// **'Restored {count} items.'**
  String restoredCountItems(int count);

  /// No description provided for @hiddenFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Moved to Archive.'**
  String get hiddenFromLibrary;

  /// No description provided for @hiddenCountItems.
  ///
  /// In en, this message translates to:
  /// **'Moved {count} items to Archive.'**
  String hiddenCountItems(int count);

  /// No description provided for @libraryHideFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not move that item to Archive.'**
  String get libraryHideFailed;

  /// No description provided for @favoriteAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to favorites.'**
  String get favoriteAdded;

  /// No description provided for @favoriteRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from favorites.'**
  String get favoriteRemoved;

  /// No description provided for @favoriteUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update favorites.'**
  String get favoriteUpdateFailed;

  /// No description provided for @shareOutsideTitle.
  ///
  /// In en, this message translates to:
  /// **'Share outside Orbit?'**
  String get shareOutsideTitle;

  /// No description provided for @shareCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Share {count} files?'**
  String shareCountTitle(int count);

  /// No description provided for @shareCountOutsideTitle.
  ///
  /// In en, this message translates to:
  /// **'Share {count} files outside Orbit?'**
  String shareCountOutsideTitle(int count);

  /// No description provided for @openOutsideTitle.
  ///
  /// In en, this message translates to:
  /// **'Open outside Orbit?'**
  String get openOutsideTitle;

  /// No description provided for @outboundConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Orbit will decrypt a plaintext copy into a temporary folder so another app can read it. That plaintext leaves Orbit\'s encryption while it exists outside the vault.'**
  String get outboundConfirmBody;

  /// No description provided for @recentShareConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This decrypts a plaintext copy into Orbit temporary app storage where other apps can read it. The copy stays on this phone.'**
  String get recentShareConfirmBody;

  /// No description provided for @shareSelectFiles.
  ///
  /// In en, this message translates to:
  /// **'Select files to share.'**
  String get shareSelectFiles;

  /// No description provided for @shareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Sharing is not available right now.'**
  String get shareUnavailable;

  /// No description provided for @shareFilesFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not share those files.'**
  String get shareFilesFailed;

  /// No description provided for @openFileNoApp.
  ///
  /// In en, this message translates to:
  /// **'No app can open that file.'**
  String get openFileNoApp;

  /// No description provided for @openFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open that file.'**
  String get openFileFailed;

  /// No description provided for @shareFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not share that file.'**
  String get shareFileFailed;

  /// No description provided for @compressProgressSingle.
  ///
  /// In en, this message translates to:
  /// **'Compressing…'**
  String get compressProgressSingle;

  /// No description provided for @compressProgressMany.
  ///
  /// In en, this message translates to:
  /// **'Compressing {count} items…'**
  String compressProgressMany(int count);

  /// No description provided for @compressCreated.
  ///
  /// In en, this message translates to:
  /// **'Created {name}.'**
  String compressCreated(String name);

  /// No description provided for @compressFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the ZIP archive.'**
  String get compressFailed;

  /// No description provided for @libraryMovedToFolder.
  ///
  /// In en, this message translates to:
  /// **'Moved to {name}.'**
  String libraryMovedToFolder(String name);

  /// No description provided for @libraryMoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not move that item.'**
  String get libraryMoveFailed;

  /// No description provided for @libraryFolderUnavailable.
  ///
  /// In en, this message translates to:
  /// **'That folder is no longer available.'**
  String get libraryFolderUnavailable;

  /// No description provided for @pickerMoveToTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to'**
  String get pickerMoveToTitle;

  /// No description provided for @pickerCopyToTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy to'**
  String get pickerCopyToTitle;

  /// No description provided for @pickerMoveHere.
  ///
  /// In en, this message translates to:
  /// **'Move here'**
  String get pickerMoveHere;

  /// No description provided for @pickerCopyHere.
  ///
  /// In en, this message translates to:
  /// **'Copy here'**
  String get pickerCopyHere;

  /// No description provided for @pickerNoFolders.
  ///
  /// In en, this message translates to:
  /// **'No folders here'**
  String get pickerNoFolders;

  /// No description provided for @pickerLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load folders.'**
  String get pickerLoadFailed;

  /// No description provided for @pickerMovedOne.
  ///
  /// In en, this message translates to:
  /// **'Moved 1 item to {destination}.'**
  String pickerMovedOne(String destination);

  /// No description provided for @pickerMovedMany.
  ///
  /// In en, this message translates to:
  /// **'Moved {count} items to {destination}.'**
  String pickerMovedMany(int count, String destination);

  /// No description provided for @pickerCopiedOne.
  ///
  /// In en, this message translates to:
  /// **'Copied 1 item to {destination}.'**
  String pickerCopiedOne(String destination);

  /// No description provided for @pickerCopiedMany.
  ///
  /// In en, this message translates to:
  /// **'Copied {count} items to {destination}.'**
  String pickerCopiedMany(int count, String destination);

  /// No description provided for @pickerMoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not move those items.'**
  String get pickerMoveFailed;

  /// No description provided for @pickerCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy those items.'**
  String get pickerCopyFailed;

  /// No description provided for @archiveEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty archive'**
  String get archiveEmptyTitle;

  /// No description provided for @archiveEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'This ZIP file has no entries to extract.'**
  String get archiveEmptyBody;

  /// No description provided for @archiveExtractionComplete.
  ///
  /// In en, this message translates to:
  /// **'Extraction complete'**
  String get archiveExtractionComplete;

  /// No description provided for @archiveMoreErrors.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String archiveMoreErrors(int count);

  /// No description provided for @archiveOpenLibrary.
  ///
  /// In en, this message translates to:
  /// **'Open library'**
  String get archiveOpenLibrary;

  /// No description provided for @archiveOpenFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not open archive'**
  String get archiveOpenFailedTitle;

  /// No description provided for @archiveReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read this archive.'**
  String get archiveReadFailed;

  /// No description provided for @archiveExtractingProgress.
  ///
  /// In en, this message translates to:
  /// **'Extracting {done}/{total}'**
  String archiveExtractingProgress(int done, int total);

  /// No description provided for @archiveExtracting.
  ///
  /// In en, this message translates to:
  /// **'Extracting…'**
  String get archiveExtracting;

  /// No description provided for @archiveExtractAll.
  ///
  /// In en, this message translates to:
  /// **'Extract all'**
  String get archiveExtractAll;

  /// No description provided for @archiveEntriesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry} other{{count} entries}}'**
  String archiveEntriesCount(int count);

  /// No description provided for @archiveExtractedSummary.
  ///
  /// In en, this message translates to:
  /// **'Extracted {files} and {folders}.'**
  String archiveExtractedSummary(String files, String folders);

  /// No description provided for @archiveSkippedSummary.
  ///
  /// In en, this message translates to:
  /// **'Skipped {entries}.'**
  String archiveSkippedSummary(String entries);

  /// No description provided for @archiveMoreErrorsInline.
  ///
  /// In en, this message translates to:
  /// **' (+{count} more)'**
  String archiveMoreErrorsInline(int count);

  /// No description provided for @storageEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No storage used yet'**
  String get storageEmptyTitle;

  /// No description provided for @storageEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Files you add will show up here with sizes, folders, and duplicates.'**
  String get storageEmptyBody;

  /// No description provided for @storageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load storage details.'**
  String get storageLoadFailed;

  /// No description provided for @storageStoredInVault.
  ///
  /// In en, this message translates to:
  /// **'Stored in your vault'**
  String get storageStoredInVault;

  /// No description provided for @storageInTrash.
  ///
  /// In en, this message translates to:
  /// **'In Trash'**
  String get storageInTrash;

  /// No description provided for @storageInTrashSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Deleted files held until Trash is emptied.'**
  String get storageInTrashSubtitle;

  /// No description provided for @storageByCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get storageByCategory;

  /// No description provided for @storageByFolder.
  ///
  /// In en, this message translates to:
  /// **'By folder'**
  String get storageByFolder;

  /// No description provided for @storageNoLiveFolders.
  ///
  /// In en, this message translates to:
  /// **'No live folders yet.'**
  String get storageNoLiveFolders;

  /// No description provided for @storageVaultRoot.
  ///
  /// In en, this message translates to:
  /// **'Vault root'**
  String get storageVaultRoot;

  /// No description provided for @storageLargestFiles.
  ///
  /// In en, this message translates to:
  /// **'Largest files'**
  String get storageLargestFiles;

  /// No description provided for @storageNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No files yet.'**
  String get storageNoFiles;

  /// No description provided for @storageDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get storageDuplicates;

  /// No description provided for @storageNoDuplicates.
  ///
  /// In en, this message translates to:
  /// **'No duplicate files.'**
  String get storageNoDuplicates;

  /// No description provided for @storageCopiesEach.
  ///
  /// In en, this message translates to:
  /// **'{count} copies · {size} each'**
  String storageCopiesEach(int count, String size);

  /// No description provided for @storageReclaim.
  ///
  /// In en, this message translates to:
  /// **'Reclaim {size}'**
  String storageReclaim(String size);

  /// No description provided for @tagsRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename tag'**
  String get tagsRenameTitle;

  /// No description provided for @tagsTagNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Tag name'**
  String get tagsTagNameLabel;

  /// No description provided for @tagsNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Tag name cannot be empty.'**
  String get tagsNameEmpty;

  /// No description provided for @tagsRenamed.
  ///
  /// In en, this message translates to:
  /// **'Tag renamed.'**
  String get tagsRenamed;

  /// No description provided for @tagsNothingToRename.
  ///
  /// In en, this message translates to:
  /// **'Nothing to rename.'**
  String get tagsNothingToRename;

  /// No description provided for @tagsRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not rename that tag.'**
  String get tagsRenameFailed;

  /// No description provided for @tagsDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete tag?'**
  String get tagsDeleteConfirmTitle;

  /// No description provided for @tagsDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Remove this tag from {files}? The files stay in your vault.'**
  String tagsDeleteConfirmBody(String files);

  /// No description provided for @tagsDeleted.
  ///
  /// In en, this message translates to:
  /// **'Tag deleted.'**
  String get tagsDeleted;

  /// No description provided for @tagsDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete that tag.'**
  String get tagsDeleteFailed;

  /// No description provided for @tagsFilesSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Files tagged \"{tag}\"'**
  String tagsFilesSheetTitle(String tag);

  /// No description provided for @tagsFilesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load files for this tag.'**
  String get tagsFilesLoadFailed;

  /// No description provided for @tagsFilesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No files found for this tag.'**
  String get tagsFilesEmpty;

  /// No description provided for @tagsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search tags'**
  String get tagsSearchHint;

  /// No description provided for @tagsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load tags.'**
  String get tagsLoadFailed;

  /// No description provided for @tagsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No tags yet'**
  String get tagsEmptyTitle;

  /// No description provided for @tagsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Tags created by OCR or added to files show up here.'**
  String get tagsEmptyBody;

  /// No description provided for @tagsNoMatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'No matching tags'**
  String get tagsNoMatchesTitle;

  /// No description provided for @tagsNoMatchesBody.
  ///
  /// In en, this message translates to:
  /// **'Try a shorter search.'**
  String get tagsNoMatchesBody;

  /// No description provided for @tagsDeleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete tag'**
  String get tagsDeleteTooltip;

  /// No description provided for @searchThisFolder.
  ///
  /// In en, this message translates to:
  /// **'This folder'**
  String get searchThisFolder;

  /// No description provided for @searchDateAny.
  ///
  /// In en, this message translates to:
  /// **'Any date'**
  String get searchDateAny;

  /// No description provided for @searchDateWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get searchDateWeek;

  /// No description provided for @searchSizeAny.
  ///
  /// In en, this message translates to:
  /// **'Any size'**
  String get searchSizeAny;

  /// No description provided for @searchSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get searchSizeSmall;

  /// No description provided for @searchSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get searchSizeLarge;

  /// No description provided for @searchResultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 result} other{{count} results}}'**
  String searchResultsCount(int count);

  /// No description provided for @searchFirstResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Showing first 200 results'**
  String get searchFirstResultsHint;

  /// No description provided for @trashEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get trashEmptyAction;

  /// No description provided for @trashEmptyConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty trash?'**
  String get trashEmptyConfirmTitle;

  /// No description provided for @trashEmptyConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete {items}? This cannot be undone.'**
  String trashEmptyConfirmBody(String items);

  /// No description provided for @trashPurgeSelectedBody.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete {count} items? This cannot be undone.'**
  String trashPurgeSelectedBody(int count);

  /// No description provided for @trashEmptied.
  ///
  /// In en, this message translates to:
  /// **'Trash emptied.'**
  String get trashEmptied;

  /// No description provided for @trashEmptyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not empty Trash.'**
  String get trashEmptyFailed;

  /// No description provided for @trashDeletedCount.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} items.'**
  String trashDeletedCount(int count);

  /// No description provided for @viewerActionsSyncNote.
  ///
  /// In en, this message translates to:
  /// **'Changes sync to your encrypted vault.'**
  String get viewerActionsSyncNote;

  /// No description provided for @viewerDetailsFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get viewerDetailsFormat;

  /// No description provided for @viewerDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get viewerDetailsUnavailable;

  /// No description provided for @viewerDetailsReading.
  ///
  /// In en, this message translates to:
  /// **'Reading…'**
  String get viewerDetailsReading;

  /// No description provided for @viewerDetailsDimensions.
  ///
  /// In en, this message translates to:
  /// **'Dimensions'**
  String get viewerDetailsDimensions;

  /// No description provided for @viewerSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Viewer settings'**
  String get viewerSettingsTitle;

  /// No description provided for @viewerThumbnailSemantics.
  ///
  /// In en, this message translates to:
  /// **'Show image {current} of {total}, {name}'**
  String viewerThumbnailSemantics(int current, int total, String name);

  /// No description provided for @viewerSettingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Viewer settings'**
  String get viewerSettingsTooltip;

  /// No description provided for @viewerFilmstripTitle.
  ///
  /// In en, this message translates to:
  /// **'Thumbnail strip'**
  String get viewerFilmstripTitle;

  /// No description provided for @viewerFilmstripBody.
  ///
  /// In en, this message translates to:
  /// **'Show nearby thumbnails above the actions.'**
  String get viewerFilmstripBody;

  /// No description provided for @viewerAutoplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Autoplay videos'**
  String get viewerAutoplayTitle;

  /// No description provided for @viewerAutoplayBody.
  ///
  /// In en, this message translates to:
  /// **'Start videos as soon as they open.'**
  String get viewerAutoplayBody;

  /// No description provided for @viewerLoopTitle.
  ///
  /// In en, this message translates to:
  /// **'Loop videos'**
  String get viewerLoopTitle;

  /// No description provided for @viewerLoopBody.
  ///
  /// In en, this message translates to:
  /// **'Restart a video when it ends.'**
  String get viewerLoopBody;

  /// No description provided for @viewerSettingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save viewer settings.'**
  String get viewerSettingsSaveFailed;

  /// No description provided for @viewerFileStillSafeInVault.
  ///
  /// In en, this message translates to:
  /// **'The file is still safe in your vault.'**
  String get viewerFileStillSafeInVault;

  /// No description provided for @viewerNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get viewerNoMatches;

  /// No description provided for @findPreviousMatch.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get findPreviousMatch;

  /// No description provided for @findNextMatch.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get findNextMatch;

  /// No description provided for @viewerRotateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get viewerRotateTooltip;

  /// No description provided for @viewerMoreTooltip.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get viewerMoreTooltip;

  /// No description provided for @viewerOpenAsPlaintextTitle.
  ///
  /// In en, this message translates to:
  /// **'Open as plaintext?'**
  String get viewerOpenAsPlaintextTitle;

  /// No description provided for @viewerShareAsPlaintextTitle.
  ///
  /// In en, this message translates to:
  /// **'Share as plaintext?'**
  String get viewerShareAsPlaintextTitle;

  /// No description provided for @viewerPlaintextDialogBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be decrypted to a temporary plaintext copy in orbit-tmp so another app can use it.'**
  String viewerPlaintextDialogBody(String name);

  /// No description provided for @documentDecreaseTextSize.
  ///
  /// In en, this message translates to:
  /// **'Decrease text size'**
  String get documentDecreaseTextSize;

  /// No description provided for @documentIncreaseTextSize.
  ///
  /// In en, this message translates to:
  /// **'Increase text size'**
  String get documentIncreaseTextSize;

  /// No description provided for @documentResetTextSize.
  ///
  /// In en, this message translates to:
  /// **'Reset text size'**
  String get documentResetTextSize;

  /// No description provided for @documentFindInDocument.
  ///
  /// In en, this message translates to:
  /// **'Find in document'**
  String get documentFindInDocument;

  /// No description provided for @documentCloseFind.
  ///
  /// In en, this message translates to:
  /// **'Close find'**
  String get documentCloseFind;

  /// No description provided for @pdfOnlyWebEmailLinks.
  ///
  /// In en, this message translates to:
  /// **'Only web and email links can be opened.'**
  String get pdfOnlyWebEmailLinks;

  /// No description provided for @pdfOpenExternalLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Open external link?'**
  String get pdfOpenExternalLinkTitle;

  /// No description provided for @pdfOpenLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open link.'**
  String get pdfOpenLinkFailed;

  /// No description provided for @pdfOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get pdfOutline;

  /// No description provided for @pdfCloseOutline.
  ///
  /// In en, this message translates to:
  /// **'Close outline'**
  String get pdfCloseOutline;

  /// No description provided for @pdfUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get pdfUntitled;

  /// No description provided for @pdfSearchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Type to search this document'**
  String get pdfSearchPrompt;

  /// No description provided for @pdfSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching...'**
  String get pdfSearching;

  /// No description provided for @pdfSearchingFound.
  ///
  /// In en, this message translates to:
  /// **'Searching... {count} found'**
  String pdfSearchingFound(int count);

  /// No description provided for @pdfOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening PDF'**
  String get pdfOpening;

  /// No description provided for @pdfOpenFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not open this PDF.'**
  String get pdfOpenFailedTitle;

  /// No description provided for @pdfPasswordNeededBody.
  ///
  /// In en, this message translates to:
  /// **'This PDF needs a password to open. The file is still safe in your vault.'**
  String get pdfPasswordNeededBody;

  /// No description provided for @pdfSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search in document'**
  String get pdfSearchHint;

  /// No description provided for @pdfCloseSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get pdfCloseSearch;

  /// No description provided for @pdfPreviousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get pdfPreviousPage;

  /// No description provided for @pdfNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get pdfNextPage;

  /// No description provided for @pdfGoToPage.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get pdfGoToPage;

  /// No description provided for @pdfPageIndicator.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {pages}'**
  String pdfPageIndicator(int page, int pages);

  /// No description provided for @pdfDayMode.
  ///
  /// In en, this message translates to:
  /// **'Day mode'**
  String get pdfDayMode;

  /// No description provided for @pdfNightMode.
  ///
  /// In en, this message translates to:
  /// **'Night mode'**
  String get pdfNightMode;

  /// No description provided for @pdfPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password required'**
  String get pdfPasswordRequired;

  /// No description provided for @pdfPasswordWrong.
  ///
  /// In en, this message translates to:
  /// **'That password did not work. Try again.'**
  String get pdfPasswordWrong;

  /// No description provided for @pdfPasswordProtected.
  ///
  /// In en, this message translates to:
  /// **'This PDF is password protected.'**
  String get pdfPasswordProtected;

  /// No description provided for @pdfShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get pdfShowPassword;

  /// No description provided for @pdfHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get pdfHidePassword;

  /// No description provided for @pdfPageRangeError.
  ///
  /// In en, this message translates to:
  /// **'Enter a page from 1 to {count}.'**
  String pdfPageRangeError(int count);

  /// No description provided for @pdfPageNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Page number'**
  String get pdfPageNumberLabel;

  /// No description provided for @mediaNoFurtherDetails.
  ///
  /// In en, this message translates to:
  /// **'No further details.'**
  String get mediaNoFurtherDetails;

  /// No description provided for @mediaPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Playback failed.'**
  String get mediaPlaybackFailed;

  /// No description provided for @mediaBackgroundStopped.
  ///
  /// In en, this message translates to:
  /// **'Background playback stopped'**
  String get mediaBackgroundStopped;

  /// No description provided for @mediaPlayingInBackground.
  ///
  /// In en, this message translates to:
  /// **'Playing in background'**
  String get mediaPlayingInBackground;

  /// No description provided for @mediaBackgroundUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Background playback unavailable'**
  String get mediaBackgroundUnavailable;

  /// No description provided for @mediaTracksTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio and subtitles'**
  String get mediaTracksTitle;

  /// No description provided for @mediaSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get mediaSubtitles;

  /// No description provided for @mediaTracksOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get mediaTracksOff;

  /// No description provided for @mediaNoEmbeddedTracks.
  ///
  /// In en, this message translates to:
  /// **'No embedded tracks.'**
  String get mediaNoEmbeddedTracks;

  /// No description provided for @mediaPlaybackDetails.
  ///
  /// In en, this message translates to:
  /// **'Playback details'**
  String get mediaPlaybackDetails;

  /// No description provided for @mediaOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening media'**
  String get mediaOpening;

  /// No description provided for @mediaCannotPlay.
  ///
  /// In en, this message translates to:
  /// **'This phone cannot play this file.'**
  String get mediaCannotPlay;

  /// No description provided for @mediaUnlockControls.
  ///
  /// In en, this message translates to:
  /// **'Unlock controls'**
  String get mediaUnlockControls;

  /// No description provided for @mediaLockControls.
  ///
  /// In en, this message translates to:
  /// **'Lock controls'**
  String get mediaLockControls;

  /// No description provided for @mediaBack10Seconds.
  ///
  /// In en, this message translates to:
  /// **'Back 10 seconds'**
  String get mediaBack10Seconds;

  /// No description provided for @mediaForward10Seconds.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get mediaForward10Seconds;

  /// No description provided for @mediaMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get mediaMute;

  /// No description provided for @mediaUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get mediaUnmute;

  /// No description provided for @mediaPictureInPicture.
  ///
  /// In en, this message translates to:
  /// **'Picture in picture'**
  String get mediaPictureInPicture;

  /// No description provided for @mediaExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen'**
  String get mediaExitFullscreen;

  /// No description provided for @mediaFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get mediaFullscreen;

  /// No description provided for @mediaReplay.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get mediaReplay;

  /// No description provided for @mediaPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get mediaPlay;

  /// No description provided for @mediaStopBackground.
  ///
  /// In en, this message translates to:
  /// **'Stop background playback'**
  String get mediaStopBackground;

  /// No description provided for @mediaPlayInBackground.
  ///
  /// In en, this message translates to:
  /// **'Play in background'**
  String get mediaPlayInBackground;

  /// No description provided for @mediaPlaybackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get mediaPlaybackSpeed;

  /// No description provided for @mediaFitContain.
  ///
  /// In en, this message translates to:
  /// **'Contain'**
  String get mediaFitContain;

  /// No description provided for @mediaFitCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get mediaFitCover;

  /// No description provided for @mediaFitFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get mediaFitFill;

  /// No description provided for @mediaFitHint.
  ///
  /// In en, this message translates to:
  /// **'Fit: {fit}'**
  String mediaFitHint(String fit);

  /// No description provided for @mediaVideoFitTooltip.
  ///
  /// In en, this message translates to:
  /// **'Video fit: {fit}'**
  String mediaVideoFitTooltip(String fit);

  /// No description provided for @mediaVolumeHint.
  ///
  /// In en, this message translates to:
  /// **'Volume {percent}%'**
  String mediaVolumeHint(int percent);

  /// No description provided for @mediaBrightnessHint.
  ///
  /// In en, this message translates to:
  /// **'Brightness {percent}%'**
  String mediaBrightnessHint(int percent);

  /// No description provided for @mediaOrientationTooltip.
  ///
  /// In en, this message translates to:
  /// **'Screen orientation'**
  String get mediaOrientationTooltip;

  /// No description provided for @mediaOrientationAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto rotate'**
  String get mediaOrientationAuto;

  /// No description provided for @mediaOrientationPortrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get mediaOrientationPortrait;

  /// No description provided for @mediaOrientationLandscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get mediaOrientationLandscape;

  /// No description provided for @mediaOrientationHint.
  ///
  /// In en, this message translates to:
  /// **'Orientation: {mode}'**
  String mediaOrientationHint(String mode);

  /// No description provided for @lockUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock Orbit'**
  String get lockUnlockTitle;

  /// No description provided for @lockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Orbit is locked'**
  String get lockSubtitle;

  /// No description provided for @lockDescription.
  ///
  /// In en, this message translates to:
  /// **'Verify your screen lock to open your vault.'**
  String get lockDescription;

  /// No description provided for @lockScreenBody.
  ///
  /// In en, this message translates to:
  /// **'Verify your screen lock to access your vault.'**
  String get lockScreenBody;

  /// No description provided for @lockAuthCanceled.
  ///
  /// In en, this message translates to:
  /// **'Authentication canceled. Try again.'**
  String get lockAuthCanceled;

  /// No description provided for @settingsAppLockSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save app lock settings.'**
  String get settingsAppLockSaveFailed;

  /// No description provided for @settingsAppLockNoScreenLock.
  ///
  /// In en, this message translates to:
  /// **'Set a screen lock on your phone first.'**
  String get settingsAppLockNoScreenLock;

  /// No description provided for @settingsAppLockEnableTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable app lock'**
  String get settingsAppLockEnableTitle;

  /// No description provided for @settingsAppLockConfirmSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm your screen lock'**
  String get settingsAppLockConfirmSubtitle;

  /// No description provided for @settingsAppLockConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'Orbit will require your screen lock to open.'**
  String get settingsAppLockConfirmDescription;

  /// No description provided for @settingsAppLockVerifyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not verify your screen lock.'**
  String get settingsAppLockVerifyFailed;

  /// No description provided for @settingsAppLockTitle.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get settingsAppLockTitle;

  /// No description provided for @settingsAppLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Require your screen lock to open Orbit'**
  String get settingsAppLockSubtitle;

  /// No description provided for @settingsBlockScreenshotsTitle.
  ///
  /// In en, this message translates to:
  /// **'Block screenshots'**
  String get settingsBlockScreenshotsTitle;

  /// No description provided for @settingsBlockScreenshotsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide Orbit in screenshots and recent apps'**
  String get settingsBlockScreenshotsSubtitle;

  /// No description provided for @settingsLockAfter.
  ///
  /// In en, this message translates to:
  /// **'Lock after'**
  String get settingsLockAfter;

  /// No description provided for @settingsLockImmediately.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get settingsLockImmediately;

  /// No description provided for @settingsLockOneMinute.
  ///
  /// In en, this message translates to:
  /// **'1 minute'**
  String get settingsLockOneMinute;

  /// No description provided for @settingsLockFiveMinutes.
  ///
  /// In en, this message translates to:
  /// **'5 minutes'**
  String get settingsLockFiveMinutes;

  /// No description provided for @settingsDataPrivacySection.
  ///
  /// In en, this message translates to:
  /// **'Data & privacy'**
  String get settingsDataPrivacySection;

  /// No description provided for @settingsColorSchemeLabel.
  ///
  /// In en, this message translates to:
  /// **'Color scheme'**
  String get settingsColorSchemeLabel;

  /// No description provided for @settingsAccentLabel.
  ///
  /// In en, this message translates to:
  /// **'Accent'**
  String get settingsAccentLabel;

  /// No description provided for @settingsAccentOrbitBlue.
  ///
  /// In en, this message translates to:
  /// **'Orbit blue'**
  String get settingsAccentOrbitBlue;

  /// No description provided for @settingsAccentDynamic.
  ///
  /// In en, this message translates to:
  /// **'Dynamic'**
  String get settingsAccentDynamic;

  /// No description provided for @settingsOpenSourceSection.
  ///
  /// In en, this message translates to:
  /// **'Open source & legal'**
  String get settingsOpenSourceSection;

  /// No description provided for @settingsSecurityLockOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get settingsSecurityLockOn;

  /// No description provided for @settingsSecurityLockOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsSecurityLockOff;

  /// No description provided for @settingsBackupStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Telegram'**
  String get settingsBackupStatusConnected;

  /// No description provided for @settingsBackupStatusWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get settingsBackupStatusWifi;

  /// No description provided for @settingsBackupStatusLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get settingsBackupStatusLocal;

  /// No description provided for @settingsOcrShortSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Recognize text in photos and PDFs on this phone. Nothing leaves your device.'**
  String get settingsOcrShortSubtitle;

  /// No description provided for @settingsVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsVersionLabel(String version);

  /// No description provided for @librarySortTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get librarySortTooltip;

  /// No description provided for @librarySortDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get librarySortDate;

  /// No description provided for @librarySortAscending.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get librarySortAscending;

  /// No description provided for @librarySortDescending.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get librarySortDescending;

  /// No description provided for @librarySortFoldersFirst.
  ///
  /// In en, this message translates to:
  /// **'Folders first'**
  String get librarySortFoldersFirst;

  /// No description provided for @libraryFilterTooltip.
  ///
  /// In en, this message translates to:
  /// **'Filter by type'**
  String get libraryFilterTooltip;

  /// No description provided for @libraryDragToMoveHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to a folder to move'**
  String get libraryDragToMoveHint;

  /// No description provided for @shareFoldersUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Folders cannot be shared.'**
  String get shareFoldersUnsupported;

  /// No description provided for @shareLimitExceeded.
  ///
  /// In en, this message translates to:
  /// **'You can share up to 50 files at a time.'**
  String get shareLimitExceeded;

  /// No description provided for @shareOrbitFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Share Orbit files'**
  String get shareOrbitFilesTitle;

  /// No description provided for @sharePrepareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare that file to share.'**
  String get sharePrepareFailed;

  /// No description provided for @trashDeletedOn.
  ///
  /// In en, this message translates to:
  /// **'Deleted {date}'**
  String trashDeletedOn(String date);

  /// No description provided for @homeFoldersTitle.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get homeFoldersTitle;

  /// No description provided for @welcomeSlide2Title.
  ///
  /// In en, this message translates to:
  /// **'Your cloud. Zero middlemen.'**
  String get welcomeSlide2Title;

  /// No description provided for @welcomeSlide2Body.
  ///
  /// In en, this message translates to:
  /// **'Files live in your own private Telegram channel, encrypted before they ever leave your phone.'**
  String get welcomeSlide2Body;

  /// No description provided for @welcomeSlide3Title.
  ///
  /// In en, this message translates to:
  /// **'Only you hold the key'**
  String get welcomeSlide3Title;

  /// No description provided for @welcomeSlide3Body.
  ///
  /// In en, this message translates to:
  /// **'Save your 24 words once to open your vault on any phone. Nobody else can reset them.'**
  String get welcomeSlide3Body;

  /// No description provided for @welcomeSlideIndicator.
  ///
  /// In en, this message translates to:
  /// **'Slide {current} of {total}'**
  String welcomeSlideIndicator(int current, int total);

  /// No description provided for @transfersSummaryLive.
  ///
  /// In en, this message translates to:
  /// **'{active}/{total} live'**
  String transfersSummaryLive(int active, int total);

  /// No description provided for @transfersSummaryQueued.
  ///
  /// In en, this message translates to:
  /// **'{count} queued'**
  String transfersSummaryQueued(int count);

  /// No description provided for @transfersSummaryIssue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 issue} other{{count} issues}}'**
  String transfersSummaryIssue(int count);

  /// No description provided for @transfersSummaryDone.
  ///
  /// In en, this message translates to:
  /// **'{count} done'**
  String transfersSummaryDone(int count);

  /// No description provided for @tabMedia.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get tabMedia;

  /// No description provided for @mediaNotAdded.
  ///
  /// In en, this message translates to:
  /// **'Not added'**
  String get mediaNotAdded;

  /// No description provided for @mediaTimeLeft.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String mediaTimeLeft(String time);

  /// No description provided for @mediaNotInChannels.
  ///
  /// In en, this message translates to:
  /// **'Not in your channels'**
  String get mediaNotInChannels;

  /// No description provided for @mediaVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get mediaVersions;

  /// No description provided for @mediaSeason.
  ///
  /// In en, this message translates to:
  /// **'Season {number}'**
  String mediaSeason(int number);

  /// No description provided for @mediaChannels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get mediaChannels;

  /// No description provided for @mediaKindMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get mediaKindMovies;

  /// No description provided for @mediaKindTv.
  ///
  /// In en, this message translates to:
  /// **'TV shows'**
  String get mediaKindTv;

  /// No description provided for @mediaAddChannel.
  ///
  /// In en, this message translates to:
  /// **'Add channel or group'**
  String get mediaAddChannel;

  /// No description provided for @mediaRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get mediaRemove;

  /// No description provided for @mediaRemoveChannelTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this channel?'**
  String get mediaRemoveChannelTitle;

  /// No description provided for @mediaRemoveChannelBody.
  ///
  /// In en, this message translates to:
  /// **'Its titles leave your Media library. Nothing changes in Telegram.'**
  String get mediaRemoveChannelBody;

  /// No description provided for @mediaFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count} videos'**
  String mediaFileCount(int count);

  /// No description provided for @mediaTelegramProblem.
  ///
  /// In en, this message translates to:
  /// **'Could not read from Telegram. Showing what was saved. Pull down to try again.'**
  String get mediaTelegramProblem;

  /// No description provided for @mediaNeedToken.
  ///
  /// In en, this message translates to:
  /// **'Posters and titles need a TMDB key. Open Media settings and choose TMDB key to add yours.'**
  String get mediaNeedToken;

  /// No description provided for @mediaBadToken.
  ///
  /// In en, this message translates to:
  /// **'TMDB rejected the key. Tap the key icon to enter it again.'**
  String get mediaBadToken;

  /// No description provided for @mediaOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not reach TMDB. Showing what was saved. Pull down to try again.'**
  String get mediaOffline;

  /// No description provided for @mediaTokenTitle.
  ///
  /// In en, this message translates to:
  /// **'TMDB key'**
  String get mediaTokenTitle;

  /// No description provided for @mediaTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'API key or read access token'**
  String get mediaTokenLabel;

  /// No description provided for @mediaCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get mediaCancel;

  /// No description provided for @mediaSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get mediaSave;

  /// No description provided for @mediaEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No channels yet'**
  String get mediaEmptyTitle;

  /// No description provided for @mediaEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Pick a channel or group you have joined to build your library.'**
  String get mediaEmptyBody;

  /// No description provided for @mediaTrendingMovies.
  ///
  /// In en, this message translates to:
  /// **'Trending Movies'**
  String get mediaTrendingMovies;

  /// No description provided for @mediaTrendingSeries.
  ///
  /// In en, this message translates to:
  /// **'Trending Series'**
  String get mediaTrendingSeries;

  /// No description provided for @mediaPopularMovies.
  ///
  /// In en, this message translates to:
  /// **'Popular Movies'**
  String get mediaPopularMovies;

  /// No description provided for @mediaPopularSeries.
  ///
  /// In en, this message translates to:
  /// **'Popular Series'**
  String get mediaPopularSeries;

  /// No description provided for @mediaRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get mediaRecentlyAdded;

  /// No description provided for @mediaFixMatch.
  ///
  /// In en, this message translates to:
  /// **'Fix match'**
  String get mediaFixMatch;

  /// No description provided for @mediaSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search by title'**
  String get mediaSearchTitle;

  /// No description provided for @mediaNoResults.
  ///
  /// In en, this message translates to:
  /// **'Nothing found. Try fewer words.'**
  String get mediaNoResults;

  /// No description provided for @mediaNeedEpisode.
  ///
  /// In en, this message translates to:
  /// **'Enter the season and episode first.'**
  String get mediaNeedEpisode;

  /// No description provided for @mediaSeasonField.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get mediaSeasonField;

  /// No description provided for @mediaEpisodeField.
  ///
  /// In en, this message translates to:
  /// **'Episode'**
  String get mediaEpisodeField;

  /// No description provided for @mediaNextEpisode.
  ///
  /// In en, this message translates to:
  /// **'Next episode'**
  String get mediaNextEpisode;

  /// No description provided for @mediaNextIn.
  ///
  /// In en, this message translates to:
  /// **'Next episode in {seconds}s'**
  String mediaNextIn(int seconds);

  /// No description provided for @mediaUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get mediaUpNext;

  /// No description provided for @mediaWatched.
  ///
  /// In en, this message translates to:
  /// **'Watched'**
  String get mediaWatched;

  /// No description provided for @mediaMarkWatched.
  ///
  /// In en, this message translates to:
  /// **'Mark as watched'**
  String get mediaMarkWatched;

  /// No description provided for @mediaMarkUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Mark as not watched'**
  String get mediaMarkUnwatched;

  /// No description provided for @mediaSearch.
  ///
  /// In en, this message translates to:
  /// **'Search movies and shows'**
  String get mediaSearch;

  /// No description provided for @mediaSearchPublic.
  ///
  /// In en, this message translates to:
  /// **'Search public channels'**
  String get mediaSearchPublic;

  /// No description provided for @mediaYourFiles.
  ///
  /// In en, this message translates to:
  /// **'Your files'**
  String get mediaYourFiles;

  /// No description provided for @mediaInChannels.
  ///
  /// In en, this message translates to:
  /// **'In your channels'**
  String get mediaInChannels;

  /// No description provided for @mediaForReview.
  ///
  /// In en, this message translates to:
  /// **'For review'**
  String get mediaForReview;

  /// No description provided for @mediaSubtitleDelay.
  ///
  /// In en, this message translates to:
  /// **'Subtitle delay'**
  String get mediaSubtitleDelay;

  /// No description provided for @mediaSubtitleSize.
  ///
  /// In en, this message translates to:
  /// **'Subtitle size'**
  String get mediaSubtitleSize;

  /// No description provided for @mediaSubtitlePosition.
  ///
  /// In en, this message translates to:
  /// **'Subtitle height'**
  String get mediaSubtitlePosition;

  /// No description provided for @mediaStepLess.
  ///
  /// In en, this message translates to:
  /// **'Less: {setting}'**
  String mediaStepLess(String setting);

  /// No description provided for @mediaStepMore.
  ///
  /// In en, this message translates to:
  /// **'More: {setting}'**
  String mediaStepMore(String setting);

  /// No description provided for @mediaFindSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Find more subtitles'**
  String get mediaFindSubtitles;

  /// No description provided for @mediaSubtitlesNone.
  ///
  /// In en, this message translates to:
  /// **'No subtitles were found for this title.'**
  String get mediaSubtitlesNone;

  /// No description provided for @mediaSubtitlesFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load those subtitles.'**
  String get mediaSubtitlesFailed;

  /// No description provided for @mediaSkipIntro.
  ///
  /// In en, this message translates to:
  /// **'Skip intro'**
  String get mediaSkipIntro;

  /// No description provided for @mediaSkipRecap.
  ///
  /// In en, this message translates to:
  /// **'Skip recap'**
  String get mediaSkipRecap;

  /// No description provided for @mediaCast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get mediaCast;

  /// No description provided for @mediaTrailers.
  ///
  /// In en, this message translates to:
  /// **'Trailers'**
  String get mediaTrailers;

  /// No description provided for @mediaMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String mediaMinutes(int minutes);

  /// No description provided for @simklIntro.
  ///
  /// In en, this message translates to:
  /// **'Simkl keeps your watched list in one place. Create a free app at simkl.com/settings/developer, choose the type for TV, devices and command line, and paste its client ID here.'**
  String get simklIntro;

  /// No description provided for @simklClientId.
  ///
  /// In en, this message translates to:
  /// **'Client ID'**
  String get simklClientId;

  /// No description provided for @simklConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get simklConnect;

  /// No description provided for @simklEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Enter this code at simkl.com/pin. This page finishes by itself once you do.'**
  String get simklEnterCode;

  /// No description provided for @simklOpenPage.
  ///
  /// In en, this message translates to:
  /// **'Open simkl.com'**
  String get simklOpenPage;

  /// No description provided for @simklConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to Simkl'**
  String get simklConnected;

  /// No description provided for @simklHow.
  ///
  /// In en, this message translates to:
  /// **'Marks you make here are sent to Simkl, and what you watched elsewhere is marked here each time Media refreshes. Removing a mark at Simkl does not remove it here.'**
  String get simklHow;

  /// No description provided for @simklSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get simklSyncNow;

  /// No description provided for @simklDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get simklDisconnect;

  /// No description provided for @simklSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced. New watched marks: {count}'**
  String simklSynced(int count);

  /// No description provided for @simklFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach Simkl. Try again.'**
  String get simklFailed;

  /// No description provided for @simklBadClient.
  ///
  /// In en, this message translates to:
  /// **'Simkl did not accept that client ID. Check it and that the app type is TV, devices and command line.'**
  String get simklBadClient;

  /// No description provided for @simklCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'That code ran out. Connect again for a new one.'**
  String get simklCodeExpired;

  /// No description provided for @simklAttribution.
  ///
  /// In en, this message translates to:
  /// **'Watched history syncs with Simkl.'**
  String get simklAttribution;

  /// No description provided for @mediaSync.
  ///
  /// In en, this message translates to:
  /// **'Watched list sync'**
  String get mediaSync;

  /// No description provided for @traktIntro.
  ///
  /// In en, this message translates to:
  /// **'Trakt keeps your watched list in one place. Create a free API app at app.trakt.tv/settings/apps and paste its client ID here. Add the client secret too if Trakt asks for it.'**
  String get traktIntro;

  /// No description provided for @traktSecret.
  ///
  /// In en, this message translates to:
  /// **'Client secret (optional)'**
  String get traktSecret;

  /// No description provided for @traktEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Enter this code on the Trakt page below. This page finishes by itself once you do.'**
  String get traktEnterCode;

  /// No description provided for @traktOpenPage.
  ///
  /// In en, this message translates to:
  /// **'Open Trakt'**
  String get traktOpenPage;

  /// No description provided for @traktConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to Trakt'**
  String get traktConnected;

  /// No description provided for @traktHow.
  ///
  /// In en, this message translates to:
  /// **'Marks you make here are sent to Trakt, and what you watched elsewhere is marked here each time Media refreshes. Removing a mark at Trakt does not remove it here.'**
  String get traktHow;

  /// No description provided for @traktFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach Trakt. Try again.'**
  String get traktFailed;

  /// No description provided for @traktBadClient.
  ///
  /// In en, this message translates to:
  /// **'Trakt did not accept those app details. Check the client ID, and add the client secret if you left it out.'**
  String get traktBadClient;

  /// No description provided for @traktAttribution.
  ///
  /// In en, this message translates to:
  /// **'Orbit Media uses Trakt but is not endorsed or certified by Trakt.'**
  String get traktAttribution;

  /// No description provided for @mdblistIntro.
  ///
  /// In en, this message translates to:
  /// **'MDBList keeps your watched list and adds ratings from IMDb, Rotten Tomatoes and others to title pages. Copy your free API key from Preferences, then API, at mdblist.com and paste it here.'**
  String get mdblistIntro;

  /// No description provided for @mdblistKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get mdblistKey;

  /// No description provided for @mdblistConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to MDBList'**
  String get mdblistConnected;

  /// No description provided for @mdblistHow.
  ///
  /// In en, this message translates to:
  /// **'Marks you make here are sent to MDBList, and what you watched elsewhere is marked here each time Media refreshes. Removing a mark at MDBList does not remove it here. Title pages show ratings from other sites.'**
  String get mdblistHow;

  /// No description provided for @mdblistFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach MDBList. Try again.'**
  String get mdblistFailed;

  /// No description provided for @mdblistBadKey.
  ///
  /// In en, this message translates to:
  /// **'MDBList did not accept that API key. Check it and try again.'**
  String get mdblistBadKey;

  /// No description provided for @mdblistAttribution.
  ///
  /// In en, this message translates to:
  /// **'Data via MDBList'**
  String get mdblistAttribution;

  /// No description provided for @musicTitle.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get musicTitle;

  /// No description provided for @musicSources.
  ///
  /// In en, this message translates to:
  /// **'Music channels'**
  String get musicSources;

  /// No description provided for @musicEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a channel or group that posts songs to start your music library.'**
  String get musicEmpty;

  /// No description provided for @musicSongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get musicSongs;

  /// No description provided for @musicAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get musicAlbums;

  /// No description provided for @musicArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get musicArtists;

  /// No description provided for @musicLiked.
  ///
  /// In en, this message translates to:
  /// **'Liked'**
  String get musicLiked;

  /// No description provided for @musicShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get musicShuffle;

  /// No description provided for @musicPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get musicPlay;

  /// No description provided for @musicPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get musicPause;

  /// No description provided for @musicNext.
  ///
  /// In en, this message translates to:
  /// **'Next song'**
  String get musicNext;

  /// No description provided for @musicPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous song'**
  String get musicPrevious;

  /// No description provided for @musicRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get musicRepeat;

  /// No description provided for @musicLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get musicLike;

  /// No description provided for @musicUnlike.
  ///
  /// In en, this message translates to:
  /// **'Remove like'**
  String get musicUnlike;

  /// No description provided for @musicUnknownArtist.
  ///
  /// In en, this message translates to:
  /// **'Unknown artist'**
  String get musicUnknownArtist;

  /// No description provided for @musicSongCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}}'**
  String musicSongCount(int count);

  /// No description provided for @musicSearch.
  ///
  /// In en, this message translates to:
  /// **'Search songs'**
  String get musicSearch;

  /// No description provided for @musicNoSongs.
  ///
  /// In en, this message translates to:
  /// **'No songs here yet.'**
  String get musicNoSongs;

  /// No description provided for @musicCannotPlay.
  ///
  /// In en, this message translates to:
  /// **'This song could not be played.'**
  String get musicCannotPlay;

  /// No description provided for @musicRemoveSourceBody.
  ///
  /// In en, this message translates to:
  /// **'Its songs leave your music library. Nothing changes in Telegram.'**
  String get musicRemoveSourceBody;

  /// No description provided for @musicAttribution.
  ///
  /// In en, this message translates to:
  /// **'Album details from MusicBrainz and the Cover Art Archive'**
  String get musicAttribution;

  /// No description provided for @musicNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now Playing'**
  String get musicNowPlaying;

  /// No description provided for @musicQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get musicQueue;

  /// No description provided for @musicHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get musicHome;

  /// No description provided for @musicPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get musicPlaylists;

  /// No description provided for @musicYourMix.
  ///
  /// In en, this message translates to:
  /// **'Your\nMix'**
  String get musicYourMix;

  /// No description provided for @musicDailyMix.
  ///
  /// In en, this message translates to:
  /// **'DAILY MIX'**
  String get musicDailyMix;

  /// No description provided for @musicBasedOnHistory.
  ///
  /// In en, this message translates to:
  /// **'Based on History'**
  String get musicBasedOnHistory;

  /// No description provided for @musicSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get musicSeeAll;

  /// No description provided for @musicRecentlyPlayed.
  ///
  /// In en, this message translates to:
  /// **'Recently Played'**
  String get musicRecentlyPlayed;

  /// No description provided for @musicNewPlaylist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get musicNewPlaylist;

  /// No description provided for @musicPlaylistName.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get musicPlaylistName;

  /// No description provided for @musicCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get musicCreate;

  /// No description provided for @musicImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get musicImport;

  /// No description provided for @musicImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from Spotify or YouTube'**
  String get musicImportTitle;

  /// No description provided for @musicImportBody.
  ///
  /// In en, this message translates to:
  /// **'Paste a playlist link. Songs you already have in your music channels are added to a new playlist.'**
  String get musicImportBody;

  /// No description provided for @musicImportHint.
  ///
  /// In en, this message translates to:
  /// **'Playlist link'**
  String get musicImportHint;

  /// No description provided for @musicImportBadLink.
  ///
  /// In en, this message translates to:
  /// **'That is not a Spotify or YouTube playlist link.'**
  String get musicImportBadLink;

  /// No description provided for @musicImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read that playlist. Check that it is public and try again.'**
  String get musicImportFailed;

  /// No description provided for @musicImportMissing.
  ///
  /// In en, this message translates to:
  /// **'Not in your library'**
  String get musicImportMissing;

  /// No description provided for @musicAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get musicAddToPlaylist;

  /// No description provided for @musicRemoveFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get musicRemoveFromPlaylist;

  /// No description provided for @musicRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get musicRename;

  /// No description provided for @musicDeletePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get musicDeletePlaylist;

  /// No description provided for @musicNoPlaylists.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet.'**
  String get musicNoPlaylists;

  /// No description provided for @musicLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get musicLyrics;

  /// No description provided for @musicNoLyrics.
  ///
  /// In en, this message translates to:
  /// **'No lyrics found for this song.'**
  String get musicNoLyrics;

  /// No description provided for @musicLyricsAttribution.
  ///
  /// In en, this message translates to:
  /// **'Lyrics from LRCLIB'**
  String get musicLyricsAttribution;

  /// No description provided for @musicDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get musicDone;

  /// No description provided for @musicImportResult.
  ///
  /// In en, this message translates to:
  /// **'Found {found} of {total} songs in your library'**
  String musicImportResult(int found, int total);

  /// No description provided for @musicAddedTo.
  ///
  /// In en, this message translates to:
  /// **'Added to {name}'**
  String musicAddedTo(String name);

  /// No description provided for @musicAlreadyIn.
  ///
  /// In en, this message translates to:
  /// **'Already in {name}'**
  String musicAlreadyIn(String name);

  /// No description provided for @musicReadingTags.
  ///
  /// In en, this message translates to:
  /// **'Reading song details: {done} of {total}'**
  String musicReadingTags(int done, int total);

  /// No description provided for @musicAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get musicAccounts;

  /// No description provided for @musicYtMusic.
  ///
  /// In en, this message translates to:
  /// **'YouTube Music'**
  String get musicYtMusic;

  /// No description provided for @musicYtBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to bring your YouTube Music playlists and liked songs into Orbit. They are matched to the songs in your music channels; nothing is played from YouTube.'**
  String get musicYtBody;

  /// No description provided for @musicYtPrivacy.
  ///
  /// In en, this message translates to:
  /// **'You sign in on Google\'s own page; Orbit never sees your password. The sign-in is kept encrypted on this phone and sent only to YouTube.'**
  String get musicYtPrivacy;

  /// No description provided for @musicYtConnect.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get musicYtConnect;

  /// No description provided for @musicYtConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get musicYtConnected;

  /// No description provided for @musicYtSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync Library Now'**
  String get musicYtSyncNow;

  /// No description provided for @musicYtDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get musicYtDisconnect;

  /// No description provided for @musicYtSignedOut.
  ///
  /// In en, this message translates to:
  /// **'YouTube Music signed you out. Sign in again.'**
  String get musicYtSignedOut;

  /// No description provided for @musicYtFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach YouTube Music. Try again.'**
  String get musicYtFailed;

  /// No description provided for @musicYtLiked.
  ///
  /// In en, this message translates to:
  /// **'Liked on YouTube Music'**
  String get musicYtLiked;

  /// No description provided for @musicYtSynced.
  ///
  /// In en, this message translates to:
  /// **'{playlists} playlists synced. {found} of {total} songs are in your library.'**
  String musicYtSynced(int playlists, int found, int total);

  /// No description provided for @musicFromYouTube.
  ///
  /// In en, this message translates to:
  /// **'From YouTube Music'**
  String get musicFromYouTube;

  /// No description provided for @musicStartRadio.
  ///
  /// In en, this message translates to:
  /// **'Start radio'**
  String get musicStartRadio;

  /// No description provided for @musicRadioFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start a radio for this song.'**
  String get musicRadioFailed;

  /// No description provided for @musicSyncNotification.
  ///
  /// In en, this message translates to:
  /// **'Orbit is syncing music'**
  String get musicSyncNotification;

  /// No description provided for @mediaContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get mediaContinueWatching;

  /// No description provided for @mediaSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get mediaSeeAll;

  /// No description provided for @mediaWatchlist.
  ///
  /// In en, this message translates to:
  /// **'Watchlist'**
  String get mediaWatchlist;

  /// No description provided for @mediaTrailer.
  ///
  /// In en, this message translates to:
  /// **'Trailer'**
  String get mediaTrailer;

  /// No description provided for @mediaMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get mediaMovie;

  /// No description provided for @mediaSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get mediaSeries;

  /// No description provided for @mediaSeriesTab.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get mediaSeriesTab;

  /// No description provided for @mediaNothingHere.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get mediaNothingHere;

  /// No description provided for @mediaContinueEpisode.
  ///
  /// In en, this message translates to:
  /// **'Continue S{season} E{episode}'**
  String mediaContinueEpisode(int season, int episode);

  /// No description provided for @mediaPlayEpisode.
  ///
  /// In en, this message translates to:
  /// **'Play S{season} E{episode}'**
  String mediaPlayEpisode(int season, int episode);

  /// No description provided for @liveTitle.
  ///
  /// In en, this message translates to:
  /// **'Live TV'**
  String get liveTitle;

  /// No description provided for @liveSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get liveSources;

  /// No description provided for @liveAddSource.
  ///
  /// In en, this message translates to:
  /// **'Add a source'**
  String get liveAddSource;

  /// No description provided for @liveEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add the link to an add-on manifest or a playlist, or choose a playlist file, to watch live channels here.'**
  String get liveEmpty;

  /// No description provided for @liveLinkLabel.
  ///
  /// In en, this message translates to:
  /// **'Manifest or playlist link'**
  String get liveLinkLabel;

  /// No description provided for @liveAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get liveAdd;

  /// No description provided for @liveChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get liveChooseFile;

  /// No description provided for @liveFileHint.
  ///
  /// In en, this message translates to:
  /// **'Files can be M3U playlists or JSON channel lists.'**
  String get liveFileHint;

  /// No description provided for @liveUnreadable.
  ///
  /// In en, this message translates to:
  /// **'That is not a manifest or playlist this app can read.'**
  String get liveUnreadable;

  /// No description provided for @liveNeedsLink.
  ///
  /// In en, this message translates to:
  /// **'That file is an add-on manifest. Paste the link it came from instead.'**
  String get liveNeedsLink;

  /// No description provided for @liveOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not reach that source. Check the link and your connection.'**
  String get liveOffline;

  /// No description provided for @liveNoStream.
  ///
  /// In en, this message translates to:
  /// **'This channel has no stream the app can play right now.'**
  String get liveNoStream;

  /// No description provided for @liveFavourites.
  ///
  /// In en, this message translates to:
  /// **'Favourites'**
  String get liveFavourites;

  /// No description provided for @liveAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get liveAll;

  /// No description provided for @liveMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get liveMore;

  /// No description provided for @liveChooseStream.
  ///
  /// In en, this message translates to:
  /// **'Choose a stream'**
  String get liveChooseStream;

  /// No description provided for @liveRefresh.
  ///
  /// In en, this message translates to:
  /// **'Read again'**
  String get liveRefresh;

  /// No description provided for @liveNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing here right now.'**
  String get liveNothing;

  /// No description provided for @liveSearch.
  ///
  /// In en, this message translates to:
  /// **'Search channels'**
  String get liveSearch;

  /// No description provided for @liveFavourite.
  ///
  /// In en, this message translates to:
  /// **'Favourite'**
  String get liveFavourite;

  /// No description provided for @liveChannelCount.
  ///
  /// In en, this message translates to:
  /// **'{count} channels'**
  String liveChannelCount(int count);

  /// No description provided for @liveCatalogCount.
  ///
  /// In en, this message translates to:
  /// **'{count} lists'**
  String liveCatalogCount(int count);

  /// No description provided for @liveStreamOf.
  ///
  /// In en, this message translates to:
  /// **'Stream {index} of {total}'**
  String liveStreamOf(int index, int total);

  /// No description provided for @liveNextStream.
  ///
  /// In en, this message translates to:
  /// **'Next stream'**
  String get liveNextStream;

  /// No description provided for @liveEverything.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get liveEverything;

  /// No description provided for @addonFindStreams.
  ///
  /// In en, this message translates to:
  /// **'Find streams'**
  String get addonFindStreams;

  /// No description provided for @addonNone.
  ///
  /// In en, this message translates to:
  /// **'No add-on has this yet.'**
  String get addonNone;

  /// No description provided for @addonNoAddons.
  ///
  /// In en, this message translates to:
  /// **'Add an add-on that finds movies and shows to stream what your channels don\'t have.'**
  String get addonNoAddons;

  /// No description provided for @addonManage.
  ///
  /// In en, this message translates to:
  /// **'Add-ons'**
  String get addonManage;

  /// No description provided for @addonOthers.
  ///
  /// In en, this message translates to:
  /// **'{count} torrent offers were left out; Orbit plays direct links only.'**
  String addonOthers(int count);

  /// No description provided for @addonNoId.
  ///
  /// In en, this message translates to:
  /// **'This title has no IMDb id, which add-ons need.'**
  String get addonNoId;

  /// No description provided for @addonDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get addonDownloaded;

  /// No description provided for @addonDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get addonDownload;

  /// No description provided for @downloadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloadsTitle;

  /// No description provided for @downloadsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing downloaded yet. Use the download button next to a stream.'**
  String get downloadsEmpty;

  /// No description provided for @downloadsNotification.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get downloadsNotification;

  /// No description provided for @downloadQueued.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get downloadQueued;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Stopped. Tap to carry on.'**
  String get downloadFailed;

  /// No description provided for @downloadNotAFile.
  ///
  /// In en, this message translates to:
  /// **'This stream comes in pieces and can\'t be kept. Try another one.'**
  String get downloadNotAFile;

  /// No description provided for @downloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Download started'**
  String get downloadStarted;

  /// No description provided for @downloadRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get downloadRemove;

  /// No description provided for @calendarTitle.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendarTitle;

  /// No description provided for @calendarEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing coming up for your shows and watchlist.'**
  String get calendarEmpty;

  /// No description provided for @calendarOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not load the calendar. Try again.'**
  String get calendarOffline;

  /// No description provided for @calendarToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get calendarToday;

  /// No description provided for @calendarTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get calendarTomorrow;

  /// No description provided for @calendarRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently aired'**
  String get calendarRecent;

  /// No description provided for @calendarEpisode.
  ///
  /// In en, this message translates to:
  /// **'S{season} E{episode}'**
  String calendarEpisode(int season, int episode);

  /// No description provided for @calendarMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie release'**
  String get calendarMovie;

  /// No description provided for @discoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get discoverTitle;

  /// No description provided for @discoverEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add an add-on with movie or series lists to browse them here.'**
  String get discoverEmpty;

  /// No description provided for @discoverNotFound.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t match this title on TMDB.'**
  String get discoverNotFound;

  /// No description provided for @addonBestFirst.
  ///
  /// In en, this message translates to:
  /// **'Best picture first'**
  String get addonBestFirst;

  /// No description provided for @addonAutoPlay.
  ///
  /// In en, this message translates to:
  /// **'Play the first stream straight away'**
  String get addonAutoPlay;

  /// No description provided for @collectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get collectionsTitle;

  /// No description provided for @collectionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Rows you add here show on the Media page.'**
  String get collectionsEmpty;

  /// No description provided for @collectionAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a collection'**
  String get collectionAdd;

  /// No description provided for @collectionAddon.
  ///
  /// In en, this message translates to:
  /// **'Add-on list'**
  String get collectionAddon;

  /// No description provided for @collectionSeries.
  ///
  /// In en, this message translates to:
  /// **'Film series'**
  String get collectionSeries;

  /// No description provided for @collectionStudio.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get collectionStudio;

  /// No description provided for @collectionGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get collectionGenre;

  /// No description provided for @collectionList.
  ///
  /// In en, this message translates to:
  /// **'TMDB list'**
  String get collectionList;

  /// No description provided for @collectionListHint.
  ///
  /// In en, this message translates to:
  /// **'List number or link'**
  String get collectionListHint;

  /// No description provided for @collectionMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get collectionMoveUp;

  /// No description provided for @profilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Profiles'**
  String get profilesTitle;

  /// No description provided for @profileMain.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get profileMain;

  /// No description provided for @profileAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a profile'**
  String get profileAdd;

  /// No description provided for @profileRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get profileRename;

  /// No description provided for @profileSetPin.
  ///
  /// In en, this message translates to:
  /// **'Set a PIN (leave empty for none)'**
  String get profileSetPin;

  /// No description provided for @profilePin.
  ///
  /// In en, this message translates to:
  /// **'Enter the PIN'**
  String get profilePin;

  /// No description provided for @profileWrongPin.
  ///
  /// In en, this message translates to:
  /// **'That PIN is not right.'**
  String get profileWrongPin;

  /// No description provided for @profileWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching now'**
  String get profileWatching;

  /// No description provided for @profileLocked.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get profileLocked;

  /// No description provided for @profilesNote.
  ///
  /// In en, this message translates to:
  /// **'Each profile has its own watched marks, watchlist and Continue watching. Simkl, Trakt and MDBList sync with the main profile only.'**
  String get profilesNote;

  /// No description provided for @navWatchListen.
  ///
  /// In en, this message translates to:
  /// **'Watch and listen'**
  String get navWatchListen;

  /// No description provided for @mediaAudioDelay.
  ///
  /// In en, this message translates to:
  /// **'Audio delay'**
  String get mediaAudioDelay;

  /// No description provided for @mediaSubtitleColour.
  ///
  /// In en, this message translates to:
  /// **'Subtitle colour'**
  String get mediaSubtitleColour;

  /// No description provided for @mediaSubtitleBackdrop.
  ///
  /// In en, this message translates to:
  /// **'Subtitle background'**
  String get mediaSubtitleBackdrop;

  /// No description provided for @mediaColourWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get mediaColourWhite;

  /// No description provided for @mediaColourYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get mediaColourYellow;

  /// No description provided for @mediaColourCyan.
  ///
  /// In en, this message translates to:
  /// **'Cyan'**
  String get mediaColourCyan;

  /// No description provided for @mediaColourGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get mediaColourGreen;

  /// No description provided for @mediaBackdropNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get mediaBackdropNone;

  /// No description provided for @mediaBackdropDim.
  ///
  /// In en, this message translates to:
  /// **'Dimmed'**
  String get mediaBackdropDim;

  /// No description provided for @mediaBackdropSolid.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get mediaBackdropSolid;

  /// No description provided for @mediaSubtitleSync.
  ///
  /// In en, this message translates to:
  /// **'Sync to a line'**
  String get mediaSubtitleSync;

  /// No description provided for @mediaSubtitleSyncHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the line being spoken right now.'**
  String get mediaSubtitleSyncHint;

  /// No description provided for @playerOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get playerOptionsTitle;

  /// No description provided for @playerAutoNext.
  ///
  /// In en, this message translates to:
  /// **'Play the next episode automatically'**
  String get playerAutoNext;

  /// No description provided for @playerCountdown.
  ///
  /// In en, this message translates to:
  /// **'Seconds before the next episode'**
  String get playerCountdown;

  /// No description provided for @playerSkipIntro.
  ///
  /// In en, this message translates to:
  /// **'Skip intros automatically'**
  String get playerSkipIntro;

  /// No description provided for @playerSkipRecap.
  ///
  /// In en, this message translates to:
  /// **'Skip recaps automatically'**
  String get playerSkipRecap;

  /// No description provided for @playerSkipNote.
  ///
  /// In en, this message translates to:
  /// **'Only where someone has timed the intro or recap.'**
  String get playerSkipNote;

  /// No description provided for @playerBuffer.
  ///
  /// In en, this message translates to:
  /// **'Loading ahead'**
  String get playerBuffer;

  /// No description provided for @playerBufferLow.
  ///
  /// In en, this message translates to:
  /// **'Little'**
  String get playerBufferLow;

  /// No description provided for @playerBufferNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get playerBufferNormal;

  /// No description provided for @playerBufferHigh.
  ///
  /// In en, this message translates to:
  /// **'A lot'**
  String get playerBufferHigh;

  /// No description provided for @playerAudioLanguage.
  ///
  /// In en, this message translates to:
  /// **'Audio language'**
  String get playerAudioLanguage;

  /// No description provided for @playerSubtitleLanguage.
  ///
  /// In en, this message translates to:
  /// **'Subtitles on by themselves'**
  String get playerSubtitleLanguage;

  /// No description provided for @playerLanguageNone.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get playerLanguageNone;

  /// No description provided for @playerLanguageFile.
  ///
  /// In en, this message translates to:
  /// **'As in the file'**
  String get playerLanguageFile;

  /// No description provided for @playerNextVideoNote.
  ///
  /// In en, this message translates to:
  /// **'Language and loading choices apply from the next video.'**
  String get playerNextVideoNote;

  /// No description provided for @serversTitle.
  ///
  /// In en, this message translates to:
  /// **'Servers'**
  String get serversTitle;

  /// No description provided for @serverAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a server'**
  String get serverAdd;

  /// No description provided for @serverAddress.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get serverAddress;

  /// No description provided for @serverUser.
  ///
  /// In en, this message translates to:
  /// **'User name'**
  String get serverUser;

  /// No description provided for @serverPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get serverPassword;

  /// No description provided for @serverPlexToken.
  ///
  /// In en, this message translates to:
  /// **'X-Plex-Token'**
  String get serverPlexToken;

  /// No description provided for @serverPasswordNote.
  ///
  /// In en, this message translates to:
  /// **'For example http://192.168.1.20:8096. The password is used once to sign in and is not kept. The server\'s access token is kept on this device, encrypted.'**
  String get serverPasswordNote;

  /// No description provided for @serverPlexNote.
  ///
  /// In en, this message translates to:
  /// **'For example http://192.168.1.20:32400. The token is kept on this device, encrypted. Plex shows it under Get Info, View XML, at the end of the address.'**
  String get serverPlexNote;

  /// No description provided for @serverBadAddress.
  ///
  /// In en, this message translates to:
  /// **'That is not a web address. Start it with http:// or https://.'**
  String get serverBadAddress;

  /// No description provided for @serverRefused.
  ///
  /// In en, this message translates to:
  /// **'The server refused the sign-in.'**
  String get serverRefused;

  /// No description provided for @serverOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server.'**
  String get serverOffline;

  /// No description provided for @serverEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here.'**
  String get serverEmpty;

  /// No description provided for @serverNoFile.
  ///
  /// In en, this message translates to:
  /// **'The server gave no file for this.'**
  String get serverNoFile;

  /// No description provided for @debridTitle.
  ///
  /// In en, this message translates to:
  /// **'Debrid'**
  String get debridTitle;

  /// No description provided for @debridAbout.
  ///
  /// In en, this message translates to:
  /// **'A debrid account turns the torrent offers of your add-ons into direct links Orbit can play. The key is kept on this device, encrypted, and is sent to that service only.'**
  String get debridAbout;

  /// No description provided for @debridKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get debridKeyLabel;

  /// No description provided for @debridConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get debridConnect;

  /// No description provided for @debridDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get debridDisconnect;

  /// No description provided for @debridConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected as {name}.'**
  String debridConnected(String name);

  /// No description provided for @debridUsing.
  ///
  /// In en, this message translates to:
  /// **'Using {service}'**
  String debridUsing(String service);

  /// No description provided for @debridNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set up'**
  String get debridNotSet;

  /// No description provided for @debridBadKey.
  ///
  /// In en, this message translates to:
  /// **'The service refused the key.'**
  String get debridBadKey;

  /// No description provided for @debridNotReady.
  ///
  /// In en, this message translates to:
  /// **'Your debrid service does not have this one ready to play.'**
  String get debridNotReady;

  /// No description provided for @debridNoFile.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this torrent can be played.'**
  String get debridNoFile;

  /// No description provided for @debridOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the debrid service.'**
  String get debridOffline;

  /// No description provided for @layoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get layoutTitle;

  /// No description provided for @layoutPosterSize.
  ///
  /// In en, this message translates to:
  /// **'Poster size'**
  String get layoutPosterSize;

  /// No description provided for @layoutSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get layoutSmall;

  /// No description provided for @layoutMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get layoutMedium;

  /// No description provided for @layoutLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get layoutLarge;

  /// No description provided for @layoutThemeNote.
  ///
  /// In en, this message translates to:
  /// **'Colours and the dark or light theme follow Orbit\'s own Appearance settings.'**
  String get layoutThemeNote;

  /// No description provided for @noticeToggle.
  ///
  /// In en, this message translates to:
  /// **'New episode notifications'**
  String get noticeToggle;

  /// No description provided for @noticeOn.
  ///
  /// In en, this message translates to:
  /// **'Orbit will tell you about new episodes when it is opened.'**
  String get noticeOn;

  /// No description provided for @noticeOff.
  ///
  /// In en, this message translates to:
  /// **'New episode notifications are off.'**
  String get noticeOff;

  /// No description provided for @noticeNewEpisode.
  ///
  /// In en, this message translates to:
  /// **'New episode: {episode}'**
  String noticeNewEpisode(String episode);

  /// No description provided for @partyTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch party'**
  String get partyTitle;

  /// No description provided for @partyAbout.
  ///
  /// In en, this message translates to:
  /// **'Watch together through a Telegram group. The host\'s Orbit posts one message in the group and keeps it up to date; the others\' players follow it. Everyone needs the channel the video is in. Only the host controls play, pause and seeking.'**
  String get partyAbout;

  /// No description provided for @partyHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get partyHost;

  /// No description provided for @partyJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get partyJoin;

  /// No description provided for @partyLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave the party'**
  String get partyLeave;

  /// No description provided for @partyHosting.
  ///
  /// In en, this message translates to:
  /// **'Hosting in {group}'**
  String partyHosting(String group);

  /// No description provided for @partyHostNote.
  ///
  /// In en, this message translates to:
  /// **'Play a movie or episode from your library now. The group sees a message from you with what is playing.'**
  String get partyHostNote;

  /// No description provided for @partyWith.
  ///
  /// In en, this message translates to:
  /// **'Watch party · {group}'**
  String partyWith(String group);

  /// No description provided for @partyNone.
  ///
  /// In en, this message translates to:
  /// **'No party is running in this group.'**
  String get partyNone;

  /// No description provided for @partyMissing.
  ///
  /// In en, this message translates to:
  /// **'The party is watching \"{title}\", which is not in your library. Add the channel it is in first.'**
  String partyMissing(String title);

  /// No description provided for @partyNoGroups.
  ///
  /// In en, this message translates to:
  /// **'You are in no Telegram groups to party in.'**
  String get partyNoGroups;

  /// No description provided for @partyEnded.
  ///
  /// In en, this message translates to:
  /// **'The host ended the party'**
  String get partyEnded;

  /// No description provided for @partyNotSent.
  ///
  /// In en, this message translates to:
  /// **'Could not post to the group'**
  String get partyNotSent;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Media settings'**
  String get settingsTitle;

  /// No description provided for @settingsLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get settingsLibrary;

  /// No description provided for @settingsSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get settingsSources;

  /// No description provided for @settingsAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts and sync'**
  String get settingsAccounts;

  /// No description provided for @settingsWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get settingsWatching;

  /// No description provided for @settingsHomeLayout.
  ///
  /// In en, this message translates to:
  /// **'Home layout'**
  String get settingsHomeLayout;

  /// No description provided for @settingsEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get settingsEpisodes;

  /// No description provided for @settingsLanguages.
  ///
  /// In en, this message translates to:
  /// **'Languages and loading'**
  String get settingsLanguages;

  /// No description provided for @layoutRows.
  ///
  /// In en, this message translates to:
  /// **'Rows on the home'**
  String get layoutRows;

  /// No description provided for @layoutPosters.
  ///
  /// In en, this message translates to:
  /// **'Posters'**
  String get layoutPosters;

  /// No description provided for @channelsYours.
  ///
  /// In en, this message translates to:
  /// **'Your channels'**
  String get channelsYours;

  /// No description provided for @sourcesYours.
  ///
  /// In en, this message translates to:
  /// **'Your sources'**
  String get sourcesYours;

  /// No description provided for @sourcesStreams.
  ///
  /// In en, this message translates to:
  /// **'Streams'**
  String get sourcesStreams;

  /// No description provided for @collectionsYours.
  ///
  /// In en, this message translates to:
  /// **'Your rows'**
  String get collectionsYours;

  /// No description provided for @mediaEpisodeNumber.
  ///
  /// In en, this message translates to:
  /// **'Episode {number}'**
  String mediaEpisodeNumber(int number);

  /// No description provided for @addonStreamsShort.
  ///
  /// In en, this message translates to:
  /// **'Streams'**
  String get addonStreamsShort;

  /// No description provided for @downloadsBusy.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get downloadsBusy;

  /// No description provided for @downloadsKept.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get downloadsKept;

  /// No description provided for @personNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing else listed for this person.'**
  String get personNothing;

  /// No description provided for @settingsApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get settingsApp;

  /// No description provided for @settingsUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get settingsUpToDate;

  /// No description provided for @settingsUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check'**
  String get settingsUpdateFailed;

  /// No description provided for @changes057.
  ///
  /// In en, this message translates to:
  /// **'Live TV, Discover, Calendar, Downloads and cast pages redrawn\nUpdates and this list in Media settings\nEmpty pages say what to do next'**
  String get changes057;

  /// No description provided for @changes056.
  ///
  /// In en, this message translates to:
  /// **'Title page redrawn in black, with Play on its own row\nEpisodes named instead of showing file names\nChannels, Sources, Collections and Profiles regrouped'**
  String get changes056;

  /// No description provided for @changes055.
  ///
  /// In en, this message translates to:
  /// **'One Media settings page instead of a long row of buttons\nPlayback and Layout pages redrawn'**
  String get changes055;

  /// No description provided for @changes054.
  ///
  /// In en, this message translates to:
  /// **'Watch party through a Telegram group\nNew episode notifications\nHome rows and poster size can be chosen'**
  String get changes054;

  /// No description provided for @changes053.
  ///
  /// In en, this message translates to:
  /// **'Jellyfin, Emby and Plex servers\nReal-Debrid and Premiumize for torrent offers'**
  String get changes053;

  /// No description provided for @changes052.
  ///
  /// In en, this message translates to:
  /// **'Next episode by itself, skipping intros and recaps\nPreferred audio and subtitle languages\nAudio delay and subtitle colours'**
  String get changes052;

  /// No description provided for @changes051.
  ///
  /// In en, this message translates to:
  /// **'Black theme for Media and Music\nMedia, Live TV and Music in the side drawer'**
  String get changes051;

  /// No description provided for @changes050.
  ///
  /// In en, this message translates to:
  /// **'Brought in Orbit 0.33.4, with the side drawer'**
  String get changes050;

  /// No description provided for @usenetTitle.
  ///
  /// In en, this message translates to:
  /// **'Usenet'**
  String get usenetTitle;

  /// No description provided for @usenetProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get usenetProvider;

  /// No description provided for @usenetProviderNote.
  ///
  /// In en, this message translates to:
  /// **'The news server you pay for. Your password is kept encrypted on this device and sent to that server only.'**
  String get usenetProviderNote;

  /// No description provided for @usenetHost.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get usenetHost;

  /// No description provided for @usenetPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get usenetPort;

  /// No description provided for @usenetUser.
  ///
  /// In en, this message translates to:
  /// **'User name'**
  String get usenetUser;

  /// No description provided for @usenetPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get usenetPassword;

  /// No description provided for @usenetConnections.
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get usenetConnections;

  /// No description provided for @usenetTls.
  ///
  /// In en, this message translates to:
  /// **'Secure connection (TLS)'**
  String get usenetTls;

  /// No description provided for @usenetLines.
  ///
  /// In en, this message translates to:
  /// **'{count} connections'**
  String usenetLines(int count);

  /// No description provided for @usenetConnected.
  ///
  /// In en, this message translates to:
  /// **'Signed in to the provider.'**
  String get usenetConnected;

  /// No description provided for @usenetIndexer.
  ///
  /// In en, this message translates to:
  /// **'Indexer'**
  String get usenetIndexer;

  /// No description provided for @usenetIndexerNote.
  ///
  /// In en, this message translates to:
  /// **'A Newznab indexer finds releases for a movie or episode. Use the address and API key from your indexer account.'**
  String get usenetIndexerNote;

  /// No description provided for @usenetIndexerAddress.
  ///
  /// In en, this message translates to:
  /// **'Indexer address'**
  String get usenetIndexerAddress;

  /// No description provided for @usenetIndexerAdd.
  ///
  /// In en, this message translates to:
  /// **'Add indexer'**
  String get usenetIndexerAdd;

  /// No description provided for @usenetIndexerAdded.
  ///
  /// In en, this message translates to:
  /// **'The indexer answered.'**
  String get usenetIndexerAdded;

  /// No description provided for @usenetBadAccount.
  ///
  /// In en, this message translates to:
  /// **'The name, password or key was refused.'**
  String get usenetBadAccount;

  /// No description provided for @usenetOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server.'**
  String get usenetOffline;

  /// No description provided for @usenetMissing.
  ///
  /// In en, this message translates to:
  /// **'Parts of this release are gone from the provider. Try another one.'**
  String get usenetMissing;

  /// No description provided for @usenetPacked.
  ///
  /// In en, this message translates to:
  /// **'This release is compressed or locked with a password and cannot be played directly.'**
  String get usenetPacked;

  /// No description provided for @usenetNoFile.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this release can be played.'**
  String get usenetNoFile;

  /// No description provided for @torrentDirect.
  ///
  /// In en, this message translates to:
  /// **'Play torrents directly'**
  String get torrentDirect;

  /// No description provided for @torrentDirectNote.
  ///
  /// In en, this message translates to:
  /// **'Without a debrid account. Others sharing the torrent can see your IP address.'**
  String get torrentDirectNote;

  /// No description provided for @torrentLabel.
  ///
  /// In en, this message translates to:
  /// **'Torrent'**
  String get torrentLabel;

  /// No description provided for @torrentNoPeers.
  ///
  /// In en, this message translates to:
  /// **'Nobody answered for this torrent. Try another one.'**
  String get torrentNoPeers;

  /// No description provided for @torrentNoFile.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this torrent can be played.'**
  String get torrentNoFile;

  /// No description provided for @torrentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Torrents cannot be played on this device.'**
  String get torrentUnavailable;

  /// No description provided for @changes058.
  ///
  /// In en, this message translates to:
  /// **'Torrents can play directly, without a debrid account\nUsenet playback with your own provider and indexer'**
  String get changes058;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navMe.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get navMe;

  /// No description provided for @heroNew.
  ///
  /// In en, this message translates to:
  /// **'New in your channels'**
  String get heroNew;

  /// No description provided for @discoverTrending.
  ///
  /// In en, this message translates to:
  /// **'Trending'**
  String get discoverTrending;

  /// No description provided for @discoverPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get discoverPopular;

  /// No description provided for @discoverEverything.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get discoverEverything;

  /// No description provided for @discoverOwned.
  ///
  /// In en, this message translates to:
  /// **'In your channels'**
  String get discoverOwned;

  /// No description provided for @discoverShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get discoverShow;

  /// No description provided for @discoverList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get discoverList;

  /// No description provided for @discoverFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get discoverFrom;

  /// No description provided for @discoverDimmed.
  ///
  /// In en, this message translates to:
  /// **'Dimmed titles are not in your channels.'**
  String get discoverDimmed;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sortNewest;

  /// No description provided for @sortName.
  ///
  /// In en, this message translates to:
  /// **'A to Z'**
  String get sortName;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @heroAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get heroAlbum;

  /// No description provided for @heroNewMusic.
  ///
  /// In en, this message translates to:
  /// **'New in your music'**
  String get heroNewMusic;

  /// No description provided for @changes059.
  ///
  /// In en, this message translates to:
  /// **'Media and Music have a banner, a bottom bar and Search, Discover and Library pages\nNow playing sits above the bar on every Music page'**
  String get changes059;

  /// No description provided for @storageAdd.
  ///
  /// In en, this message translates to:
  /// **'Add storage'**
  String get storageAdd;

  /// No description provided for @storageNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get storageNetwork;

  /// No description provided for @storageCloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud'**
  String get storageCloud;

  /// No description provided for @storageConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get storageConnected;

  /// No description provided for @storageNote.
  ///
  /// In en, this message translates to:
  /// **'Your sign-ins stay on this phone, in Orbit\'s encrypted settings, and go only to the storage they belong to. Orbit only reads files; it never changes or deletes them.'**
  String get storageNote;

  /// No description provided for @storageSmb.
  ///
  /// In en, this message translates to:
  /// **'SMB share'**
  String get storageSmb;

  /// No description provided for @storageWebdav.
  ///
  /// In en, this message translates to:
  /// **'WebDAV / Alist'**
  String get storageWebdav;

  /// No description provided for @storageSynology.
  ///
  /// In en, this message translates to:
  /// **'Synology NAS'**
  String get storageSynology;

  /// No description provided for @storageName.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get storageName;

  /// No description provided for @storageAddress.
  ///
  /// In en, this message translates to:
  /// **'Address, such as https://nas.example:5006/dav'**
  String get storageAddress;

  /// No description provided for @storageNasAddress.
  ///
  /// In en, this message translates to:
  /// **'Address, such as https://nas.example:5001'**
  String get storageNasAddress;

  /// No description provided for @storageHost.
  ///
  /// In en, this message translates to:
  /// **'Computer or NAS address'**
  String get storageHost;

  /// No description provided for @storageShare.
  ///
  /// In en, this message translates to:
  /// **'Share name'**
  String get storageShare;

  /// No description provided for @storageDomain.
  ///
  /// In en, this message translates to:
  /// **'Domain (optional)'**
  String get storageDomain;

  /// No description provided for @storageInsecure.
  ///
  /// In en, this message translates to:
  /// **'Allow a self-signed certificate'**
  String get storageInsecure;

  /// No description provided for @storageInsecureNote.
  ///
  /// In en, this message translates to:
  /// **'Only for a NAS on your own network.'**
  String get storageInsecureNote;

  /// No description provided for @storageClientId.
  ///
  /// In en, this message translates to:
  /// **'Client ID'**
  String get storageClientId;

  /// No description provided for @storageClientSecret.
  ///
  /// In en, this message translates to:
  /// **'Client secret'**
  String get storageClientSecret;

  /// No description provided for @storageAppKey.
  ///
  /// In en, this message translates to:
  /// **'App key'**
  String get storageAppKey;

  /// No description provided for @storageKeyGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in needs a key from a Google Cloud project: an OAuth client of type Desktop app, with the Drive API turned on. It is entered once.'**
  String get storageKeyGoogle;

  /// No description provided for @storageKeyOnedrive.
  ///
  /// In en, this message translates to:
  /// **'OneDrive sign-in needs the client ID of an app registered in Microsoft Entra, with public client flows allowed. It is entered once.'**
  String get storageKeyOnedrive;

  /// No description provided for @storageSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get storageSignIn;

  /// No description provided for @storageOpenPage.
  ///
  /// In en, this message translates to:
  /// **'Open sign-in page'**
  String get storageOpenPage;

  /// No description provided for @storageDeviceCode.
  ///
  /// In en, this message translates to:
  /// **'Type this code on the sign-in page: {code}'**
  String storageDeviceCode(String code);

  /// No description provided for @storageWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for you to finish signing in…'**
  String get storageWaiting;

  /// No description provided for @storageAddFolder.
  ///
  /// In en, this message translates to:
  /// **'Add this folder'**
  String get storageAddFolder;

  /// No description provided for @storageAddAs.
  ///
  /// In en, this message translates to:
  /// **'Add this folder as'**
  String get storageAddAs;

  /// No description provided for @storageAdded.
  ///
  /// In en, this message translates to:
  /// **'{name} was added. Orbit is reading it now.'**
  String storageAdded(String name);

  /// No description provided for @storageEmptyFolder.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this folder.'**
  String get storageEmptyFolder;

  /// No description provided for @storageFolderCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No folders added yet} =1{1 folder in the library} other{{count} folders in the library}}'**
  String storageFolderCount(int count);

  /// No description provided for @storageOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the storage. Check the address and your connection.'**
  String get storageOffline;

  /// No description provided for @storageDenied.
  ///
  /// In en, this message translates to:
  /// **'The sign-in was not accepted.'**
  String get storageDenied;

  /// No description provided for @storageNotFound.
  ///
  /// In en, this message translates to:
  /// **'That folder or file is not there.'**
  String get storageNotFound;

  /// No description provided for @storageNeedsKey.
  ///
  /// In en, this message translates to:
  /// **'Add the sign-in key first.'**
  String get storageNeedsKey;

  /// No description provided for @storageExpired.
  ///
  /// In en, this message translates to:
  /// **'The sign-in ran out. Connect the storage again.'**
  String get storageExpired;

  /// No description provided for @changes060.
  ///
  /// In en, this message translates to:
  /// **'Storage: connect an SMB share, WebDAV or Alist, a Synology NAS, Dropbox, OneDrive or Google Drive\nAdd folders from a storage as Movies, Series or Music'**
  String get changes060;

  /// No description provided for @storageSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get storageSoon;

  /// No description provided for @storageNoBrowser.
  ///
  /// In en, this message translates to:
  /// **'The sign-in page could not be opened. Check that a web browser is installed.'**
  String get storageNoBrowser;

  /// No description provided for @playerWatching.
  ///
  /// In en, this message translates to:
  /// **'While watching'**
  String get playerWatching;

  /// No description provided for @playerAutoPip.
  ///
  /// In en, this message translates to:
  /// **'Small window when you leave the app'**
  String get playerAutoPip;

  /// No description provided for @playerAutoSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Find subtitles automatically'**
  String get playerAutoSubtitles;

  /// No description provided for @playerAutoSubtitlesNote.
  ///
  /// In en, this message translates to:
  /// **'Subtitles are looked up when you chose a subtitle language, or when the sound is in another language than your audio language, and the video has none of its own.'**
  String get playerAutoSubtitlesNote;

  /// No description provided for @mediaSubtitlesAdded.
  ///
  /// In en, this message translates to:
  /// **'{language} subtitles added'**
  String mediaSubtitlesAdded(String language);

  /// No description provided for @changes061.
  ///
  /// In en, this message translates to:
  /// **'Picture-in-picture when you leave a playing video, and subtitles found automatically'**
  String get changes061;

  /// No description provided for @mediaAudioSwitched.
  ///
  /// In en, this message translates to:
  /// **'Audio switched to {language}'**
  String mediaAudioSwitched(String language);

  /// No description provided for @changes063.
  ///
  /// In en, this message translates to:
  /// **'New look for the video player: a round play button in the middle of the picture, the time and small round buttons just above a thicker seek bar, and a ring for volume and brightness. Player settings now have a speed page with a slider, loop, a sleep timer, skip silence, volume boost and an equalizer.'**
  String get changes063;

  /// No description provided for @mediaPlayerSettings.
  ///
  /// In en, this message translates to:
  /// **'Player settings'**
  String get mediaPlayerSettings;

  /// No description provided for @mediaSectionPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get mediaSectionPlayback;

  /// No description provided for @mediaSectionSound.
  ///
  /// In en, this message translates to:
  /// **'Sound and captions'**
  String get mediaSectionSound;

  /// No description provided for @mediaSectionDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get mediaSectionDisplay;

  /// No description provided for @mediaSectionControls.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get mediaSectionControls;

  /// No description provided for @mediaLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop'**
  String get mediaLoop;

  /// No description provided for @mediaSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get mediaSleepTimer;

  /// No description provided for @mediaSettingOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get mediaSettingOff;

  /// No description provided for @mediaSleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String mediaSleepMinutes(int minutes);

  /// No description provided for @mediaSleepDone.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer paused the video'**
  String get mediaSleepDone;

  /// No description provided for @mediaSkipSilence.
  ///
  /// In en, this message translates to:
  /// **'Skip silence'**
  String get mediaSkipSilence;

  /// No description provided for @mediaVolumeBoost.
  ///
  /// In en, this message translates to:
  /// **'Volume boost'**
  String get mediaVolumeBoost;

  /// No description provided for @mediaBoostDb.
  ///
  /// In en, this message translates to:
  /// **'+{db} dB'**
  String mediaBoostDb(int db);

  /// No description provided for @mediaEqualizer.
  ///
  /// In en, this message translates to:
  /// **'Equalizer'**
  String get mediaEqualizer;

  /// No description provided for @mediaAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get mediaAbout;

  /// No description provided for @changes064.
  ///
  /// In en, this message translates to:
  /// **'The player page looks new: the video sits at the top with its buttons on the picture (back, subtitles, sleep timer, settings, previous and next, quality, fullscreen), and the title, watched and watchlist buttons, what\'s next, the story and the cast sit underneath.'**
  String get changes064;

  /// No description provided for @mediaSaveFrame.
  ///
  /// In en, this message translates to:
  /// **'Save this frame'**
  String get mediaSaveFrame;

  /// No description provided for @mediaFrameSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to Pictures'**
  String get mediaFrameSaved;

  /// No description provided for @mediaFrameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this frame'**
  String get mediaFrameFailed;

  /// No description provided for @mediaStableVolume.
  ///
  /// In en, this message translates to:
  /// **'Stable volume'**
  String get mediaStableVolume;

  /// No description provided for @mediaAmbient.
  ///
  /// In en, this message translates to:
  /// **'Ambient glow'**
  String get mediaAmbient;

  /// No description provided for @mediaStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get mediaStats;

  /// No description provided for @changes065.
  ///
  /// In en, this message translates to:
  /// **'Live TV and add-on streams now use the new player. Player settings gain Save this frame, Stable volume, Ambient glow and Stats; tap the time to see what is left.'**
  String get changes065;

  /// No description provided for @playerLook.
  ///
  /// In en, this message translates to:
  /// **'Player look'**
  String get playerLook;

  /// No description provided for @playerIdleProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress line while buttons are hidden'**
  String get playerIdleProgress;

  /// No description provided for @playerSeekSpaced.
  ///
  /// In en, this message translates to:
  /// **'Gap at the ends of the seek bar'**
  String get playerSeekSpaced;

  /// No description provided for @playerSeekInset.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen seek bar margin'**
  String get playerSeekInset;

  /// No description provided for @playerSeekInsetNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get playerSeekInsetNone;

  /// No description provided for @playerSeekInsetWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get playerSeekInsetWide;

  /// No description provided for @playerHudStyle.
  ///
  /// In en, this message translates to:
  /// **'Volume and brightness read-out'**
  String get playerHudStyle;

  /// No description provided for @playerHudRing.
  ///
  /// In en, this message translates to:
  /// **'Ring'**
  String get playerHudRing;

  /// No description provided for @playerHudBar.
  ///
  /// In en, this message translates to:
  /// **'Bar'**
  String get playerHudBar;

  /// No description provided for @playerHudNumber.
  ///
  /// In en, this message translates to:
  /// **'Number only'**
  String get playerHudNumber;

  /// No description provided for @playerSpeedPill.
  ///
  /// In en, this message translates to:
  /// **'Show speed on the picture'**
  String get playerSpeedPill;

  /// No description provided for @changes066.
  ///
  /// In en, this message translates to:
  /// **'Player look options in Media settings, Playback: a progress line while the buttons are hidden, seek bar margins, the style of the volume and brightness read-out, and the speed on the picture.'**
  String get changes066;

  /// No description provided for @playerScrubStyle.
  ///
  /// In en, this message translates to:
  /// **'While seeking, show'**
  String get playerScrubStyle;

  /// No description provided for @playerScrubTime.
  ///
  /// In en, this message translates to:
  /// **'Time only'**
  String get playerScrubTime;

  /// No description provided for @playerScrubFrame.
  ///
  /// In en, this message translates to:
  /// **'One picture'**
  String get playerScrubFrame;

  /// No description provided for @playerScrubStrip.
  ///
  /// In en, this message translates to:
  /// **'Picture strip'**
  String get playerScrubStrip;

  /// No description provided for @playerFrameStep.
  ///
  /// In en, this message translates to:
  /// **'Frame-by-frame buttons'**
  String get playerFrameStep;

  /// No description provided for @changes067.
  ///
  /// In en, this message translates to:
  /// **'While seeking, the player can show a picture of where you are going, or a strip of pictures. Frame-by-frame buttons can be turned on in Media settings, Playback.'**
  String get changes067;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'es', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en': return AppLocalizationsEn();
    case 'es': return AppLocalizationsEs();
    case 'hi': return AppLocalizationsHi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
