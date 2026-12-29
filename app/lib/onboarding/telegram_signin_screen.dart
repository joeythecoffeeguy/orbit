import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import '../tdlib_spike/tdlib_ffi.dart';
import '../ui/clean_surfaces.dart';
import '../ui/motion.dart';
import '../ui/orbit_feedback.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../telegram_gateway/bundled_telegram_credentials.dart';
import '../telegram_gateway/tdlib_auth.dart';
import '../telegram_gateway/tdlib_transport.dart';
import '../vault/secret_store.dart';
import 'onboarding_theme.dart';

/// Builds a [TdlibAuth] for one sign-in attempt. Tests inject a factory
/// backed by a scripted fake transport.
typedef TelegramAuthFactory = TdlibAuth Function({
  required TdlibTransport transport,
  required int apiId,
  required String apiHash,
  required Directory supportDirectory,
});

/// Builds the transport a sign-in attempt runs over. Tests inject a fake.
typedef TelegramTransportFactory = TdlibTransport Function();

/// Parameters for the production TDLib client used by sign-in and by the
/// telegram vault environment.
///
/// [databaseEncryptionKeyBase64] is the per-install random key from
/// TelegramCredentialStore.readOrCreateTdlibDatabaseKeyHex, base64 encoded
/// for TDLib's bytes field. The same key must be used at sign-in and on
/// every later open or TDLib cannot unlock its database.
TdlibParameters telegramTdlibParameters({
  required int apiId,
  required String apiHash,
  required Directory supportDirectory,
  required String databaseEncryptionKeyBase64,
}) {
  final databaseDir = p.join(supportDirectory.path, 'orbit', 'telegram-tdlib');
  return TdlibParameters(
    apiId: apiId,
    apiHash: apiHash,
    databaseDirectory: databaseDir,
    filesDirectory: p.join(databaseDir, 'files'),
    databaseEncryptionKey: databaseEncryptionKeyBase64,
    useFileDatabase: true,
    useChatInfoDatabase: true,
    useMessageDatabase: true,
  );
}

/// Hex database key to the base64 form TDLib expects for a bytes field.
String hexToBase64(String hex) {
  final bytes = <int>[
    for (var i = 0; i + 1 < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
  return base64Encode(bytes);
}

/// Returned to onboarding once authorization reaches ready. The hash is
/// redacted from [toString] so it can never surface in a widget tree dump.
class TelegramSignInResult {
  const TelegramSignInResult({
    required this.apiId,
    required this.apiHash,
    this.chatId,
  });

  final int apiId;
  final String apiHash;
  final String? chatId;

  @override
  String toString() => 'TelegramSignInResult(apiId: $apiId, '
      'apiHash: <redacted>, chatId: $chatId)';
}

const String telegramAppsPageUrl = 'https://my.telegram.org/apps';

/// Extracts an API ID and 32 hex API hash from text the user copied out of
/// my.telegram.org. Returns nulls for values that are not present.
({int? apiId, String? apiHash}) parseTelegramCredentialsFromClipboard(
  String text,
) {
  int? apiId;
  final labeledId = RegExp(
    r'api[_ -]?id[^0-9]{0,12}(\d{5,12})',
    caseSensitive: false,
  ).firstMatch(text);
  if (labeledId != null) apiId = int.tryParse(labeledId.group(1)!);
  if (apiId == null) {
    final trimmed = text.trim();
    // Avoid mistaking a 10+ digit phone number for an API ID.
    if (RegExp(r'^\d{6,9}$').hasMatch(trimmed)) {
      apiId = int.tryParse(trimmed);
    }
  }
  final hashMatch = RegExp(
    r'(?:^|[^0-9a-fA-F])([0-9a-fA-F]{32})(?![0-9a-fA-F])',
  ).firstMatch(text);
  return (apiId: apiId, apiHash: hashMatch?.group(1)?.toLowerCase());
}

Future<bool> _defaultOpenUrl(Uri uri) async {
  try {
    final opened = await const MethodChannel('orbit/share_inbox')
        .invokeMethod<bool>('openUrl', {'url': uri.toString()});
    return opened ?? false;
  } on Object {
    return false;
  }
}

/// Signs the user in to Telegram with their own app credentials, one
/// auth-state step at a time. Credentials are saved only after the state
/// reaches ready. Backing out at any earlier step saves nothing.
class TelegramSignInScreen extends StatefulWidget {
  const TelegramSignInScreen({
    super.key,
    required this.credentialStore,
    this.authFactory,
    this.transportFactory,
    this.supportDirectory,
    this.openUrl,
    this.bundledCredentials,
    this.persistOnReady = true,
  });

  final TelegramCredentialStore credentialStore;
  final TelegramAuthFactory? authFactory;
  final TelegramTransportFactory? transportFactory;
  final Directory? supportDirectory;
  final Future<bool> Function(Uri uri)? openUrl;

  /// Overrides the build-time Orbit credentials in tests. Production leaves
  /// this null and reads [bundledTelegramCredentials].
  final TelegramAppCredentials? bundledCredentials;

  /// Settings migration turns this off so credentials switch only after the
  /// Telegram channel and metadata are ready.
  final bool persistOnReady;

  @override
  State<TelegramSignInScreen> createState() => _TelegramSignInScreenState();
}

class _TelegramSignInScreenState extends State<TelegramSignInScreen>
    with WidgetsBindingObserver {
  final TextEditingController _apiIdController = TextEditingController();
  final TextEditingController _apiHashController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  String? _autofillNote;
  String? _info;

  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<Map<String, dynamic>>? _routerSubscription;
  Timer? _pollTimer;
  TdlibAuth? _auth;
  UpdateRouter? _router;
  AuthState _authState = const AuthInitial();

  int? _pendingApiId;
  String? _pendingApiHash;
  String? _error;
  var _creatingAuth = false;
  var _completing = false;
  var _authDisposed = false;
  var _bundledFailed = false;

  /// True between tapping Send code / Verify / Sign in and the next auth
  /// state or error, so the tapped button shows its busy state instead of
  /// looking unresponsive while TDLib works.
  var _busyAction = false;
  var _obscurePassword = true;
  String _dialCode = '+91';

  bool get _hasInjectedSeam =>
      widget.authFactory != null || widget.transportFactory != null;

  TelegramAppCredentials? get _bundled =>
      widget.bundledCredentials ?? bundledTelegramCredentials();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final bundled = _bundled;
    if (bundled == null) return;
    _pendingApiId = bundled.apiId;
    _pendingApiHash = bundled.apiHash;
    _creatingAuth = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_startBundledAuth(bundled));
    });
  }

  Future<void> _startBundledAuth(TelegramAppCredentials bundled) async {
    await _createAuth(bundled.apiId, bundled.apiHash);
    if (!mounted) return;
    setState(() {
      _creatingAuth = false;
      if (_auth == null) {
        _bundledFailed = true;
        _error = null;
      }
    });
  }

  void _retryBundled() {
    final bundled = _bundled;
    if (bundled == null || _creatingAuth) return;
    setState(() {
      _bundledFailed = false;
      _error = null;
      _creatingAuth = true;
      _pendingApiId = bundled.apiId;
      _pendingApiHash = bundled.apiHash;
    });
    unawaited(_startBundledAuth(bundled));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_fillFromClipboard());
  }

  Future<void> _fillFromClipboard() async {
    if (!mounted || _auth != null || _bundled != null) return;
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on Object {
      return;
    }
    if (text == null || text.trim().isEmpty) return;
    final parsed = parseTelegramCredentialsFromClipboard(text);
    if (!mounted) return;
    var filled = false;
    if (parsed.apiId != null && _apiIdController.text.trim().isEmpty) {
      _apiIdController.text = '${parsed.apiId}';
      filled = true;
    }
    if (parsed.apiHash != null && _apiHashController.text.trim().isEmpty) {
      _apiHashController.text = parsed.apiHash!;
      filled = true;
    }
    if (filled) {
      setState(() => _autofillNote = context.l10n.telegramFilledFromClipboard);
    }
  }

  Future<void> _openApiPage() async {
    final launcher = widget.openUrl ?? _defaultOpenUrl;
    var opened = false;
    try {
      opened = await launcher(Uri.parse(telegramAppsPageUrl));
    } on Object {
      opened = false;
    }
    if (!mounted || opened) return;
    _setError(context.l10n.telegramBrowserFailed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    unawaited(_disposeAuth());
    _apiIdController.dispose();
    _apiHashController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _disposeAuth() async {
    if (_authDisposed) return;
    _authDisposed = true;
    final authSubscription = _authSubscription;
    final routerSubscription = _routerSubscription;
    final router = _router;
    final auth = _auth;
    _authSubscription = null;
    _routerSubscription = null;
    _router = null;
    _auth = null;
    // Listener removal is synchronous on these broadcast streams. Do not
    // await the cancel futures: their completed futures can sit in another
    // zone under widget tests and stall the sign-in pop.
    unawaited(authSubscription?.cancel());
    unawaited(routerSubscription?.cancel());
    await router?.close();
    await auth?.dispose();
  }

  void _goBack() {
    if (_completing) return;
    Navigator.of(context).pop(null);
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _info = null;
      _busyAction = false;
    });
  }

  void _showError(Object error) {
    if (!mounted) return;
    _setError(
      error is TdlibAuthException
          ? error.message
          : context.l10n.telegramCouldNotContinue,
    );
  }

  Future<void> _submitCredentials() async {
    if (_creatingAuth || _auth != null) return;
    final apiId = int.tryParse(_apiIdController.text.trim());
    if (apiId == null || apiId <= 0) {
      _setError(context.l10n.telegramEnterApiId);
      return;
    }
    final apiHash = _apiHashController.text.trim();
    if (apiHash.isEmpty) {
      _setError(context.l10n.telegramEnterApiHash);
      return;
    }
    _pendingApiId = apiId;
    _pendingApiHash = apiHash;
    setState(() {
      _creatingAuth = true;
      _error = null;
    });
    await _createAuth(apiId, apiHash);
    if (mounted) setState(() => _creatingAuth = false);
  }

  Future<void> _createAuth(int apiId, String apiHash) async {
    TdlibTransport? transport;
    try {
      final support = await _resolveSupportDirectory();
      if (!mounted) return;
      transport = widget.transportFactory?.call() ??
          TdJsonTransport(client: TdJsonClient());
      final TdlibAuth auth;
      if (widget.authFactory != null) {
        auth = widget.authFactory!(
          transport: transport,
          apiId: apiId,
          apiHash: apiHash,
          supportDirectory: support,
        );
      } else {
        final keyHex =
            await widget.credentialStore.readOrCreateTdlibDatabaseKeyHex();
        if (!mounted) {
          try {
            transport.close();
          } on Object {
            // Best effort cleanup on a discarded sign-in attempt.
          }
          return;
        }
        auth = _productionAuth(
          transport,
          apiId,
          apiHash,
          support,
          databaseEncryptionKeyBase64: hexToBase64(keyHex),
        );
      }
      _auth = auth;
      _authSubscription = auth.stateChanges.listen(_onAuthState);
      if (widget.authFactory == null && widget.transportFactory == null) {
        // The production router polling already feeds handleUpdate.
      } else {
        _startPolling(transport);
      }
      _onAuthState(auth.state);
    } on Object catch (error) {
      if (_auth == null && transport != null) {
        try {
          transport.close();
        } on Object {
          // Nothing was saved; closing a failed transport is best effort.
        }
      }
      _showError(error);
    }
  }

  Future<Directory> _resolveSupportDirectory() async {
    final injected = widget.supportDirectory;
    if (injected != null) return injected;
    if (_hasInjectedSeam) return Directory.systemTemp;
    return getApplicationSupportDirectory();
  }

  TdlibAuth _productionAuth(
    TdlibTransport transport,
    int apiId,
    String apiHash,
    Directory support, {
    required String databaseEncryptionKeyBase64,
  }) {
    final parameters = telegramTdlibParameters(
      apiId: apiId,
      apiHash: apiHash,
      supportDirectory: support,
      databaseEncryptionKeyBase64: databaseEncryptionKeyBase64,
    );
    Directory(parameters.databaseDirectory).createSync(recursive: true);
    Directory(parameters.filesDirectory).createSync(recursive: true);
    final auth = TdlibAuth(transport: transport, parameters: parameters);
    _router = UpdateRouter.fromTransport(transport);
    _routerSubscription = _router!.updates.listen(auth.handleUpdate);
    return auth;
  }

  void _startPolling(TdlibTransport transport) {
    _pollTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      final auth = _auth;
      if (auth == null) return;
      final String? raw;
      try {
        raw = transport.receive(timeoutSeconds: 0.05);
      } on Object {
        return;
      }
      if (raw == null) return;
      final Object? decoded;
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        return;
      }
      if (decoded is Map) {
        auth.handleUpdate(Map<String, dynamic>.from(decoded));
      }
    });
  }

  void _onAuthState(AuthState state) {
    if (!mounted) return;
    setState(() {
      _authState = state;
      _error = null;
      _busyAction = false;
    });
    if (state is AuthWaitTdlibParameters) {
      try {
        _auth?.startTdlib();
      } on Object catch (error) {
        _showError(error);
      }
    } else if (state is AuthReady) {
      // Defer past the synchronous stream callback so disposing the auth
      // cannot close its state controller while it is firing.
      unawaited(Future<void>.microtask(_finishReady));
    }
  }

  Future<void> _finishReady() async {
    if (!mounted || _completing) return;
    final apiId = _pendingApiId;
    final apiHash = _pendingApiHash;
    if (apiId == null || apiHash == null) {
      _setError(context.l10n.telegramMissingCredentials);
      return;
    }
    _completing = true;
    if (widget.persistOnReady) {
      try {
        await widget.credentialStore.saveCredentials(
          apiId: apiId,
          apiHash: apiHash,
          backend: vaultBackendTelegram,
        );
        // Keep any stored chat id. VaultEnvironment.open trial-decrypts it
        // and falls back to discovered channels before trusting it.
      } on Object {
        _completing = false;
        if (!mounted) return;
        _setError(context.l10n.telegramSaveCredentialsFailed);
        return;
      }
    }
    if (!mounted) return;
    final result = TelegramSignInResult(apiId: apiId, apiHash: apiHash);
    await _disposeAuth();
    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  /// National number with the picked dial code applied. A number already
  /// starting with + is kept as typed, and one leading trunk zero is
  /// dropped before prefixing.
  String _phoneWithDialCode() {
    final text = _phoneController.text.trim();
    if (text.startsWith('+')) return text;
    final digits = text.replaceAll(RegExp(r'\D'), '');
    final national = digits.startsWith('0') ? digits.substring(1) : digits;
    return '$_dialCode$national';
  }

  void _submitPhoneNumber() {
    final auth = _auth;
    if (auth == null || _busyAction) return;
    final String normalized;
    try {
      normalized = TdlibAuth.normalizePhoneNumber(_phoneWithDialCode());
    } on Object {
      _setError(context.l10n.telegramEnterPhone);
      return;
    }
    setState(() => _busyAction = true);
    try {
      auth.submitPhoneNumber(normalized);
    } on Object catch (error) {
      _showError(error);
    }
  }

  void _submitCode() {
    final auth = _auth;
    if (auth == null || _busyAction) return;
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      _setError(context.l10n.telegramEnterCode);
      return;
    }
    setState(() => _busyAction = true);
    try {
      auth.submitCode(code);
    } on Object catch (error) {
      _showError(error);
    }
  }

  void _resendCode() {
    final auth = _auth;
    if (auth == null) return;
    try {
      auth.resendCode();
      setState(() {
        _error = null;
        _info = context.l10n.telegramCodeResent;
      });
    } on Object catch (error) {
      _showError(error);
    }
  }

  void _submitPassword() {
    final auth = _auth;
    if (auth == null || _busyAction) return;
    if (_passwordController.text.isEmpty) {
      _setError(context.l10n.telegramEnterPassword);
      return;
    }
    setState(() => _busyAction = true);
    try {
      auth.submitPassword(_passwordController.text);
    } on Object catch (error) {
      _showError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: orbitOverlayStyle(dark: OrbitColors.isDark).copyWith(
        systemNavigationBarColor: OrbitColors.settingsBackground,
      ),
      child: Theme(
        data: orbitOnboardingTheme(),
        child: Scaffold(
          backgroundColor: OrbitColors.settingsBackground,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: OrbitSpacing.five,
                      vertical: OrbitSpacing.five,
                    ),
                    sliver: SliverFillRemaining(
                      hasScrollBody: false,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: math.max(
                              0.0,
                              constraints.maxHeight - OrbitSpacing.five * 2,
                            ),
                            maxWidth: 520,
                          ),
                          child: _buildContent(),
                        ),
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

  Widget _buildContent() {
    if (_auth == null) {
      if (_bundled != null) {
        if (_bundledFailed) {
          return _stepShell(
            title: context.l10n.welcomeTelegramSignIn,
            subtitle: context.l10n.telegramCouldNotContinue,
            children: const [],
            primaryKey: const ValueKey('telegram-retry'),
            primaryLabel: context.l10n.actionRetry,
            onPrimary: _retryBundled,
          );
        }
        return _waitingStep(context.l10n.telegramConnecting);
      }
      return _credentialsStep();
    }
    final l10n = context.l10n;
    final state = _authState;
    if (state is AuthWaitPhoneNumber) return _phoneStep();
    if (state is AuthWaitCode) return _codeStep();
    if (state is AuthWaitPassword) return _passwordStep(state);
    if (state is AuthWaitOtherDeviceConfirmation) {
      // QR sign-in is out of scope for this pass. The state carries a
      // one-time link this screen deliberately never renders.
      return _messageStep(
        title: l10n.telegramOtherDeviceTitle,
        message: l10n.telegramOtherDeviceMessage,
      );
    }
    if (state is AuthWaitRegistration) {
      return _messageStep(
        title: l10n.telegramRegistrationTitle,
        message: l10n.telegramRegistrationMessage,
      );
    }
    if (state is AuthReady) {
      return _waitingStep(l10n.telegramFinishingSignIn);
    }
    if (state is AuthInitial ||
        state is AuthWaitTdlibParameters ||
        state is AuthLoggingOut ||
        state is AuthClosing ||
        state is AuthClosed) {
      if (state is AuthLoggingOut ||
          state is AuthClosing ||
          state is AuthClosed) {
        return _messageStep(
          title: l10n.telegramSignInEndedTitle,
          message: l10n.telegramSignInEndedMessage,
        );
      }
      return _waitingStep(l10n.telegramConnecting);
    }
    return _waitingStep(l10n.telegramConnecting);
  }

  Widget _credentialsStep() {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return _stepShell(
      title: l10n.welcomeTelegramSignIn,
      subtitle: l10n.telegramCredentialsSubtitle,
      children: [
        _field(
          key: const ValueKey('telegram-api-id'),
          controller: _apiIdController,
          label: l10n.telegramApiIdLabel,
          keyboardType: TextInputType.number,
          tabular: true,
        ),
        const SizedBox(height: 14),
        _field(
          key: const ValueKey('telegram-api-hash'),
          controller: _apiHashController,
          label: l10n.telegramApiHashLabel,
          obscure: true,
        ),
        const SizedBox(height: 12),
        Text(
          _autofillNote ?? l10n.telegramApiFreeNote,
          key: const ValueKey('telegram-autofill-note'),
          style: textTheme.bodySmall?.copyWith(
            fontSize: 12.5,
            color: _autofillNote == null
                ? OrbitColors.textSecondary
                : OrbitColors.success,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 22),
        CleanGroupCard(
          dividers: false,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              l10n.telegramApiSteps,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 13,
                color: OrbitColors.textSecondary,
                height: 1.46,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const ValueKey('telegram-open-api-page'),
                onPressed: _creatingAuth ? null : _openApiPage,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  backgroundColor: OrbitColors.settingsSubtleButton,
                  foregroundColor: OrbitColors.textPrimary,
                  disabledForegroundColor: OrbitColors.textSecondary,
                  side: BorderSide(color: OrbitColors.settingsCardBorder),
                  shape: const StadiumBorder(),
                  elevation: 0,
                ),
                child: Text(
                  l10n.telegramOpenApiPage,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
      primaryKey: const ValueKey('telegram-credentials-submit'),
      primaryLabel: l10n.telegramContinue,
      onPrimary: _creatingAuth ? null : _submitCredentials,
      busy: _creatingAuth,
    );
  }

  Widget _phoneStep() {
    final l10n = context.l10n;
    return _stepShell(
      title: l10n.telegramPhoneTitle,
      subtitle: l10n.telegramPhoneSubtitle,
      stepIndex: 1,
      stepCount: 3,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Material(
              color: OrbitColors.settingsCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: OrbitColors.settingsCardBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('telegram-country-code'),
                onTap: _busyAction ? null : _pickCountry,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minHeight: 56, minWidth: 82),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _dialCode,
                          style: orbitTabularStyle(
                            TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: OrbitColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        OrbitIcon(
                          OrbitGlyph.chevronDown,
                          size: 16,
                          color: OrbitColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _field(
                key: const ValueKey('telegram-phone'),
                controller: _phoneController,
                label: l10n.telegramPhoneLabel,
                keyboardType: TextInputType.phone,
                tabular: true,
                fontSize: 16.5,
                autofocus: true,
                onSubmitted: (_) => _submitPhoneNumber(),
              ),
            ),
          ],
        ),
      ],
      primaryKey: const ValueKey('telegram-phone-submit'),
      primaryLabel: l10n.telegramSendCode,
      onPrimary: _busyAction ? null : _submitPhoneNumber,
      busy: _busyAction,
    );
  }

  Future<void> _pickCountry() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: OrbitColors.settingsCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(CleanMetrics.cardRadius),
        ),
        side: BorderSide(color: OrbitColors.settingsCardBorder),
      ),
      builder: (_) => const _CountryPickerSheet(),
    );
    if (picked != null && mounted) {
      setState(() => _dialCode = picked);
    }
  }

  Widget _codeStep() {
    final l10n = context.l10n;
    return _stepShell(
      title: l10n.telegramCodeTitle,
      subtitle: l10n.telegramCodeSubtitle,
      stepIndex: 2,
      stepCount: 3,
      children: [
        _field(
          key: const ValueKey('telegram-code'),
          controller: _codeController,
          label: l10n.telegramCodeLabel,
          keyboardType: TextInputType.number,
          tabular: true,
          fontSize: 22,
          letterSpacing: 4,
          autofocus: true,
          onSubmitted: (_) => _submitCode(),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('telegram-resend-code'),
            onPressed: _busyAction ? null : _resendCode,
            style: TextButton.styleFrom(
              foregroundColor: OrbitColors.accent,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            ),
            child: Text(
              l10n.telegramResendCode,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
      primaryKey: const ValueKey('telegram-code-submit'),
      primaryLabel: l10n.telegramVerifyCode,
      onPrimary: _busyAction ? null : _submitCode,
      busy: _busyAction,
    );
  }

  Widget _passwordStep(AuthWaitPassword state) {
    final l10n = context.l10n;
    return _stepShell(
      title: l10n.telegramPasswordTitle,
      subtitle: state.passwordHint.isEmpty
          ? l10n.telegramPasswordSubtitle
          : l10n.telegramPasswordHint(state.passwordHint),
      stepIndex: 3,
      stepCount: 3,
      children: [
        _field(
          key: const ValueKey('telegram-password'),
          controller: _passwordController,
          label: l10n.telegramPasswordLabel,
          obscure: _obscurePassword,
          autofocus: true,
          onSubmitted: (_) => _submitPassword(),
          suffixIcon: IconButton(
            tooltip:
                _obscurePassword ? l10n.pdfShowPassword : l10n.pdfHidePassword,
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: OrbitColors.textSecondary,
            ),
          ),
        ),
      ],
      primaryKey: const ValueKey('telegram-password-submit'),
      primaryLabel: l10n.telegramSignInButton,
      onPrimary: _busyAction ? null : _submitPassword,
      busy: _busyAction,
    );
  }

  Widget _messageStep({required String title, required String message}) {
    return _stepShell(
      title: title,
      subtitle: message,
      children: const [],
      primaryKey: null,
      primaryLabel: null,
      onPrimary: null,
    );
  }

  Widget _waitingStep(String label) {
    return _stepShell(
      title: context.l10n.welcomeTelegramSignIn,
      subtitle: label,
      children: const [
        Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      ],
      primaryKey: null,
      primaryLabel: null,
      onPrimary: null,
    );
  }

  Widget _stepShell({
    required String title,
    required String subtitle,
    required List<Widget> children,
    required Key? primaryKey,
    required String? primaryLabel,
    required VoidCallback? onPrimary,
    bool busy = false,
    int? stepIndex,
    int? stepCount,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top navigation row matching CleanPageHeader + quiet step counter.
        Row(
          children: [
            CleanCircleButton(
              key: const ValueKey('telegram-back'),
              glyph: OrbitGlyph.chevronLeft,
              tooltip: l10n.actionBack,
              onPressed: _completing ? null : _goBack,
            ),
            const Spacer(),
            if (stepIndex != null && stepCount != null)
              ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 1; i <= stepCount; i++) ...[
                      if (i > 1) const SizedBox(width: 5),
                      AnimatedContainer(
                        duration: OrbitMotion.duration(
                          context,
                          const Duration(milliseconds: 220),
                        ),
                        width: i == stepIndex ? 20 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i <= stepIndex
                              ? OrbitColors.settingsCta
                              : OrbitColors.textSecondary.withOpacity(0.28),
                          borderRadius: BorderRadius.circular(OrbitRadii.full),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 28),
        Semantics(
          header: true,
          child: Text(
            title,
            style: textTheme.headlineSmall?.copyWith(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.7,
              height: 1.12,
              color: OrbitColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: textTheme.bodyLarge?.copyWith(
            fontSize: 15,
            color: OrbitColors.textSecondary,
            height: 1.46,
          ),
        ),
        if (children.isNotEmpty) ...[
          const SizedBox(height: 28),
          ...children,
        ],
        if (_info != null) ...[
          const SizedBox(height: 16),
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(
              _info!,
              key: const ValueKey('telegram-info'),
              style: textTheme.bodyMedium?.copyWith(
                fontSize: 13.5,
                color: OrbitColors.success,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          CleanInlineError(
            key: const ValueKey('telegram-error'),
            text: _error!,
          ),
        ],
        const Spacer(),
        const SizedBox(height: 28),
        if (primaryLabel != null)
          SizedBox(
            width: double.infinity,
            child: OrbitBusyButton(
              key: primaryKey,
              busy: busy,
              onPressed: busy ? null : onPrimary,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
                backgroundColor: OrbitColors.settingsCta,
                foregroundColor: OrbitColors.settingsCtaForeground,
                disabledBackgroundColor: OrbitColors.settingsSubtleButton,
                disabledForegroundColor: OrbitColors.textSecondary,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: Text(
                busy ? l10n.telegramConnectingButton : primaryLabel,
                textAlign: TextAlign.center,
                style: busy
                    ? null
                    : const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        Text(
          l10n.telegramLegalDisclosure,
          key: const ValueKey('telegram-legal-disclosure'),
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            fontSize: 12,
            color: OrbitColors.textSecondary.withOpacity(0.72),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    bool obscure = false,
    bool tabular = false,
    bool autofocus = false,
    double? fontSize,
    double? letterSpacing,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    ValueChanged<String>? onSubmitted,
  }) {
    final baseStyle = TextStyle(
      fontSize: fontSize ?? 15.5,
      fontWeight: FontWeight.w500,
      letterSpacing: letterSpacing,
      color: OrbitColors.textPrimary,
    );
    return TextField(
      key: key,
      controller: controller,
      obscureText: obscure,
      autofocus: autofocus,
      enableSuggestions: false,
      autocorrect: false,
      keyboardType: keyboardType,
      textInputAction:
          onSubmitted != null ? TextInputAction.done : TextInputAction.next,
      onSubmitted: onSubmitted,
      style: tabular ? orbitTabularStyle(baseStyle) : baseStyle,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: OrbitColors.settingsCard,
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 17,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: OrbitColors.settingsCardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: OrbitColors.settingsCta, width: 1.5),
        ),
      ),
    );
  }
}

/// Dial codes for the phone step, covering every country and territory.
/// Names stay in English in every locale; the matching dial code is what
/// the user is choosing.
const List<({String name, String dial})> telegramCountries = [
  (name: 'India', dial: '+91'),
  (name: 'United States', dial: '+1'),
  (name: 'United Kingdom', dial: '+44'),
  (name: 'United Arab Emirates', dial: '+971'),
  (name: 'Singapore', dial: '+65'),
  (name: 'Malaysia', dial: '+60'),
  (name: 'Indonesia', dial: '+62'),
  (name: 'Thailand', dial: '+66'),
  (name: 'Philippines', dial: '+63'),
  (name: 'Vietnam', dial: '+84'),
  (name: 'Japan', dial: '+81'),
  (name: 'South Korea', dial: '+82'),
  (name: 'Australia', dial: '+61'),
  (name: 'New Zealand', dial: '+64'),
  (name: 'Canada', dial: '+1'),
  (name: 'Germany', dial: '+49'),
  (name: 'France', dial: '+33'),
  (name: 'Spain', dial: '+34'),
  (name: 'Italy', dial: '+39'),
  (name: 'Netherlands', dial: '+31'),
  (name: 'Saudi Arabia', dial: '+966'),
  (name: 'Qatar', dial: '+974'),
  (name: 'Kuwait', dial: '+965'),
  (name: 'Pakistan', dial: '+92'),
  (name: 'Bangladesh', dial: '+880'),
  (name: 'Sri Lanka', dial: '+94'),
  (name: 'Nepal', dial: '+977'),
  (name: 'South Africa', dial: '+27'),
  (name: 'Nigeria', dial: '+234'),
  (name: 'Kenya', dial: '+254'),
  (name: 'Brazil', dial: '+55'),
  (name: 'Mexico', dial: '+52'),
  (name: 'Russia', dial: '+7'),
  (name: 'Turkey', dial: '+90'),
  (name: 'Egypt', dial: '+20'),
  (name: 'Afghanistan', dial: '+93'),
  (name: 'Albania', dial: '+355'),
  (name: 'Algeria', dial: '+213'),
  (name: 'American Samoa', dial: '+1'),
  (name: 'Andorra', dial: '+376'),
  (name: 'Angola', dial: '+244'),
  (name: 'Anguilla', dial: '+1'),
  (name: 'Antigua and Barbuda', dial: '+1'),
  (name: 'Argentina', dial: '+54'),
  (name: 'Armenia', dial: '+374'),
  (name: 'Aruba', dial: '+297'),
  (name: 'Ascension Island', dial: '+247'),
  (name: 'Austria', dial: '+43'),
  (name: 'Azerbaijan', dial: '+994'),
  (name: 'Bahamas', dial: '+1'),
  (name: 'Bahrain', dial: '+973'),
  (name: 'Barbados', dial: '+1'),
  (name: 'Belarus', dial: '+375'),
  (name: 'Belgium', dial: '+32'),
  (name: 'Belize', dial: '+501'),
  (name: 'Benin', dial: '+229'),
  (name: 'Bermuda', dial: '+1'),
  (name: 'Bhutan', dial: '+975'),
  (name: 'Bolivia', dial: '+591'),
  (name: 'Bosnia and Herzegovina', dial: '+387'),
  (name: 'Botswana', dial: '+267'),
  (name: 'British Indian Ocean Territory', dial: '+246'),
  (name: 'British Virgin Islands', dial: '+1'),
  (name: 'Brunei', dial: '+673'),
  (name: 'Bulgaria', dial: '+359'),
  (name: 'Burkina Faso', dial: '+226'),
  (name: 'Burundi', dial: '+257'),
  (name: 'Cambodia', dial: '+855'),
  (name: 'Cameroon', dial: '+237'),
  (name: 'Cape Verde', dial: '+238'),
  (name: 'Caribbean Netherlands', dial: '+599'),
  (name: 'Cayman Islands', dial: '+1'),
  (name: 'Central African Republic', dial: '+236'),
  (name: 'Chad', dial: '+235'),
  (name: 'Chile', dial: '+56'),
  (name: 'China', dial: '+86'),
  (name: 'Christmas Island', dial: '+61'),
  (name: 'Cocos (Keeling) Islands', dial: '+61'),
  (name: 'Colombia', dial: '+57'),
  (name: 'Comoros', dial: '+269'),
  (name: 'Congo', dial: '+242'),
  (name: 'Cook Islands', dial: '+682'),
  (name: 'Costa Rica', dial: '+506'),
  (name: 'Croatia', dial: '+385'),
  (name: 'Cuba', dial: '+53'),
  (name: 'Curaçao', dial: '+599'),
  (name: 'Cyprus', dial: '+357'),
  (name: 'Czechia', dial: '+420'),
  (name: 'Côte d\'Ivoire', dial: '+225'),
  (name: 'Denmark', dial: '+45'),
  (name: 'Djibouti', dial: '+253'),
  (name: 'Dominica', dial: '+1'),
  (name: 'Dominican Republic', dial: '+1'),
  (name: 'DR Congo', dial: '+243'),
  (name: 'Ecuador', dial: '+593'),
  (name: 'El Salvador', dial: '+503'),
  (name: 'Equatorial Guinea', dial: '+240'),
  (name: 'Eritrea', dial: '+291'),
  (name: 'Estonia', dial: '+372'),
  (name: 'Eswatini', dial: '+268'),
  (name: 'Ethiopia', dial: '+251'),
  (name: 'Falkland Islands', dial: '+500'),
  (name: 'Faroe Islands', dial: '+298'),
  (name: 'Fiji', dial: '+679'),
  (name: 'Finland', dial: '+358'),
  (name: 'French Guiana', dial: '+594'),
  (name: 'French Polynesia', dial: '+689'),
  (name: 'Gabon', dial: '+241'),
  (name: 'Gambia', dial: '+220'),
  (name: 'Georgia', dial: '+995'),
  (name: 'Ghana', dial: '+233'),
  (name: 'Gibraltar', dial: '+350'),
  (name: 'Greece', dial: '+30'),
  (name: 'Greenland', dial: '+299'),
  (name: 'Grenada', dial: '+1'),
  (name: 'Guadeloupe', dial: '+590'),
  (name: 'Guam', dial: '+1'),
  (name: 'Guatemala', dial: '+502'),
  (name: 'Guernsey', dial: '+44'),
  (name: 'Guinea', dial: '+224'),
  (name: 'Guinea-Bissau', dial: '+245'),
  (name: 'Guyana', dial: '+592'),
  (name: 'Haiti', dial: '+509'),
  (name: 'Honduras', dial: '+504'),
  (name: 'Hong Kong', dial: '+852'),
  (name: 'Hungary', dial: '+36'),
  (name: 'Iceland', dial: '+354'),
  (name: 'Iran', dial: '+98'),
  (name: 'Iraq', dial: '+964'),
  (name: 'Ireland', dial: '+353'),
  (name: 'Isle of Man', dial: '+44'),
  (name: 'Israel', dial: '+972'),
  (name: 'Jamaica', dial: '+1'),
  (name: 'Jersey', dial: '+44'),
  (name: 'Jordan', dial: '+962'),
  (name: 'Kazakhstan', dial: '+7'),
  (name: 'Kiribati', dial: '+686'),
  (name: 'Kosovo', dial: '+383'),
  (name: 'Kyrgyzstan', dial: '+996'),
  (name: 'Laos', dial: '+856'),
  (name: 'Latvia', dial: '+371'),
  (name: 'Lebanon', dial: '+961'),
  (name: 'Lesotho', dial: '+266'),
  (name: 'Liberia', dial: '+231'),
  (name: 'Libya', dial: '+218'),
  (name: 'Liechtenstein', dial: '+423'),
  (name: 'Lithuania', dial: '+370'),
  (name: 'Luxembourg', dial: '+352'),
  (name: 'Macao', dial: '+853'),
  (name: 'Madagascar', dial: '+261'),
  (name: 'Malawi', dial: '+265'),
  (name: 'Maldives', dial: '+960'),
  (name: 'Mali', dial: '+223'),
  (name: 'Malta', dial: '+356'),
  (name: 'Marshall Islands', dial: '+692'),
  (name: 'Martinique', dial: '+596'),
  (name: 'Mauritania', dial: '+222'),
  (name: 'Mauritius', dial: '+230'),
  (name: 'Mayotte', dial: '+262'),
  (name: 'Micronesia', dial: '+691'),
  (name: 'Moldova', dial: '+373'),
  (name: 'Monaco', dial: '+377'),
  (name: 'Mongolia', dial: '+976'),
  (name: 'Montenegro', dial: '+382'),
  (name: 'Montserrat', dial: '+1'),
  (name: 'Morocco', dial: '+212'),
  (name: 'Mozambique', dial: '+258'),
  (name: 'Myanmar', dial: '+95'),
  (name: 'Namibia', dial: '+264'),
  (name: 'Nauru', dial: '+674'),
  (name: 'New Caledonia', dial: '+687'),
  (name: 'Nicaragua', dial: '+505'),
  (name: 'Niger', dial: '+227'),
  (name: 'Niue', dial: '+683'),
  (name: 'Norfolk Island', dial: '+672'),
  (name: 'North Korea', dial: '+850'),
  (name: 'North Macedonia', dial: '+389'),
  (name: 'Northern Mariana Islands', dial: '+1'),
  (name: 'Norway', dial: '+47'),
  (name: 'Oman', dial: '+968'),
  (name: 'Palau', dial: '+680'),
  (name: 'Palestine', dial: '+970'),
  (name: 'Panama', dial: '+507'),
  (name: 'Papua New Guinea', dial: '+675'),
  (name: 'Paraguay', dial: '+595'),
  (name: 'Peru', dial: '+51'),
  (name: 'Poland', dial: '+48'),
  (name: 'Portugal', dial: '+351'),
  (name: 'Puerto Rico', dial: '+1'),
  (name: 'Romania', dial: '+40'),
  (name: 'Rwanda', dial: '+250'),
  (name: 'Réunion', dial: '+262'),
  (name: 'Saint Barthélemy', dial: '+590'),
  (name: 'Saint Helena', dial: '+290'),
  (name: 'Saint Kitts and Nevis', dial: '+1'),
  (name: 'Saint Lucia', dial: '+1'),
  (name: 'Saint Martin', dial: '+590'),
  (name: 'Saint Pierre and Miquelon', dial: '+508'),
  (name: 'Saint Vincent and the Grenadines', dial: '+1'),
  (name: 'Samoa', dial: '+685'),
  (name: 'San Marino', dial: '+378'),
  (name: 'Sao Tome and Principe', dial: '+239'),
  (name: 'Senegal', dial: '+221'),
  (name: 'Serbia', dial: '+381'),
  (name: 'Seychelles', dial: '+248'),
  (name: 'Sierra Leone', dial: '+232'),
  (name: 'Sint Maarten', dial: '+1'),
  (name: 'Slovakia', dial: '+421'),
  (name: 'Slovenia', dial: '+386'),
  (name: 'Solomon Islands', dial: '+677'),
  (name: 'Somalia', dial: '+252'),
  (name: 'South Sudan', dial: '+211'),
  (name: 'Sudan', dial: '+249'),
  (name: 'Suriname', dial: '+597'),
  (name: 'Svalbard and Jan Mayen', dial: '+47'),
  (name: 'Sweden', dial: '+46'),
  (name: 'Switzerland', dial: '+41'),
  (name: 'Syria', dial: '+963'),
  (name: 'Taiwan', dial: '+886'),
  (name: 'Tajikistan', dial: '+992'),
  (name: 'Tanzania', dial: '+255'),
  (name: 'Timor-Leste', dial: '+670'),
  (name: 'Togo', dial: '+228'),
  (name: 'Tokelau', dial: '+690'),
  (name: 'Tonga', dial: '+676'),
  (name: 'Trinidad and Tobago', dial: '+1'),
  (name: 'Tristan da Cunha', dial: '+290'),
  (name: 'Tunisia', dial: '+216'),
  (name: 'Turkmenistan', dial: '+993'),
  (name: 'Turks and Caicos Islands', dial: '+1'),
  (name: 'Tuvalu', dial: '+688'),
  (name: 'Uganda', dial: '+256'),
  (name: 'Ukraine', dial: '+380'),
  (name: 'Uruguay', dial: '+598'),
  (name: 'US Virgin Islands', dial: '+1'),
  (name: 'Uzbekistan', dial: '+998'),
  (name: 'Vanuatu', dial: '+678'),
  (name: 'Vatican City', dial: '+39'),
  (name: 'Venezuela', dial: '+58'),
  (name: 'Wallis and Futuna', dial: '+681'),
  (name: 'Western Sahara', dial: '+212'),
  (name: 'Yemen', dial: '+967'),
  (name: 'Zambia', dial: '+260'),
  (name: 'Zimbabwe', dial: '+263'),
  (name: 'Åland Islands', dial: '+358'),
];

/// Searchable country list shown from the phone step country chip.
class _CountryPickerSheet extends StatefulWidget {
  const _CountryPickerSheet();

  @override
  State<_CountryPickerSheet> createState() => _CountryPickerSheetState();
}

class _CountryPickerSheetState extends State<_CountryPickerSheet> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = _search.text.trim().toLowerCase();
    final filtered = [
      for (final country in telegramCountries)
        if (query.isEmpty ||
            country.name.toLowerCase().contains(query) ||
            country.dial.contains(query))
          country,
    ];
    Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: OrbitColors.settingsDivider,
                  borderRadius: BorderRadius.circular(OrbitRadii.full),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  OrbitSpacing.four,
                  14,
                  OrbitSpacing.four,
                  12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.telegramCountryCode,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: OrbitColors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const ValueKey('telegram-country-search'),
                      controller: _search,
                      autofocus: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(
                        hintText: l10n.telegramCountrySearch,
                        prefixIcon: OrbitIcon(
                          OrbitGlyph.search,
                          size: 19,
                          color: OrbitColors.textSecondary,
                        ),
                        filled: true,
                        fillColor: OrbitColors.settingsWell,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(OrbitRadii.full),
                          borderSide:
                              BorderSide(color: OrbitColors.settingsCardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(OrbitRadii.full),
                          borderSide: BorderSide(
                            color: OrbitColors.settingsCta,
                            width: 1.5,
                          ),
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ),
              const CleanDivider(indent: OrbitSpacing.four),
              Expanded(
                child: ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) =>
                      const CleanDivider(indent: OrbitSpacing.four),
                  itemBuilder: (context, index) {
                    final country = filtered[index];
                    return ListTile(
                      key: ValueKey(
                        'telegram-country-${country.name}-${country.dial}',
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: OrbitSpacing.four,
                        vertical: 2,
                      ),
                      title: Text(
                        country.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: OrbitColors.textPrimary,
                        ),
                      ),
                      trailing: Text(
                        country.dial,
                        style: orbitTabularStyle(
                          TextStyle(
                            fontSize: 14.5,
                            color: OrbitColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      onTap: () => Navigator.of(context).pop(country.dial),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
