import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get actionRetry => 'पुनः प्रयास करें';

  @override
  String get actionCancel => 'रद्द करें';

  @override
  String get actionBack => 'वापस';

  @override
  String get actionDelete => 'हटाएँ';

  @override
  String get actionRestore => 'पुनर्स्थापित करें';

  @override
  String get actionView => 'देखें';

  @override
  String get actionUndo => 'पूर्ववत करें';

  @override
  String get actionCreate => 'बनाएँ';

  @override
  String get actionRename => 'नाम बदलें';

  @override
  String get actionDetails => 'विवरण';

  @override
  String get actionUpdate => 'अपडेट करें';

  @override
  String get actionTryAgain => 'फिर से कोशिश करें';

  @override
  String get actionOk => 'ठीक है';

  @override
  String get actionStartOver => 'फिर से शुरू करें';

  @override
  String get actionClose => 'बंद करें';

  @override
  String get commonFolder => 'फ़ोल्डर';

  @override
  String get commonFile => 'फ़ाइल';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count आइटम',
      one: '1 आइटम',
    );
    return '$_temp0';
  }

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count फ़ाइलें',
      one: '1 फ़ाइल',
    );
    return '$_temp0';
  }

  @override
  String foldersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count फ़ोल्डर',
      one: '1 फ़ोल्डर',
    );
    return '$_temp0';
  }

  @override
  String get bootstrapOpeningSemantics => 'आपकी वॉल्ट खोली जा रही है';

  @override
  String get bootstrapUnlocking => 'आपकी वॉल्ट अनलॉक हो रही है';

  @override
  String get storageOpenFailureTitle => 'Orbit ऐप की स्टोरेज नहीं खोल सका';

  @override
  String get storageOpenFailureBody => 'थोड़ी जगह खाली करें या ऐप को फिर से शुरू करके दोबारा कोशिश करें।';

  @override
  String get shareAddFailed => 'वह फ़ाइल जोड़ी नहीं जा सकी।';

  @override
  String get addedToTransfers => 'ट्रांसफ़र में जोड़ा गया';

  @override
  String get bootstrapFailureTitle => 'Orbit आपकी वॉल्ट नहीं खोल सका';

  @override
  String get bootstrapRetrySemantics => 'वॉल्ट खोलने की फिर से कोशिश करें';

  @override
  String get bootstrapStartOverSemantics => 'फिर से शुरू करें और स्थानीय पहुँच हटाएँ';

  @override
  String get bootstrapStartOverRemoveSemantics => 'स्थानीय पहुँच हटाएँ और फिर से शुरू करें';

  @override
  String get startOverTitle => 'फिर से शुरू करें?';

  @override
  String get startOverDetailNoSession => 'इससे इस डिवाइस पर सहेजी गई कुंजी और Telegram सत्र का डेटा हट जाता है। वॉल्ट की फ़ाइलें तब तक रहती हैं जब तक आप वाक्यांश से पुनर्स्थापित न करें या ऐप स्टोरेज साफ़ न करें।';

  @override
  String get startOverDetailWithSession => 'इससे इस वॉल्ट का स्थानीय डेटा, सहेजी गई कुंजी और इस डिवाइस पर Telegram सत्र का डेटा हट जाता है। आप इसे बाद में अपने रिकवरी वाक्यांश से पुनर्स्थापित कर सकते हैं।';

  @override
  String get bootstrapFailureKeyRead => 'सहेजी गई वॉल्ट कुंजी पढ़ी नहीं जा सकी।';

  @override
  String get bootstrapFailureVaultRead => 'वॉल्ट की फ़ाइलें पढ़ी नहीं जा सकीं। फिर से कोशिश करें।';

  @override
  String get bootstrapFailureTelegramNotReady => 'Telegram तैयार नहीं है। फिर से कोशिश करें।';

  @override
  String get bootstrapFailureGeneric => 'वॉल्ट खोलते समय कुछ गलत हो गया।';

  @override
  String get bootstrapFailureVaultFolderMissing => 'स्थानीय वॉल्ट फ़ोल्डर नहीं मिला।';

  @override
  String get bootstrapFailureResetFailed => 'स्थानीय वॉल्ट रीसेट नहीं किया जा सका।';

  @override
  String get bootstrapFailureVaultNotFoundTelegram => 'इस वाक्यांश के लिए आपके Telegram चैनलों में कोई बैकअप नहीं मिला। वाक्यांश और Telegram खाता जांचें, फिर पुनः प्रयास टैप करें। फिर से शुरू करने पर नया वॉल्ट बनेगा।';

  @override
  String get bootstrapFailureVaultNotFoundLocal => 'इस डिवाइस पर इस वाक्यांश के लिए कोई वॉल्ट डेटा नहीं मिला। यदि यह वॉल्ट Telegram में बैकअप था, तो फिर से शुरू करें, पहले Telegram कनेक्ट करें, फिर रिस्टोर करें।';

  @override
  String get tabLibrary => 'लाइब्रेरी';

  @override
  String get tabRecent => 'हालिया';

  @override
  String get tabSettings => 'सेटिंग्स';

  @override
  String updateBannerTitle(String version) {
    return 'Orbit $version उपलब्ध है';
  }

  @override
  String get updateBannerDismissTooltip => 'अपडेट हटाएँ';

  @override
  String get transfersPillHint => 'ट्रांसफ़र खोलता है';

  @override
  String transfersPillLabel(int count, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count फ़ाइलें अपलोड हो रही हैं',
      one: '1 फ़ाइल अपलोड हो रही है',
    );
    return '$_temp0 · $percent%';
  }

  @override
  String get settingsAppearanceSection => 'दिखावट';

  @override
  String get themeSystem => 'सिस्टम';

  @override
  String get themeLight => 'हल्का';

  @override
  String get themeDark => 'गहरा';

  @override
  String get themeFollowingPhone => 'इस फ़ोन की सेटिंग का पालन हो रहा है। बदलने के लिए हल्का या गहरा चुनें।';

  @override
  String get themeDarkOn => 'Orbit में गहरे रंग चालू हैं।';

  @override
  String get themeLightOn => 'Orbit में हल्के रंग चालू हैं।';

  @override
  String get themeSaveFailed => 'दिखावट सहेजी नहीं जा सकी।';

  @override
  String get settingsDynamicColorTitle => 'डायनामिक रंग';

  @override
  String get settingsDynamicColorSubtitle => 'Android 12 और नए वर्ज़न पर आपके वॉलपेपर के रंग अपनाएं।';

  @override
  String get settingsDynamicColorSemantics => 'वॉलपेपर से डायनामिक रंग';

  @override
  String get settingsLanguageSection => 'भाषा';

  @override
  String get languageSystem => 'सिस्टम';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languageHindi => 'हिन्दी';

  @override
  String get languageSaveFailed => 'भाषा सहेजी नहीं जा सकी।';

  @override
  String get settingsSecuritySection => 'सुरक्षा';

  @override
  String get recoveryPhraseTitle => 'रिकवरी वाक्यांश';

  @override
  String get settingsRecoveryPhraseSubtitle => 'इस वॉल्ट को पुनर्स्थापित करने वाले 24 शब्द दिखाएँ या कॉपी करें।';

  @override
  String get settingsLocalIndexTitle => 'स्थानीय इंडेक्स';

  @override
  String get settingsLocalIndexSubtitle => 'नाम, आकार और फ़ोल्डर इस फ़ोन की एन्क्रिप्टेड SQLCipher डेटाबेस में रहते हैं। फ़ाइलों की सामग्री सीलबंद रहती है।';

  @override
  String get settingsBackupSection => 'बैकअप';

  @override
  String get settingsBackupWifiTitle => 'केवल Wi-Fi';

  @override
  String get settingsBackupWifiSubtitle => 'केवल Wi-Fi से जुड़े रहने पर अपलोड करें।';

  @override
  String get settingsBackupWifiSemantics => 'केवल Wi-Fi अपलोड';

  @override
  String get settingsBackupChargingTitle => 'केवल चार्जिंग पर';

  @override
  String get settingsBackupChargingSubtitle => 'केवल चार्ज होने के दौरान अपलोड करें।';

  @override
  String get settingsBackupChargingSemantics => 'केवल चार्जिंग अपलोड';

  @override
  String get settingsBackupCameraTitle => 'कैमरा फ़ोल्डर';

  @override
  String get settingsBackupCameraNotSet => 'सेट नहीं है';

  @override
  String get settingsBackupCameraRemove => 'हटाएँ';

  @override
  String get settingsTelegramBackupTitle => 'Telegram में बैकअप';

  @override
  String get settingsTelegramBackupSubtitle => 'एन्क्रिप्टेड फ़ाइलें अपने निजी चैनल में सहेजें। वही रिकवरी वाक्यांश।';

  @override
  String get settingsTelegramConnectedTitle => 'Telegram बैकअप जुड़ा है';

  @override
  String get settingsTelegramConnectedSubtitle => 'एन्क्रिप्टेड फ़ाइलें आपके निजी Telegram चैनल में सहेजी जाती हैं।';

  @override
  String get settingsTelegramConfirmTitle => 'Telegram में बैकअप लें?';

  @override
  String get settingsTelegramConfirmBody => 'आप फ़ोन से साइन इन करेंगे। Orbit एक निजी चैनल बनाएगा, आपकी एन्क्रिप्टेड फ़ाइलें अपलोड करेगा और वही रिकवरी वाक्यांश रखेगा।';

  @override
  String get settingsTelegramConfirmAction => 'जारी रखें';

  @override
  String get settingsTelegramProgressTitle => 'Telegram में बैकअप बन रहा है';

  @override
  String get settingsTelegramProgressBody => 'एन्क्रिप्टेड फ़ाइलें अपलोड होने तक ऐप खुला रखें।';

  @override
  String get settingsTelegramProgressPreparing => 'आपका बैकअप तैयार हो रहा है...';

  @override
  String settingsTelegramProgressCount(int done, int total) {
    return '$done / $total एन्क्रिप्टेड हिस्से';
  }

  @override
  String get settingsTelegramMigrateFailed => 'Telegram में बैकअप नहीं बन सका। आपका वॉल्ट अभी भी इसी फ़ोन पर स्थानीय है। अपना कनेक्शन जाँचें और फिर से कोशिश करें।';

  @override
  String get settingsDataSection => 'डेटा';

  @override
  String get settingsTrashTitle => 'ट्रैश';

  @override
  String get settingsTrashSubtitle => 'आइटम पुनर्स्थापित करें या उन्हें हमेशा के लिए हटाएँ।';

  @override
  String get transfersTitle => 'ट्रांसफ़र';

  @override
  String get settingsTransfersSubtitle => 'अपलोड देखें, उन्हें रोकें या रद्द करें, और पूरी हुई फ़ाइलें जाँचें।';

  @override
  String get settingsExportTitle => 'डिक्रिप्टेड निर्यात करें';

  @override
  String get settingsExportSubtitleProgress => 'चुने गए फ़ोल्डर में फ़ाइलें लिखी जा रही हैं...';

  @override
  String get settingsExportSubtitle => 'हर फ़ाइल को आपकी चुनी हुई फ़ोल्डर में सादे टेक्स्ट के रूप में लिखें।';

  @override
  String get settingsVaultSection => 'वॉल्ट';

  @override
  String get settingsHealthTitle => 'स्वास्थ्य';

  @override
  String get settingsHealthSubtitle => 'जाँचें कि संग्रहीत हिस्से अब भी डिक्रिप्ट होते हैं।';

  @override
  String get settingsAboutSection => 'जानकारी';

  @override
  String get settingsUpdatesTitle => 'ऐप अपडेट';

  @override
  String get settingsWhereFilesTitle => 'फ़ाइलें कहाँ रहती हैं';

  @override
  String get settingsWhereFilesSubtitle => 'स्थानीय वॉल्ट इसी फ़ोन पर रहते हैं। सेटअप के दौरान या सेटिंग्स में Telegram जोड़कर एन्क्रिप्टेड फ़ाइलें अपने चैनल में सहेजें।';

  @override
  String get settingsDesignGalleryTitle => 'डिज़ाइन गैलरी';

  @override
  String get settingsDesignGallerySubtitle => 'रंग, टाइप, बटन, चिप्स, टाइल्स और स्थितियाँ।';

  @override
  String get settingsSourceCodeTitle => 'सोर्स कोड';

  @override
  String get settingsMitTitle => 'MIT लाइसेंस';

  @override
  String get settingsMitSubtitle => 'Orbit MIT लाइसेंस के तहत जारी है। पूरा पाठ सोर्स रिपॉज़िटरी में मौजूद है।';

  @override
  String get settingsTelegramApiTitle => 'Telegram API';

  @override
  String get settingsTelegramApiSubtitle => 'Telegram साइन-इन में Telegram API का उपयोग होता है। Orbit का Telegram से कोई संबंध नहीं है और न ही उसे Telegram का समर्थन प्राप्त है।';

  @override
  String get settingsSourceCopied => 'सोर्स लिंक कॉपी हो गया।';

  @override
  String get folderPickerFailed => 'फ़ोल्डर चुनने वाला नहीं खुल सका।';

  @override
  String exportFailedCount(int exported, String path) {
    return '$path में $exported फ़ाइलें निर्यात की गईं।';
  }

  @override
  String exportFailedPartial(int exported, int failed) {
    return '$exported फ़ाइलें निर्यात की गईं। $failed लिखी नहीं जा सकीं।';
  }

  @override
  String get exportVaultFailed => 'वॉल्ट निर्यात नहीं किया जा सका।';

  @override
  String get cameraFolderSaveFailed => 'कैमरा फ़ोल्डर सहेजा नहीं जा सका।';

  @override
  String get updateStatusCheck => 'अपडेट जाँचें';

  @override
  String get updateStatusChecking => 'जाँच हो रही है...';

  @override
  String get updateStatusUpToDate => 'आप नवीनतम संस्करण पर हैं';

  @override
  String get updateStatusAvailableGeneric => 'अपडेट उपलब्ध है';

  @override
  String updateStatusAvailableVersion(String version) {
    return '$version तक अपडेट उपलब्ध है';
  }

  @override
  String get updateStatusDownloading => 'अपडेट डाउनलोड हो रहा है...';

  @override
  String get updateStatusDownloaded => 'अपडेट डाउनलोड हो गया';

  @override
  String get updateStatusAwaitingPermission => 'जारी रखने के लिए ऐप इंस्टॉल की अनुमति दें';

  @override
  String get updateStatusInstalling => 'इंस्टॉलर खोला जा रहा है...';

  @override
  String get updateStatusError => 'अपडेट जाँचे नहीं जा सके। दोबारा कोशिश करने के लिए टैप करें।';

  @override
  String get updateSheetTitle => 'Orbit अपडेट करें';

  @override
  String get updateWhatsNew => 'नया क्या है';

  @override
  String get updateHighlightsFallback => 'बग फिक्स और परफ़ॉर्मेंस सुधार।';

  @override
  String updateVersionOnly(String version) {
    return 'संस्करण $version';
  }

  @override
  String updateVersionFrom(String current, String version) {
    return 'संस्करण $current → $version';
  }

  @override
  String get updateChecking => 'अपडेट जाँचे जा रहे हैं...';

  @override
  String get updateUpToDate => 'आप नवीनतम संस्करण पर हैं।';

  @override
  String get updateCheckFailed => 'अपडेट जाँचे नहीं जा सके।';

  @override
  String get updateCheckPrompt => 'Orbit का नवीनतम रिलीज़ जाँचें।';

  @override
  String get updateReadyToInstall => 'अपडेट इंस्टॉल के लिए तैयार है।';

  @override
  String get updateInstall => 'इंस्टॉल करें';

  @override
  String get updatePermissionMessage => 'अगली स्क्रीन में Orbit को ऐप इंस्टॉल करने दें, फिर यहाँ वापस आएँ। इंस्टॉलेशन अपने आप जारी रहेगा।';

  @override
  String get updatePermissionSettings => 'अनुमति सेटिंग्स खोलें';

  @override
  String get updateInstalling => 'सिस्टम इंस्टॉलर खोला जा रहा है...';

  @override
  String get updateErrorFallback => 'Orbit अपडेट नहीं हो सका।';

  @override
  String updateDownloading(String received) {
    return 'डाउनलोड हो रहा है... $received';
  }

  @override
  String updateDownloadProgress(int percent, String received, String total) {
    return '$percent% · $total में से $received';
  }

  @override
  String get recoveryNoKey => 'इस डिवाइस पर कोई वॉल्ट कुंजी संग्रहीत नहीं है।';

  @override
  String get recoveryReadFailed => 'वॉल्ट कुंजी पढ़ी नहीं जा सकी। फिर से कोशिश करें।';

  @override
  String get recoveryReading => 'पढ़ा जा रहा है...';

  @override
  String get recoveryShowButton => 'रिकवरी वाक्यांश दिखाएँ';

  @override
  String get recoveryNeedWords => 'दूसरे फ़ोन पर वॉल्ट खोलने के लिए आपको ये शब्द चाहिए। Orbit आपके लिए इन्हें रीसेट नहीं कर सकता।';

  @override
  String get recoveryCopied => 'रिकवरी वाक्यांश कॉपी हो गया';

  @override
  String get recoveryCopy => 'रिकवरी वाक्यांश कॉपी करें';

  @override
  String get recoveryHide => 'रिकवरी वाक्यांश छिपाएँ';

  @override
  String get recoveryWarning => 'जिसके पास ये 24 शब्द हों, वह आपका वॉल्ट पढ़ सकता है। इन्हें निजी रखें और कभी साझा न करें।';

  @override
  String get onboardingCreateFailed => 'वॉल्ट बनाया नहीं जा सका। फिर से कोशिश करें।';

  @override
  String get onboardingPhraseReadFailed => 'वह वाक्यांश पढ़ा नहीं जा सका। फिर से कोशिश करें।';

  @override
  String get onboardingSaveKeyFailed => 'वॉल्ट कुंजी सहेजी नहीं जा सकी। फिर से कोशिश करें।';

  @override
  String get restoreErrorWrongWordCount => 'रिकवरी वाक्यांश में 24 शब्द होते हैं। गिनती जाँचें और फिर से कोशिश करें।';

  @override
  String get restoreErrorUnknownWord => 'इनमें से एक शब्द रिकवरी शब्द सूची में नहीं है।';

  @override
  String get restoreErrorBadChecksum => 'ये शब्द मान्य रिकवरी वाक्यांश नहीं बनाते।';

  @override
  String get welcomeTagline => 'अपनी फ़ाइलें निजी तौर पर अपने Telegram खाते में सहेजें। सब कुछ एन्क्रिप्टेड रहता है।';

  @override
  String get welcomeNoAccount => 'कोई Orbit खाता नहीं। कोई Orbit सर्वर नहीं।';

  @override
  String get welcomeCreateVault => 'वॉल्ट बनाएँ';

  @override
  String get welcomeCreatingVault => 'वॉल्ट बनाया जा रहा है...';

  @override
  String get welcomeRestoreVault => 'वॉल्ट पुनर्स्थापित करें';

  @override
  String get welcomeTelegramSignIn => 'Telegram से साइन इन करें';

  @override
  String get restoreBackTooltip => 'स्वागत पर वापस जाएँ';

  @override
  String get restoreTitle => 'वॉल्ट पुनर्स्थापित करें';

  @override
  String get restoreSubtitle => 'इस वॉल्ट को बनाते समय सहेजा गया 24 शब्दों का रिकवरी वाक्यांश दर्ज करें।';

  @override
  String get restorePhraseHelper => '24 शब्द, स्पेस से अलग।';

  @override
  String get restoringVault => 'वॉल्ट पुनर्स्थापित हो रहा है...';

  @override
  String get restoreTelegramConnectedDetail => 'Telegram खाता जुड़ गया। अपना वॉल्ट खोलने के लिए पुनर्स्थापित करें।';

  @override
  String get restoreTelegramConnectDetail => 'Telegram चैनल में सहेजा है? पहले वही खाता जोड़ें, फिर अपना वाक्यांश दर्ज करें।';

  @override
  String get restoreTelegramConnected => 'Telegram जुड़ गया';

  @override
  String get restoreTelegramConnect => 'Telegram खाता जोड़ें';

  @override
  String get telegramConfirmTitle => 'आप जुड़ गए हैं';

  @override
  String get telegramCreateVault => 'नया वॉल्ट बनाएँ';

  @override
  String get telegramCreatingVault => 'वॉल्ट बनाया जा रहा है...';

  @override
  String get telegramCreateVaultHelper => 'नई शुरुआत करें।';

  @override
  String get telegramRestoreExisting => 'मौजूदा वॉल्ट पुनर्स्थापित करें';

  @override
  String get telegramRestoreExistingHelper => 'अपना 24 शब्दों वाला रिकवरी वाक्यांश इस्तेमाल करें।';

  @override
  String get telegramFilledFromClipboard => 'क्लिपबोर्ड से भरा गया।';

  @override
  String get telegramBrowserFailed => 'ब्राउज़र नहीं खुल सका। my.telegram.org/apps पर जाएँ';

  @override
  String get telegramCouldNotContinue => 'Telegram से कनेक्ट नहीं हो सका। फिर से कोशिश करें।';

  @override
  String get telegramEnterApiId => 'मान्य API ID दर्ज करें।';

  @override
  String get telegramEnterApiHash => 'अपना API हैश दर्ज करें।';

  @override
  String get telegramMissingCredentials => 'साइन-इन शुरू नहीं हो सका। फिर से कोशिश करें।';

  @override
  String get telegramSaveCredentialsFailed => 'आपका Telegram साइन-इन सहेजा नहीं जा सका। फिर से कोशिश करें।';

  @override
  String get telegramEnterPhone => 'अपना फ़ोन नंबर दर्ज करें।';

  @override
  String get telegramEnterCode => 'Telegram द्वारा भेजा गया कोड दर्ज करें।';

  @override
  String get telegramCodeResent => 'कोड फिर से भेजा गया। Telegram देखें।';

  @override
  String get telegramEnterPassword => 'अपना पासवर्ड दर्ज करें।';

  @override
  String get telegramOtherDeviceTitle => 'दूसरे तरीके से साइन इन करें';

  @override
  String get telegramOtherDeviceMessage => 'QR साइन-इन अभी समर्थित नहीं है। वापस जाकर फ़ोन कोड से साइन इन करें।';

  @override
  String get telegramRegistrationTitle => 'पंजीकरण ज़रूरी है';

  @override
  String get telegramRegistrationMessage => 'Telegram ने इस नंबर को पंजीकृत करने के लिए कहा है। यह संस्करण पंजीकरण पूरा नहीं कर सकता। वापस जाकर दूसरा नंबर आज़माएँ।';

  @override
  String get telegramFinishingSignIn => 'साइन-इन पूरा हो रहा है...';

  @override
  String get telegramSignInEndedTitle => 'Telegram साइन-इन समाप्त हो गया';

  @override
  String get telegramSignInEndedMessage => 'यह साइन-इन प्रयास समाप्त हो गया। वापस जाकर फिर से कोशिश करें।';

  @override
  String get telegramConnecting => 'Telegram से कनेक्ट हो रहा है...';

  @override
  String get telegramCredentialsSubtitle => 'जारी रखने के लिए अपनी Telegram ऐप का विवरण दर्ज करें।';

  @override
  String get telegramLegalDisclosure => 'Orbit Telegram से संबद्ध नहीं है।';

  @override
  String get telegramOpenApiPage => 'my.telegram.org खोलें';

  @override
  String get telegramApiSteps => '1. ब्राउज़र में साइन इन करें।\n2. API development tools खोलें और एक ऐप बनाएँ।\n3. API ID कॉपी करें, फिर API hash। लौटने पर Orbit बॉक्स भर देता है।';

  @override
  String get telegramApiIdLabel => 'API ID';

  @override
  String get telegramApiHashLabel => 'API हैश';

  @override
  String get telegramApiFreeNote => 'अपने ऐप के लिए ये मुफ़्त में my.telegram.org से लें';

  @override
  String get telegramContinue => 'आगे बढ़ें';

  @override
  String get telegramPhoneTitle => 'अपना फ़ोन नंबर दर्ज करें';

  @override
  String get telegramPhoneSubtitle => 'Telegram इस नंबर पर एक कोड भेजता है।';

  @override
  String get telegramPhoneLabel => 'फ़ोन नंबर';

  @override
  String get telegramCountryCode => 'देश कोड';

  @override
  String get telegramCountrySearch => 'देश या कोड खोजें';

  @override
  String get telegramSendCode => 'कोड भेजें';

  @override
  String get telegramCodeTitle => 'कोड दर्ज करें';

  @override
  String get telegramCodeSubtitle => 'Telegram द्वारा भेजा गया कोड टाइप करें।';

  @override
  String get telegramCodeLabel => 'कोड';

  @override
  String get telegramResendCode => 'कोड फिर से भेजें';

  @override
  String get telegramVerifyCode => 'कोड सत्यापित करें';

  @override
  String get telegramPasswordTitle => 'अपना पासवर्ड दर्ज करें';

  @override
  String get telegramPasswordSubtitle => 'आपके खाते में दो-चरणीय पासवर्ड है।';

  @override
  String telegramPasswordHint(String hint) {
    return 'संकेत: $hint';
  }

  @override
  String get telegramPasswordLabel => 'पासवर्ड';

  @override
  String get telegramSignInButton => 'साइन इन करें';

  @override
  String get telegramConnectingButton => 'कनेक्ट हो रहा है...';

  @override
  String get libraryImportTooltip => 'फ़ाइल इम्पोर्ट करें';

  @override
  String get libraryImport => 'इम्पोर्ट करें';

  @override
  String get libraryLoadMoreFailed => 'और लोड नहीं हो सका। दोबारा कोशिश करने के लिए टैप करें।';

  @override
  String get libraryOptionsTooltip => 'लाइब्रेरी विकल्प';

  @override
  String get libraryNewFolder => 'नया फ़ोल्डर';

  @override
  String get libraryRewindThisFolder => 'इस फ़ोल्डर को रीवाइंड करें';

  @override
  String get librarySearchTooltip => 'खोजें';

  @override
  String get librarySearchPlaceholder => 'फ़ाइलें खोजें';

  @override
  String get libraryEncryptedOnPhone => 'इस फ़ोन पर एन्क्रिप्टेड';

  @override
  String libraryEncryptedSemantics(String files, String folders) {
    return 'इस फ़ोन पर एन्क्रिप्टेड, $files, $folders। स्वास्थ्य खोलता है।';
  }

  @override
  String libraryCategorySemantics(String label, String count, String page) {
    return '$label, $count। $page पृष्ठ खोलता है।';
  }

  @override
  String get homeCategoriesTitle => 'श्रेणियाँ';

  @override
  String get homeViewAll => 'सभी देखें';

  @override
  String get homeCategoryApps => 'ऐप्स';

  @override
  String get homeCollectionsTitle => 'संग्रह';

  @override
  String get homeSafeFolder => 'सेफ़ फ़ोल्डर';

  @override
  String get homeSafeFolderSoon => 'सेफ़ फ़ोल्डर जल्द आ रहा है';

  @override
  String get libraryShowListTooltip => 'सूची दिखाएँ';

  @override
  String get libraryShowGridTooltip => 'ग्रिड दिखाएँ';

  @override
  String get libraryVaultOpenFailed => 'सहेजा गया वॉल्ट नहीं खुल सका।';

  @override
  String get libraryLoadFailed => 'लाइब्रेरी लोड नहीं हो सकी।';

  @override
  String get libraryEmptyTitle => 'अभी यहाँ कुछ नहीं है';

  @override
  String get libraryEmptyBody => 'फ़ाइलें जोड़ने के लिए इम्पोर्ट करें पर टैप करें। सहेजने से पहले उन्हें इसी फ़ोन पर एन्क्रिप्ट किया जाता है, इसलिए आपका फ़ोल्डर इस डिवाइस पर निजी रहता है।';

  @override
  String libraryMoreActionsTooltip(String name) {
    return '$name के लिए और विकल्प';
  }

  @override
  String get librarySaveCopy => 'कॉपी सहेजें';

  @override
  String get libraryRenameNameLabel => 'नाम';

  @override
  String get libraryRenamed => 'नाम बदल गया।';

  @override
  String get libraryRenameFailed => 'उस आइटम का नाम नहीं बदला जा सका।';

  @override
  String get librarySaveCopyDialogTitle => 'कॉपी यहाँ सहेजें';

  @override
  String librarySaved(String name) {
    return '$name सहेजी गई।';
  }

  @override
  String get librarySaveFailed => 'वह फ़ाइल सहेजी नहीं जा सकी।';

  @override
  String get libraryFilePickerFailed => 'फ़ाइल चुनने वाला नहीं खुल सका।';

  @override
  String get libraryCouldNotReadFile => 'वह फ़ाइल पढ़ी नहीं जा सकी।';

  @override
  String libraryAddedFiles(int added) {
    return 'ट्रांसफ़र में $added फ़ाइलें जोड़ी गईं';
  }

  @override
  String libraryAddedSomeFiles(int added, int total) {
    return 'ट्रांसफ़र में $total में से $added फ़ाइलें जोड़ी गईं';
  }

  @override
  String get libraryFolderNameLabel => 'फ़ोल्डर का नाम';

  @override
  String get libraryFolderCreated => 'फ़ोल्डर बन गया।';

  @override
  String get libraryFolderCreateFailed => 'फ़ोल्डर नहीं बनाया जा सका।';

  @override
  String get movedToTrash => 'ट्रैश में भेजा गया।';

  @override
  String get libraryDeleteFailed => 'वह आइटम हटाया नहीं जा सका।';

  @override
  String libraryRestored(String name) {
    return '$name पुनर्स्थापित किया गया।';
  }

  @override
  String get libraryRestoreFailed => 'वह आइटम पुनर्स्थापित नहीं किया जा सका।';

  @override
  String get detailsType => 'प्रकार';

  @override
  String get detailsSize => 'आकार';

  @override
  String get detailsLocation => 'स्थान';

  @override
  String get detailsModified => 'संशोधित';

  @override
  String get detailsStored => 'संग्रहित';

  @override
  String get detailsEncryptedBeforeStorage => 'सहेजने से पहले एन्क्रिप्टेड';

  @override
  String detailsFileType(String type) {
    return '$type फ़ाइल';
  }

  @override
  String get categoryLoadFailedTitle => 'फ़ाइलें लोड नहीं हो सकीं';

  @override
  String get categoryLoadFailedBody => 'इस फ़ोन पर लाइब्रेरी नहीं पढ़ी जा सकी। फिर से कोशिश करें।';

  @override
  String get categoryBackToLibrary => 'लाइब्रेरी पर वापस जाएँ';

  @override
  String get categoryEmptyBody => 'इस श्रेणी की फ़ाइलें आपके सभी फ़ोल्डरों से यहाँ दिखती हैं, सबसे नई पहले।';

  @override
  String get categoryEmptyImages => 'अभी कोई तस्वीर नहीं';

  @override
  String get categoryEmptyVideos => 'अभी कोई वीडियो नहीं';

  @override
  String get categoryEmptyAudio => 'अभी कोई ऑडियो नहीं';

  @override
  String get categoryEmptyDocuments => 'अभी कोई दस्तावेज़ नहीं';

  @override
  String get categoryEmptyOther => 'अभी कोई अन्य फ़ाइल नहीं';

  @override
  String get categoryEmptyAll => 'अभी कोई फ़ाइल नहीं';

  @override
  String get categoryToday => 'आज';

  @override
  String get categoryYesterday => 'बीता कल';

  @override
  String get recentEarlier => 'पहले';

  @override
  String daysAgo(int days) {
    return '$days दिन पहले';
  }

  @override
  String get monthJan => 'जन॰';

  @override
  String get monthFeb => 'फ़र॰';

  @override
  String get monthMar => 'मार्च';

  @override
  String get monthApr => 'अप्रैल';

  @override
  String get monthMay => 'मई';

  @override
  String get monthJun => 'जून';

  @override
  String get monthJul => 'जुल॰';

  @override
  String get monthAug => 'अग॰';

  @override
  String get monthSep => 'सित॰';

  @override
  String get monthOct => 'अक्तू॰';

  @override
  String get monthNov => 'नव॰';

  @override
  String get monthDec => 'दिस॰';

  @override
  String get weekdayMonShort => 'सोम';

  @override
  String get weekdayTueShort => 'मंगल';

  @override
  String get weekdayWedShort => 'बुध';

  @override
  String get weekdayThuShort => 'गुरु';

  @override
  String get weekdayFriShort => 'शुक्र';

  @override
  String get weekdaySatShort => 'शनि';

  @override
  String get weekdaySunShort => 'रवि';

  @override
  String get recentLoadFailed => 'हालिया फ़ाइलें लोड नहीं हो सकीं।';

  @override
  String get recentEmptyTitle => 'कोई हालिया फ़ाइल नहीं';

  @override
  String get recentEmptyBody => 'आपकी हर इम्पोर्ट की गई फ़ाइल आपके सभी फ़ोल्डरों से यहाँ दिखती है, सबसे नई पहले।';

  @override
  String get recentBrowseLibrary => 'लाइब्रेरी देखें';

  @override
  String get searchHint => 'नाम खोजें';

  @override
  String get searchClearTooltip => 'खोज साफ़ करें';

  @override
  String get searchEmptyTitle => 'अपनी वॉल्ट में खोजें';

  @override
  String get searchEmptyBody => 'खोजने के लिए नाम लिखें। मिलान इसी फ़ोन पर रहता है।';

  @override
  String get searchRecent => 'हालिया खोजें';

  @override
  String get searchSuggestionsTitle => 'आप शायद यह ढूंढ रहे हों';

  @override
  String get searchFiltersTitle => 'फ़िल्टर';

  @override
  String get searchByNameOnly => 'केवल नाम से खोजें';

  @override
  String get utilitiesTitle => 'उपयोगिताएँ';

  @override
  String get searchFailedTitle => 'खोज नहीं हो सकी।';

  @override
  String get searchFailedBody => 'थोड़ी देर में फिर से कोशिश करें।';

  @override
  String get searchNoMatchesTitle => 'कोई मिलान नहीं।';

  @override
  String get searchNoMatchesBody => 'छोटा प्रीफ़िक्स या दूसरा नाम आज़माएँ।';

  @override
  String get trashLoadFailed => 'ट्रैश लोड नहीं हो सका।';

  @override
  String get trashEmptyTitle => 'ट्रैश खाली है।';

  @override
  String get trashEmptyBody => 'हटाई गई फ़ाइलें आपके पुनर्स्थापित करने या हमेशा के लिए हटाने तक यहाँ रहती हैं।';

  @override
  String get trashPurge => 'हमेशा के लिए हटाएँ';

  @override
  String get trashDeleteConfirmTitle => 'हमेशा के लिए हटाएँ?';

  @override
  String get deleteConfirmTitle => 'ट्रैश में ले जाएँ?';

  @override
  String get deleteConfirmAction => 'ट्रैश में ले जाएँ';

  @override
  String deleteConfirmSingleBody(String name) {
    return '$name को ट्रैश में ले जाया जाएगा। आप इसे बाद में वापस ला सकते हैं।';
  }

  @override
  String deleteConfirmManyBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count आइटम ट्रैश में ले जाए जाएँगे। आप उन्हें बाद में वापस ला सकते हैं।',
      one: '1 आइटम ट्रैश में ले जाया जाएगा। आप इसे बाद में वापस ला सकते हैं।',
    );
    return '$_temp0';
  }

  @override
  String get exportConfirmTitle => 'डिक्रिप्टेड फ़ाइलें एक्सपोर्ट करें?';

  @override
  String get exportConfirmBody => 'हर फ़ाइल आपकी चुनी हुई फ़ोल्डर में प्लेनटेक्स्ट के रूप में लिखी जाएगी। वह डिक्रिप्टेड कॉपी आपके हटाने तक वॉल्ट के बाहर रहेगी।';

  @override
  String get exportConfirmAction => 'फ़ोल्डर चुनें';

  @override
  String get cameraFolderRemoveConfirmTitle => 'कैमरा फ़ोल्डर हटाएँ?';

  @override
  String cameraFolderRemoveConfirmBody(String path) {
    return '$path से अपने आप इम्पोर्ट करना बंद हो जाएगा।';
  }

  @override
  String get cancelUploadConfirmTitle => 'अपलोड रद्द करें?';

  @override
  String cancelUploadConfirmBody(String name) {
    return '$name अपलोड होना बंद हो जाएगा और अधूरे ट्रांसफ़र डेटा को हटा दिया जाएगा।';
  }

  @override
  String trashDeleteConfirmBody(String name) {
    return '$name और उसके अंदर की सब कुछ हट जाएगी। इसे पूर्ववत नहीं किया जा सकता।';
  }

  @override
  String trashDeleted(String name) {
    return '$name हटा दिया गया।';
  }

  @override
  String get trashPurgeFailed => 'वह आइटम हमेशा के लिए हटाया नहीं जा सका।';

  @override
  String get rewindTitle => 'रीवाइंड';

  @override
  String get rewindLoadFailed => 'इतिहास लोड नहीं हो सका।';

  @override
  String get rewindEmptyTitle => 'अभी कोई इतिहास नहीं।';

  @override
  String get rewindEmptyBody => 'इस फ़ोल्डर में किए गए बदलाव यहाँ दिखाई देंगे।';

  @override
  String get rewindNothingAtTime => 'इस समय इस फ़ोल्डर में कुछ नहीं था।';

  @override
  String get rewindRestoreName => 'नाम पुनर्स्थापित करें';

  @override
  String get rewindDeleted => 'हटाया गया';

  @override
  String rewindRenamedTo(String name) {
    return 'नाम बदलकर $name कर दिया गया।';
  }

  @override
  String get rewindRenameFailed => 'उस आइटम का नाम नहीं बदला जा सका।';

  @override
  String get healthRepairNone => 'कोई भी हिस्सा ठीक नहीं हो सका। पैरिटी गायब या खराब हो सकती है।';

  @override
  String get healthRepairedOne => 'पैरिटी से 1 हिस्सा ठीक किया गया।';

  @override
  String healthRepairedMany(int count) {
    return 'पैरिटी से $count हिस्से ठीक किए गए।';
  }

  @override
  String get healthRepairFailed => 'मरम्मत पूरी नहीं हो सकी। फिर से कोशिश करें।';

  @override
  String get healthUnknownFile => 'अज्ञात फ़ाइल';

  @override
  String get healthScanningButton => 'जाँच हो रही है...';

  @override
  String get healthScanAgain => 'फिर से जाँचें';

  @override
  String get healthPartsChecked => 'जाँचे गए हिस्से';

  @override
  String get healthMissing => 'गायब';

  @override
  String get healthUnreadable => 'अपठनीय';

  @override
  String get healthMissingStatus => 'गायब';

  @override
  String get healthUnreadableStatus => 'अपठनीय';

  @override
  String get healthIssuesSection => 'समस्याएँ';

  @override
  String get healthParityInfo => 'Orbit बहु-भाग फ़ाइलों के लिए पैरिटी रखता है। मरम्मत बचे हुए हिस्सों और पैरिटी से गायब हिस्सा फिर से बनाती है। अगर पैरिटी गायब है या बहुत सारे हिस्से नहीं हैं, तो Orbit बता देता है और कुछ नहीं बदलता।';

  @override
  String get healthRepairing => 'मरम्मत हो रही है...';

  @override
  String get healthRepairButton => 'गायब हिस्से ठीक करें';

  @override
  String get healthStatusFailed => 'जाँच पूरी नहीं हो सकी। फिर से कोशिश करें।';

  @override
  String get healthStatusChecking => 'संग्रहीत हिस्से जाँचे जा रहे हैं...';

  @override
  String get healthStatusNotChecked => 'अभी जाँचा नहीं गया।';

  @override
  String get healthStatusNothingToCheck => 'अभी जाँचने के लिए कुछ नहीं है।';

  @override
  String get healthStatusAllIntact => 'जाँचे गए सभी हिस्से सही हैं।';

  @override
  String get healthStatusOneNeedsAttention => '1 हिस्से पर ध्यान देने की ज़रूरत है।';

  @override
  String healthStatusManyNeedAttention(int count) {
    return '$count हिस्सों पर ध्यान देने की ज़रूरत है।';
  }

  @override
  String get healthLastCheckedReading => 'केवल स्थानीय सिफ़रटेक्स्ट पढ़ा जा रहा है।';

  @override
  String get healthLastCheckedImportThenScan => 'एक फ़ाइल इम्पोर्ट करें, फिर से जाँचें।';

  @override
  String healthLastChecked(String time) {
    return 'आख़िरी जाँच $time';
  }

  @override
  String get healthRingSemanticsNoParts => 'वॉल्ट स्वास्थ्य, कोई हिस्सा जाँचा नहीं गया';

  @override
  String healthRingSemanticsPercent(int percent) {
    return 'वॉल्ट स्वास्थ्य, $percent प्रतिशत सत्यापित';
  }

  @override
  String get healthVerified => 'सत्यापित';

  @override
  String healthPartStatus(int number, String status) {
    return 'हिस्सा $number · $status';
  }

  @override
  String healthPartStatusWithDetail(int number, String status, String detail) {
    return 'हिस्सा $number · $status · $detail';
  }

  @override
  String get viewerOpenFailed => 'यह फ़ाइल नहीं खुल सकी।';

  @override
  String get viewerOpeningFile => 'फ़ाइल खोली जा रही है';

  @override
  String get viewerShowImageFailed => 'यह तस्वीर नहीं दिखाई जा सकी।';

  @override
  String get viewerReadFileFailed => 'यह फ़ाइल पढ़ी नहीं जा सकी।';

  @override
  String get viewerReadingDocument => 'दस्तावेज़ पढ़ा जा रहा है';

  @override
  String get viewerPreviousImage => 'पिछली तस्वीर';

  @override
  String get viewerNextImage => 'अगली तस्वीर';

  @override
  String get viewerDoubleTapZoom => 'ज़ूम करने के लिए दो बार टैप करें';

  @override
  String get viewerResetZoom => 'ज़ूम रीसेट करें';

  @override
  String viewerPageIndicator(int current, int total) {
    return '$total में से $current';
  }

  @override
  String viewerPageSemantics(int current, int total, String name) {
    return '$total में से तस्वीर $current, $name';
  }

  @override
  String get viewerDeleteFailed => 'वह फ़ाइल हटाई नहीं जा सकी।';

  @override
  String get viewerRestoreFailed => 'वह फ़ाइल पुनर्स्थापित नहीं की जा सकी।';

  @override
  String transfersActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count सक्रिय',
      one: '1 सक्रिय',
    );
    return '$_temp0';
  }

  @override
  String get transfersLoadFailed => 'ट्रांसफ़र लोड नहीं हो सके।';

  @override
  String get transfersEmptyTitle => 'कुछ भी ट्रांज़िट में नहीं है';

  @override
  String get transfersEmptyBody => 'आपकी इम्पोर्ट की गई फ़ाइलें यहाँ दिखती हैं। Orbit खुला रहने पर अपलोड चलते हैं और इस स्क्रीन से बाहर जाने पर भी अपनी जगह बनाए रखते हैं।';

  @override
  String get transfersBrowseLibrary => 'लाइब्रेरी देखें';

  @override
  String get transfersActionUnavailable => 'यह क्रिया अभी उपलब्ध नहीं है।';

  @override
  String get transfersCompletedSection => 'पूर्ण';

  @override
  String get transfersPreparing => 'तैयार हो रहा है';

  @override
  String get transfersStateUploading => 'अपलोड हो रहा है';

  @override
  String get transfersStateWaiting => 'प्रतीक्षा में';

  @override
  String get transfersStatePaused => 'रुका हुआ';

  @override
  String get transfersStateFailed => 'विफल';

  @override
  String get transfersStateComplete => 'पूर्ण';

  @override
  String get transfersStateCancelled => 'रद्द';

  @override
  String get transfersEstimating => 'अनुमान लगाया जा रहा है';

  @override
  String transfersSpeedLeft(String speed, String eta) {
    return '$speed · $eta बाकी';
  }

  @override
  String transfersPartsProgress(int done, int total) {
    return '$total में से $done हिस्से';
  }

  @override
  String transfersBytesProgress(String done, String total) {
    return '$total में से $done';
  }

  @override
  String get transfersPausing => 'रोका जा रहा है…';

  @override
  String get transfersResuming => 'फिर से शुरू हो रहा है…';

  @override
  String get transfersCancelling => 'रद्द किया जा रहा है…';

  @override
  String get transfersRetrying => 'फिर से कोशिश हो रही है…';

  @override
  String get transfersPrioritizing => 'प्राथमिकता दी जा रही है…';

  @override
  String get transferPause => 'रोकें';

  @override
  String get transferResume => 'फिर से शुरू करें';

  @override
  String get transferPrioritize => 'प्राथमिकता दें';

  @override
  String transferCancelSemantics(String name) {
    return '$name का अपलोड रद्द करें';
  }

  @override
  String transferPauseSemantics(String name) {
    return '$name का अपलोड रोकें';
  }

  @override
  String transferPrioritizeSemantics(String name) {
    return '$name के अपलोड को प्राथमिकता दें';
  }

  @override
  String transferResumeSemantics(String name) {
    return '$name का अपलोड फिर से शुरू करें';
  }

  @override
  String transferRetrySemantics(String name) {
    return '$name का अपलोड फिर से आज़माएँ';
  }

  @override
  String get filterAll => 'सभी';

  @override
  String get filterImages => 'तस्वीरें';

  @override
  String get filterVideos => 'वीडियो';

  @override
  String get filterAudio => 'ऑडियो';

  @override
  String get filterDocuments => 'दस्तावेज़';

  @override
  String get filterOther => 'अन्य';

  @override
  String get settingsOcrTitle => 'डिवाइस पर OCR';

  @override
  String get settingsOcrSubtitle => 'इस फ़ोन पर फ़ोटो और PDF में टेक्स्ट पहचानें. टेक्स्ट और टैग आपकी एन्क्रिप्टेड डेटाबेस में रहते हैं और कुछ भी सर्वर पर नहीं भेजा जाता.';

  @override
  String get settingsOcrSemantics => 'डिवाइस पर OCR';

  @override
  String get settingsOcrSaveFailed => 'OCR सेटिंग सेव नहीं हो सकी.';

  @override
  String get settingsResilienceSection => 'लचीलापन';

  @override
  String get settingsResilientTitle => 'लचीला मोड';

  @override
  String get settingsResilientSubtitle => 'गुम हिस्सों को फिर से बनाने के लिए एन्क्रिप्टेड पैरिटी शार्ड्स को दूसरे निजी Telegram चैनल में रखता है. Telegram-आधारित वॉल्ट के लिए उपलब्ध. लागू करने के लिए वॉल्ट को फिर से खोलें.';

  @override
  String get settingsResilientSemantics => 'लचीला मोड';

  @override
  String get settingsResilientSaveFailed => 'लचीले मोड की सेटिंग सेव नहीं हो सकी.';

  @override
  String get viewerOcrTooltip => 'टेक्स्ट पहचानें';

  @override
  String get ocrSheetTitle => 'डिवाइस पर OCR';

  @override
  String get ocrNotice => 'यह इस फ़ोन पर चलता है. पहचाना गया टेक्स्ट और टैग आपकी एन्क्रिप्टेड वॉल्ट डेटाबेस में ही रहते हैं.';

  @override
  String get ocrScanning => 'इस डिवाइस पर टेक्स्ट पढ़ा जा रहा है...';

  @override
  String get ocrUnavailable => 'इस डिवाइस पर OCR उपलब्ध नहीं है.';

  @override
  String get ocrFailed => 'इस फ़ाइल से टेक्स्ट नहीं पढ़ा जा सका.';

  @override
  String get ocrEmpty => 'इस फ़ाइल में कोई टेक्स्ट नहीं मिला.';

  @override
  String get ocrBusy => 'OCR पहले से चल रहा है.';

  @override
  String get ocrRecognizedText => 'पहचाना गया टेक्स्ट';

  @override
  String get ocrTagsLabel => 'टैग';

  @override
  String get ocrTagFieldHint => 'टैग जोड़ें';

  @override
  String get ocrTagAddTooltip => 'टैग जोड़ें';

  @override
  String ocrRemoveTagSemantics(String tag) {
    return 'टैग $tag हटाएँ';
  }

  @override
  String get ocrScanAgain => 'फिर से स्कैन करें';

  @override
  String get ocrSaveFailed => 'इस फ़ोन पर टैग सेव नहीं हो सके.';

  @override
  String get ocrSave => 'सेव करें';

  @override
  String get ocrSaved => 'इस फ़ोन पर सेव हो गया.';

  @override
  String get actionMove => 'स्थानांतरित करें';

  @override
  String get actionCopy => 'कॉपी करें';

  @override
  String get actionShare => 'शेयर करें';

  @override
  String get actionOpen => 'खोलें';

  @override
  String get actionOpenWith => 'इसके साथ खोलें';

  @override
  String get actionHistory => 'इतिहास';

  @override
  String get actionFavorite => 'पसंदीदा';

  @override
  String get actionHide => 'आर्काइव करें';

  @override
  String get actionCompress => 'कंप्रेस करें';

  @override
  String get actionSelectAll => 'सभी चुनें';

  @override
  String get actionClearAll => 'सभी हटाएँ';

  @override
  String get actionCloseSelection => 'चयन बंद करें';

  @override
  String get actionUnlock => 'अनलॉक करें';

  @override
  String get actionGo => 'जाएँ';

  @override
  String get actionDone => 'हो गया';

  @override
  String get actionClear => 'साफ़ करें';

  @override
  String selectionCount(int count) {
    return '$count चयनित';
  }

  @override
  String commonVaultPath(String path) {
    return 'वॉल्ट / $path';
  }

  @override
  String libraryLocationPath(String path) {
    return 'लाइब्रेरी / $path';
  }

  @override
  String get detailsCreated => 'बनाया गया';

  @override
  String get sidebarQuickAccess => 'त्वरित पहुँच';

  @override
  String get favoritesTitle => 'पसंदीदा';

  @override
  String get sidebarCategories => 'श्रेणियाँ';

  @override
  String get hiddenItemsTitle => 'आर्काइव';

  @override
  String get storageTitle => 'स्टोरेज';

  @override
  String get sidebarRecentFolders => 'हाल के फ़ोल्डर';

  @override
  String hiddenItemShown(String name) {
    return '$name अब वापस लाइब्रेरी में है।';
  }

  @override
  String get hiddenUnhideFailed => 'उस आइटम को आर्काइव से वापस नहीं लाया जा सका।';

  @override
  String get hiddenEmptyTitle => 'आर्काइव खाली है';

  @override
  String get hiddenEmptyBody => 'लाइब्रेरी से आर्काइव किए गए आइटम यहाँ दिखते हैं।';

  @override
  String get favoritesEmptyTitle => 'अभी कोई पसंदीदा नहीं';

  @override
  String get favoritesEmptyBody => 'फ़ाइलों और फ़ोल्डरों को स्टार करें ताकि वे यहाँ दिखें।';

  @override
  String get hiddenUnhideButton => 'वापस लाएँ';

  @override
  String get hiddenItemSubtitle => 'आर्काइव किया गया';

  @override
  String get libraryHideFromLibrary => 'आर्काइव में ले जाएँ';

  @override
  String get historyOpFolderCreated => 'फ़ोल्डर बनाया गया';

  @override
  String get historyOpVersionAdded => 'संस्करण जोड़ा गया';

  @override
  String get historyOpFileAdded => 'फ़ाइल जोड़ी गई';

  @override
  String historyOpAdded(String name) {
    return '$name जोड़ा गया';
  }

  @override
  String get historyOpRenamed => 'नाम बदला गया';

  @override
  String historyOpRenamedTo(String name) {
    return '$name में नाम बदला गया';
  }

  @override
  String get historyOpMoved => 'स्थानांतरित किया गया';

  @override
  String get historyOpMovedToTrashLower => 'ट्रैश में ले जाया गया';

  @override
  String get historyOpMovedToTrash => 'ट्रैश में ले जाया गया';

  @override
  String get historyOpRestored => 'पुनर्स्थापित किया गया';

  @override
  String get historyOpRestoredFromTrash => 'ट्रैश से पुनर्स्थापित किया गया';

  @override
  String get historyOpPermanentlyDeleted => 'स्थायी रूप से हटाया गया';

  @override
  String get historyOpDeletedPermanently => 'स्थायी रूप से हटाया गया';

  @override
  String get historyOpCreatedFolder => 'फ़ोल्डर बनाया गया';

  @override
  String get historyOpImportedFile => 'फ़ाइल आयात की गई';

  @override
  String get historyLoadFailedTitle => 'इतिहास लोड नहीं हो सका';

  @override
  String get historyEmptyTitle => 'अभी कोई इतिहास नहीं';

  @override
  String get historyEmptyBody => 'इस आइटम के बदलाव यहाँ दिखेंगे।';

  @override
  String get favoriteRemove => 'पसंदीदा से हटाएँ';

  @override
  String get favoriteAdd => 'पसंदीदा में जोड़ें';

  @override
  String get favoriteRemoveShort => 'पसंदीदा हटाएँ';

  @override
  String get libraryBrowseArchive => 'संग्रह देखें';

  @override
  String get batchRenameTitle => 'बैच में नाम बदलें';

  @override
  String batchSelected(int count) {
    return '$count आइटम चयनित';
  }

  @override
  String get batchPrefixLabel => 'उपसर्ग';

  @override
  String get batchSuffixLabel => 'प्रत्यय';

  @override
  String get batchAddNumbering => 'नंबरिंग जोड़ें';

  @override
  String get batchStartAtLabel => 'शुरुआत करें';

  @override
  String batchRenamedMany(int count) {
    return '$count आइटम का नाम बदला गया।';
  }

  @override
  String get batchRenameFailed => 'उन आइटमों का नाम नहीं बदला जा सका।';

  @override
  String movedCountToTrash(int count) {
    return '$count आइटम ट्रैश में ले जाए गए।';
  }

  @override
  String restoredCountItems(int count) {
    return '$count आइटम पुनर्स्थापित किए गए।';
  }

  @override
  String get hiddenFromLibrary => 'आर्काइव में ले जाया गया।';

  @override
  String hiddenCountItems(int count) {
    return '$count आइटम आर्काइव में ले जाए गए।';
  }

  @override
  String get libraryHideFailed => 'उस आइटम को आर्काइव में नहीं ले जाया जा सका।';

  @override
  String get favoriteAdded => 'पसंदीदा में जोड़ा गया।';

  @override
  String get favoriteRemoved => 'पसंदीदा से हटाया गया।';

  @override
  String get favoriteUpdateFailed => 'पसंदीदा अपडेट नहीं हो सके।';

  @override
  String get shareOutsideTitle => 'Orbit के बाहर शेयर करें?';

  @override
  String shareCountTitle(int count) {
    return '$count फ़ाइलें शेयर करें?';
  }

  @override
  String shareCountOutsideTitle(int count) {
    return 'Orbit के बाहर $count फ़ाइलें शेयर करें?';
  }

  @override
  String get openOutsideTitle => 'Orbit के बाहर खोलें?';

  @override
  String get outboundConfirmBody => 'Orbit एक अस्थायी फ़ोल्डर में सादी प्रति डिक्रिप्ट करेगा ताकि दूसरा ऐप उसे पढ़ सके। जब तक यह वॉल्ट के बाहर रहती है, यह सादी प्रति Orbit के एन्क्रिप्शन से बाहर रहती है।';

  @override
  String get recentShareConfirmBody => 'यह एक सादी प्रति को Orbit के अस्थायी ऐप स्टोरेज में डिक्रिप्ट करता है जहाँ दूसरे ऐप उसे पढ़ सकते हैं। यह प्रति इसी फ़ोन पर रहती है।';

  @override
  String get shareSelectFiles => 'शेयर करने के लिए फ़ाइलें चुनें।';

  @override
  String get shareUnavailable => 'अभी शेयरिंग उपलब्ध नहीं है।';

  @override
  String get shareFilesFailed => 'उन फ़ाइलों को शेयर नहीं किया जा सका।';

  @override
  String get openFileNoApp => 'कोई ऐप उस फ़ाइल को नहीं खोल सकता।';

  @override
  String get openFileFailed => 'उस फ़ाइल को खोला नहीं जा सका।';

  @override
  String get shareFileFailed => 'उस फ़ाइल को शेयर नहीं किया जा सका।';

  @override
  String get compressProgressSingle => 'कंप्रेस किया जा रहा है…';

  @override
  String compressProgressMany(int count) {
    return '$count आइटम कंप्रेस किए जा रहे हैं…';
  }

  @override
  String compressCreated(String name) {
    return '$name बनाया गया।';
  }

  @override
  String get compressFailed => 'ZIP संग्रह नहीं बनाया जा सका।';

  @override
  String libraryMovedToFolder(String name) {
    return '$name में ले जाया गया।';
  }

  @override
  String get libraryMoveFailed => 'उस आइटम को स्थानांतरित नहीं किया जा सका।';

  @override
  String get libraryFolderUnavailable => 'वह फ़ोल्डर अब उपलब्ध नहीं है।';

  @override
  String get pickerMoveToTitle => 'यहाँ ले जाएँ';

  @override
  String get pickerCopyToTitle => 'यहाँ कॉपी करें';

  @override
  String get pickerMoveHere => 'यहाँ ले जाएँ';

  @override
  String get pickerCopyHere => 'यहाँ कॉपी करें';

  @override
  String get pickerNoFolders => 'यहाँ कोई फ़ोल्डर नहीं';

  @override
  String get pickerLoadFailed => 'फ़ोल्डर लोड नहीं हो सके।';

  @override
  String pickerMovedOne(String destination) {
    return '1 आइटम $destination में ले जाया गया।';
  }

  @override
  String pickerMovedMany(int count, String destination) {
    return '$count आइटम $destination में ले जाए गए।';
  }

  @override
  String pickerCopiedOne(String destination) {
    return '1 आइटम $destination में कॉपी किया गया।';
  }

  @override
  String pickerCopiedMany(int count, String destination) {
    return '$count आइटम $destination में कॉपी किए गए।';
  }

  @override
  String get pickerMoveFailed => 'उन आइटमों को स्थानांतरित नहीं किया जा सका।';

  @override
  String get pickerCopyFailed => 'उन आइटमों को कॉपी नहीं किया जा सका।';

  @override
  String get archiveEmptyTitle => 'खाली संग्रह';

  @override
  String get archiveEmptyBody => 'इस ZIP फ़ाइल में निकालने के लिए कोई प्रविष्टि नहीं है।';

  @override
  String get archiveExtractionComplete => 'निष्कर्षण पूरा हुआ';

  @override
  String archiveMoreErrors(int count) {
    return '+$count और';
  }

  @override
  String get archiveOpenLibrary => 'लाइब्रेरी खोलें';

  @override
  String get archiveOpenFailedTitle => 'संग्रह नहीं खोला जा सका';

  @override
  String get archiveReadFailed => 'यह संग्रह पढ़ा नहीं जा सका।';

  @override
  String archiveExtractingProgress(int done, int total) {
    return 'निकाला जा रहा है $done/$total';
  }

  @override
  String get archiveExtracting => 'निकाला जा रहा है…';

  @override
  String get archiveExtractAll => 'सब निकालें';

  @override
  String archiveEntriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count प्रविष्टियाँ',
      one: '1 प्रविष्टि',
    );
    return '$_temp0';
  }

  @override
  String archiveExtractedSummary(String files, String folders) {
    return '$files और $folders निकाले गए।';
  }

  @override
  String archiveSkippedSummary(String entries) {
    return '$entries छोड़ी गईं।';
  }

  @override
  String archiveMoreErrorsInline(int count) {
    return ' (+$count और)';
  }

  @override
  String get storageEmptyTitle => 'अभी कोई स्टोरेज इस्तेमाल नहीं हुआ';

  @override
  String get storageEmptyBody => 'आप जो फ़ाइलें जोड़ेंगे वे आकार, फ़ोल्डर और डुप्लिकेट के साथ यहाँ दिखेंगी।';

  @override
  String get storageLoadFailed => 'स्टोरेज विवरण लोड नहीं हो सके।';

  @override
  String get storageStoredInVault => 'आपके वॉल्ट में संग्रहीत';

  @override
  String get storageInTrash => 'ट्रैश में';

  @override
  String get storageInTrashSubtitle => 'हटाई गई फ़ाइलें ट्रैश खाली होने तक रखी जाती हैं।';

  @override
  String get storageByCategory => 'श्रेणी के अनुसार';

  @override
  String get storageByFolder => 'फ़ोल्डर के अनुसार';

  @override
  String get storageNoLiveFolders => 'अभी कोई सक्रिय फ़ोल्डर नहीं।';

  @override
  String get storageVaultRoot => 'वॉल्ट रूट';

  @override
  String get storageLargestFiles => 'सबसे बड़ी फ़ाइलें';

  @override
  String get storageNoFiles => 'अभी कोई फ़ाइल नहीं।';

  @override
  String get storageDuplicates => 'डुप्लिकेट';

  @override
  String get storageNoDuplicates => 'कोई डुप्लिकेट फ़ाइल नहीं।';

  @override
  String storageCopiesEach(int count, String size) {
    return '$count प्रतियाँ · हर एक $size';
  }

  @override
  String storageReclaim(String size) {
    return '$size वापस पाएँ';
  }

  @override
  String get tagsRenameTitle => 'टैग का नाम बदलें';

  @override
  String get tagsTagNameLabel => 'टैग का नाम';

  @override
  String get tagsNameEmpty => 'टैग का नाम खाली नहीं हो सकता।';

  @override
  String get tagsRenamed => 'टैग का नाम बदल गया।';

  @override
  String get tagsNothingToRename => 'बदलने के लिए कुछ नहीं।';

  @override
  String get tagsRenameFailed => 'उस टैग का नाम नहीं बदला जा सका।';

  @override
  String get tagsDeleteConfirmTitle => 'टैग हटाएँ?';

  @override
  String tagsDeleteConfirmBody(String files) {
    return 'इस टैग को $files से हटाएँ? फ़ाइलें आपके वॉल्ट में रहेंगी।';
  }

  @override
  String get tagsDeleted => 'टैग हटा दिया गया।';

  @override
  String get tagsDeleteFailed => 'वह टैग हटाया नहीं जा सका।';

  @override
  String tagsFilesSheetTitle(String tag) {
    return '\"$tag\" टैग वाली फ़ाइलें';
  }

  @override
  String get tagsFilesLoadFailed => 'इस टैग की फ़ाइलें लोड नहीं हो सकीं।';

  @override
  String get tagsFilesEmpty => 'इस टैग के लिए कोई फ़ाइल नहीं मिली।';

  @override
  String get tagsSearchHint => 'टैग खोजें';

  @override
  String get tagsLoadFailed => 'टैग लोड नहीं हो सके।';

  @override
  String get tagsEmptyTitle => 'अभी कोई टैग नहीं';

  @override
  String get tagsEmptyBody => 'OCR द्वारा बनाए गए या फ़ाइलों में जोड़े गए टैग यहाँ दिखते हैं।';

  @override
  String get tagsNoMatchesTitle => 'कोई मिलता-जुलता टैग नहीं';

  @override
  String get tagsNoMatchesBody => 'छोटी खोज आज़माएँ।';

  @override
  String get tagsDeleteTooltip => 'टैग हटाएँ';

  @override
  String get searchThisFolder => 'यह फ़ोल्डर';

  @override
  String get searchDateAny => 'कोई भी तारीख';

  @override
  String get searchDateWeek => 'इस सप्ताह';

  @override
  String get searchSizeAny => 'कोई भी आकार';

  @override
  String get searchSizeSmall => 'छोटा';

  @override
  String get searchSizeLarge => 'बड़ा';

  @override
  String searchResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count परिणाम',
      one: '1 परिणाम',
    );
    return '$_temp0';
  }

  @override
  String get searchFirstResultsHint => 'पहले 200 परिणाम दिखाए जा रहे हैं';

  @override
  String get trashEmptyAction => 'ट्रैश खाली करें';

  @override
  String get trashEmptyConfirmTitle => 'ट्रैश खाली करें?';

  @override
  String trashEmptyConfirmBody(String items) {
    return '$items स्थायी रूप से हटाएँ? इसे पूर्ववत नहीं किया जा सकता।';
  }

  @override
  String trashPurgeSelectedBody(int count) {
    return '$count आइटम स्थायी रूप से हटाएँ? इसे पूर्ववत नहीं किया जा सकता।';
  }

  @override
  String get trashEmptied => 'ट्रैश खाली हो गया।';

  @override
  String get trashEmptyFailed => 'ट्रैश खाली नहीं हो सका।';

  @override
  String trashDeletedCount(int count) {
    return '$count आइटम हटाए गए।';
  }

  @override
  String get viewerActionsSyncNote => 'बदलाव आपके एन्क्रिप्टेड वॉल्ट में सिंक होते हैं।';

  @override
  String get viewerDetailsFormat => 'फ़ॉर्मेट';

  @override
  String get viewerDetailsUnavailable => 'उपलब्ध नहीं';

  @override
  String get viewerDetailsReading => 'पढ़ा जा रहा है…';

  @override
  String get viewerDetailsDimensions => 'आयाम';

  @override
  String get viewerSettingsTitle => 'व्यूअर सेटिंग्स';

  @override
  String viewerThumbnailSemantics(int current, int total, String name) {
    return 'छवि $current / $total दिखाएँ, $name';
  }

  @override
  String get viewerSettingsTooltip => 'व्यूअर सेटिंग्स';

  @override
  String get viewerFilmstripTitle => 'थंबनेल पट्टी';

  @override
  String get viewerFilmstripBody => 'क्रियाओं के ऊपर आस-पास की थंबनेल दिखाएँ।';

  @override
  String get viewerAutoplayTitle => 'वीडियो अपने आप चलाएँ';

  @override
  String get viewerAutoplayBody => 'खुलते ही वीडियो शुरू करें।';

  @override
  String get viewerLoopTitle => 'वीडियो दोहराएँ';

  @override
  String get viewerLoopBody => 'खत्म होने पर वीडियो फिर से शुरू करें।';

  @override
  String get viewerSettingsSaveFailed => 'व्यूअर सेटिंग्स सहेजी नहीं जा सकीं।';

  @override
  String get viewerFileStillSafeInVault => 'फ़ाइल अभी भी आपके वॉल्ट में सुरक्षित है।';

  @override
  String get viewerNoMatches => 'कोई मेल नहीं';

  @override
  String get findPreviousMatch => 'पिछला मेल';

  @override
  String get findNextMatch => 'अगला मेल';

  @override
  String get viewerRotateTooltip => 'घुमाएँ';

  @override
  String get viewerMoreTooltip => 'और';

  @override
  String get viewerOpenAsPlaintextTitle => 'सादे टेक्स्ट के रूप में खोलें?';

  @override
  String get viewerShareAsPlaintextTitle => 'सादे टेक्स्ट के रूप में शेयर करें?';

  @override
  String viewerPlaintextDialogBody(String name) {
    return '\"$name\" को orbit-tmp में अस्थायी सादी प्रति में डिक्रिप्ट किया जाएगा ताकि दूसरा ऐप उसका उपयोग कर सके।';
  }

  @override
  String get documentDecreaseTextSize => 'टेक्स्ट का आकार घटाएँ';

  @override
  String get documentIncreaseTextSize => 'टेक्स्ट का आकार बढ़ाएँ';

  @override
  String get documentResetTextSize => 'टेक्स्ट का आकार रीसेट करें';

  @override
  String get documentFindInDocument => 'दस्तावेज़ में खोजें';

  @override
  String get documentCloseFind => 'खोज बंद करें';

  @override
  String get pdfOnlyWebEmailLinks => 'केवल वेब और ईमेल लिंक खोले जा सकते हैं।';

  @override
  String get pdfOpenExternalLinkTitle => 'बाहरी लिंक खोलें?';

  @override
  String get pdfOpenLinkFailed => 'लिंक नहीं खोला जा सका।';

  @override
  String get pdfOutline => 'रूपरेखा';

  @override
  String get pdfCloseOutline => 'रूपरेखा बंद करें';

  @override
  String get pdfUntitled => 'शीर्षकहीन';

  @override
  String get pdfSearchPrompt => 'इस दस्तावेज़ में खोजने के लिए टाइप करें';

  @override
  String get pdfSearching => 'खोजा जा रहा है...';

  @override
  String pdfSearchingFound(int count) {
    return 'खोजा जा रहा है... $count मिले';
  }

  @override
  String get pdfOpening => 'PDF खोली जा रही है';

  @override
  String get pdfOpenFailedTitle => 'यह PDF नहीं खुल सकी।';

  @override
  String get pdfPasswordNeededBody => 'इस PDF को खोलने के लिए पासवर्ड चाहिए। फ़ाइल अभी भी आपके वॉल्ट में सुरक्षित है।';

  @override
  String get pdfSearchHint => 'दस्तावेज़ में खोजें';

  @override
  String get pdfCloseSearch => 'खोज बंद करें';

  @override
  String get pdfPreviousPage => 'पिछला पृष्ठ';

  @override
  String get pdfNextPage => 'अगला पृष्ठ';

  @override
  String get pdfGoToPage => 'पृष्ठ पर जाएँ';

  @override
  String pdfPageIndicator(int page, int pages) {
    return 'पृष्ठ $page / $pages';
  }

  @override
  String get pdfDayMode => 'डे मोड';

  @override
  String get pdfNightMode => 'नाइट मोड';

  @override
  String get pdfPasswordRequired => 'पासवर्ड आवश्यक है';

  @override
  String get pdfPasswordWrong => 'वह पासवर्ड काम नहीं आया। फिर से कोशिश करें।';

  @override
  String get pdfPasswordProtected => 'यह PDF पासवर्ड से सुरक्षित है।';

  @override
  String get pdfShowPassword => 'पासवर्ड दिखाएँ';

  @override
  String get pdfHidePassword => 'पासवर्ड छिपाएँ';

  @override
  String pdfPageRangeError(int count) {
    return '1 से $count तक का पृष्ठ दर्ज करें।';
  }

  @override
  String get pdfPageNumberLabel => 'पृष्ठ संख्या';

  @override
  String get mediaNoFurtherDetails => 'अधिक विवरण नहीं।';

  @override
  String get mediaPlaybackFailed => 'प्लेबैक विफल हुआ।';

  @override
  String get mediaBackgroundStopped => 'बैकग्राउंड प्लेबैक रोका गया';

  @override
  String get mediaPlayingInBackground => 'बैकग्राउंड में चल रहा है';

  @override
  String get mediaBackgroundUnavailable => 'बैकग्राउंड प्लेबैक उपलब्ध नहीं';

  @override
  String get mediaTracksTitle => 'ऑडियो और सबटाइटल';

  @override
  String get mediaSubtitles => 'सबटाइटल';

  @override
  String get mediaTracksOff => 'बंद';

  @override
  String get mediaNoEmbeddedTracks => 'कोई अंतर्निहित ट्रैक नहीं।';

  @override
  String get mediaPlaybackDetails => 'प्लेबैक विवरण';

  @override
  String get mediaOpening => 'मीडिया खोला जा रहा है';

  @override
  String get mediaCannotPlay => 'यह फ़ोन यह फ़ाइल नहीं चला सकता।';

  @override
  String get mediaUnlockControls => 'नियंत्रण अनलॉक करें';

  @override
  String get mediaLockControls => 'नियंत्रण लॉक करें';

  @override
  String get mediaBack10Seconds => '10 सेकंड पीछे';

  @override
  String get mediaForward10Seconds => '10 सेकंड आगे';

  @override
  String get mediaMute => 'म्यूट करें';

  @override
  String get mediaUnmute => 'अनम्यूट करें';

  @override
  String get mediaPictureInPicture => 'पिक्चर-इन-पिक्चर';

  @override
  String get mediaExitFullscreen => 'फ़ुलस्क्रीन से बाहर निकलें';

  @override
  String get mediaFullscreen => 'फ़ुलस्क्रीन';

  @override
  String get mediaReplay => 'फिर चलाएँ';

  @override
  String get mediaPlay => 'चलाएँ';

  @override
  String get mediaStopBackground => 'बैकग्राउंड प्लेबैक रोकें';

  @override
  String get mediaPlayInBackground => 'बैकग्राउंड में चलाएँ';

  @override
  String get mediaPlaybackSpeed => 'प्लेबैक गति';

  @override
  String get mediaFitContain => 'कंटेन';

  @override
  String get mediaFitCover => 'कवर';

  @override
  String get mediaFitFill => 'फ़िल';

  @override
  String mediaFitHint(String fit) {
    return 'फ़िट: $fit';
  }

  @override
  String mediaVideoFitTooltip(String fit) {
    return 'वीडियो फ़िट: $fit';
  }

  @override
  String mediaVolumeHint(int percent) {
    return 'वॉल्यूम $percent%';
  }

  @override
  String mediaBrightnessHint(int percent) {
    return 'चमक $percent%';
  }

  @override
  String get mediaOrientationTooltip => 'स्क्रीन ओरिएंटेशन';

  @override
  String get mediaOrientationAuto => 'ऑटो घुमाएँ';

  @override
  String get mediaOrientationPortrait => 'पोर्ट्रेट';

  @override
  String get mediaOrientationLandscape => 'लैंडस्केप';

  @override
  String mediaOrientationHint(String mode) {
    return 'ओरिएंटेशन: $mode';
  }

  @override
  String get lockUnlockTitle => 'Orbit अनलॉक करें';

  @override
  String get lockSubtitle => 'Orbit लॉक है';

  @override
  String get lockDescription => 'अपना वॉल्ट खोलने के लिए स्क्रीन लॉक सत्यापित करें।';

  @override
  String get lockScreenBody => 'अपने वॉल्ट तक पहुँचने के लिए स्क्रीन लॉक सत्यापित करें।';

  @override
  String get lockAuthCanceled => 'प्रमाणीकरण रद्द हुआ। फिर से कोशिश करें।';

  @override
  String get settingsAppLockSaveFailed => 'ऐप लॉक सेटिंग्स सेव नहीं हो सकीं।';

  @override
  String get settingsAppLockNoScreenLock => 'पहले अपने फ़ोन पर स्क्रीन लॉक सेट करें।';

  @override
  String get settingsAppLockEnableTitle => 'ऐप लॉक चालू करें';

  @override
  String get settingsAppLockConfirmSubtitle => 'अपना स्क्रीन लॉक पुष्ट करें';

  @override
  String get settingsAppLockConfirmDescription => 'Orbit खोलने के लिए आपका स्क्रीन लॉक मांगेगा।';

  @override
  String get settingsAppLockVerifyFailed => 'आपका स्क्रीन लॉक सत्यापित नहीं हो सका।';

  @override
  String get settingsAppLockTitle => 'ऐप लॉक';

  @override
  String get settingsAppLockSubtitle => 'Orbit खोलने के लिए स्क्रीन लॉक ज़रूरी करें';

  @override
  String get settingsBlockScreenshotsTitle => 'स्क्रीनशॉट रोकें';

  @override
  String get settingsBlockScreenshotsSubtitle => 'स्क्रीनशॉट और हाल के ऐप्स में Orbit छिपाएँ';

  @override
  String get settingsLockAfter => 'इसके बाद लॉक करें';

  @override
  String get settingsLockImmediately => 'तुरंत';

  @override
  String get settingsLockOneMinute => '1 मिनट';

  @override
  String get settingsLockFiveMinutes => '5 मिनट';

  @override
  String get settingsDataPrivacySection => 'डेटा और गोपनीयता';

  @override
  String get settingsColorSchemeLabel => 'रंग योजना';

  @override
  String get settingsAccentLabel => 'एक्सेंट';

  @override
  String get settingsAccentOrbitBlue => 'Orbit नीला';

  @override
  String get settingsAccentDynamic => 'डायनामिक';

  @override
  String get settingsOpenSourceSection => 'ओपन सोर्स और कानूनी';

  @override
  String get settingsSecurityLockOn => 'चालू';

  @override
  String get settingsSecurityLockOff => 'बंद';

  @override
  String get settingsBackupStatusConnected => 'Telegram';

  @override
  String get settingsBackupStatusWifi => 'Wi-Fi';

  @override
  String get settingsBackupStatusLocal => 'लोकल';

  @override
  String get settingsOcrShortSubtitle => 'इस फ़ोन पर फ़ोटो और PDF में टेक्स्ट पहचानें। कुछ भी आपके डिवाइस से बाहर नहीं जाता।';

  @override
  String settingsVersionLabel(String version) {
    return 'संस्करण $version';
  }

  @override
  String get librarySortTooltip => 'क्रमबद्ध करें';

  @override
  String get librarySortDate => 'तारीख';

  @override
  String get librarySortAscending => 'बढ़ता हुआ';

  @override
  String get librarySortDescending => 'घटता हुआ';

  @override
  String get librarySortFoldersFirst => 'पहले फ़ोल्डर';

  @override
  String get libraryFilterTooltip => 'प्रकार से फ़िल्टर करें';

  @override
  String get libraryDragToMoveHint => 'स्थानांतरित करने के लिए फ़ोल्डर पर खींचें';

  @override
  String get shareFoldersUnsupported => 'फ़ोल्डर शेयर नहीं किए जा सकते।';

  @override
  String get shareLimitExceeded => 'एक बार में अधिकतम 50 फ़ाइलें शेयर कर सकते हैं।';

  @override
  String get shareOrbitFilesTitle => 'Orbit फ़ाइलें शेयर करें';

  @override
  String get sharePrepareFailed => 'उस फ़ाइल को शेयर करने के लिए तैयार नहीं किया जा सका।';

  @override
  String trashDeletedOn(String date) {
    return 'हटाया गया $date';
  }

  @override
  String get homeFoldersTitle => 'फ़ोल्डर';

  @override
  String get welcomeSlide2Title => 'आपका क्लाउड। बिना किसी बिचौलिए के।';

  @override
  String get welcomeSlide2Body => 'फ़ाइलें आपके अपने निजी Telegram चैनल में रहती हैं और फ़ोन से निकलने से पहले ही एन्क्रिप्ट हो जाती हैं।';

  @override
  String get welcomeSlide3Title => 'चाबी केवल आपके पास है';

  @override
  String get welcomeSlide3Body => 'किसी भी फ़ोन पर अपना वॉल्ट खोलने के लिए 24 शब्द एक बार सहेज लें। कोई और उन्हें रीसेट नहीं कर सकता।';

  @override
  String welcomeSlideIndicator(int current, int total) {
    return 'स्लाइड $current / $total';
  }

  @override
  String transfersSummaryLive(int active, int total) {
    return '$active/$total चालू';
  }

  @override
  String transfersSummaryQueued(int count) {
    return '$count कतार में';
  }

  @override
  String transfersSummaryIssue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count समस्याएँ',
      one: '1 समस्या',
    );
    return '$_temp0';
  }

  @override
  String transfersSummaryDone(int count) {
    return '$count पूरे';
  }

  @override
  String get tabMedia => 'मीडिया';

  @override
  String get mediaNotAdded => 'जोड़ा नहीं गया';

  @override
  String mediaTimeLeft(String time) {
    return '$time बाकी';
  }

  @override
  String get mediaNotInChannels => 'आपके चैनलों में नहीं है';

  @override
  String get mediaVersions => 'संस्करण';

  @override
  String mediaSeason(int number) {
    return 'सीज़न $number';
  }

  @override
  String get mediaChannels => 'चैनल';

  @override
  String get mediaKindMovies => 'फ़िल्में';

  @override
  String get mediaKindTv => 'टीवी शो';

  @override
  String get mediaAddChannel => 'चैनल या समूह जोड़ें';

  @override
  String get mediaRemove => 'हटाएँ';

  @override
  String get mediaRemoveChannelTitle => 'यह चैनल हटाएँ?';

  @override
  String get mediaRemoveChannelBody => 'इसके शीर्षक आपकी मीडिया लाइब्रेरी से हट जाएँगे। Telegram में कुछ नहीं बदलेगा।';

  @override
  String mediaFileCount(int count) {
    return '$count वीडियो';
  }

  @override
  String get mediaTelegramProblem => 'Telegram से पढ़ा नहीं जा सका। सहेजी गई सूची दिखाई जा रही है। फिर कोशिश करने के लिए नीचे खींचें।';

  @override
  String get mediaNeedToken => 'पोस्टर और शीर्षक के लिए TMDB कुंजी चाहिए। मीडिया सेटिंग खोलें और अपनी कुंजी जोड़ने के लिए TMDB कुंजी चुनें।';

  @override
  String get mediaBadToken => 'TMDB ने कुंजी अस्वीकार कर दी। दोबारा डालने के लिए कुंजी आइकन पर टैप करें।';

  @override
  String get mediaOffline => 'TMDB तक नहीं पहुँचा जा सका। सहेजी गई सूची दिखाई जा रही है। फिर कोशिश करने के लिए नीचे खींचें।';

  @override
  String get mediaTokenTitle => 'TMDB कुंजी';

  @override
  String get mediaTokenLabel => 'API कुंजी या रीड एक्सेस टोकन';

  @override
  String get mediaCancel => 'रद्द करें';

  @override
  String get mediaSave => 'सहेजें';

  @override
  String get mediaEmptyTitle => 'अभी कोई चैनल नहीं';

  @override
  String get mediaEmptyBody => 'अपनी लाइब्रेरी बनाने के लिए कोई चैनल या समूह चुनें जिसमें आप शामिल हैं।';

  @override
  String get mediaTrendingMovies => 'ट्रेंडिंग फ़िल्में';

  @override
  String get mediaTrendingSeries => 'ट्रेंडिंग सीरीज़';

  @override
  String get mediaPopularMovies => 'लोकप्रिय फ़िल्में';

  @override
  String get mediaPopularSeries => 'लोकप्रिय सीरीज़';

  @override
  String get mediaRecentlyAdded => 'हाल ही में जोड़े गए';

  @override
  String get mediaFixMatch => 'मिलान ठीक करें';

  @override
  String get mediaSearchTitle => 'शीर्षक से खोजें';

  @override
  String get mediaNoResults => 'कुछ नहीं मिला। कम शब्द आज़माएँ।';

  @override
  String get mediaNeedEpisode => 'पहले सीज़न और एपिसोड भरें।';

  @override
  String get mediaSeasonField => 'सीज़न';

  @override
  String get mediaEpisodeField => 'एपिसोड';

  @override
  String get mediaNextEpisode => 'अगला एपिसोड';

  @override
  String mediaNextIn(int seconds) {
    return 'अगला एपिसोड $seconds सेकंड में';
  }

  @override
  String get mediaUpNext => 'अगला';

  @override
  String get mediaWatched => 'देखा हुआ';

  @override
  String get mediaMarkWatched => 'देखा हुआ चिह्नित करें';

  @override
  String get mediaMarkUnwatched => 'न देखा हुआ चिह्नित करें';

  @override
  String get mediaSearch => 'फ़िल्में और सीरीज़ खोजें';

  @override
  String get mediaSearchPublic => 'सार्वजनिक चैनल खोजें';

  @override
  String get mediaYourFiles => 'आपकी फ़ाइलें';

  @override
  String get mediaInChannels => 'आपके चैनलों में';

  @override
  String get mediaForReview => 'समीक्षा के लिए';

  @override
  String get mediaSubtitleDelay => 'सबटाइटल देरी';

  @override
  String get mediaSubtitleSize => 'सबटाइटल आकार';

  @override
  String get mediaSubtitlePosition => 'सबटाइटल ऊँचाई';

  @override
  String mediaStepLess(String setting) {
    return 'कम: $setting';
  }

  @override
  String mediaStepMore(String setting) {
    return 'ज़्यादा: $setting';
  }

  @override
  String get mediaFindSubtitles => 'और सबटाइटल खोजें';

  @override
  String get mediaSubtitlesNone => 'इस शीर्षक के लिए कोई सबटाइटल नहीं मिला।';

  @override
  String get mediaSubtitlesFailed => 'वे सबटाइटल लोड नहीं हो सके।';

  @override
  String get mediaSkipIntro => 'इंट्रो छोड़ें';

  @override
  String get mediaSkipRecap => 'रीकैप छोड़ें';

  @override
  String get mediaCast => 'कलाकार';

  @override
  String get mediaTrailers => 'ट्रेलर';

  @override
  String mediaMinutes(int minutes) {
    return '$minutes मिनट';
  }

  @override
  String get simklIntro => 'Simkl आपकी देखी गई सूची एक जगह रखता है। simkl.com/settings/developer पर एक मुफ़्त ऐप बनाएँ, टीवी, डिवाइस और कमांड लाइन वाला प्रकार चुनें, और उसकी क्लाइंट आईडी यहाँ चिपकाएँ।';

  @override
  String get simklClientId => 'क्लाइंट आईडी';

  @override
  String get simklConnect => 'कनेक्ट करें';

  @override
  String get simklEnterCode => 'यह कोड simkl.com/pin पर डालें। ऐसा करते ही यह पेज अपने आप पूरा हो जाएगा।';

  @override
  String get simklOpenPage => 'simkl.com खोलें';

  @override
  String get simklConnected => 'Simkl से जुड़ा है';

  @override
  String get simklHow => 'यहाँ लगाए गए निशान Simkl को भेजे जाते हैं, और कहीं और देखी गई चीज़ें मीडिया के हर रीफ़्रेश पर यहाँ चिह्नित होती हैं। Simkl पर निशान हटाने से यहाँ नहीं हटता।';

  @override
  String get simklSyncNow => 'अभी सिंक करें';

  @override
  String get simklDisconnect => 'डिस्कनेक्ट करें';

  @override
  String simklSynced(int count) {
    return 'सिंक हो गया। नए देखे गए निशान: $count';
  }

  @override
  String get simklFailed => 'Simkl से संपर्क नहीं हो सका। फिर कोशिश करें।';

  @override
  String get simklBadClient => 'Simkl ने वह क्लाइंट आईडी स्वीकार नहीं की। उसे जाँचें और देखें कि ऐप का प्रकार टीवी, डिवाइस और कमांड लाइन है।';

  @override
  String get simklCodeExpired => 'वह कोड समाप्त हो गया। नए कोड के लिए फिर से कनेक्ट करें।';

  @override
  String get simklAttribution => 'देखी गई सूची Simkl के साथ सिंक होती है।';

  @override
  String get mediaSync => 'देखी गई सूची सिंक';

  @override
  String get traktIntro => 'Trakt आपकी देखी गई सूची एक जगह रखता है। app.trakt.tv/settings/apps पर एक मुफ़्त API ऐप बनाएँ और उसकी क्लाइंट आईडी यहाँ चिपकाएँ। अगर Trakt माँगे तो क्लाइंट सीक्रेट भी जोड़ें।';

  @override
  String get traktSecret => 'क्लाइंट सीक्रेट (वैकल्पिक)';

  @override
  String get traktEnterCode => 'यह कोड नीचे दिए Trakt पेज पर डालें। ऐसा करते ही यह पेज अपने आप पूरा हो जाएगा।';

  @override
  String get traktOpenPage => 'Trakt खोलें';

  @override
  String get traktConnected => 'Trakt से जुड़ा है';

  @override
  String get traktHow => 'यहाँ लगाए गए निशान Trakt को भेजे जाते हैं, और कहीं और देखी गई चीज़ें मीडिया के हर रीफ़्रेश पर यहाँ चिह्नित होती हैं। Trakt पर निशान हटाने से यहाँ नहीं हटता।';

  @override
  String get traktFailed => 'Trakt से संपर्क नहीं हो सका। फिर कोशिश करें।';

  @override
  String get traktBadClient => 'Trakt ने वे ऐप विवरण स्वीकार नहीं किए। क्लाइंट आईडी जाँचें, और अगर छोड़ दिया हो तो क्लाइंट सीक्रेट जोड़ें।';

  @override
  String get traktAttribution => 'Orbit Media Trakt का उपयोग करता है, लेकिन Trakt द्वारा समर्थित या प्रमाणित नहीं है।';

  @override
  String get mdblistIntro => 'MDBList आपकी देखी गई सूची रखता है और शीर्षक पेजों पर IMDb, Rotten Tomatoes और अन्य की रेटिंग जोड़ता है। mdblist.com पर Preferences, फिर API से अपनी मुफ़्त API कुंजी कॉपी करें और यहाँ चिपकाएँ।';

  @override
  String get mdblistKey => 'API कुंजी';

  @override
  String get mdblistConnected => 'MDBList से जुड़ा है';

  @override
  String get mdblistHow => 'यहाँ लगाए गए निशान MDBList को भेजे जाते हैं, और कहीं और देखी गई चीज़ें मीडिया के हर रीफ़्रेश पर यहाँ चिह्नित होती हैं। MDBList पर निशान हटाने से यहाँ नहीं हटता। शीर्षक पेज अन्य साइटों की रेटिंग दिखाते हैं।';

  @override
  String get mdblistFailed => 'MDBList से संपर्क नहीं हो सका। फिर कोशिश करें।';

  @override
  String get mdblistBadKey => 'MDBList ने वह API कुंजी स्वीकार नहीं की। उसे जाँचें और फिर कोशिश करें।';

  @override
  String get mdblistAttribution => 'डेटा MDBList से';

  @override
  String get musicTitle => 'संगीत';

  @override
  String get musicSources => 'संगीत चैनल';

  @override
  String get musicEmpty => 'अपनी संगीत लाइब्रेरी शुरू करने के लिए गाने पोस्ट करने वाला चैनल या समूह जोड़ें।';

  @override
  String get musicSongs => 'गाने';

  @override
  String get musicAlbums => 'एल्बम';

  @override
  String get musicArtists => 'कलाकार';

  @override
  String get musicLiked => 'पसंदीदा';

  @override
  String get musicShuffle => 'शफ़ल';

  @override
  String get musicPlay => 'चलाएँ';

  @override
  String get musicPause => 'रोकें';

  @override
  String get musicNext => 'अगला गाना';

  @override
  String get musicPrevious => 'पिछला गाना';

  @override
  String get musicRepeat => 'दोहराएँ';

  @override
  String get musicLike => 'पसंद करें';

  @override
  String get musicUnlike => 'पसंद हटाएँ';

  @override
  String get musicUnknownArtist => 'अज्ञात कलाकार';

  @override
  String musicSongCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count गाने',
      one: '1 गाना',
    );
    return '$_temp0';
  }

  @override
  String get musicSearch => 'गाने खोजें';

  @override
  String get musicNoSongs => 'यहाँ अभी कोई गाना नहीं है।';

  @override
  String get musicCannotPlay => 'यह गाना नहीं चल सका।';

  @override
  String get musicRemoveSourceBody => 'इसके गाने आपकी संगीत लाइब्रेरी से हट जाएँगे। Telegram में कुछ नहीं बदलेगा।';

  @override
  String get musicAttribution => 'एल्बम की जानकारी MusicBrainz और Cover Art Archive से';

  @override
  String get musicNowPlaying => 'अभी चल रहा है';

  @override
  String get musicQueue => 'कतार';

  @override
  String get musicHome => 'होम';

  @override
  String get musicPlaylists => 'प्लेलिस्ट';

  @override
  String get musicYourMix => 'आपका\nमिक्स';

  @override
  String get musicDailyMix => 'डेली मिक्स';

  @override
  String get musicBasedOnHistory => 'आपके इतिहास पर आधारित';

  @override
  String get musicSeeAll => 'सभी देखें';

  @override
  String get musicRecentlyPlayed => 'हाल ही में चलाए गए';

  @override
  String get musicNewPlaylist => 'नई प्लेलिस्ट';

  @override
  String get musicPlaylistName => 'प्लेलिस्ट का नाम';

  @override
  String get musicCreate => 'बनाएँ';

  @override
  String get musicImport => 'आयात करें';

  @override
  String get musicImportTitle => 'Spotify या YouTube से आयात करें';

  @override
  String get musicImportBody => 'प्लेलिस्ट का लिंक चिपकाएँ। जो गाने आपके संगीत चैनलों में पहले से हैं, वे नई प्लेलिस्ट में जुड़ जाते हैं।';

  @override
  String get musicImportHint => 'प्लेलिस्ट लिंक';

  @override
  String get musicImportBadLink => 'यह Spotify या YouTube प्लेलिस्ट का लिंक नहीं है।';

  @override
  String get musicImportFailed => 'वह प्लेलिस्ट पढ़ी नहीं जा सकी। जाँचें कि वह सार्वजनिक है और फिर कोशिश करें।';

  @override
  String get musicImportMissing => 'आपकी लाइब्रेरी में नहीं हैं';

  @override
  String get musicAddToPlaylist => 'प्लेलिस्ट में जोड़ें';

  @override
  String get musicRemoveFromPlaylist => 'प्लेलिस्ट से हटाएँ';

  @override
  String get musicRename => 'नाम बदलें';

  @override
  String get musicDeletePlaylist => 'प्लेलिस्ट हटाएँ';

  @override
  String get musicNoPlaylists => 'अभी कोई प्लेलिस्ट नहीं है।';

  @override
  String get musicLyrics => 'बोल';

  @override
  String get musicNoLyrics => 'इस गाने के बोल नहीं मिले।';

  @override
  String get musicLyricsAttribution => 'बोल LRCLIB से';

  @override
  String get musicDone => 'ठीक है';

  @override
  String musicImportResult(int found, int total) {
    return 'आपकी लाइब्रेरी में $total में से $found गाने मिले';
  }

  @override
  String musicAddedTo(String name) {
    return '$name में जोड़ा गया';
  }

  @override
  String musicAlreadyIn(String name) {
    return 'पहले से $name में है';
  }

  @override
  String musicReadingTags(int done, int total) {
    return 'गानों की जानकारी पढ़ी जा रही है: $total में से $done';
  }

  @override
  String get musicAccounts => 'खाते';

  @override
  String get musicYtMusic => 'YouTube Music';

  @override
  String get musicYtBody => 'अपनी YouTube Music प्लेलिस्ट और पसंद किए गए गाने Orbit में लाने के लिए साइन इन करें। उन्हें आपके संगीत चैनलों के गानों से मिलाया जाता है; YouTube से कुछ नहीं चलाया जाता।';

  @override
  String get musicYtPrivacy => 'आप Google के अपने पेज पर साइन इन करते हैं; Orbit आपका पासवर्ड कभी नहीं देखता। साइन-इन इस फ़ोन पर एन्क्रिप्ट होकर रहता है और केवल YouTube को भेजा जाता है।';

  @override
  String get musicYtConnect => 'Google से साइन इन करें';

  @override
  String get musicYtConnected => 'जुड़ा हुआ';

  @override
  String get musicYtSyncNow => 'लाइब्रेरी अभी सिंक करें';

  @override
  String get musicYtDisconnect => 'डिस्कनेक्ट करें';

  @override
  String get musicYtSignedOut => 'YouTube Music ने आपको साइन आउट कर दिया। फिर से साइन इन करें।';

  @override
  String get musicYtFailed => 'YouTube Music तक नहीं पहुँचा जा सका। फिर कोशिश करें।';

  @override
  String get musicYtLiked => 'YouTube Music पर पसंद किए गए';

  @override
  String musicYtSynced(int playlists, int found, int total) {
    return '$playlists प्लेलिस्ट सिंक हुईं। $total में से $found गाने आपकी लाइब्रेरी में हैं।';
  }

  @override
  String get musicFromYouTube => 'YouTube Music से';

  @override
  String get musicStartRadio => 'रेडियो शुरू करें';

  @override
  String get musicRadioFailed => 'इस गाने के लिए रेडियो शुरू नहीं हो सका।';

  @override
  String get musicSyncNotification => 'Orbit संगीत सिंक कर रहा है';

  @override
  String get mediaContinueWatching => 'देखना जारी रखें';

  @override
  String get mediaSeeAll => 'सभी देखें';

  @override
  String get mediaWatchlist => 'वॉचलिस्ट';

  @override
  String get mediaTrailer => 'ट्रेलर';

  @override
  String get mediaMovie => 'फ़िल्म';

  @override
  String get mediaSeries => 'सीरीज़';

  @override
  String get mediaSeriesTab => 'सीरीज़';

  @override
  String get mediaNothingHere => 'यहाँ अभी कुछ नहीं है।';

  @override
  String mediaContinueEpisode(int season, int episode) {
    return 'जारी रखें S$season E$episode';
  }

  @override
  String mediaPlayEpisode(int season, int episode) {
    return 'चलाएँ S$season E$episode';
  }

  @override
  String get liveTitle => 'लाइव टीवी';

  @override
  String get liveSources => 'स्रोत';

  @override
  String get liveAddSource => 'स्रोत जोड़ें';

  @override
  String get liveEmpty => 'यहाँ लाइव चैनल देखने के लिए किसी ऐड-ऑन मैनिफ़ेस्ट या प्लेलिस्ट का लिंक जोड़ें, या प्लेलिस्ट फ़ाइल चुनें।';

  @override
  String get liveLinkLabel => 'मैनिफ़ेस्ट या प्लेलिस्ट लिंक';

  @override
  String get liveAdd => 'जोड़ें';

  @override
  String get liveChooseFile => 'फ़ाइल चुनें';

  @override
  String get liveFileHint => 'फ़ाइलें M3U प्लेलिस्ट या JSON चैनल सूची हो सकती हैं।';

  @override
  String get liveUnreadable => 'यह ऐसा मैनिफ़ेस्ट या प्लेलिस्ट नहीं है जिसे ऐप पढ़ सके।';

  @override
  String get liveNeedsLink => 'यह फ़ाइल ऐड-ऑन मैनिफ़ेस्ट है। इसके बजाय वह लिंक चिपकाएँ जहाँ से यह आई है।';

  @override
  String get liveOffline => 'उस स्रोत तक नहीं पहुँचा जा सका। लिंक और अपना कनेक्शन जाँचें।';

  @override
  String get liveNoStream => 'इस चैनल में अभी ऐसी कोई स्ट्रीम नहीं है जिसे ऐप चला सके।';

  @override
  String get liveFavourites => 'पसंदीदा';

  @override
  String get liveAll => 'सभी';

  @override
  String get liveMore => 'और';

  @override
  String get liveChooseStream => 'स्ट्रीम चुनें';

  @override
  String get liveRefresh => 'फिर से पढ़ें';

  @override
  String get liveNothing => 'अभी यहाँ कुछ नहीं है।';

  @override
  String get liveSearch => 'चैनल खोजें';

  @override
  String get liveFavourite => 'पसंदीदा';

  @override
  String liveChannelCount(int count) {
    return '$count चैनल';
  }

  @override
  String liveCatalogCount(int count) {
    return '$count सूचियाँ';
  }

  @override
  String liveStreamOf(int index, int total) {
    return 'स्ट्रीम $index / $total';
  }

  @override
  String get liveNextStream => 'अगली स्ट्रीम';

  @override
  String get liveEverything => 'सब कुछ';

  @override
  String get addonFindStreams => 'स्ट्रीम खोजें';

  @override
  String get addonNone => 'किसी ऐड-ऑन में यह अभी नहीं है।';

  @override
  String get addonNoAddons => 'ऐसा ऐड-ऑन जोड़ें जो फ़िल्में और शो ढूँढता हो, ताकि जो आपके चैनलों में नहीं है वह भी चल सके।';

  @override
  String get addonManage => 'ऐड-ऑन';

  @override
  String addonOthers(int count) {
    return '$count टोरेंट विकल्प छोड़ दिए गए; Orbit सिर्फ़ सीधे लिंक चलाता है।';
  }

  @override
  String get addonNoId => 'इस शीर्षक की IMDb आईडी नहीं है, जो ऐड-ऑन को चाहिए।';

  @override
  String get addonDownloaded => 'डाउनलोड हो चुका';

  @override
  String get addonDownload => 'डाउनलोड';

  @override
  String get downloadsTitle => 'डाउनलोड';

  @override
  String get downloadsEmpty => 'अभी कुछ डाउनलोड नहीं हुआ। स्ट्रीम के पास वाला डाउनलोड बटन दबाएँ।';

  @override
  String get downloadsNotification => 'डाउनलोड हो रहा है';

  @override
  String get downloadQueued => 'प्रतीक्षा में';

  @override
  String get downloadFailed => 'रुक गया। जारी रखने के लिए टैप करें।';

  @override
  String get downloadNotAFile => 'यह स्ट्रीम टुकड़ों में आती है और रखी नहीं जा सकती। कोई और आज़माएँ।';

  @override
  String get downloadStarted => 'डाउनलोड शुरू हुआ';

  @override
  String get downloadRemove => 'हटाएँ';

  @override
  String get calendarTitle => 'कैलेंडर';

  @override
  String get calendarEmpty => 'आपके शो और वॉचलिस्ट के लिए आगे कुछ नहीं है।';

  @override
  String get calendarOffline => 'कैलेंडर लोड नहीं हो सका। फिर कोशिश करें।';

  @override
  String get calendarToday => 'आज';

  @override
  String get calendarTomorrow => 'कल';

  @override
  String get calendarRecent => 'हाल में प्रसारित';

  @override
  String calendarEpisode(int season, int episode) {
    return 'S$season E$episode';
  }

  @override
  String get calendarMovie => 'फ़िल्म रिलीज़';

  @override
  String get discoverTitle => 'खोजें';

  @override
  String get discoverEmpty => 'यहाँ ब्राउज़ करने के लिए फ़िल्मों या सीरीज़ की सूचियों वाला ऐड-ऑन जोड़ें।';

  @override
  String get discoverNotFound => 'यह शीर्षक TMDB पर नहीं मिला।';

  @override
  String get addonBestFirst => 'सबसे अच्छी तस्वीर पहले';

  @override
  String get addonAutoPlay => 'पहली स्ट्रीम तुरंत चलाएँ';

  @override
  String get collectionsTitle => 'संग्रह';

  @override
  String get collectionsEmpty => 'यहाँ जोड़ी गई पंक्तियाँ मीडिया पेज पर दिखती हैं।';

  @override
  String get collectionAdd => 'संग्रह जोड़ें';

  @override
  String get collectionAddon => 'ऐड-ऑन सूची';

  @override
  String get collectionSeries => 'फ़िल्म शृंखला';

  @override
  String get collectionStudio => 'स्टूडियो';

  @override
  String get collectionGenre => 'शैली';

  @override
  String get collectionList => 'TMDB सूची';

  @override
  String get collectionListHint => 'सूची संख्या या लिंक';

  @override
  String get collectionMoveUp => 'ऊपर ले जाएँ';

  @override
  String get profilesTitle => 'प्रोफ़ाइल';

  @override
  String get profileMain => 'मुख्य';

  @override
  String get profileAdd => 'प्रोफ़ाइल जोड़ें';

  @override
  String get profileRename => 'नाम बदलें';

  @override
  String get profileSetPin => 'पिन सेट करें (न चाहिए तो खाली छोड़ें)';

  @override
  String get profilePin => 'पिन डालें';

  @override
  String get profileWrongPin => 'यह पिन सही नहीं है।';

  @override
  String get profileWatching => 'अभी देख रहे हैं';

  @override
  String get profileLocked => 'पिन';

  @override
  String get profilesNote => 'हर प्रोफ़ाइल के अपने देखे गए निशान, वॉचलिस्ट और देखना जारी रखें होते हैं। Simkl, Trakt और MDBList सिर्फ़ मुख्य प्रोफ़ाइल से सिंक होते हैं।';

  @override
  String get navWatchListen => 'देखें और सुनें';

  @override
  String get mediaAudioDelay => 'ऑडियो विलंब';

  @override
  String get mediaSubtitleColour => 'सबटाइटल का रंग';

  @override
  String get mediaSubtitleBackdrop => 'सबटाइटल की पृष्ठभूमि';

  @override
  String get mediaColourWhite => 'सफ़ेद';

  @override
  String get mediaColourYellow => 'पीला';

  @override
  String get mediaColourCyan => 'आसमानी';

  @override
  String get mediaColourGreen => 'हरा';

  @override
  String get mediaBackdropNone => 'कोई नहीं';

  @override
  String get mediaBackdropDim => 'हल्की';

  @override
  String get mediaBackdropSolid => 'गहरी';

  @override
  String get mediaSubtitleSync => 'किसी पंक्ति से मिलाएँ';

  @override
  String get mediaSubtitleSyncHint => 'जो पंक्ति अभी बोली जा रही है उस पर टैप करें।';

  @override
  String get playerOptionsTitle => 'प्लेबैक';

  @override
  String get playerAutoNext => 'अगला एपिसोड अपने आप चलाएँ';

  @override
  String get playerCountdown => 'अगले एपिसोड से पहले सेकंड';

  @override
  String get playerSkipIntro => 'इंट्रो अपने आप छोड़ें';

  @override
  String get playerSkipRecap => 'रीकैप अपने आप छोड़ें';

  @override
  String get playerSkipNote => 'केवल वहाँ जहाँ किसी ने इंट्रो या रीकैप का समय दर्ज किया है।';

  @override
  String get playerBuffer => 'पहले से लोड करना';

  @override
  String get playerBufferLow => 'थोड़ा';

  @override
  String get playerBufferNormal => 'सामान्य';

  @override
  String get playerBufferHigh => 'बहुत';

  @override
  String get playerAudioLanguage => 'ऑडियो भाषा';

  @override
  String get playerSubtitleLanguage => 'सबटाइटल अपने आप चालू';

  @override
  String get playerLanguageNone => 'बंद';

  @override
  String get playerLanguageFile => 'फ़ाइल के अनुसार';

  @override
  String get playerNextVideoNote => 'भाषा और लोडिंग के विकल्प अगले वीडियो से लागू होंगे।';

  @override
  String get serversTitle => 'सर्वर';

  @override
  String get serverAdd => 'सर्वर जोड़ें';

  @override
  String get serverAddress => 'सर्वर का पता';

  @override
  String get serverUser => 'उपयोगकर्ता नाम';

  @override
  String get serverPassword => 'पासवर्ड';

  @override
  String get serverPlexToken => 'X-Plex-Token';

  @override
  String get serverPasswordNote => 'उदाहरण: http://192.168.1.20:8096। पासवर्ड केवल एक बार साइन इन के लिए इस्तेमाल होता है और रखा नहीं जाता। सर्वर का एक्सेस टोकन इस डिवाइस पर एन्क्रिप्ट करके रखा जाता है।';

  @override
  String get serverPlexNote => 'उदाहरण: http://192.168.1.20:32400। टोकन इस डिवाइस पर एन्क्रिप्ट करके रखा जाता है। Plex इसे Get Info, View XML में पते के अंत में दिखाता है।';

  @override
  String get serverBadAddress => 'यह वेब पता नहीं है। इसे http:// या https:// से शुरू करें।';

  @override
  String get serverRefused => 'सर्वर ने साइन इन अस्वीकार कर दिया।';

  @override
  String get serverOffline => 'सर्वर से संपर्क नहीं हो सका।';

  @override
  String get serverEmpty => 'यहाँ कुछ नहीं है।';

  @override
  String get serverNoFile => 'सर्वर ने इसके लिए कोई फ़ाइल नहीं दी।';

  @override
  String get debridTitle => 'डीब्रिड';

  @override
  String get debridAbout => 'डीब्रिड खाता आपके ऐड-ऑन के टोरेंट प्रस्तावों को सीधे लिंक में बदलता है जिन्हें Orbit चला सकता है। कुंजी इस डिवाइस पर एन्क्रिप्ट करके रखी जाती है और केवल उसी सेवा को भेजी जाती है।';

  @override
  String get debridKeyLabel => 'API कुंजी';

  @override
  String get debridConnect => 'कनेक्ट करें';

  @override
  String get debridDisconnect => 'डिस्कनेक्ट करें';

  @override
  String debridConnected(String name) {
    return '$name के रूप में कनेक्ट हुआ।';
  }

  @override
  String debridUsing(String service) {
    return '$service का उपयोग हो रहा है';
  }

  @override
  String get debridNotSet => 'सेट नहीं है';

  @override
  String get debridBadKey => 'सेवा ने कुंजी अस्वीकार कर दी।';

  @override
  String get debridNotReady => 'आपकी डीब्रिड सेवा के पास यह चलाने के लिए तैयार नहीं है।';

  @override
  String get debridNoFile => 'इस टोरेंट में चलाने लायक कुछ नहीं है।';

  @override
  String get debridOffline => 'डीब्रिड सेवा से संपर्क नहीं हो सका।';

  @override
  String get layoutTitle => 'लेआउट';

  @override
  String get layoutPosterSize => 'पोस्टर का आकार';

  @override
  String get layoutSmall => 'छोटा';

  @override
  String get layoutMedium => 'मध्यम';

  @override
  String get layoutLarge => 'बड़ा';

  @override
  String get layoutThemeNote => 'रंग और गहरी या हल्की थीम Orbit की अपनी Appearance सेटिंग के अनुसार चलते हैं।';

  @override
  String get noticeToggle => 'नए एपिसोड की सूचनाएँ';

  @override
  String get noticeOn => 'Orbit खुलने पर आपको नए एपिसोड के बारे में बताएगा।';

  @override
  String get noticeOff => 'नए एपिसोड की सूचनाएँ बंद हैं।';

  @override
  String noticeNewEpisode(String episode) {
    return 'नया एपिसोड: $episode';
  }

  @override
  String get partyTitle => 'साथ में देखें';

  @override
  String get partyAbout => 'Telegram समूह के ज़रिए साथ में देखें। होस्ट का Orbit समूह में एक संदेश डालता है और उसे अपडेट रखता है; बाकी सबके प्लेयर उसका अनुसरण करते हैं। सबके पास वह चैनल होना चाहिए जिसमें वीडियो है। चलाना, रोकना और आगे-पीछे करना केवल होस्ट के हाथ में है।';

  @override
  String get partyHost => 'होस्ट करें';

  @override
  String get partyJoin => 'जुड़ें';

  @override
  String get partyLeave => 'पार्टी छोड़ें';

  @override
  String partyHosting(String group) {
    return '$group में होस्ट कर रहे हैं';
  }

  @override
  String get partyHostNote => 'अब अपनी लाइब्रेरी से कोई फ़िल्म या एपिसोड चलाएँ। समूह को आपका एक संदेश दिखेगा कि क्या चल रहा है।';

  @override
  String partyWith(String group) {
    return 'साथ में देखें · $group';
  }

  @override
  String get partyNone => 'इस समूह में कोई पार्टी नहीं चल रही।';

  @override
  String partyMissing(String title) {
    return 'पार्टी \"$title\" देख रही है, जो आपकी लाइब्रेरी में नहीं है। पहले वह चैनल जोड़ें जिसमें यह है।';
  }

  @override
  String get partyNoGroups => 'आप किसी Telegram समूह में नहीं हैं।';

  @override
  String get partyEnded => 'होस्ट ने पार्टी समाप्त कर दी';

  @override
  String get partyNotSent => 'समूह में संदेश नहीं भेजा जा सका';

  @override
  String get settingsTitle => 'मीडिया सेटिंग';

  @override
  String get settingsLibrary => 'लाइब्रेरी';

  @override
  String get settingsSources => 'स्रोत';

  @override
  String get settingsAccounts => 'खाते और सिंक';

  @override
  String get settingsWatching => 'देखना';

  @override
  String get settingsHomeLayout => 'होम लेआउट';

  @override
  String get settingsEpisodes => 'एपिसोड';

  @override
  String get settingsLanguages => 'भाषाएँ और लोडिंग';

  @override
  String get layoutRows => 'होम की पंक्तियाँ';

  @override
  String get layoutPosters => 'पोस्टर';

  @override
  String get channelsYours => 'आपके चैनल';

  @override
  String get sourcesYours => 'आपके स्रोत';

  @override
  String get sourcesStreams => 'स्ट्रीम';

  @override
  String get collectionsYours => 'आपकी पंक्तियाँ';

  @override
  String mediaEpisodeNumber(int number) {
    return 'एपिसोड $number';
  }

  @override
  String get addonStreamsShort => 'स्ट्रीम';

  @override
  String get downloadsBusy => 'डाउनलोड हो रहा है';

  @override
  String get downloadsKept => 'इस डिवाइस पर';

  @override
  String get personNothing => 'इस व्यक्ति के लिए और कुछ सूचीबद्ध नहीं है।';

  @override
  String get settingsApp => 'ऐप';

  @override
  String get settingsUpToDate => 'अप टू डेट';

  @override
  String get settingsUpdateFailed => 'जाँच नहीं हो सकी';

  @override
  String get changes057 => 'लाइव टीवी, डिस्कवर, कैलेंडर, डाउनलोड और कलाकार पेज नए रूप में\nमीडिया सेटिंग में अपडेट और यह सूची\nखाली पेज बताते हैं कि आगे क्या करें';

  @override
  String get changes056 => 'शीर्षक पेज काले रंग में, चलाएँ बटन अपनी पंक्ति में\nएपिसोड फ़ाइल नाम की जगह नाम से दिखते हैं\nचैनल, स्रोत, संग्रह और प्रोफ़ाइल नए समूहों में';

  @override
  String get changes055 => 'बटनों की लंबी पंक्ति की जगह एक मीडिया सेटिंग पेज\nप्लेबैक और लेआउट पेज नए रूप में';

  @override
  String get changes054 => 'Telegram समूह के ज़रिए साथ में देखना\nनए एपिसोड की सूचनाएँ\nहोम की पंक्तियाँ और पोस्टर का आकार चुन सकते हैं';

  @override
  String get changes053 => 'Jellyfin, Emby और Plex सर्वर\nटोरेंट प्रस्तावों के लिए Real-Debrid और Premiumize';

  @override
  String get changes052 => 'अगला एपिसोड अपने आप, इंट्रो और रीकैप छोड़ना\nपसंदीदा ऑडियो और सबटाइटल भाषाएँ\nऑडियो विलंब और सबटाइटल के रंग';

  @override
  String get changes051 => 'मीडिया और संगीत के लिए काली थीम\nसाइड ड्रॉअर में मीडिया, लाइव टीवी और संगीत';

  @override
  String get changes050 => 'Orbit 0.33.4 शामिल किया गया, साइड ड्रॉअर के साथ';

  @override
  String get usenetTitle => 'Usenet';

  @override
  String get usenetProvider => 'प्रदाता';

  @override
  String get usenetProviderNote => 'वह न्यूज़ सर्वर जिसके लिए आप भुगतान करते हैं। आपका पासवर्ड इस डिवाइस पर एन्क्रिप्ट रहता है और केवल उसी सर्वर को भेजा जाता है।';

  @override
  String get usenetHost => 'सर्वर का पता';

  @override
  String get usenetPort => 'पोर्ट';

  @override
  String get usenetUser => 'उपयोगकर्ता नाम';

  @override
  String get usenetPassword => 'पासवर्ड';

  @override
  String get usenetConnections => 'कनेक्शन';

  @override
  String get usenetTls => 'सुरक्षित कनेक्शन (TLS)';

  @override
  String usenetLines(int count) {
    return '$count कनेक्शन';
  }

  @override
  String get usenetConnected => 'प्रदाता में साइन इन हो गया।';

  @override
  String get usenetIndexer => 'इंडेक्सर';

  @override
  String get usenetIndexerNote => 'Newznab इंडेक्सर किसी फ़िल्म या एपिसोड के रिलीज़ ढूँढता है। अपने इंडेक्सर खाते का पता और API कुंजी डालें।';

  @override
  String get usenetIndexerAddress => 'इंडेक्सर का पता';

  @override
  String get usenetIndexerAdd => 'इंडेक्सर जोड़ें';

  @override
  String get usenetIndexerAdded => 'इंडेक्सर ने जवाब दिया।';

  @override
  String get usenetBadAccount => 'नाम, पासवर्ड या कुंजी अस्वीकार हुई।';

  @override
  String get usenetOffline => 'सर्वर तक नहीं पहुँचा जा सका।';

  @override
  String get usenetMissing => 'इस रिलीज़ के कुछ हिस्से प्रदाता पर नहीं हैं। कोई और आज़माएँ।';

  @override
  String get usenetPacked => 'यह रिलीज़ संपीड़ित या पासवर्ड से बंद है और सीधे नहीं चल सकती।';

  @override
  String get usenetNoFile => 'इस रिलीज़ में चलाने लायक कुछ नहीं है।';

  @override
  String get torrentDirect => 'टोरेंट सीधे चलाएँ';

  @override
  String get torrentDirectNote => 'डेब्रिड खाते के बिना। टोरेंट साझा करने वाले आपका IP पता देख सकते हैं।';

  @override
  String get torrentLabel => 'टोरेंट';

  @override
  String get torrentNoPeers => 'इस टोरेंट के लिए किसी ने जवाब नहीं दिया। कोई और आज़माएँ।';

  @override
  String get torrentNoFile => 'इस टोरेंट में चलाने लायक कुछ नहीं है।';

  @override
  String get torrentUnavailable => 'इस डिवाइस पर टोरेंट नहीं चल सकते।';

  @override
  String get changes058 => 'टोरेंट बिना डेब्रिड खाते के सीधे चलते हैं\nअपने प्रदाता और इंडेक्सर के साथ Usenet प्लेबैक';

  @override
  String get navSearch => 'खोजें';

  @override
  String get navMe => 'मैं';

  @override
  String get heroNew => 'आपके चैनलों में नया';

  @override
  String get discoverTrending => 'ट्रेंडिंग';

  @override
  String get discoverPopular => 'लोकप्रिय';

  @override
  String get discoverEverything => 'सब कुछ';

  @override
  String get discoverOwned => 'आपके चैनलों में';

  @override
  String get discoverShow => 'दिखाएँ';

  @override
  String get discoverList => 'सूची';

  @override
  String get discoverFrom => 'स्रोत';

  @override
  String get discoverDimmed => 'धुंधले शीर्षक आपके चैनलों में नहीं हैं।';

  @override
  String get sortNewest => 'नए पहले';

  @override
  String get sortName => 'A से Z';

  @override
  String get sortBy => 'क्रम';

  @override
  String get heroAlbum => 'एल्बम';

  @override
  String get heroNewMusic => 'आपके संगीत में नया';

  @override
  String get changes059 => 'मीडिया और संगीत में बैनर, नीचे की पट्टी और खोज, डिस्कवर व लाइब्रेरी पेज\nसंगीत के हर पेज पर अभी चल रहा गाना पट्टी के ऊपर रहता है';

  @override
  String get storageAdd => 'स्टोरेज जोड़ें';

  @override
  String get storageNetwork => 'नेटवर्क';

  @override
  String get storageCloud => 'क्लाउड';

  @override
  String get storageConnected => 'जुड़े हुए';

  @override
  String get storageNote => 'आपके साइन-इन इसी फ़ोन पर, Orbit की एन्क्रिप्टेड सेटिंग्स में रहते हैं और केवल अपने स्टोरेज को भेजे जाते हैं। Orbit फ़ाइलें केवल पढ़ता है; उन्हें कभी बदलता या हटाता नहीं।';

  @override
  String get storageSmb => 'SMB शेयर';

  @override
  String get storageWebdav => 'WebDAV / Alist';

  @override
  String get storageSynology => 'Synology NAS';

  @override
  String get storageName => 'नाम (वैकल्पिक)';

  @override
  String get storageAddress => 'पता, जैसे https://nas.example:5006/dav';

  @override
  String get storageNasAddress => 'पता, जैसे https://nas.example:5001';

  @override
  String get storageHost => 'कंप्यूटर या NAS का पता';

  @override
  String get storageShare => 'शेयर का नाम';

  @override
  String get storageDomain => 'डोमेन (वैकल्पिक)';

  @override
  String get storageInsecure => 'स्व-हस्ताक्षरित प्रमाणपत्र की अनुमति दें';

  @override
  String get storageInsecureNote => 'केवल आपके अपने नेटवर्क के NAS के लिए।';

  @override
  String get storageClientId => 'क्लाइंट ID';

  @override
  String get storageClientSecret => 'क्लाइंट सीक्रेट';

  @override
  String get storageAppKey => 'ऐप कुंजी';

  @override
  String get storageKeyGoogle => 'Google साइन-इन के लिए Google Cloud प्रोजेक्ट की कुंजी चाहिए: Desktop app प्रकार का OAuth क्लाइंट, Drive API चालू के साथ। इसे एक बार दर्ज किया जाता है।';

  @override
  String get storageKeyOnedrive => 'OneDrive साइन-इन के लिए Microsoft Entra में पंजीकृत ऐप की क्लाइंट ID चाहिए, जिसमें पब्लिक क्लाइंट फ़्लो की अनुमति हो। इसे एक बार दर्ज किया जाता है।';

  @override
  String get storageSignIn => 'साइन इन करें';

  @override
  String get storageOpenPage => 'साइन-इन पेज खोलें';

  @override
  String storageDeviceCode(String code) {
    return 'साइन-इन पेज पर यह कोड लिखें: $code';
  }

  @override
  String get storageWaiting => 'आपके साइन-इन पूरा करने की प्रतीक्षा…';

  @override
  String get storageAddFolder => 'यह फ़ोल्डर जोड़ें';

  @override
  String get storageAddAs => 'इस फ़ोल्डर को इस रूप में जोड़ें';

  @override
  String storageAdded(String name) {
    return '$name जोड़ा गया। Orbit इसे अभी पढ़ रहा है।';
  }

  @override
  String get storageEmptyFolder => 'इस फ़ोल्डर में कुछ नहीं है।';

  @override
  String storageFolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'लाइब्रेरी में $count फ़ोल्डर',
      one: 'लाइब्रेरी में 1 फ़ोल्डर',
      zero: 'अभी कोई फ़ोल्डर नहीं जोड़ा गया',
    );
    return '$_temp0';
  }

  @override
  String get storageOffline => 'स्टोरेज तक नहीं पहुँचा जा सका। पता और अपना कनेक्शन जाँचें।';

  @override
  String get storageDenied => 'साइन-इन स्वीकार नहीं हुआ।';

  @override
  String get storageNotFound => 'वह फ़ोल्डर या फ़ाइल वहाँ नहीं है।';

  @override
  String get storageNeedsKey => 'पहले साइन-इन कुंजी जोड़ें।';

  @override
  String get storageExpired => 'साइन-इन समाप्त हो गया। स्टोरेज फिर से जोड़ें।';

  @override
  String get changes060 => 'स्टोरेज: SMB शेयर, WebDAV या Alist, Synology NAS, Dropbox, OneDrive या Google Drive जोड़ें\nस्टोरेज के फ़ोल्डर फ़िल्मों, सीरीज़ या संगीत के रूप में जोड़ें';

  @override
  String get storageSoon => 'जल्द आ रहा है';

  @override
  String get storageNoBrowser => 'साइन-इन पेज नहीं खुल सका। जाँचें कि कोई वेब ब्राउज़र इंस्टॉल है।';

  @override
  String get playerWatching => 'देखते समय';

  @override
  String get playerAutoPip => 'ऐप छोड़ने पर छोटी विंडो';

  @override
  String get playerAutoSubtitles => 'सबटाइटल अपने आप खोजें';

  @override
  String get playerAutoSubtitlesNote => 'सबटाइटल तब खोजे जाते हैं जब आपने सबटाइटल भाषा चुनी हो, या आवाज़ आपकी ऑडियो भाषा से अलग भाषा में हो, और वीडियो में अपने सबटाइटल न हों।';

  @override
  String mediaSubtitlesAdded(String language) {
    return '$language सबटाइटल जोड़े गए';
  }

  @override
  String get changes061 => 'चलते वीडियो से बाहर जाने पर पिक्चर-इन-पिक्चर, और सबटाइटल अपने आप मिलते हैं';

  @override
  String mediaAudioSwitched(String language) {
    return 'ऑडियो $language में बदला गया';
  }

  @override
  String get changes063 => 'वीडियो प्लेयर का नया रूप: तस्वीर के बीच में गोल प्ले बटन, मोटी सीक बार के ठीक ऊपर समय और छोटे गोल बटन, और आवाज़ व चमक के लिए एक छल्ला। प्लेयर सेटिंग्स में अब स्लाइडर वाला स्पीड पेज, दोहराना, स्लीप टाइमर, चुप्पी छोड़ना, आवाज़ बढ़ाना और इक्वलाइज़र है।';

  @override
  String get mediaPlayerSettings => 'प्लेयर सेटिंग्स';

  @override
  String get mediaSectionPlayback => 'प्लेबैक';

  @override
  String get mediaSectionSound => 'आवाज़ और सबटाइटल';

  @override
  String get mediaSectionDisplay => 'डिस्प्ले';

  @override
  String get mediaSectionControls => 'कंट्रोल';

  @override
  String get mediaLoop => 'दोहराएँ';

  @override
  String get mediaSleepTimer => 'स्लीप टाइमर';

  @override
  String get mediaSettingOff => 'बंद';

  @override
  String mediaSleepMinutes(int minutes) {
    return '$minutes मिनट';
  }

  @override
  String get mediaSleepDone => 'स्लीप टाइमर ने वीडियो रोक दिया';

  @override
  String get mediaSkipSilence => 'चुप्पी छोड़ें';

  @override
  String get mediaVolumeBoost => 'आवाज़ बढ़ाएँ';

  @override
  String mediaBoostDb(int db) {
    return '+$db dB';
  }

  @override
  String get mediaEqualizer => 'इक्वलाइज़र';

  @override
  String get mediaAbout => 'परिचय';

  @override
  String get changes064 => 'प्लेयर पेज नया है: वीडियो ऊपर रहता है और उसके बटन तस्वीर पर (वापस, सबटाइटल, स्लीप टाइमर, सेटिंग्स, पिछला और अगला, क्वालिटी, फ़ुलस्क्रीन), और नीचे शीर्षक, देखा और वॉचलिस्ट बटन, आगे क्या है, कहानी और कलाकार।';

  @override
  String get mediaSaveFrame => 'यह फ़्रेम सहेजें';

  @override
  String get mediaFrameSaved => 'Pictures में सहेजा गया';

  @override
  String get mediaFrameFailed => 'यह फ़्रेम सहेजा नहीं जा सका';

  @override
  String get mediaStableVolume => 'स्थिर आवाज़';

  @override
  String get mediaAmbient => 'एम्बिएंट चमक';

  @override
  String get mediaStats => 'आँकड़े';

  @override
  String get changes065 => 'लाइव टीवी और ऐड-ऑन स्ट्रीम अब नया प्लेयर इस्तेमाल करते हैं। सेटिंग्स में फ़्रेम सहेजना, स्थिर आवाज़, एम्बिएंट चमक और आँकड़े जुड़े; बचा समय देखने के लिए समय पर टैप करें।';

  @override
  String get playerLook => 'प्लेयर का रूप';

  @override
  String get playerIdleProgress => 'बटन छिपे होने पर प्रगति रेखा';

  @override
  String get playerSeekSpaced => 'सीक बार के सिरों पर जगह';

  @override
  String get playerSeekInset => 'फ़ुलस्क्रीन सीक बार का हाशिया';

  @override
  String get playerSeekInsetNone => 'नहीं';

  @override
  String get playerSeekInsetWide => 'चौड़ा';

  @override
  String get playerHudStyle => 'आवाज़ और चमक का सूचक';

  @override
  String get playerHudRing => 'छल्ला';

  @override
  String get playerHudBar => 'पट्टी';

  @override
  String get playerHudNumber => 'केवल संख्या';

  @override
  String get playerSpeedPill => 'तस्वीर पर गति दिखाएँ';

  @override
  String get changes066 => 'मीडिया सेटिंग्स, प्लेबैक में प्लेयर के रूप के विकल्प: बटन छिपे होने पर प्रगति रेखा, सीक बार के हाशिये, आवाज़ और चमक के सूचक की शैली, और तस्वीर पर गति।';

  @override
  String get playerScrubStyle => 'खोजते समय दिखाएँ';

  @override
  String get playerScrubTime => 'केवल समय';

  @override
  String get playerScrubFrame => 'एक तस्वीर';

  @override
  String get playerScrubStrip => 'तस्वीरों की पट्टी';

  @override
  String get playerFrameStep => 'फ़्रेम-दर-फ़्रेम बटन';

  @override
  String get changes067 => 'खोजते समय प्लेयर उस जगह की तस्वीर या तस्वीरों की पट्टी दिखा सकता है। फ़्रेम-दर-फ़्रेम बटन मीडिया सेटिंग्स, प्लेबैक में चालू किए जा सकते हैं।';
}
