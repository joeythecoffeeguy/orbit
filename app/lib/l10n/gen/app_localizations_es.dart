import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get actionRetry => 'Reintentar';

  @override
  String get actionCancel => 'Cancelar';

  @override
  String get actionBack => 'Atrás';

  @override
  String get actionDelete => 'Eliminar';

  @override
  String get actionRestore => 'Restaurar';

  @override
  String get actionView => 'Ver';

  @override
  String get actionUndo => 'Deshacer';

  @override
  String get actionCreate => 'Crear';

  @override
  String get actionRename => 'Cambiar nombre';

  @override
  String get actionDetails => 'Detalles';

  @override
  String get actionUpdate => 'Actualizar';

  @override
  String get actionTryAgain => 'Inténtalo de nuevo';

  @override
  String get actionOk => 'OK';

  @override
  String get actionStartOver => 'Empezar de nuevo';

  @override
  String get actionClose => 'Cerrar';

  @override
  String get commonFolder => 'Carpeta';

  @override
  String get commonFile => 'Archivo';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
    );
    return '$_temp0';
  }

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos',
      one: '1 archivo',
    );
    return '$_temp0';
  }

  @override
  String foldersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carpetas',
      one: '1 carpeta',
    );
    return '$_temp0';
  }

  @override
  String get bootstrapOpeningSemantics => 'Abriendo tu bóveda';

  @override
  String get bootstrapUnlocking => 'Desbloqueando tu bóveda';

  @override
  String get storageOpenFailureTitle => 'Orbit no pudo abrir el almacenamiento de la app';

  @override
  String get storageOpenFailureBody => 'Libera un poco de espacio o reinicia la aplicación y vuelve a intentarlo.';

  @override
  String get shareAddFailed => 'No se pudo añadir ese archivo.';

  @override
  String get addedToTransfers => 'Añadido a Transferencias';

  @override
  String get bootstrapFailureTitle => 'Orbit no pudo abrir tu bóveda';

  @override
  String get bootstrapRetrySemantics => 'Reintentar abrir la bóveda';

  @override
  String get bootstrapStartOverSemantics => 'Empezar de nuevo y quitar el acceso local';

  @override
  String get bootstrapStartOverRemoveSemantics => 'Quitar el acceso local y empezar de nuevo';

  @override
  String get startOverTitle => '¿Empezar de nuevo?';

  @override
  String get startOverDetailNoSession => 'Esto elimina la clave guardada y los datos de la sesión de Telegram en este dispositivo. Los archivos de la bóveda permanecen hasta que restaures una frase o borres el almacenamiento de la app.';

  @override
  String get startOverDetailWithSession => 'Esto borra los datos locales de esta bóveda, la clave guardada y los datos de la sesión de Telegram en este dispositivo. Puedes restaurarla más tarde con tu frase de recuperación.';

  @override
  String get bootstrapFailureKeyRead => 'No se pudo leer la clave guardada de la bóveda.';

  @override
  String get bootstrapFailureVaultRead => 'No se pudieron leer los archivos de la bóveda. Inténtalo de nuevo.';

  @override
  String get bootstrapFailureTelegramNotReady => 'Telegram no está listo. Inténtalo de nuevo.';

  @override
  String get bootstrapFailureGeneric => 'Algo salió mal al abrir la bóveda.';

  @override
  String get bootstrapFailureVaultFolderMissing => 'No se encontró la carpeta local de la bóveda.';

  @override
  String get bootstrapFailureResetFailed => 'No se pudo restablecer la bóveda local.';

  @override
  String get bootstrapFailureVaultNotFoundTelegram => 'No se encontró ninguna copia de seguridad para esta frase en tus canales de Telegram. Revisa la frase y la cuenta de Telegram y toca Reintentar. Empezar de nuevo crea una bóveda nueva.';

  @override
  String get bootstrapFailureVaultNotFoundLocal => 'No se encontraron datos de bóveda en este dispositivo para esta frase. Si esta bóveda tenía copia en Telegram, elige Empezar de nuevo, conecta Telegram primero y luego restaura.';

  @override
  String get tabLibrary => 'Biblioteca';

  @override
  String get tabRecent => 'Recientes';

  @override
  String get tabSettings => 'Ajustes';

  @override
  String updateBannerTitle(String version) {
    return 'Orbit $version ya está disponible';
  }

  @override
  String get updateBannerDismissTooltip => 'Descartar actualización';

  @override
  String get transfersPillHint => 'Abre Transferencias';

  @override
  String transfersPillLabel(int count, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos',
      one: '1 archivo',
    );
    return 'Subiendo $_temp0 · $percent%';
  }

  @override
  String get settingsAppearanceSection => 'Apariencia';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeFollowingPhone => 'Sigue a este teléfono. Elige Claro u Oscuro para cambiarlo.';

  @override
  String get themeDarkOn => 'Los colores oscuros están activados en Orbit.';

  @override
  String get themeLightOn => 'Los colores claros están activados en Orbit.';

  @override
  String get themeSaveFailed => 'No se pudo guardar la apariencia.';

  @override
  String get settingsDynamicColorTitle => 'Color dinámico';

  @override
  String get settingsDynamicColorSubtitle => 'Adapta los colores al fondo de pantalla en Android 12 o superior.';

  @override
  String get settingsDynamicColorSemantics => 'Color dinámico del fondo de pantalla';

  @override
  String get settingsLanguageSection => 'Idioma';

  @override
  String get languageSystem => 'Sistema';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languageHindi => 'हिन्दी';

  @override
  String get languageSaveFailed => 'No se pudo guardar el idioma.';

  @override
  String get settingsSecuritySection => 'Seguridad';

  @override
  String get recoveryPhraseTitle => 'Frase de recuperación';

  @override
  String get settingsRecoveryPhraseSubtitle => 'Muestra o copia las 24 palabras que restauran esta bóveda.';

  @override
  String get settingsLocalIndexTitle => 'Índice local';

  @override
  String get settingsLocalIndexSubtitle => 'Los nombres, tamaños y carpetas están en una base de datos SQLCipher cifrada en este teléfono. El contenido de los archivos permanece sellado.';

  @override
  String get settingsBackupSection => 'Copia de seguridad';

  @override
  String get settingsBackupWifiTitle => 'Solo Wi-Fi';

  @override
  String get settingsBackupWifiSubtitle => 'Subir solo con conexión Wi-Fi.';

  @override
  String get settingsBackupWifiSemantics => 'Subidas solo por Wi-Fi';

  @override
  String get settingsBackupChargingTitle => 'Solo cargando';

  @override
  String get settingsBackupChargingSubtitle => 'Subir solo mientras se carga.';

  @override
  String get settingsBackupChargingSemantics => 'Subidas solo al cargar';

  @override
  String get settingsBackupCameraTitle => 'Carpeta de cámara';

  @override
  String get settingsBackupCameraNotSet => 'No configurada';

  @override
  String get settingsBackupCameraRemove => 'Quitar';

  @override
  String get settingsTelegramBackupTitle => 'Copia de seguridad en Telegram';

  @override
  String get settingsTelegramBackupSubtitle => 'Guarda archivos cifrados en tu propio canal privado. La misma frase de recuperación.';

  @override
  String get settingsTelegramConnectedTitle => 'Copia en Telegram conectada';

  @override
  String get settingsTelegramConnectedSubtitle => 'Los archivos cifrados se guardan en tu propio canal privado de Telegram.';

  @override
  String get settingsTelegramConfirmTitle => '¿Copia de seguridad en Telegram?';

  @override
  String get settingsTelegramConfirmBody => 'Iniciarás sesión con tu teléfono. Orbit creará un canal privado, subirá tus archivos cifrados y mantendrá la misma frase de recuperación.';

  @override
  String get settingsTelegramConfirmAction => 'Continuar';

  @override
  String get settingsTelegramProgressTitle => 'Creando copia en Telegram';

  @override
  String get settingsTelegramProgressBody => 'Mantén la app abierta mientras se suben los archivos cifrados.';

  @override
  String get settingsTelegramProgressPreparing => 'Preparando tu copia...';

  @override
  String settingsTelegramProgressCount(int done, int total) {
    return '$done de $total partes cifradas';
  }

  @override
  String get settingsTelegramMigrateFailed => 'No se pudo crear la copia en Telegram. Tu bóveda sigue siendo local en este teléfono. Comprueba tu conexión e inténtalo de nuevo.';

  @override
  String get settingsDataSection => 'Datos';

  @override
  String get settingsTrashTitle => 'Papelera';

  @override
  String get settingsTrashSubtitle => 'Restaura elementos o elimínalos de forma permanente.';

  @override
  String get transfersTitle => 'Transferencias';

  @override
  String get settingsTransfersSubtitle => 'Consulta las subidas, pausa o cancélalas y revisa los archivos completados.';

  @override
  String get settingsExportTitle => 'Exportar descifrado';

  @override
  String get settingsExportSubtitleProgress => 'Escribiendo archivos en la carpeta que elegiste...';

  @override
  String get settingsExportSubtitle => 'Escribe cada archivo como texto sin cifrar en una carpeta que elijas.';

  @override
  String get settingsVaultSection => 'Bóveda';

  @override
  String get settingsHealthTitle => 'Salud';

  @override
  String get settingsHealthSubtitle => 'Verifica que las partes almacenadas aún se descifren.';

  @override
  String get settingsAboutSection => 'Acerca de';

  @override
  String get settingsUpdatesTitle => 'Actualizaciones de la app';

  @override
  String get settingsWhereFilesTitle => 'Dónde viven los archivos';

  @override
  String get settingsWhereFilesSubtitle => 'Las bóvedas locales se quedan en este teléfono. Conecta Telegram al configurar o en Ajustes para guardar archivos cifrados en tu propio canal.';

  @override
  String get settingsDesignGalleryTitle => 'Galería de diseño';

  @override
  String get settingsDesignGallerySubtitle => 'Color, tipografía, botones, chips, tarjetas y estados.';

  @override
  String get settingsSourceCodeTitle => 'Código fuente';

  @override
  String get settingsMitTitle => 'Licencia MIT';

  @override
  String get settingsMitSubtitle => 'Orbit se publica bajo la licencia MIT. El texto completo está en el repositorio de código fuente.';

  @override
  String get settingsTelegramApiTitle => 'API de Telegram';

  @override
  String get settingsTelegramApiSubtitle => 'El inicio de sesión con Telegram usa la API de Telegram. Orbit no está afiliado a Telegram ni cuenta con su respaldo.';

  @override
  String get settingsSourceCopied => 'Enlace del código fuente copiado.';

  @override
  String get folderPickerFailed => 'No se pudo abrir el selector de carpetas.';

  @override
  String exportFailedCount(int exported, String path) {
    return 'Se exportaron $exported archivos a $path.';
  }

  @override
  String exportFailedPartial(int exported, int failed) {
    return 'Se exportaron $exported archivos. No se pudieron escribir $failed.';
  }

  @override
  String get exportVaultFailed => 'No se pudo exportar la bóveda.';

  @override
  String get cameraFolderSaveFailed => 'No se pudo guardar la carpeta de cámara.';

  @override
  String get updateStatusCheck => 'Buscar actualizaciones';

  @override
  String get updateStatusChecking => 'Comprobando...';

  @override
  String get updateStatusUpToDate => 'Tienes la última versión';

  @override
  String get updateStatusAvailableGeneric => 'Actualización disponible';

  @override
  String updateStatusAvailableVersion(String version) {
    return 'Actualización a $version disponible';
  }

  @override
  String get updateStatusDownloading => 'Descargando actualización...';

  @override
  String get updateStatusDownloaded => 'Actualización descargada';

  @override
  String get updateStatusAwaitingPermission => 'Permite instalar apps para continuar';

  @override
  String get updateStatusInstalling => 'Abriendo el instalador...';

  @override
  String get updateStatusError => 'No se pudieron buscar actualizaciones. Toca para reintentar.';

  @override
  String get updateSheetTitle => 'Actualizar Orbit';

  @override
  String get updateWhatsNew => 'Novedades';

  @override
  String get updateHighlightsFallback => 'Correcciones de errores y mejoras de rendimiento.';

  @override
  String updateVersionOnly(String version) {
    return 'Versión $version';
  }

  @override
  String updateVersionFrom(String current, String version) {
    return 'Versión $current → $version';
  }

  @override
  String get updateChecking => 'Buscando actualizaciones...';

  @override
  String get updateUpToDate => 'Tienes la última versión.';

  @override
  String get updateCheckFailed => 'No se pudieron buscar actualizaciones.';

  @override
  String get updateCheckPrompt => 'Busca la última versión de Orbit.';

  @override
  String get updateReadyToInstall => 'La actualización está lista para instalarse.';

  @override
  String get updateInstall => 'Instalar';

  @override
  String get updatePermissionMessage => 'Permite que Orbit instale apps en la siguiente pantalla y luego vuelve aquí. La instalación continúa automáticamente.';

  @override
  String get updatePermissionSettings => 'Abrir ajustes de permisos';

  @override
  String get updateInstalling => 'Abriendo el instalador del sistema...';

  @override
  String get updateErrorFallback => 'No se pudo actualizar Orbit.';

  @override
  String updateDownloading(String received) {
    return 'Descargando... $received';
  }

  @override
  String updateDownloadProgress(int percent, String received, String total) {
    return '$percent% · $received de $total';
  }

  @override
  String get recoveryNoKey => 'No hay ninguna clave de bóveda guardada en este dispositivo.';

  @override
  String get recoveryReadFailed => 'No se pudo leer la clave de la bóveda. Inténtalo de nuevo.';

  @override
  String get recoveryReading => 'Leyendo...';

  @override
  String get recoveryShowButton => 'Mostrar frase de recuperación';

  @override
  String get recoveryNeedWords => 'Necesitas estas palabras para abrir la bóveda en otro teléfono. Orbit no puede restablecerlas por ti.';

  @override
  String get recoveryCopied => 'Frase de recuperación copiada';

  @override
  String get recoveryCopy => 'Copiar frase de recuperación';

  @override
  String get recoveryHide => 'Ocultar frase de recuperación';

  @override
  String get recoveryWarning => 'Cualquiera que tenga estas 24 palabras puede leer tu bóveda. Mantenlas en privado y nunca las compartas.';

  @override
  String get onboardingCreateFailed => 'No se pudo crear la bóveda. Inténtalo de nuevo.';

  @override
  String get onboardingPhraseReadFailed => 'No se pudo leer esa frase. Inténtalo de nuevo.';

  @override
  String get onboardingSaveKeyFailed => 'No se pudo guardar la clave de la bóveda. Inténtalo de nuevo.';

  @override
  String get restoreErrorWrongWordCount => 'Una frase de recuperación tiene 24 palabras. Comprueba la cantidad e inténtalo de nuevo.';

  @override
  String get restoreErrorUnknownWord => 'Una de esas palabras no está en la lista de palabras de recuperación.';

  @override
  String get restoreErrorBadChecksum => 'Esas palabras no forman una frase de recuperación válida.';

  @override
  String get welcomeTagline => 'Guarda tus archivos de forma privada en tu propia cuenta de Telegram. Todo sigue cifrado.';

  @override
  String get welcomeNoAccount => 'Sin cuenta de Orbit. Sin servidor de Orbit.';

  @override
  String get welcomeCreateVault => 'Crear bóveda';

  @override
  String get welcomeCreatingVault => 'Creando bóveda...';

  @override
  String get welcomeRestoreVault => 'Restaurar bóveda';

  @override
  String get welcomeTelegramSignIn => 'Iniciar sesión con Telegram';

  @override
  String get restoreBackTooltip => 'Volver a la bienvenida';

  @override
  String get restoreTitle => 'Restaurar una bóveda';

  @override
  String get restoreSubtitle => 'Introduce la frase de recuperación de 24 palabras que guardaste al crear esta bóveda.';

  @override
  String get restorePhraseHelper => '24 palabras separadas por espacios.';

  @override
  String get restoringVault => 'Restaurando bóveda...';

  @override
  String get restoreTelegramConnectedDetail => 'Cuenta de Telegram conectada. Restaura para abrir tu bóveda.';

  @override
  String get restoreTelegramConnectDetail => '¿Guardado en un canal de Telegram? Conecta primero la misma cuenta y luego introduce tu frase.';

  @override
  String get restoreTelegramConnected => 'Telegram conectado';

  @override
  String get restoreTelegramConnect => 'Conectar cuenta de Telegram';

  @override
  String get telegramConfirmTitle => 'Ya estás conectado';

  @override
  String get telegramCreateVault => 'Crear bóveda nueva';

  @override
  String get telegramCreatingVault => 'Creando bóveda...';

  @override
  String get telegramCreateVaultHelper => 'Empezar de cero.';

  @override
  String get telegramRestoreExisting => 'Restaurar bóveda existente';

  @override
  String get telegramRestoreExistingHelper => 'Usa tu frase de recuperación de 24 palabras.';

  @override
  String get telegramFilledFromClipboard => 'Rellenado desde el portapapeles.';

  @override
  String get telegramBrowserFailed => 'No se pudo abrir un navegador. Visita my.telegram.org/apps';

  @override
  String get telegramCouldNotContinue => 'No se pudo conectar con Telegram. Inténtalo de nuevo.';

  @override
  String get telegramEnterApiId => 'Introduce un ID de API válido.';

  @override
  String get telegramEnterApiHash => 'Introduce tu hash de API.';

  @override
  String get telegramMissingCredentials => 'No se pudo iniciar el inicio de sesión. Inténtalo de nuevo.';

  @override
  String get telegramSaveCredentialsFailed => 'No se pudo guardar tu inicio de sesión de Telegram. Inténtalo de nuevo.';

  @override
  String get telegramEnterPhone => 'Introduce tu número de teléfono.';

  @override
  String get telegramEnterCode => 'Introduce el código que envió Telegram.';

  @override
  String get telegramCodeResent => 'Código enviado de nuevo. Revisa Telegram.';

  @override
  String get telegramEnterPassword => 'Introduce tu contraseña.';

  @override
  String get telegramOtherDeviceTitle => 'Iniciar sesión de otra manera';

  @override
  String get telegramOtherDeviceMessage => 'El inicio de sesión por QR aún no es compatible. Vuelve e inicia sesión con un código por teléfono.';

  @override
  String get telegramRegistrationTitle => 'Se necesita registro';

  @override
  String get telegramRegistrationMessage => 'Telegram te pidió registrar este número. Esta versión no puede completar el registro. Vuelve e intenta con otro número.';

  @override
  String get telegramFinishingSignIn => 'Finalizando el inicio de sesión...';

  @override
  String get telegramSignInEndedTitle => 'El inicio de sesión con Telegram terminó';

  @override
  String get telegramSignInEndedMessage => 'Este intento de inicio de sesión terminó. Vuelve e inténtalo de nuevo.';

  @override
  String get telegramConnecting => 'Conectando con Telegram...';

  @override
  String get telegramCredentialsSubtitle => 'Introduce los datos de tu propia app de Telegram para continuar.';

  @override
  String get telegramLegalDisclosure => 'Orbit no está afiliado a Telegram.';

  @override
  String get telegramOpenApiPage => 'Abrir my.telegram.org';

  @override
  String get telegramApiSteps => '1. Inicia sesión en el navegador.\n2. Abre Herramientas de desarrollo de API y crea una app.\n3. Copia el ID de API y luego el hash de API. Orbit rellena las casillas cuando regreses.';

  @override
  String get telegramApiIdLabel => 'ID de API';

  @override
  String get telegramApiHashLabel => 'Hash de API';

  @override
  String get telegramApiFreeNote => 'Consíguelos gratis en my.telegram.org para tu propia app';

  @override
  String get telegramContinue => 'Continuar';

  @override
  String get telegramPhoneTitle => 'Introduce tu número de teléfono';

  @override
  String get telegramPhoneSubtitle => 'Telegram envía un código a este número.';

  @override
  String get telegramPhoneLabel => 'Número de teléfono';

  @override
  String get telegramCountryCode => 'Código del país';

  @override
  String get telegramCountrySearch => 'Buscar país o código';

  @override
  String get telegramSendCode => 'Enviar código';

  @override
  String get telegramCodeTitle => 'Introduce el código';

  @override
  String get telegramCodeSubtitle => 'Escribe el código que te envió Telegram.';

  @override
  String get telegramCodeLabel => 'Código';

  @override
  String get telegramResendCode => 'Reenviar código';

  @override
  String get telegramVerifyCode => 'Verificar código';

  @override
  String get telegramPasswordTitle => 'Introduce tu contraseña';

  @override
  String get telegramPasswordSubtitle => 'Tu cuenta tiene una contraseña de dos pasos.';

  @override
  String telegramPasswordHint(String hint) {
    return 'Pista: $hint';
  }

  @override
  String get telegramPasswordLabel => 'Contraseña';

  @override
  String get telegramSignInButton => 'Iniciar sesión';

  @override
  String get telegramConnectingButton => 'Conectando...';

  @override
  String get libraryImportTooltip => 'Importar archivo';

  @override
  String get libraryImport => 'Importar';

  @override
  String get libraryLoadMoreFailed => 'No se pudo cargar más. Toca para reintentar.';

  @override
  String get libraryOptionsTooltip => 'Opciones de la biblioteca';

  @override
  String get libraryNewFolder => 'Nueva carpeta';

  @override
  String get libraryRewindThisFolder => 'Rebobinar esta carpeta';

  @override
  String get librarySearchTooltip => 'Buscar';

  @override
  String get librarySearchPlaceholder => 'Buscar archivos';

  @override
  String get libraryEncryptedOnPhone => 'Cifrado en este teléfono';

  @override
  String libraryEncryptedSemantics(String files, String folders) {
    return 'Cifrado en este teléfono, $files, $folders. Abre Salud.';
  }

  @override
  String libraryCategorySemantics(String label, String count, String page) {
    return '$label, $count. Abre la página $page.';
  }

  @override
  String get homeCategoriesTitle => 'Categorías';

  @override
  String get homeViewAll => 'Ver todo';

  @override
  String get homeCategoryApps => 'Aplicaciones';

  @override
  String get homeCollectionsTitle => 'Colecciones';

  @override
  String get homeSafeFolder => 'Carpeta segura';

  @override
  String get homeSafeFolderSoon => 'La carpeta segura llegará pronto';

  @override
  String get libraryShowListTooltip => 'Mostrar lista';

  @override
  String get libraryShowGridTooltip => 'Mostrar cuadrícula';

  @override
  String get libraryVaultOpenFailed => 'No se pudo abrir la bóveda guardada.';

  @override
  String get libraryLoadFailed => 'No se pudo cargar la biblioteca.';

  @override
  String get libraryEmptyTitle => 'Aquí aún no hay nada';

  @override
  String get libraryEmptyBody => 'Toca Importar para añadir archivos. Se cifran en este teléfono antes de guardarse, así que tu carpeta sigue siendo privada en este dispositivo.';

  @override
  String libraryMoreActionsTooltip(String name) {
    return 'Más acciones para $name';
  }

  @override
  String get librarySaveCopy => 'Guardar una copia';

  @override
  String get libraryRenameNameLabel => 'Nombre';

  @override
  String get libraryRenamed => 'Se cambió el nombre.';

  @override
  String get libraryRenameFailed => 'No se pudo cambiar el nombre de ese elemento.';

  @override
  String get librarySaveCopyDialogTitle => 'Guardar una copia en';

  @override
  String librarySaved(String name) {
    return 'Se guardó $name.';
  }

  @override
  String get librarySaveFailed => 'No se pudo guardar ese archivo.';

  @override
  String get libraryFilePickerFailed => 'No se pudo abrir el selector de archivos.';

  @override
  String get libraryCouldNotReadFile => 'No se pudo leer ese archivo.';

  @override
  String libraryAddedFiles(int added) {
    return 'Se añadieron $added archivos a Transferencias';
  }

  @override
  String libraryAddedSomeFiles(int added, int total) {
    return 'Se añadieron $added de $total archivos a Transferencias';
  }

  @override
  String get libraryFolderNameLabel => 'Nombre de la carpeta';

  @override
  String get libraryFolderCreated => 'Carpeta creada.';

  @override
  String get libraryFolderCreateFailed => 'No se pudo crear la carpeta.';

  @override
  String get movedToTrash => 'Se movió a la Papelera.';

  @override
  String get libraryDeleteFailed => 'No se pudo eliminar ese elemento.';

  @override
  String libraryRestored(String name) {
    return 'Se restauró $name.';
  }

  @override
  String get libraryRestoreFailed => 'No se pudo restaurar ese elemento.';

  @override
  String get detailsType => 'Tipo';

  @override
  String get detailsSize => 'Tamaño';

  @override
  String get detailsLocation => 'Ubicación';

  @override
  String get detailsModified => 'Modificado';

  @override
  String get detailsStored => 'Guardado';

  @override
  String get detailsEncryptedBeforeStorage => 'Cifrado antes de guardarse';

  @override
  String detailsFileType(String type) {
    return 'Archivo $type';
  }

  @override
  String get categoryLoadFailedTitle => 'No se pudieron cargar los archivos';

  @override
  String get categoryLoadFailedBody => 'No se pudo leer la biblioteca en este teléfono. Inténtalo de nuevo.';

  @override
  String get categoryBackToLibrary => 'Volver a la biblioteca';

  @override
  String get categoryEmptyBody => 'Los archivos de esta categoría aparecen aquí, del más reciente al más antiguo, en todas tus carpetas.';

  @override
  String get categoryEmptyImages => 'Aún no hay imágenes';

  @override
  String get categoryEmptyVideos => 'Aún no hay videos';

  @override
  String get categoryEmptyAudio => 'Aún no hay audio';

  @override
  String get categoryEmptyDocuments => 'Aún no hay documentos';

  @override
  String get categoryEmptyOther => 'Aún no hay otros archivos';

  @override
  String get categoryEmptyAll => 'Aún no hay archivos';

  @override
  String get categoryToday => 'Hoy';

  @override
  String get categoryYesterday => 'Ayer';

  @override
  String get recentEarlier => 'Antes';

  @override
  String daysAgo(int days) {
    return 'Hace $days días';
  }

  @override
  String get monthJan => 'ene';

  @override
  String get monthFeb => 'feb';

  @override
  String get monthMar => 'mar';

  @override
  String get monthApr => 'abr';

  @override
  String get monthMay => 'may';

  @override
  String get monthJun => 'jun';

  @override
  String get monthJul => 'jul';

  @override
  String get monthAug => 'ago';

  @override
  String get monthSep => 'sep';

  @override
  String get monthOct => 'oct';

  @override
  String get monthNov => 'nov';

  @override
  String get monthDec => 'dic';

  @override
  String get weekdayMonShort => 'lun';

  @override
  String get weekdayTueShort => 'mar';

  @override
  String get weekdayWedShort => 'mié';

  @override
  String get weekdayThuShort => 'jue';

  @override
  String get weekdayFriShort => 'vie';

  @override
  String get weekdaySatShort => 'sáb';

  @override
  String get weekdaySunShort => 'dom';

  @override
  String get recentLoadFailed => 'No se pudieron cargar los archivos recientes.';

  @override
  String get recentEmptyTitle => 'No hay archivos recientes';

  @override
  String get recentEmptyBody => 'Cada archivo que importas aparece aquí, del más reciente al más antiguo, en todas tus carpetas.';

  @override
  String get recentBrowseLibrary => 'Explorar biblioteca';

  @override
  String get searchHint => 'Buscar nombres';

  @override
  String get searchClearTooltip => 'Borrar búsqueda';

  @override
  String get searchEmptyTitle => 'Busca en tu bóveda';

  @override
  String get searchEmptyBody => 'Escribe un nombre para buscar. La búsqueda se queda en este teléfono.';

  @override
  String get searchRecent => 'Búsquedas recientes';

  @override
  String get searchSuggestionsTitle => 'Quizás estés buscando';

  @override
  String get searchFiltersTitle => 'Filtros';

  @override
  String get searchByNameOnly => 'Buscar solo por nombre';

  @override
  String get utilitiesTitle => 'Utilidades';

  @override
  String get searchFailedTitle => 'No se pudo buscar.';

  @override
  String get searchFailedBody => 'Inténtalo de nuevo en un momento.';

  @override
  String get searchNoMatchesTitle => 'Sin coincidencias.';

  @override
  String get searchNoMatchesBody => 'Prueba con un prefijo más corto u otro nombre.';

  @override
  String get trashLoadFailed => 'No se pudo cargar la Papelera.';

  @override
  String get trashEmptyTitle => 'La papelera está vacía.';

  @override
  String get trashEmptyBody => 'Los archivos eliminados esperan aquí hasta que los restaures o los elimines de forma permanente.';

  @override
  String get trashPurge => 'Eliminar permanentemente';

  @override
  String get trashDeleteConfirmTitle => '¿Eliminar de forma permanente?';

  @override
  String get deleteConfirmTitle => '¿Mover a la papelera?';

  @override
  String get deleteConfirmAction => 'Mover a la papelera';

  @override
  String deleteConfirmSingleBody(String name) {
    return '$name se moverá a la papelera. Puedes restaurarlo más tarde.';
  }

  @override
  String deleteConfirmManyBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos se moverán a la papelera. Puedes restaurarlos más tarde.',
      one: '1 elemento se moverá a la papelera. Puedes restaurarlo más tarde.',
    );
    return '$_temp0';
  }

  @override
  String get exportConfirmTitle => '¿Exportar archivos descifrados?';

  @override
  String get exportConfirmBody => 'Cada archivo se escribirá como texto plano en la carpeta que elijas. Esa copia descifrada queda fuera de la bóveda hasta que la borres.';

  @override
  String get exportConfirmAction => 'Elegir carpeta';

  @override
  String get cameraFolderRemoveConfirmTitle => '¿Quitar carpeta de cámara?';

  @override
  String cameraFolderRemoveConfirmBody(String path) {
    return '$path dejará de importarse automáticamente.';
  }

  @override
  String get cancelUploadConfirmTitle => '¿Cancelar subida?';

  @override
  String cancelUploadConfirmBody(String name) {
    return '$name dejará de subirse y los datos de transferencia sin terminar se descartarán.';
  }

  @override
  String trashDeleteConfirmBody(String name) {
    return 'Se eliminará $name y todo lo que contiene. Esta acción no se puede deshacer.';
  }

  @override
  String trashDeleted(String name) {
    return 'Se eliminó $name.';
  }

  @override
  String get trashPurgeFailed => 'No se pudo eliminar permanentemente ese elemento.';

  @override
  String get rewindTitle => 'Rebobinar';

  @override
  String get rewindLoadFailed => 'No se pudo cargar el historial.';

  @override
  String get rewindEmptyTitle => 'Aún no hay historial.';

  @override
  String get rewindEmptyBody => 'Los cambios de esta carpeta aparecerán aquí cuando los hagas.';

  @override
  String get rewindNothingAtTime => 'No había nada en esta carpeta en este momento.';

  @override
  String get rewindRestoreName => 'Restaurar nombre';

  @override
  String get rewindDeleted => 'Eliminado';

  @override
  String rewindRenamedTo(String name) {
    return 'Se cambió el nombre a $name.';
  }

  @override
  String get rewindRenameFailed => 'No se pudo cambiar el nombre de ese elemento.';

  @override
  String get healthRepairNone => 'No se pudo reparar ninguna parte. Es posible que falte la paridad o que esté dañada.';

  @override
  String get healthRepairedOne => 'Se reparó 1 parte con la paridad.';

  @override
  String healthRepairedMany(int count) {
    return 'Se repararon $count partes con la paridad.';
  }

  @override
  String get healthRepairFailed => 'No se pudo completar la reparación. Inténtalo de nuevo.';

  @override
  String get healthUnknownFile => 'Archivo desconocido';

  @override
  String get healthScanningButton => 'Analizando...';

  @override
  String get healthScanAgain => 'Analizar de nuevo';

  @override
  String get healthPartsChecked => 'Partes comprobadas';

  @override
  String get healthMissing => 'Faltantes';

  @override
  String get healthUnreadable => 'Ilegibles';

  @override
  String get healthMissingStatus => 'Faltante';

  @override
  String get healthUnreadableStatus => 'Ilegible';

  @override
  String get healthIssuesSection => 'Problemas';

  @override
  String get healthParityInfo => 'Orbit guarda paridad para archivos de varias partes. Reparar reconstruye una parte faltante con las partes que quedan y la paridad. Si falta la paridad o faltan demasiadas partes, Orbit lo indica y no cambia nada.';

  @override
  String get healthRepairing => 'Reparando...';

  @override
  String get healthRepairButton => 'Reparar partes faltantes';

  @override
  String get healthStatusFailed => 'No se pudo completar el análisis. Inténtalo de nuevo.';

  @override
  String get healthStatusChecking => 'Comprobando las partes guardadas...';

  @override
  String get healthStatusNotChecked => 'Aún no comprobado.';

  @override
  String get healthStatusNothingToCheck => 'Aún no hay nada que comprobar.';

  @override
  String get healthStatusAllIntact => 'Todas las partes comprobadas están intactas.';

  @override
  String get healthStatusOneNeedsAttention => '1 parte necesita atención.';

  @override
  String healthStatusManyNeedAttention(int count) {
    return '$count partes necesitan atención.';
  }

  @override
  String get healthLastCheckedReading => 'Leyendo solo el texto cifrado local.';

  @override
  String get healthLastCheckedImportThenScan => 'Importa un archivo y luego analiza de nuevo.';

  @override
  String healthLastChecked(String time) {
    return 'Última comprobación: $time';
  }

  @override
  String get healthRingSemanticsNoParts => 'Salud de la bóveda, ninguna parte comprobada';

  @override
  String healthRingSemanticsPercent(int percent) {
    return 'Salud de la bóveda, $percent por ciento verificado';
  }

  @override
  String get healthVerified => 'verificado';

  @override
  String healthPartStatus(int number, String status) {
    return 'Parte $number · $status';
  }

  @override
  String healthPartStatusWithDetail(int number, String status, String detail) {
    return 'Parte $number · $status · $detail';
  }

  @override
  String get viewerOpenFailed => 'No se pudo abrir este archivo.';

  @override
  String get viewerOpeningFile => 'Abriendo archivo';

  @override
  String get viewerShowImageFailed => 'No se pudo mostrar esta imagen.';

  @override
  String get viewerReadFileFailed => 'No se pudo leer este archivo.';

  @override
  String get viewerReadingDocument => 'Leyendo documento';

  @override
  String get viewerPreviousImage => 'Imagen anterior';

  @override
  String get viewerNextImage => 'Imagen siguiente';

  @override
  String get viewerDoubleTapZoom => 'Toca dos veces para ampliar';

  @override
  String get viewerResetZoom => 'Restablecer zoom';

  @override
  String viewerPageIndicator(int current, int total) {
    return '$current de $total';
  }

  @override
  String viewerPageSemantics(int current, int total, String name) {
    return 'Imagen $current de $total, $name';
  }

  @override
  String get viewerDeleteFailed => 'No se pudo eliminar ese archivo.';

  @override
  String get viewerRestoreFailed => 'No se pudo restaurar ese archivo.';

  @override
  String transfersActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count activas',
      one: '1 activa',
    );
    return '$_temp0';
  }

  @override
  String get transfersLoadFailed => 'No se pudieron cargar las transferencias.';

  @override
  String get transfersEmptyTitle => 'No hay nada en tránsito';

  @override
  String get transfersEmptyBody => 'Los archivos que importas aparecen aquí. Las subidas se ejecutan mientras Orbit está abierto y conservan su lugar si sales de esta pantalla.';

  @override
  String get transfersBrowseLibrary => 'Explorar biblioteca';

  @override
  String get transfersActionUnavailable => 'Esa acción no está disponible en este momento.';

  @override
  String get transfersCompletedSection => 'Completadas';

  @override
  String get transfersPreparing => 'Preparando';

  @override
  String get transfersStateUploading => 'Subiendo';

  @override
  String get transfersStateWaiting => 'En espera';

  @override
  String get transfersStatePaused => 'En pausa';

  @override
  String get transfersStateFailed => 'Falló';

  @override
  String get transfersStateComplete => 'Completado';

  @override
  String get transfersStateCancelled => 'Cancelado';

  @override
  String get transfersEstimating => 'Calculando';

  @override
  String transfersSpeedLeft(String speed, String eta) {
    return '$speed · faltan $eta';
  }

  @override
  String transfersPartsProgress(int done, int total) {
    return '$done de $total partes';
  }

  @override
  String transfersBytesProgress(String done, String total) {
    return '$done de $total';
  }

  @override
  String get transfersPausing => 'Pausando…';

  @override
  String get transfersResuming => 'Reanudando…';

  @override
  String get transfersCancelling => 'Cancelando…';

  @override
  String get transfersRetrying => 'Reintentando…';

  @override
  String get transfersPrioritizing => 'Priorizando…';

  @override
  String get transferPause => 'Pausar';

  @override
  String get transferResume => 'Reanudar';

  @override
  String get transferPrioritize => 'Priorizar';

  @override
  String transferCancelSemantics(String name) {
    return 'Cancelar subida de $name';
  }

  @override
  String transferPauseSemantics(String name) {
    return 'Pausar subida de $name';
  }

  @override
  String transferPrioritizeSemantics(String name) {
    return 'Priorizar subida de $name';
  }

  @override
  String transferResumeSemantics(String name) {
    return 'Reanudar subida de $name';
  }

  @override
  String transferRetrySemantics(String name) {
    return 'Reintentar subida de $name';
  }

  @override
  String get filterAll => 'Todo';

  @override
  String get filterImages => 'Imágenes';

  @override
  String get filterVideos => 'Videos';

  @override
  String get filterAudio => 'Audio';

  @override
  String get filterDocuments => 'Documentos';

  @override
  String get filterOther => 'Otros';

  @override
  String get settingsOcrTitle => 'OCR en el dispositivo';

  @override
  String get settingsOcrSubtitle => 'Reconoce texto en fotos y PDF en este teléfono. El texto y las etiquetas se guardan en tu base de datos cifrada y nada se envía a un servidor.';

  @override
  String get settingsOcrSemantics => 'OCR en el dispositivo';

  @override
  String get settingsOcrSaveFailed => 'No se pudo guardar el ajuste de OCR.';

  @override
  String get settingsResilienceSection => 'Resistencia';

  @override
  String get settingsResilientTitle => 'Modo resistente';

  @override
  String get settingsResilientSubtitle => 'Guarda fragmentos de paridad cifrados en un segundo canal privado de Telegram para poder reconstruir partes faltantes. Disponible para bóvedas en Telegram. Vuelve a abrir la bóveda para aplicarlo.';

  @override
  String get settingsResilientSemantics => 'Modo resistente';

  @override
  String get settingsResilientSaveFailed => 'No se pudo guardar el ajuste del modo resistente.';

  @override
  String get viewerOcrTooltip => 'Reconocer texto';

  @override
  String get ocrSheetTitle => 'OCR en el dispositivo';

  @override
  String get ocrNotice => 'Funciona en este teléfono. El texto y las etiquetas reconocidos permanecen en tu base de datos cifrada de la bóveda.';

  @override
  String get ocrScanning => 'Leyendo texto en este dispositivo...';

  @override
  String get ocrUnavailable => 'El OCR en el dispositivo no está disponible en este teléfono.';

  @override
  String get ocrFailed => 'No se pudo leer texto de este archivo.';

  @override
  String get ocrEmpty => 'No se encontró texto en este archivo.';

  @override
  String get ocrBusy => 'El OCR ya está en marcha.';

  @override
  String get ocrRecognizedText => 'Texto reconocido';

  @override
  String get ocrTagsLabel => 'Etiquetas';

  @override
  String get ocrTagFieldHint => 'Añadir una etiqueta';

  @override
  String get ocrTagAddTooltip => 'Añadir etiqueta';

  @override
  String ocrRemoveTagSemantics(String tag) {
    return 'Quitar la etiqueta $tag';
  }

  @override
  String get ocrScanAgain => 'Escanear de nuevo';

  @override
  String get ocrSaveFailed => 'No se pudieron guardar las etiquetas en este teléfono.';

  @override
  String get ocrSave => 'Guardar';

  @override
  String get ocrSaved => 'Guardado en este teléfono.';

  @override
  String get actionMove => 'Mover';

  @override
  String get actionCopy => 'Copiar';

  @override
  String get actionShare => 'Compartir';

  @override
  String get actionOpen => 'Abrir';

  @override
  String get actionOpenWith => 'Abrir con';

  @override
  String get actionHistory => 'Historial';

  @override
  String get actionFavorite => 'Favorito';

  @override
  String get actionHide => 'Archivar';

  @override
  String get actionCompress => 'Comprimir';

  @override
  String get actionSelectAll => 'Seleccionar todo';

  @override
  String get actionClearAll => 'Quitar selección';

  @override
  String get actionCloseSelection => 'Cerrar selección';

  @override
  String get actionUnlock => 'Desbloquear';

  @override
  String get actionGo => 'Ir';

  @override
  String get actionDone => 'Listo';

  @override
  String get actionClear => 'Limpiar';

  @override
  String selectionCount(int count) {
    return '$count seleccionados';
  }

  @override
  String commonVaultPath(String path) {
    return 'Bóveda / $path';
  }

  @override
  String libraryLocationPath(String path) {
    return 'Biblioteca / $path';
  }

  @override
  String get detailsCreated => 'Creado';

  @override
  String get sidebarQuickAccess => 'ACCESO RÁPIDO';

  @override
  String get favoritesTitle => 'Favoritos';

  @override
  String get sidebarCategories => 'Categorías';

  @override
  String get hiddenItemsTitle => 'Archivados';

  @override
  String get storageTitle => 'Almacenamiento';

  @override
  String get sidebarRecentFolders => 'Carpetas recientes';

  @override
  String hiddenItemShown(String name) {
    return '$name vuelve a estar en la biblioteca.';
  }

  @override
  String get hiddenUnhideFailed => 'No se pudo sacar ese elemento del archivo.';

  @override
  String get hiddenEmptyTitle => 'El archivo está vacío';

  @override
  String get hiddenEmptyBody => 'Los elementos que mueves al archivo desde la biblioteca aparecen aquí.';

  @override
  String get favoritesEmptyTitle => 'No hay favoritos aún';

  @override
  String get favoritesEmptyBody => 'Marca archivos y carpetas para encontrarlos aquí.';

  @override
  String get hiddenUnhideButton => 'Desarchivar';

  @override
  String get hiddenItemSubtitle => 'Archivado';

  @override
  String get libraryHideFromLibrary => 'Mover al archivo';

  @override
  String get historyOpFolderCreated => 'Carpeta creada';

  @override
  String get historyOpVersionAdded => 'Versión añadida';

  @override
  String get historyOpFileAdded => 'Archivo añadido';

  @override
  String historyOpAdded(String name) {
    return 'Se añadió $name';
  }

  @override
  String get historyOpRenamed => 'Se cambió el nombre';

  @override
  String historyOpRenamedTo(String name) {
    return 'Se cambió el nombre a $name';
  }

  @override
  String get historyOpMoved => 'Movido';

  @override
  String get historyOpMovedToTrashLower => 'Movido a la papelera';

  @override
  String get historyOpMovedToTrash => 'Movido a la Papelera';

  @override
  String get historyOpRestored => 'Restaurado';

  @override
  String get historyOpRestoredFromTrash => 'Restaurado desde la Papelera';

  @override
  String get historyOpPermanentlyDeleted => 'Eliminado permanentemente';

  @override
  String get historyOpDeletedPermanently => 'Eliminado permanentemente';

  @override
  String get historyOpCreatedFolder => 'Carpeta creada';

  @override
  String get historyOpImportedFile => 'Archivo importado';

  @override
  String get historyLoadFailedTitle => 'No se pudo cargar el historial';

  @override
  String get historyEmptyTitle => 'Aún no hay historial';

  @override
  String get historyEmptyBody => 'Los cambios de este elemento aparecerán aquí.';

  @override
  String get favoriteRemove => 'Quitar de favoritos';

  @override
  String get favoriteAdd => 'Añadir a favoritos';

  @override
  String get favoriteRemoveShort => 'Quitar de favoritos';

  @override
  String get libraryBrowseArchive => 'Explorar archivo';

  @override
  String get batchRenameTitle => 'Renombrar en lote';

  @override
  String batchSelected(int count) {
    return '$count elementos seleccionados';
  }

  @override
  String get batchPrefixLabel => 'Prefijo';

  @override
  String get batchSuffixLabel => 'Sufijo';

  @override
  String get batchAddNumbering => 'Añadir numeración';

  @override
  String get batchStartAtLabel => 'Empezar en';

  @override
  String batchRenamedMany(int count) {
    return 'Se cambió el nombre a $count elementos.';
  }

  @override
  String get batchRenameFailed => 'No se pudo cambiar el nombre de esos elementos.';

  @override
  String movedCountToTrash(int count) {
    return 'Se movieron $count elementos a la Papelera.';
  }

  @override
  String restoredCountItems(int count) {
    return 'Se restauraron $count elementos.';
  }

  @override
  String get hiddenFromLibrary => 'Movido al archivo.';

  @override
  String hiddenCountItems(int count) {
    return '$count elementos movidos al archivo.';
  }

  @override
  String get libraryHideFailed => 'No se pudo mover ese elemento al archivo.';

  @override
  String get favoriteAdded => 'Añadido a favoritos.';

  @override
  String get favoriteRemoved => 'Quitado de favoritos.';

  @override
  String get favoriteUpdateFailed => 'No se pudieron actualizar los favoritos.';

  @override
  String get shareOutsideTitle => '¿Compartir fuera de Orbit?';

  @override
  String shareCountTitle(int count) {
    return '¿Compartir $count archivos?';
  }

  @override
  String shareCountOutsideTitle(int count) {
    return '¿Compartir $count archivos fuera de Orbit?';
  }

  @override
  String get openOutsideTitle => '¿Abrir fuera de Orbit?';

  @override
  String get outboundConfirmBody => 'Orbit descifrará una copia en texto plano en una carpeta temporal para que otra app pueda leerla. Ese texto plano sale del cifrado de Orbit mientras exista fuera de la bóveda.';

  @override
  String get recentShareConfirmBody => 'Esto descifra una copia en texto plano en el almacenamiento temporal de Orbit, donde otras apps pueden leerla. La copia permanece en este teléfono.';

  @override
  String get shareSelectFiles => 'Selecciona archivos para compartir.';

  @override
  String get shareUnavailable => 'Compartir no está disponible en este momento.';

  @override
  String get shareFilesFailed => 'No se pudieron compartir esos archivos.';

  @override
  String get openFileNoApp => 'Ninguna app puede abrir ese archivo.';

  @override
  String get openFileFailed => 'No se pudo abrir ese archivo.';

  @override
  String get shareFileFailed => 'No se pudo compartir ese archivo.';

  @override
  String get compressProgressSingle => 'Comprimiendo…';

  @override
  String compressProgressMany(int count) {
    return 'Comprimiendo $count elementos…';
  }

  @override
  String compressCreated(String name) {
    return 'Se creó $name.';
  }

  @override
  String get compressFailed => 'No se pudo crear el archivo ZIP.';

  @override
  String libraryMovedToFolder(String name) {
    return 'Movido a $name.';
  }

  @override
  String get libraryMoveFailed => 'No se pudo mover ese elemento.';

  @override
  String get libraryFolderUnavailable => 'Esa carpeta ya no está disponible.';

  @override
  String get pickerMoveToTitle => 'Mover a';

  @override
  String get pickerCopyToTitle => 'Copiar a';

  @override
  String get pickerMoveHere => 'Mover aquí';

  @override
  String get pickerCopyHere => 'Copiar aquí';

  @override
  String get pickerNoFolders => 'No hay carpetas aquí';

  @override
  String get pickerLoadFailed => 'No se pudieron cargar las carpetas.';

  @override
  String pickerMovedOne(String destination) {
    return 'Se movió 1 elemento a $destination.';
  }

  @override
  String pickerMovedMany(int count, String destination) {
    return 'Se movieron $count elementos a $destination.';
  }

  @override
  String pickerCopiedOne(String destination) {
    return 'Se copió 1 elemento a $destination.';
  }

  @override
  String pickerCopiedMany(int count, String destination) {
    return 'Se copiaron $count elementos a $destination.';
  }

  @override
  String get pickerMoveFailed => 'No se pudieron mover esos elementos.';

  @override
  String get pickerCopyFailed => 'No se pudieron copiar esos elementos.';

  @override
  String get archiveEmptyTitle => 'Archivo vacío';

  @override
  String get archiveEmptyBody => 'Este archivo ZIP no tiene entradas para extraer.';

  @override
  String get archiveExtractionComplete => 'Extracción completada';

  @override
  String archiveMoreErrors(int count) {
    return '+$count más';
  }

  @override
  String get archiveOpenLibrary => 'Abrir biblioteca';

  @override
  String get archiveOpenFailedTitle => 'No se pudo abrir el archivo';

  @override
  String get archiveReadFailed => 'No se pudo leer este archivo.';

  @override
  String archiveExtractingProgress(int done, int total) {
    return 'Extrayendo $done/$total';
  }

  @override
  String get archiveExtracting => 'Extrayendo…';

  @override
  String get archiveExtractAll => 'Extraer todo';

  @override
  String archiveEntriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entradas',
      one: '1 entrada',
    );
    return '$_temp0';
  }

  @override
  String archiveExtractedSummary(String files, String folders) {
    return 'Se extrajeron $files y $folders.';
  }

  @override
  String archiveSkippedSummary(String entries) {
    return 'Se omitieron $entries.';
  }

  @override
  String archiveMoreErrorsInline(int count) {
    return ' (+$count más)';
  }

  @override
  String get storageEmptyTitle => 'Aún no se usa almacenamiento';

  @override
  String get storageEmptyBody => 'Los archivos que añadas aparecerán aquí con tamaños, carpetas y duplicados.';

  @override
  String get storageLoadFailed => 'No se pudieron cargar los detalles de almacenamiento.';

  @override
  String get storageStoredInVault => 'Guardado en tu bóveda';

  @override
  String get storageInTrash => 'En la Papelera';

  @override
  String get storageInTrashSubtitle => 'Archivos eliminados retenidos hasta que se vacíe la Papelera.';

  @override
  String get storageByCategory => 'Por categoría';

  @override
  String get storageByFolder => 'Por carpeta';

  @override
  String get storageNoLiveFolders => 'Aún no hay carpetas activas.';

  @override
  String get storageVaultRoot => 'Raíz de la bóveda';

  @override
  String get storageLargestFiles => 'Archivos más grandes';

  @override
  String get storageNoFiles => 'Aún no hay archivos.';

  @override
  String get storageDuplicates => 'Duplicados';

  @override
  String get storageNoDuplicates => 'No hay archivos duplicados.';

  @override
  String storageCopiesEach(int count, String size) {
    return '$count copias · $size cada una';
  }

  @override
  String storageReclaim(String size) {
    return 'Recuperar $size';
  }

  @override
  String get tagsRenameTitle => 'Cambiar nombre de etiqueta';

  @override
  String get tagsTagNameLabel => 'Nombre de etiqueta';

  @override
  String get tagsNameEmpty => 'El nombre de la etiqueta no puede estar vacío.';

  @override
  String get tagsRenamed => 'Etiqueta renombrada.';

  @override
  String get tagsNothingToRename => 'Nada que renombrar.';

  @override
  String get tagsRenameFailed => 'No se pudo cambiar el nombre de esa etiqueta.';

  @override
  String get tagsDeleteConfirmTitle => '¿Eliminar etiqueta?';

  @override
  String tagsDeleteConfirmBody(String files) {
    return '¿Quitar esta etiqueta de $files? Los archivos permanecen en tu bóveda.';
  }

  @override
  String get tagsDeleted => 'Etiqueta eliminada.';

  @override
  String get tagsDeleteFailed => 'No se pudo eliminar esa etiqueta.';

  @override
  String tagsFilesSheetTitle(String tag) {
    return 'Archivos con la etiqueta \"$tag\"';
  }

  @override
  String get tagsFilesLoadFailed => 'No se pudieron cargar los archivos de esta etiqueta.';

  @override
  String get tagsFilesEmpty => 'No se encontraron archivos para esta etiqueta.';

  @override
  String get tagsSearchHint => 'Buscar etiquetas';

  @override
  String get tagsLoadFailed => 'No se pudieron cargar las etiquetas.';

  @override
  String get tagsEmptyTitle => 'Aún no hay etiquetas';

  @override
  String get tagsEmptyBody => 'Las etiquetas creadas por OCR o añadidas a archivos aparecen aquí.';

  @override
  String get tagsNoMatchesTitle => 'No hay etiquetas coincidentes';

  @override
  String get tagsNoMatchesBody => 'Prueba una búsqueda más corta.';

  @override
  String get tagsDeleteTooltip => 'Eliminar etiqueta';

  @override
  String get searchThisFolder => 'Esta carpeta';

  @override
  String get searchDateAny => 'Cualquier fecha';

  @override
  String get searchDateWeek => 'Esta semana';

  @override
  String get searchSizeAny => 'Cualquier tamaño';

  @override
  String get searchSizeSmall => 'Pequeño';

  @override
  String get searchSizeLarge => 'Grande';

  @override
  String searchResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count resultados',
      one: '1 resultado',
    );
    return '$_temp0';
  }

  @override
  String get searchFirstResultsHint => 'Mostrando los primeros 200 resultados';

  @override
  String get trashEmptyAction => 'Vaciar papelera';

  @override
  String get trashEmptyConfirmTitle => '¿Vaciar papelera?';

  @override
  String trashEmptyConfirmBody(String items) {
    return '¿Eliminar $items permanentemente? Esto no se puede deshacer.';
  }

  @override
  String trashPurgeSelectedBody(int count) {
    return '¿Eliminar $count elementos permanentemente? Esto no se puede deshacer.';
  }

  @override
  String get trashEmptied => 'Papelera vaciada.';

  @override
  String get trashEmptyFailed => 'No se pudo vaciar la Papelera.';

  @override
  String trashDeletedCount(int count) {
    return 'Se eliminaron $count elementos.';
  }

  @override
  String get viewerActionsSyncNote => 'Los cambios se sincronizan con tu bóveda cifrada.';

  @override
  String get viewerDetailsFormat => 'Formato';

  @override
  String get viewerDetailsUnavailable => 'No disponible';

  @override
  String get viewerDetailsReading => 'Leyendo…';

  @override
  String get viewerDetailsDimensions => 'Dimensiones';

  @override
  String get viewerSettingsTitle => 'Ajustes del visor';

  @override
  String viewerThumbnailSemantics(int current, int total, String name) {
    return 'Mostrar imagen $current de $total, $name';
  }

  @override
  String get viewerSettingsTooltip => 'Ajustes del visor';

  @override
  String get viewerFilmstripTitle => 'Tira de miniaturas';

  @override
  String get viewerFilmstripBody => 'Muestra miniaturas cercanas encima de las acciones.';

  @override
  String get viewerAutoplayTitle => 'Reproducir videos automáticamente';

  @override
  String get viewerAutoplayBody => 'Inicia los videos en cuanto se abren.';

  @override
  String get viewerLoopTitle => 'Repetir videos';

  @override
  String get viewerLoopBody => 'Reinicia un video cuando termina.';

  @override
  String get viewerSettingsSaveFailed => 'No se pudieron guardar los ajustes del visor.';

  @override
  String get viewerFileStillSafeInVault => 'El archivo sigue a salvo en tu bóveda.';

  @override
  String get viewerNoMatches => 'Sin coincidencias';

  @override
  String get findPreviousMatch => 'Coincidencia anterior';

  @override
  String get findNextMatch => 'Siguiente coincidencia';

  @override
  String get viewerRotateTooltip => 'Girar';

  @override
  String get viewerMoreTooltip => 'Más';

  @override
  String get viewerOpenAsPlaintextTitle => '¿Abrir como texto plano?';

  @override
  String get viewerShareAsPlaintextTitle => '¿Compartir como texto plano?';

  @override
  String viewerPlaintextDialogBody(String name) {
    return '\"$name\" se descifrará en una copia temporal en texto plano en orbit-tmp para que otra app pueda usarla.';
  }

  @override
  String get documentDecreaseTextSize => 'Reducir tamaño del texto';

  @override
  String get documentIncreaseTextSize => 'Aumentar tamaño del texto';

  @override
  String get documentResetTextSize => 'Restablecer tamaño del texto';

  @override
  String get documentFindInDocument => 'Buscar en el documento';

  @override
  String get documentCloseFind => 'Cerrar búsqueda';

  @override
  String get pdfOnlyWebEmailLinks => 'Solo se pueden abrir enlaces web y de correo.';

  @override
  String get pdfOpenExternalLinkTitle => '¿Abrir enlace externo?';

  @override
  String get pdfOpenLinkFailed => 'No se pudo abrir el enlace.';

  @override
  String get pdfOutline => 'Esquema';

  @override
  String get pdfCloseOutline => 'Cerrar esquema';

  @override
  String get pdfUntitled => 'Sin título';

  @override
  String get pdfSearchPrompt => 'Escribe para buscar en este documento';

  @override
  String get pdfSearching => 'Buscando...';

  @override
  String pdfSearchingFound(int count) {
    return 'Buscando... $count encontrados';
  }

  @override
  String get pdfOpening => 'Abriendo PDF';

  @override
  String get pdfOpenFailedTitle => 'No se pudo abrir este PDF.';

  @override
  String get pdfPasswordNeededBody => 'Este PDF necesita una contraseña para abrirse. El archivo sigue a salvo en tu bóveda.';

  @override
  String get pdfSearchHint => 'Buscar en el documento';

  @override
  String get pdfCloseSearch => 'Cerrar búsqueda';

  @override
  String get pdfPreviousPage => 'Página anterior';

  @override
  String get pdfNextPage => 'Página siguiente';

  @override
  String get pdfGoToPage => 'Ir a la página';

  @override
  String pdfPageIndicator(int page, int pages) {
    return 'Página $page de $pages';
  }

  @override
  String get pdfDayMode => 'Modo diurno';

  @override
  String get pdfNightMode => 'Modo nocturno';

  @override
  String get pdfPasswordRequired => 'Se requiere contraseña';

  @override
  String get pdfPasswordWrong => 'Esa contraseña no funcionó. Inténtalo de nuevo.';

  @override
  String get pdfPasswordProtected => 'Este PDF está protegido con contraseña.';

  @override
  String get pdfShowPassword => 'Mostrar contraseña';

  @override
  String get pdfHidePassword => 'Ocultar contraseña';

  @override
  String pdfPageRangeError(int count) {
    return 'Escribe una página del 1 al $count.';
  }

  @override
  String get pdfPageNumberLabel => 'Número de página';

  @override
  String get mediaNoFurtherDetails => 'No hay más detalles.';

  @override
  String get mediaPlaybackFailed => 'No se pudo reproducir.';

  @override
  String get mediaBackgroundStopped => 'Reproducción en segundo plano detenida';

  @override
  String get mediaPlayingInBackground => 'Reproduciendo en segundo plano';

  @override
  String get mediaBackgroundUnavailable => 'Reproducción en segundo plano no disponible';

  @override
  String get mediaTracksTitle => 'Audio y subtítulos';

  @override
  String get mediaSubtitles => 'Subtítulos';

  @override
  String get mediaTracksOff => 'Ninguno';

  @override
  String get mediaNoEmbeddedTracks => 'No hay pistas integradas.';

  @override
  String get mediaPlaybackDetails => 'Detalles de reproducción';

  @override
  String get mediaOpening => 'Abriendo contenido multimedia';

  @override
  String get mediaCannotPlay => 'Este teléfono no puede reproducir este archivo.';

  @override
  String get mediaUnlockControls => 'Desbloquear controles';

  @override
  String get mediaLockControls => 'Bloquear controles';

  @override
  String get mediaBack10Seconds => 'Retroceder 10 segundos';

  @override
  String get mediaForward10Seconds => 'Avanzar 10 segundos';

  @override
  String get mediaMute => 'Silenciar';

  @override
  String get mediaUnmute => 'Activar sonido';

  @override
  String get mediaPictureInPicture => 'Imagen en imagen';

  @override
  String get mediaExitFullscreen => 'Salir de pantalla completa';

  @override
  String get mediaFullscreen => 'Pantalla completa';

  @override
  String get mediaReplay => 'Reproducir de nuevo';

  @override
  String get mediaPlay => 'Reproducir';

  @override
  String get mediaStopBackground => 'Detener reproducción en segundo plano';

  @override
  String get mediaPlayInBackground => 'Reproducir en segundo plano';

  @override
  String get mediaPlaybackSpeed => 'Velocidad de reproducción';

  @override
  String get mediaFitContain => 'Contener';

  @override
  String get mediaFitCover => 'Cubrir';

  @override
  String get mediaFitFill => 'Rellenar';

  @override
  String mediaFitHint(String fit) {
    return 'Ajuste: $fit';
  }

  @override
  String mediaVideoFitTooltip(String fit) {
    return 'Ajuste de vídeo: $fit';
  }

  @override
  String mediaVolumeHint(int percent) {
    return 'Volumen $percent%';
  }

  @override
  String mediaBrightnessHint(int percent) {
    return 'Brillo $percent%';
  }

  @override
  String get mediaOrientationTooltip => 'Orientación de pantalla';

  @override
  String get mediaOrientationAuto => 'Girar automáticamente';

  @override
  String get mediaOrientationPortrait => 'Vertical';

  @override
  String get mediaOrientationLandscape => 'Horizontal';

  @override
  String mediaOrientationHint(String mode) {
    return 'Orientación: $mode';
  }

  @override
  String get lockUnlockTitle => 'Desbloquear Orbit';

  @override
  String get lockSubtitle => 'Orbit está bloqueado';

  @override
  String get lockDescription => 'Verifica el bloqueo de pantalla para abrir tu bóveda.';

  @override
  String get lockScreenBody => 'Verifica el bloqueo de pantalla para acceder a tu bóveda.';

  @override
  String get lockAuthCanceled => 'Autenticación cancelada. Inténtalo de nuevo.';

  @override
  String get settingsAppLockSaveFailed => 'No se pudo guardar la configuración del bloqueo de la app.';

  @override
  String get settingsAppLockNoScreenLock => 'Primero configura un bloqueo de pantalla en tu teléfono.';

  @override
  String get settingsAppLockEnableTitle => 'Activar bloqueo de la app';

  @override
  String get settingsAppLockConfirmSubtitle => 'Confirma tu bloqueo de pantalla';

  @override
  String get settingsAppLockConfirmDescription => 'Orbit pedirá tu bloqueo de pantalla para abrirse.';

  @override
  String get settingsAppLockVerifyFailed => 'No se pudo verificar tu bloqueo de pantalla.';

  @override
  String get settingsAppLockTitle => 'Bloqueo de la app';

  @override
  String get settingsAppLockSubtitle => 'Pedir tu bloqueo de pantalla para abrir Orbit';

  @override
  String get settingsBlockScreenshotsTitle => 'Bloquear capturas de pantalla';

  @override
  String get settingsBlockScreenshotsSubtitle => 'Oculta Orbit en capturas de pantalla y apps recientes';

  @override
  String get settingsLockAfter => 'Bloquear tras';

  @override
  String get settingsLockImmediately => 'Inmediatamente';

  @override
  String get settingsLockOneMinute => '1 minuto';

  @override
  String get settingsLockFiveMinutes => '5 minutos';

  @override
  String get settingsDataPrivacySection => 'Datos y privacidad';

  @override
  String get settingsColorSchemeLabel => 'Esquema de color';

  @override
  String get settingsAccentLabel => 'Acento';

  @override
  String get settingsAccentOrbitBlue => 'Azul Orbit';

  @override
  String get settingsAccentDynamic => 'Dinámico';

  @override
  String get settingsOpenSourceSection => 'Código abierto y legal';

  @override
  String get settingsSecurityLockOn => 'Activado';

  @override
  String get settingsSecurityLockOff => 'Desactivado';

  @override
  String get settingsBackupStatusConnected => 'Telegram';

  @override
  String get settingsBackupStatusWifi => 'Wi-Fi';

  @override
  String get settingsBackupStatusLocal => 'Local';

  @override
  String get settingsOcrShortSubtitle => 'Reconoce texto en fotos y PDF en este teléfono. Nada sale de tu dispositivo.';

  @override
  String settingsVersionLabel(String version) {
    return 'Versión $version';
  }

  @override
  String get librarySortTooltip => 'Ordenar';

  @override
  String get librarySortDate => 'Fecha';

  @override
  String get librarySortAscending => 'Ascendente';

  @override
  String get librarySortDescending => 'Descendente';

  @override
  String get librarySortFoldersFirst => 'Carpetas primero';

  @override
  String get libraryFilterTooltip => 'Filtrar por tipo';

  @override
  String get libraryDragToMoveHint => 'Arrastra a una carpeta para mover';

  @override
  String get shareFoldersUnsupported => 'No se pueden compartir carpetas.';

  @override
  String get shareLimitExceeded => 'Puedes compartir hasta 50 archivos a la vez.';

  @override
  String get shareOrbitFilesTitle => 'Compartir archivos de Orbit';

  @override
  String get sharePrepareFailed => 'No se pudo preparar ese archivo para compartir.';

  @override
  String trashDeletedOn(String date) {
    return 'Eliminado el $date';
  }

  @override
  String get homeFoldersTitle => 'Carpetas';

  @override
  String get welcomeSlide2Title => 'Tu nube. Sin intermediarios.';

  @override
  String get welcomeSlide2Body => 'Tus archivos viven en tu propio canal privado de Telegram, cifrados antes de salir de tu teléfono.';

  @override
  String get welcomeSlide3Title => 'Solo tú tienes la llave';

  @override
  String get welcomeSlide3Body => 'Guarda tus 24 palabras una vez para abrir tu bóveda en cualquier teléfono. Nadie más puede restablecerlas.';

  @override
  String welcomeSlideIndicator(int current, int total) {
    return 'Diapositiva $current de $total';
  }

  @override
  String transfersSummaryLive(int active, int total) {
    return '$active/$total activos';
  }

  @override
  String transfersSummaryQueued(int count) {
    return '$count en cola';
  }

  @override
  String transfersSummaryIssue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count con error',
      one: '1 con error',
    );
    return '$_temp0';
  }

  @override
  String transfersSummaryDone(int count) {
    return '$count listos';
  }

  @override
  String get tabMedia => 'Multimedia';

  @override
  String get mediaNotAdded => 'No añadido';

  @override
  String mediaTimeLeft(String time) {
    return 'Quedan $time';
  }

  @override
  String get mediaNotInChannels => 'No está en tus canales';

  @override
  String get mediaVersions => 'Versiones';

  @override
  String mediaSeason(int number) {
    return 'Temporada $number';
  }

  @override
  String get mediaChannels => 'Canales';

  @override
  String get mediaKindMovies => 'Películas';

  @override
  String get mediaKindTv => 'Series';

  @override
  String get mediaAddChannel => 'Añadir canal o grupo';

  @override
  String get mediaRemove => 'Quitar';

  @override
  String get mediaRemoveChannelTitle => '¿Quitar este canal?';

  @override
  String get mediaRemoveChannelBody => 'Sus títulos salen de tu biblioteca multimedia. Nada cambia en Telegram.';

  @override
  String mediaFileCount(int count) {
    return '$count vídeos';
  }

  @override
  String get mediaTelegramProblem => 'No se pudo leer de Telegram. Se muestra lo guardado. Desliza hacia abajo para reintentar.';

  @override
  String get mediaNeedToken => 'Los carteles y títulos necesitan una clave de TMDB. Abre Ajustes de Media y elige Clave de TMDB para añadirla.';

  @override
  String get mediaBadToken => 'TMDB rechazó la clave. Toca el icono de la llave para introducirla de nuevo.';

  @override
  String get mediaOffline => 'No se pudo conectar con TMDB. Se muestra lo guardado. Desliza hacia abajo para reintentar.';

  @override
  String get mediaTokenTitle => 'Clave de TMDB';

  @override
  String get mediaTokenLabel => 'Clave de API o token de lectura';

  @override
  String get mediaCancel => 'Cancelar';

  @override
  String get mediaSave => 'Guardar';

  @override
  String get mediaEmptyTitle => 'Aún no hay canales';

  @override
  String get mediaEmptyBody => 'Elige un canal o grupo al que te hayas unido para crear tu biblioteca.';

  @override
  String get mediaTrendingMovies => 'Películas en tendencia';

  @override
  String get mediaTrendingSeries => 'Series en tendencia';

  @override
  String get mediaPopularMovies => 'Películas populares';

  @override
  String get mediaPopularSeries => 'Series populares';

  @override
  String get mediaRecentlyAdded => 'Añadido recientemente';

  @override
  String get mediaFixMatch => 'Corregir coincidencia';

  @override
  String get mediaSearchTitle => 'Buscar por título';

  @override
  String get mediaNoResults => 'No se encontró nada. Prueba con menos palabras.';

  @override
  String get mediaNeedEpisode => 'Introduce primero la temporada y el episodio.';

  @override
  String get mediaSeasonField => 'Temporada';

  @override
  String get mediaEpisodeField => 'Episodio';

  @override
  String get mediaNextEpisode => 'Siguiente episodio';

  @override
  String mediaNextIn(int seconds) {
    return 'Siguiente episodio en $seconds s';
  }

  @override
  String get mediaUpNext => 'A continuación';

  @override
  String get mediaWatched => 'Visto';

  @override
  String get mediaMarkWatched => 'Marcar como visto';

  @override
  String get mediaMarkUnwatched => 'Marcar como no visto';

  @override
  String get mediaSearch => 'Buscar películas y series';

  @override
  String get mediaSearchPublic => 'Buscar canales públicos';

  @override
  String get mediaYourFiles => 'Tus archivos';

  @override
  String get mediaInChannels => 'En tus canales';

  @override
  String get mediaForReview => 'Para revisar';

  @override
  String get mediaSubtitleDelay => 'Retraso de subtítulos';

  @override
  String get mediaSubtitleSize => 'Tamaño de subtítulos';

  @override
  String get mediaSubtitlePosition => 'Altura de subtítulos';

  @override
  String mediaStepLess(String setting) {
    return 'Menos: $setting';
  }

  @override
  String mediaStepMore(String setting) {
    return 'Más: $setting';
  }

  @override
  String get mediaFindSubtitles => 'Buscar más subtítulos';

  @override
  String get mediaSubtitlesNone => 'No se encontraron subtítulos para este título.';

  @override
  String get mediaSubtitlesFailed => 'No se pudieron cargar esos subtítulos.';

  @override
  String get mediaSkipIntro => 'Saltar intro';

  @override
  String get mediaSkipRecap => 'Saltar resumen';

  @override
  String get mediaCast => 'Reparto';

  @override
  String get mediaTrailers => 'Tráileres';

  @override
  String mediaMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get simklIntro => 'Simkl guarda tu lista de vistos en un solo lugar. Crea una app gratuita en simkl.com/settings/developer, elige el tipo para TV, dispositivos y línea de comandos, y pega aquí su ID de cliente.';

  @override
  String get simklClientId => 'ID de cliente';

  @override
  String get simklConnect => 'Conectar';

  @override
  String get simklEnterCode => 'Introduce este código en simkl.com/pin. Esta página termina sola cuando lo hagas.';

  @override
  String get simklOpenPage => 'Abrir simkl.com';

  @override
  String get simklConnected => 'Conectado a Simkl';

  @override
  String get simklHow => 'Lo que marcas aquí se envía a Simkl, y lo que viste en otro lugar se marca aquí cada vez que Multimedia se actualiza. Quitar una marca en Simkl no la quita aquí.';

  @override
  String get simklSyncNow => 'Sincronizar ahora';

  @override
  String get simklDisconnect => 'Desconectar';

  @override
  String simklSynced(int count) {
    return 'Sincronizado. Nuevas marcas de visto: $count';
  }

  @override
  String get simklFailed => 'No se pudo conectar con Simkl. Inténtalo de nuevo.';

  @override
  String get simklBadClient => 'Simkl no aceptó ese ID de cliente. Revísalo y que el tipo de app sea TV, dispositivos y línea de comandos.';

  @override
  String get simklCodeExpired => 'Ese código caducó. Conecta de nuevo para obtener otro.';

  @override
  String get simklAttribution => 'El historial de vistos se sincroniza con Simkl.';

  @override
  String get mediaSync => 'Sincronizar lista de vistos';

  @override
  String get traktIntro => 'Trakt guarda tu lista de vistos en un solo lugar. Crea una app de API gratuita en app.trakt.tv/settings/apps y pega aquí su ID de cliente. Añade también el secreto de cliente si Trakt lo pide.';

  @override
  String get traktSecret => 'Secreto de cliente (opcional)';

  @override
  String get traktEnterCode => 'Introduce este código en la página de Trakt de abajo. Esta página termina sola cuando lo hagas.';

  @override
  String get traktOpenPage => 'Abrir Trakt';

  @override
  String get traktConnected => 'Conectado a Trakt';

  @override
  String get traktHow => 'Lo que marcas aquí se envía a Trakt, y lo que viste en otro lugar se marca aquí cada vez que Multimedia se actualiza. Quitar una marca en Trakt no la quita aquí.';

  @override
  String get traktFailed => 'No se pudo conectar con Trakt. Inténtalo de nuevo.';

  @override
  String get traktBadClient => 'Trakt no aceptó esos datos de la app. Revisa el ID de cliente y añade el secreto de cliente si lo omitiste.';

  @override
  String get traktAttribution => 'Orbit Media usa Trakt, pero no está respaldado ni certificado por Trakt.';

  @override
  String get mdblistIntro => 'MDBList guarda tu lista de vistos y añade valoraciones de IMDb, Rotten Tomatoes y otros a las páginas de títulos. Copia tu clave de API gratuita desde Preferencias, luego API, en mdblist.com y pégala aquí.';

  @override
  String get mdblistKey => 'Clave de API';

  @override
  String get mdblistConnected => 'Conectado a MDBList';

  @override
  String get mdblistHow => 'Lo que marcas aquí se envía a MDBList, y lo que viste en otro lugar se marca aquí cada vez que Multimedia se actualiza. Quitar una marca en MDBList no la quita aquí. Las páginas de títulos muestran valoraciones de otros sitios.';

  @override
  String get mdblistFailed => 'No se pudo conectar con MDBList. Inténtalo de nuevo.';

  @override
  String get mdblistBadKey => 'MDBList no aceptó esa clave de API. Revísala e inténtalo de nuevo.';

  @override
  String get mdblistAttribution => 'Datos de MDBList';

  @override
  String get musicTitle => 'Música';

  @override
  String get musicSources => 'Canales de música';

  @override
  String get musicEmpty => 'Añade un canal o grupo que publique canciones para empezar tu biblioteca de música.';

  @override
  String get musicSongs => 'Canciones';

  @override
  String get musicAlbums => 'Álbumes';

  @override
  String get musicArtists => 'Artistas';

  @override
  String get musicLiked => 'Me gusta';

  @override
  String get musicShuffle => 'Aleatorio';

  @override
  String get musicPlay => 'Reproducir';

  @override
  String get musicPause => 'Pausar';

  @override
  String get musicNext => 'Canción siguiente';

  @override
  String get musicPrevious => 'Canción anterior';

  @override
  String get musicRepeat => 'Repetir';

  @override
  String get musicLike => 'Me gusta';

  @override
  String get musicUnlike => 'Quitar me gusta';

  @override
  String get musicUnknownArtist => 'Artista desconocido';

  @override
  String musicSongCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count canciones',
      one: '1 canción',
    );
    return '$_temp0';
  }

  @override
  String get musicSearch => 'Buscar canciones';

  @override
  String get musicNoSongs => 'Aún no hay canciones aquí.';

  @override
  String get musicCannotPlay => 'No se pudo reproducir esta canción.';

  @override
  String get musicRemoveSourceBody => 'Sus canciones salen de tu biblioteca de música. Nada cambia en Telegram.';

  @override
  String get musicAttribution => 'Datos de álbumes de MusicBrainz y Cover Art Archive';

  @override
  String get musicNowPlaying => 'Reproduciendo';

  @override
  String get musicQueue => 'Cola';

  @override
  String get musicHome => 'Inicio';

  @override
  String get musicPlaylists => 'Listas';

  @override
  String get musicYourMix => 'Tu\nMix';

  @override
  String get musicDailyMix => 'MIX DIARIO';

  @override
  String get musicBasedOnHistory => 'Según tu historial';

  @override
  String get musicSeeAll => 'Ver todo';

  @override
  String get musicRecentlyPlayed => 'Escuchado recientemente';

  @override
  String get musicNewPlaylist => 'Nueva lista';

  @override
  String get musicPlaylistName => 'Nombre de la lista';

  @override
  String get musicCreate => 'Crear';

  @override
  String get musicImport => 'Importar';

  @override
  String get musicImportTitle => 'Importar de Spotify o YouTube';

  @override
  String get musicImportBody => 'Pega el enlace de una lista. Las canciones que ya tienes en tus canales de música se añaden a una lista nueva.';

  @override
  String get musicImportHint => 'Enlace de la lista';

  @override
  String get musicImportBadLink => 'Ese no es un enlace de lista de Spotify o YouTube.';

  @override
  String get musicImportFailed => 'No se pudo leer esa lista. Comprueba que sea pública e inténtalo de nuevo.';

  @override
  String get musicImportMissing => 'No están en tu biblioteca';

  @override
  String get musicAddToPlaylist => 'Añadir a una lista';

  @override
  String get musicRemoveFromPlaylist => 'Quitar de la lista';

  @override
  String get musicRename => 'Cambiar nombre';

  @override
  String get musicDeletePlaylist => 'Eliminar lista';

  @override
  String get musicNoPlaylists => 'Aún no hay listas.';

  @override
  String get musicLyrics => 'Letra';

  @override
  String get musicNoLyrics => 'No se encontró la letra de esta canción.';

  @override
  String get musicLyricsAttribution => 'Letras de LRCLIB';

  @override
  String get musicDone => 'Listo';

  @override
  String musicImportResult(int found, int total) {
    return 'Se encontraron $found de $total canciones en tu biblioteca';
  }

  @override
  String musicAddedTo(String name) {
    return 'Añadida a $name';
  }

  @override
  String musicAlreadyIn(String name) {
    return 'Ya está en $name';
  }

  @override
  String musicReadingTags(int done, int total) {
    return 'Leyendo datos de las canciones: $done de $total';
  }

  @override
  String get musicAccounts => 'Cuentas';

  @override
  String get musicYtMusic => 'YouTube Music';

  @override
  String get musicYtBody => 'Inicia sesión para traer a Orbit tus listas y canciones que te gustan de YouTube Music. Se emparejan con las canciones de tus canales de música; no se reproduce nada desde YouTube.';

  @override
  String get musicYtPrivacy => 'Inicias sesión en la página de Google; Orbit nunca ve tu contraseña. El inicio de sesión se guarda cifrado en este teléfono y solo se envía a YouTube.';

  @override
  String get musicYtConnect => 'Iniciar sesión con Google';

  @override
  String get musicYtConnected => 'Conectado';

  @override
  String get musicYtSyncNow => 'Sincronizar biblioteca ahora';

  @override
  String get musicYtDisconnect => 'Desconectar';

  @override
  String get musicYtSignedOut => 'YouTube Music cerró tu sesión. Inicia sesión de nuevo.';

  @override
  String get musicYtFailed => 'No se pudo conectar con YouTube Music. Inténtalo de nuevo.';

  @override
  String get musicYtLiked => 'Me gusta en YouTube Music';

  @override
  String musicYtSynced(int playlists, int found, int total) {
    return '$playlists listas sincronizadas. $found de $total canciones están en tu biblioteca.';
  }

  @override
  String get musicFromYouTube => 'De YouTube Music';

  @override
  String get musicStartRadio => 'Iniciar radio';

  @override
  String get musicRadioFailed => 'No se pudo iniciar una radio para esta canción.';

  @override
  String get musicSyncNotification => 'Orbit está sincronizando música';

  @override
  String get mediaContinueWatching => 'Seguir viendo';

  @override
  String get mediaSeeAll => 'Ver todo';

  @override
  String get mediaWatchlist => 'Pendientes';

  @override
  String get mediaTrailer => 'Tráiler';

  @override
  String get mediaMovie => 'Película';

  @override
  String get mediaSeries => 'Serie';

  @override
  String get mediaSeriesTab => 'Series';

  @override
  String get mediaNothingHere => 'Aún no hay nada aquí.';

  @override
  String mediaContinueEpisode(int season, int episode) {
    return 'Seguir T$season E$episode';
  }

  @override
  String mediaPlayEpisode(int season, int episode) {
    return 'Reproducir T$season E$episode';
  }

  @override
  String get liveTitle => 'TV en directo';

  @override
  String get liveSources => 'Fuentes';

  @override
  String get liveAddSource => 'Añadir una fuente';

  @override
  String get liveEmpty => 'Añade el enlace al manifiesto de un complemento o a una lista, o elige un archivo de lista, para ver canales en directo aquí.';

  @override
  String get liveLinkLabel => 'Enlace del manifiesto o la lista';

  @override
  String get liveAdd => 'Añadir';

  @override
  String get liveChooseFile => 'Elegir un archivo';

  @override
  String get liveFileHint => 'Los archivos pueden ser listas M3U o listas de canales en JSON.';

  @override
  String get liveUnreadable => 'Eso no es un manifiesto ni una lista que la app pueda leer.';

  @override
  String get liveNeedsLink => 'Ese archivo es el manifiesto de un complemento. Pega el enlace del que procede.';

  @override
  String get liveOffline => 'No se pudo acceder a esa fuente. Revisa el enlace y tu conexión.';

  @override
  String get liveNoStream => 'Este canal no tiene ahora ninguna emisión que la app pueda reproducir.';

  @override
  String get liveFavourites => 'Favoritos';

  @override
  String get liveAll => 'Todo';

  @override
  String get liveMore => 'Más';

  @override
  String get liveChooseStream => 'Elige una emisión';

  @override
  String get liveRefresh => 'Volver a leer';

  @override
  String get liveNothing => 'No hay nada aquí ahora.';

  @override
  String get liveSearch => 'Buscar canales';

  @override
  String get liveFavourite => 'Favorito';

  @override
  String liveChannelCount(int count) {
    return '$count canales';
  }

  @override
  String liveCatalogCount(int count) {
    return '$count listas';
  }

  @override
  String liveStreamOf(int index, int total) {
    return 'Emisión $index de $total';
  }

  @override
  String get liveNextStream => 'Siguiente emisión';

  @override
  String get liveEverything => 'Todo junto';

  @override
  String get addonFindStreams => 'Buscar emisiones';

  @override
  String get addonNone => 'Ningún complemento lo tiene todavía.';

  @override
  String get addonNoAddons => 'Añade un complemento que encuentre películas y series para ver lo que tus canales no tienen.';

  @override
  String get addonManage => 'Complementos';

  @override
  String addonOthers(int count) {
    return 'Se omitieron $count ofertas de torrent; Orbit solo reproduce enlaces directos.';
  }

  @override
  String get addonNoId => 'Este título no tiene id de IMDb, que los complementos necesitan.';

  @override
  String get addonDownloaded => 'Descargado';

  @override
  String get addonDownload => 'Descargar';

  @override
  String get downloadsTitle => 'Descargas';

  @override
  String get downloadsEmpty => 'Aún no hay descargas. Usa el botón de descarga junto a una emisión.';

  @override
  String get downloadsNotification => 'Descargando';

  @override
  String get downloadQueued => 'En espera';

  @override
  String get downloadFailed => 'Detenida. Toca para continuar.';

  @override
  String get downloadNotAFile => 'Esta emisión llega en partes y no se puede guardar. Prueba otra.';

  @override
  String get downloadStarted => 'Descarga iniciada';

  @override
  String get downloadRemove => 'Quitar';

  @override
  String get calendarTitle => 'Calendario';

  @override
  String get calendarEmpty => 'No hay nada próximo para tus series y tu lista.';

  @override
  String get calendarOffline => 'No se pudo cargar el calendario. Inténtalo de nuevo.';

  @override
  String get calendarToday => 'Hoy';

  @override
  String get calendarTomorrow => 'Mañana';

  @override
  String get calendarRecent => 'Emitido hace poco';

  @override
  String calendarEpisode(int season, int episode) {
    return 'T$season E$episode';
  }

  @override
  String get calendarMovie => 'Estreno de película';

  @override
  String get discoverTitle => 'Descubrir';

  @override
  String get discoverEmpty => 'Añade un complemento con listas de películas o series para explorarlas aquí.';

  @override
  String get discoverNotFound => 'No se encontró este título en TMDB.';

  @override
  String get addonBestFirst => 'Mejor imagen primero';

  @override
  String get addonAutoPlay => 'Reproducir la primera emisión al instante';

  @override
  String get collectionsTitle => 'Colecciones';

  @override
  String get collectionsEmpty => 'Las filas que añadas aquí aparecen en la página de Medios.';

  @override
  String get collectionAdd => 'Añadir una colección';

  @override
  String get collectionAddon => 'Lista de complemento';

  @override
  String get collectionSeries => 'Saga de películas';

  @override
  String get collectionStudio => 'Estudio';

  @override
  String get collectionGenre => 'Género';

  @override
  String get collectionList => 'Lista de TMDB';

  @override
  String get collectionListHint => 'Número o enlace de la lista';

  @override
  String get collectionMoveUp => 'Subir';

  @override
  String get profilesTitle => 'Perfiles';

  @override
  String get profileMain => 'Principal';

  @override
  String get profileAdd => 'Añadir un perfil';

  @override
  String get profileRename => 'Cambiar nombre';

  @override
  String get profileSetPin => 'Poner un PIN (vacío para ninguno)';

  @override
  String get profilePin => 'Introduce el PIN';

  @override
  String get profileWrongPin => 'Ese PIN no es correcto.';

  @override
  String get profileWatching => 'Viendo ahora';

  @override
  String get profileLocked => 'PIN';

  @override
  String get profilesNote => 'Cada perfil tiene sus propias marcas de visto, su lista y Seguir viendo. Simkl, Trakt y MDBList solo se sincronizan con el perfil principal.';

  @override
  String get navWatchListen => 'Ver y escuchar';

  @override
  String get mediaAudioDelay => 'Retraso del audio';

  @override
  String get mediaSubtitleColour => 'Color de los subtítulos';

  @override
  String get mediaSubtitleBackdrop => 'Fondo de los subtítulos';

  @override
  String get mediaColourWhite => 'Blanco';

  @override
  String get mediaColourYellow => 'Amarillo';

  @override
  String get mediaColourCyan => 'Cian';

  @override
  String get mediaColourGreen => 'Verde';

  @override
  String get mediaBackdropNone => 'Ninguno';

  @override
  String get mediaBackdropDim => 'Atenuado';

  @override
  String get mediaBackdropSolid => 'Sólido';

  @override
  String get mediaSubtitleSync => 'Sincronizar con una línea';

  @override
  String get mediaSubtitleSyncHint => 'Toca la línea que se está diciendo ahora.';

  @override
  String get playerOptionsTitle => 'Reproducción';

  @override
  String get playerAutoNext => 'Reproducir el siguiente episodio automáticamente';

  @override
  String get playerCountdown => 'Segundos antes del siguiente episodio';

  @override
  String get playerSkipIntro => 'Saltar las intros automáticamente';

  @override
  String get playerSkipRecap => 'Saltar los resúmenes automáticamente';

  @override
  String get playerSkipNote => 'Solo donde alguien ha marcado la intro o el resumen.';

  @override
  String get playerBuffer => 'Carga anticipada';

  @override
  String get playerBufferLow => 'Poca';

  @override
  String get playerBufferNormal => 'Normal';

  @override
  String get playerBufferHigh => 'Mucha';

  @override
  String get playerAudioLanguage => 'Idioma del audio';

  @override
  String get playerSubtitleLanguage => 'Subtítulos activados por defecto';

  @override
  String get playerLanguageNone => 'No';

  @override
  String get playerLanguageFile => 'Como en el archivo';

  @override
  String get playerNextVideoNote => 'El idioma y la carga se aplican desde el siguiente vídeo.';

  @override
  String get serversTitle => 'Servidores';

  @override
  String get serverAdd => 'Añadir un servidor';

  @override
  String get serverAddress => 'Dirección del servidor';

  @override
  String get serverUser => 'Nombre de usuario';

  @override
  String get serverPassword => 'Contraseña';

  @override
  String get serverPlexToken => 'X-Plex-Token';

  @override
  String get serverPasswordNote => 'Por ejemplo http://192.168.1.20:8096. La contraseña se usa una vez para iniciar sesión y no se guarda. El token de acceso del servidor se guarda cifrado en este dispositivo.';

  @override
  String get serverPlexNote => 'Por ejemplo http://192.168.1.20:32400. El token se guarda cifrado en este dispositivo. Plex lo muestra en Obtener información, Ver XML, al final de la dirección.';

  @override
  String get serverBadAddress => 'Eso no es una dirección web. Empieza con http:// o https://.';

  @override
  String get serverRefused => 'El servidor rechazó el inicio de sesión.';

  @override
  String get serverOffline => 'No se pudo conectar con el servidor.';

  @override
  String get serverEmpty => 'No hay nada aquí.';

  @override
  String get serverNoFile => 'El servidor no dio ningún archivo para esto.';

  @override
  String get debridTitle => 'Debrid';

  @override
  String get debridAbout => 'Una cuenta debrid convierte las ofertas de torrent de tus complementos en enlaces directos que Orbit puede reproducir. La clave se guarda cifrada en este dispositivo y solo se envía a ese servicio.';

  @override
  String get debridKeyLabel => 'Clave de API';

  @override
  String get debridConnect => 'Conectar';

  @override
  String get debridDisconnect => 'Desconectar';

  @override
  String debridConnected(String name) {
    return 'Conectado como $name.';
  }

  @override
  String debridUsing(String service) {
    return 'Usando $service';
  }

  @override
  String get debridNotSet => 'Sin configurar';

  @override
  String get debridBadKey => 'El servicio rechazó la clave.';

  @override
  String get debridNotReady => 'Tu servicio debrid no tiene este listo para reproducir.';

  @override
  String get debridNoFile => 'Nada de este torrent se puede reproducir.';

  @override
  String get debridOffline => 'No se pudo conectar con el servicio debrid.';

  @override
  String get layoutTitle => 'Diseño';

  @override
  String get layoutPosterSize => 'Tamaño de los pósteres';

  @override
  String get layoutSmall => 'Pequeño';

  @override
  String get layoutMedium => 'Mediano';

  @override
  String get layoutLarge => 'Grande';

  @override
  String get layoutThemeNote => 'Los colores y el tema oscuro o claro siguen los ajustes de Apariencia de Orbit.';

  @override
  String get noticeToggle => 'Avisos de episodios nuevos';

  @override
  String get noticeOn => 'Orbit te avisará de los episodios nuevos al abrirse.';

  @override
  String get noticeOff => 'Los avisos de episodios nuevos están desactivados.';

  @override
  String noticeNewEpisode(String episode) {
    return 'Episodio nuevo: $episode';
  }

  @override
  String get partyTitle => 'Ver en grupo';

  @override
  String get partyAbout => 'Ved juntos a través de un grupo de Telegram. El Orbit del anfitrión publica un mensaje en el grupo y lo mantiene al día; los reproductores de los demás lo siguen. Todos necesitan el canal donde está el vídeo. Solo el anfitrión controla reproducir, pausar y avanzar.';

  @override
  String get partyHost => 'Ser anfitrión';

  @override
  String get partyJoin => 'Unirse';

  @override
  String get partyLeave => 'Salir';

  @override
  String partyHosting(String group) {
    return 'Anfitrión en $group';
  }

  @override
  String get partyHostNote => 'Reproduce ahora una película o episodio de tu biblioteca. El grupo verá un mensaje tuyo con lo que se está reproduciendo.';

  @override
  String partyWith(String group) {
    return 'Ver en grupo · $group';
  }

  @override
  String get partyNone => 'No hay ninguna sesión en este grupo.';

  @override
  String partyMissing(String title) {
    return 'El grupo está viendo \"$title\", que no está en tu biblioteca. Añade primero el canal donde está.';
  }

  @override
  String get partyNoGroups => 'No estás en ningún grupo de Telegram.';

  @override
  String get partyEnded => 'El anfitrión terminó la sesión';

  @override
  String get partyNotSent => 'No se pudo publicar en el grupo';

  @override
  String get settingsTitle => 'Ajustes de Media';

  @override
  String get settingsLibrary => 'Biblioteca';

  @override
  String get settingsSources => 'Fuentes';

  @override
  String get settingsAccounts => 'Cuentas y sincronización';

  @override
  String get settingsWatching => 'Reproducción';

  @override
  String get settingsHomeLayout => 'Diseño del inicio';

  @override
  String get settingsEpisodes => 'Episodios';

  @override
  String get settingsLanguages => 'Idiomas y carga';

  @override
  String get layoutRows => 'Filas del inicio';

  @override
  String get layoutPosters => 'Pósteres';

  @override
  String get channelsYours => 'Tus canales';

  @override
  String get sourcesYours => 'Tus fuentes';

  @override
  String get sourcesStreams => 'Transmisiones';

  @override
  String get collectionsYours => 'Tus filas';

  @override
  String mediaEpisodeNumber(int number) {
    return 'Episodio $number';
  }

  @override
  String get addonStreamsShort => 'Fuentes';

  @override
  String get downloadsBusy => 'Descargando';

  @override
  String get downloadsKept => 'En este dispositivo';

  @override
  String get personNothing => 'No hay nada más de esta persona.';

  @override
  String get settingsApp => 'Aplicación';

  @override
  String get settingsUpToDate => 'Al día';

  @override
  String get settingsUpdateFailed => 'No se pudo comprobar';

  @override
  String get changes057 => 'TV en directo, Descubrir, Calendario, Descargas y reparto rediseñados\nActualizaciones y esta lista en Ajustes de Media\nLas páginas vacías dicen qué hacer';

  @override
  String get changes056 => 'Página del título rediseñada en negro, con Reproducir en su propia fila\nEpisodios con nombre en vez del nombre del archivo\nCanales, Fuentes, Colecciones y Perfiles reagrupados';

  @override
  String get changes055 => 'Una sola página de Ajustes de Media en vez de una fila larga de botones\nPáginas de Reproducción y Diseño rediseñadas';

  @override
  String get changes054 => 'Ver en grupo a través de un grupo de Telegram\nAvisos de episodios nuevos\nSe pueden elegir las filas del inicio y el tamaño de los pósteres';

  @override
  String get changes053 => 'Servidores Jellyfin, Emby y Plex\nReal-Debrid y Premiumize para ofertas de torrent';

  @override
  String get changes052 => 'Siguiente episodio automático, saltar intros y resúmenes\nIdiomas preferidos de audio y subtítulos\nRetardo de audio y colores de subtítulos';

  @override
  String get changes051 => 'Tema negro para Media y Música\nMedia, TV en directo y Música en el panel lateral';

  @override
  String get changes050 => 'Incorporado Orbit 0.33.4, con el panel lateral';

  @override
  String get usenetTitle => 'Usenet';

  @override
  String get usenetProvider => 'Proveedor';

  @override
  String get usenetProviderNote => 'El servidor de noticias que pagas. Tu contraseña se guarda cifrada en este dispositivo y solo se envía a ese servidor.';

  @override
  String get usenetHost => 'Dirección del servidor';

  @override
  String get usenetPort => 'Puerto';

  @override
  String get usenetUser => 'Usuario';

  @override
  String get usenetPassword => 'Contraseña';

  @override
  String get usenetConnections => 'Conexiones';

  @override
  String get usenetTls => 'Conexión segura (TLS)';

  @override
  String usenetLines(int count) {
    return '$count conexiones';
  }

  @override
  String get usenetConnected => 'Sesión iniciada en el proveedor.';

  @override
  String get usenetIndexer => 'Indexador';

  @override
  String get usenetIndexerNote => 'Un indexador Newznab encuentra publicaciones para una película o episodio. Usa la dirección y la clave API de tu cuenta.';

  @override
  String get usenetIndexerAddress => 'Dirección del indexador';

  @override
  String get usenetIndexerAdd => 'Añadir indexador';

  @override
  String get usenetIndexerAdded => 'El indexador respondió.';

  @override
  String get usenetBadAccount => 'El nombre, la contraseña o la clave fueron rechazados.';

  @override
  String get usenetOffline => 'No se pudo conectar con el servidor.';

  @override
  String get usenetMissing => 'Faltan partes de esta publicación en el proveedor. Prueba otra.';

  @override
  String get usenetPacked => 'Esta publicación está comprimida o protegida con contraseña y no se puede reproducir directamente.';

  @override
  String get usenetNoFile => 'Nada de esta publicación se puede reproducir.';

  @override
  String get torrentDirect => 'Reproducir torrents directamente';

  @override
  String get torrentDirectNote => 'Sin cuenta debrid. Quienes comparten el torrent pueden ver tu dirección IP.';

  @override
  String get torrentLabel => 'Torrent';

  @override
  String get torrentNoPeers => 'Nadie respondió para este torrent. Prueba otro.';

  @override
  String get torrentNoFile => 'Nada de este torrent se puede reproducir.';

  @override
  String get torrentUnavailable => 'No se pueden reproducir torrents en este dispositivo.';

  @override
  String get changes058 => 'Los torrents se reproducen directamente, sin cuenta debrid\nReproducción de Usenet con tu propio proveedor e indexador';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navMe => 'Yo';

  @override
  String get heroNew => 'Nuevo en tus canales';

  @override
  String get discoverTrending => 'Tendencias';

  @override
  String get discoverPopular => 'Populares';

  @override
  String get discoverEverything => 'Todo';

  @override
  String get discoverOwned => 'En tus canales';

  @override
  String get discoverShow => 'Mostrar';

  @override
  String get discoverList => 'Lista';

  @override
  String get discoverFrom => 'De';

  @override
  String get discoverDimmed => 'Los títulos atenuados no están en tus canales.';

  @override
  String get sortNewest => 'Más recientes primero';

  @override
  String get sortName => 'A a la Z';

  @override
  String get sortBy => 'Ordenar por';

  @override
  String get heroAlbum => 'Álbum';

  @override
  String get heroNewMusic => 'Nuevo en tu música';

  @override
  String get changes059 => 'Media y Música tienen un banner, una barra inferior y páginas de Buscar, Descubrir y Biblioteca\nLa reproducción actual queda sobre la barra en todas las páginas de Música';

  @override
  String get storageAdd => 'Añadir almacenamiento';

  @override
  String get storageNetwork => 'Red';

  @override
  String get storageCloud => 'Nube';

  @override
  String get storageConnected => 'Conectados';

  @override
  String get storageNote => 'Tus inicios de sesión se quedan en este teléfono, en los ajustes cifrados de Orbit, y solo van al almacenamiento al que pertenecen. Orbit solo lee archivos; nunca los cambia ni los borra.';

  @override
  String get storageSmb => 'Recurso SMB';

  @override
  String get storageWebdav => 'WebDAV / Alist';

  @override
  String get storageSynology => 'Synology NAS';

  @override
  String get storageName => 'Nombre (opcional)';

  @override
  String get storageAddress => 'Dirección, como https://nas.example:5006/dav';

  @override
  String get storageNasAddress => 'Dirección, como https://nas.example:5001';

  @override
  String get storageHost => 'Dirección del ordenador o NAS';

  @override
  String get storageShare => 'Nombre del recurso';

  @override
  String get storageDomain => 'Dominio (opcional)';

  @override
  String get storageInsecure => 'Permitir un certificado autofirmado';

  @override
  String get storageInsecureNote => 'Solo para un NAS en tu propia red.';

  @override
  String get storageClientId => 'ID de cliente';

  @override
  String get storageClientSecret => 'Secreto de cliente';

  @override
  String get storageAppKey => 'Clave de la app';

  @override
  String get storageKeyGoogle => 'El inicio de sesión de Google necesita una clave de un proyecto de Google Cloud: un cliente OAuth de tipo Aplicación de escritorio, con la API de Drive activada. Se introduce una vez.';

  @override
  String get storageKeyOnedrive => 'El inicio de sesión de OneDrive necesita el ID de cliente de una app registrada en Microsoft Entra, con los flujos de cliente público permitidos. Se introduce una vez.';

  @override
  String get storageSignIn => 'Iniciar sesión';

  @override
  String get storageOpenPage => 'Abrir la página de inicio de sesión';

  @override
  String storageDeviceCode(String code) {
    return 'Escribe este código en la página de inicio de sesión: $code';
  }

  @override
  String get storageWaiting => 'Esperando a que termines de iniciar sesión…';

  @override
  String get storageAddFolder => 'Añadir esta carpeta';

  @override
  String get storageAddAs => 'Añadir esta carpeta como';

  @override
  String storageAdded(String name) {
    return 'Se añadió $name. Orbit la está leyendo.';
  }

  @override
  String get storageEmptyFolder => 'No hay nada en esta carpeta.';

  @override
  String storageFolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carpetas en la biblioteca',
      one: '1 carpeta en la biblioteca',
      zero: 'Aún no hay carpetas añadidas',
    );
    return '$_temp0';
  }

  @override
  String get storageOffline => 'No se pudo llegar al almacenamiento. Revisa la dirección y tu conexión.';

  @override
  String get storageDenied => 'No se aceptó el inicio de sesión.';

  @override
  String get storageNotFound => 'Esa carpeta o archivo no está.';

  @override
  String get storageNeedsKey => 'Añade primero la clave de inicio de sesión.';

  @override
  String get storageExpired => 'El inicio de sesión caducó. Conecta el almacenamiento de nuevo.';

  @override
  String get changes060 => 'Almacenamiento: conecta un recurso SMB, WebDAV o Alist, un Synology NAS, Dropbox, OneDrive o Google Drive\nAñade carpetas de un almacenamiento como Películas, Series o Música';

  @override
  String get storageSoon => 'Próximamente';

  @override
  String get storageNoBrowser => 'No se pudo abrir la página de inicio de sesión. Comprueba que haya un navegador instalado.';

  @override
  String get playerWatching => 'Mientras ves';

  @override
  String get playerAutoPip => 'Ventana pequeña al salir de la app';

  @override
  String get playerAutoSubtitles => 'Buscar subtítulos automáticamente';

  @override
  String get playerAutoSubtitlesNote => 'Se buscan subtítulos cuando elegiste un idioma de subtítulos, o cuando el sonido está en otro idioma que tu idioma de audio, y el vídeo no trae los suyos.';

  @override
  String mediaSubtitlesAdded(String language) {
    return 'Subtítulos añadidos: $language';
  }

  @override
  String get changes061 => 'Imagen en imagen al salir de un vídeo en reproducción y subtítulos encontrados automáticamente';

  @override
  String mediaAudioSwitched(String language) {
    return 'Audio cambiado a $language';
  }

  @override
  String get changes063 => 'Nuevo aspecto del reproductor de vídeo: un botón redondo de reproducción en el centro de la imagen, el tiempo y botones redondos pequeños justo encima de una barra de avance más gruesa, y un anillo para el volumen y el brillo. Los ajustes del reproductor ahora tienen una página de velocidad con deslizador, repetición, temporizador de apagado, salto de silencios, aumento de volumen y ecualizador.';

  @override
  String get mediaPlayerSettings => 'Ajustes del reproductor';

  @override
  String get mediaSectionPlayback => 'Reproducción';

  @override
  String get mediaSectionSound => 'Sonido y subtítulos';

  @override
  String get mediaSectionDisplay => 'Pantalla';

  @override
  String get mediaSectionControls => 'Controles';

  @override
  String get mediaLoop => 'Repetir';

  @override
  String get mediaSleepTimer => 'Temporizador de apagado';

  @override
  String get mediaSettingOff => 'Desactivado';

  @override
  String mediaSleepMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get mediaSleepDone => 'El temporizador pausó el vídeo';

  @override
  String get mediaSkipSilence => 'Saltar silencios';

  @override
  String get mediaVolumeBoost => 'Aumento de volumen';

  @override
  String mediaBoostDb(int db) {
    return '+$db dB';
  }

  @override
  String get mediaEqualizer => 'Ecualizador';

  @override
  String get mediaAbout => 'Sinopsis';

  @override
  String get changes064 => 'La página del reproductor es nueva: el vídeo queda arriba con sus botones sobre la imagen (atrás, subtítulos, temporizador, ajustes, anterior y siguiente, calidad, pantalla completa), y debajo el título, los botones de visto y lista, lo siguiente, la sinopsis y el reparto.';

  @override
  String get mediaSaveFrame => 'Guardar este fotograma';

  @override
  String get mediaFrameSaved => 'Guardado en Imágenes';

  @override
  String get mediaFrameFailed => 'No se pudo guardar el fotograma';

  @override
  String get mediaStableVolume => 'Volumen estable';

  @override
  String get mediaAmbient => 'Brillo ambiental';

  @override
  String get mediaStats => 'Estadísticas';

  @override
  String get changes065 => 'La TV en directo y los streams de complementos usan ahora el nuevo reproductor. Los ajustes ganan Guardar este fotograma, Volumen estable, Brillo ambiental y Estadísticas; toca el tiempo para ver lo que queda.';

  @override
  String get playerLook => 'Aspecto del reproductor';

  @override
  String get playerIdleProgress => 'Línea de progreso con los botones ocultos';

  @override
  String get playerSeekSpaced => 'Espacio en los extremos de la barra';

  @override
  String get playerSeekInset => 'Margen de la barra en pantalla completa';

  @override
  String get playerSeekInsetNone => 'Ninguno';

  @override
  String get playerSeekInsetWide => 'Ancho';

  @override
  String get playerHudStyle => 'Indicador de volumen y brillo';

  @override
  String get playerHudRing => 'Anillo';

  @override
  String get playerHudBar => 'Barra';

  @override
  String get playerHudNumber => 'Solo número';

  @override
  String get playerSpeedPill => 'Mostrar velocidad sobre la imagen';

  @override
  String get changes066 => 'Opciones de aspecto del reproductor en Ajustes de Media, Reproducción: línea de progreso con los botones ocultos, márgenes de la barra, estilo del indicador de volumen y brillo, y la velocidad sobre la imagen.';

  @override
  String get playerScrubStyle => 'Al buscar, mostrar';

  @override
  String get playerScrubTime => 'Solo el tiempo';

  @override
  String get playerScrubFrame => 'Una imagen';

  @override
  String get playerScrubStrip => 'Tira de imágenes';

  @override
  String get playerFrameStep => 'Botones fotograma a fotograma';

  @override
  String get changes067 => 'Al buscar, el reproductor puede mostrar una imagen de adónde vas o una tira de imágenes. Los botones fotograma a fotograma se activan en Ajustes de Media, Reproducción.';
}
