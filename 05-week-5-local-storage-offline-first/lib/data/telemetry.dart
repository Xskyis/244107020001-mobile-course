import 'dart:developer' as developer;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

const String appReleaseVersion = '1.2.1+4';
const String appReleaseChannel = 'beta-internal';

/// Kontrak layanan telemetry aplikasi untuk Analytics dan Crashlytics.
abstract class TelemetryService {
  bool get isFirebaseReady;

  Future<void> logBetaFeedbackSent({required String screenName});

  Future<void> logNoteCreated({required bool offlineMode});

  Future<void> logNotesSynced({required int syncedCount});

  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  });

  void triggerTestCrash();
}

/// Implementasi produksi menggunakan Firebase Analytics dan Crashlytics.
class FirebaseTelemetryService implements TelemetryService {
  const FirebaseTelemetryService();

  @override
  bool get isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> logBetaFeedbackSent({required String screenName}) async {
    if (!isFirebaseReady) return;
    await FirebaseAnalytics.instance.logEvent(
      name: 'beta_feedback_sent',
      parameters: <String, Object>{
        'screen_name': screenName,
        'release_channel': appReleaseChannel,
      },
    );
  }

  @override
  Future<void> logNoteCreated({required bool offlineMode}) async {
    if (!isFirebaseReady) return;
    await FirebaseAnalytics.instance.logEvent(
      name: 'note_created',
      parameters: <String, Object>{
        'offline_mode': offlineMode ? 'true' : 'false',
      },
    );
  }

  @override
  Future<void> logNotesSynced({required int syncedCount}) async {
    if (!isFirebaseReady) return;
    await FirebaseAnalytics.instance.logEvent(
      name: 'notes_sync_completed',
      parameters: <String, Object>{'synced_count': syncedCount},
    );
  }

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) async {
    if (!isFirebaseReady || kIsWeb) return;
    await FirebaseCrashlytics.instance.recordError(
      error,
      stack,
      reason: reason,
      fatal: false,
    );
  }

  @override
  void triggerTestCrash() {
    if (!isFirebaseReady || kIsWeb) return;
    FirebaseCrashlytics.instance.crash();
  }
}

/// Implementasi no-op untuk lingkungan test atau saat Firebase tidak aktif.
class NoopTelemetryService implements TelemetryService {
  const NoopTelemetryService();

  @override
  bool get isFirebaseReady => false;

  @override
  Future<void> logBetaFeedbackSent({required String screenName}) async {}

  @override
  Future<void> logNoteCreated({required bool offlineMode}) async {}

  @override
  Future<void> logNotesSynced({required int syncedCount}) async {}

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) async {}

  @override
  void triggerTestCrash() {}
}

/// Menginisialisasi Firebase dan mendaftarkan error handler Crashlytics global.
Future<bool> initializeTelemetry() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    if (!kIsWeb) {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
      await FirebaseCrashlytics.instance.setCustomKey(
        'release_channel',
        appReleaseChannel,
      );
      await FirebaseCrashlytics.instance.setCustomKey(
        'build_version',
        appReleaseVersion,
      );
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }
    return true;
  } catch (_) {
    return false;
  }
}

final RegExp _bearerTokenPattern = RegExp(
  r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
  caseSensitive: false,
);
final RegExp _googHeaderKeyPattern = RegExp(
  r'(x-goog-api-key\s*[:=]\s*)(\S+)',
  caseSensitive: false,
);
final RegExp _googleApiKeyPattern = RegExp(r'AIza[0-9A-Za-z\-_]{20,}');
final RegExp _secretKeyPattern = RegExp(r'sk-[0-9A-Za-z\-_]{20,}');
final RegExp _nikOrCardPattern = RegExp(r'\b\d{16}\b');
final RegExp _emailPattern = RegExp(
  r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
);
final RegExp _querySecretPattern = RegExp(
  r'\b(token|api_key|key|password|secret)=([^&\s]+)',
  caseSensitive: false,
);
final RegExp _userIdPattern = RegExp(
  r'\b(user_?id|uid)(\s*[:=]\s*)([^\s,;]+)',
  caseSensitive: false,
);

/// Menyamarkan kredensial, token, API key, email, NIK/kartu 16-digit, dan pengenal pengguna sebelum log dianalisis AI.
String sanitizeLogForAi(String rawLog) {
  var sanitized = rawLog;
  sanitized = sanitized.replaceAll(
    _bearerTokenPattern,
    'Bearer [REDACTED_TOKEN]',
  );
  sanitized = sanitized.replaceAllMapped(
    _googHeaderKeyPattern,
    (match) => '${match.group(1)}[REDACTED_API_KEY]',
  );
  sanitized = sanitized.replaceAll(_googleApiKeyPattern, '[REDACTED_API_KEY]');
  sanitized = sanitized.replaceAll(_secretKeyPattern, '[REDACTED_SECRET_KEY]');
  sanitized = sanitized.replaceAll(_nikOrCardPattern, '[REDACTED_ID_16]');
  sanitized = sanitized.replaceAll(_emailPattern, '[REDACTED_EMAIL]');
  sanitized = sanitized.replaceAllMapped(
    _querySecretPattern,
    (match) => '${match.group(1)}=[REDACTED]',
  );
  sanitized = sanitized.replaceAllMapped(
    _userIdPattern,
    (match) => '${match.group(1)}${match.group(2)}[REDACTED_UID]',
  );
  return sanitized;
}

/// Mencatat log diagnostik hanya pada mode debug dengan isi yang telah disamarkan.
void logDebugRedacted(String message, {String name = 'app.security'}) {
  if (kDebugMode) {
    developer.log(sanitizeLogForAi(message), name: name);
  }
}
