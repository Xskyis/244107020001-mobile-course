import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/data/providers.dart';
import 'package:week5_offline_notes/data/repositories/note_repository.dart';
import 'package:week5_offline_notes/data/telemetry.dart';
import 'package:week5_offline_notes/main.dart';

class FakeTelemetryService implements TelemetryService {
  final List<String> betaFeedbackScreens = [];
  final List<bool> noteCreatedOfflineFlags = [];
  final List<int> syncedCounts = [];
  final List<String?> nonFatalReasons = [];
  int testCrashCalls = 0;

  @override
  bool get isFirebaseReady => true;

  @override
  Future<void> logBetaFeedbackSent({required String screenName}) async {
    betaFeedbackScreens.add(screenName);
  }

  @override
  Future<void> logNoteCreated({required bool offlineMode}) async {
    noteCreatedOfflineFlags.add(offlineMode);
  }

  @override
  Future<void> logNotesSynced({required int syncedCount}) async {
    syncedCounts.add(syncedCount);
  }

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) async {
    nonFatalReasons.add(reason);
  }

  @override
  void triggerTestCrash() {
    testCrashCalls++;
  }
}

class _FakeNoteRepository extends NoteRepository {
  final List<Note> _notes = [];

  @override
  Future<List<Note>> fetchNotes() async => List<Note>.from(_notes);

  @override
  Future<int> addNote({required String title, String body = ''}) async {
    final id = _notes.length + 1;
    _notes.add(
      Note(
        id: id,
        title: title,
        body: body,
        updatedAt: DateTime(2026, 12, 8),
        dirty: true,
      ),
    );
    return id;
  }

  @override
  Future<int> countDirty() async => _notes.where((n) => n.dirty).length;
}

void main() {
  group('Unit Test - Sanitasi Log untuk AI', () {
    test('menyamarkan token, API key, email, query secret, dan user ID namun mempertahankan stack trace', () {
      const rawLog = '''
[ERROR] SyncException: HTTP 401 for user_id=244107020001 uid: fb_user_99
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.abc123.sig
FirebaseKey: AIzaSyDummyKeyValue1234567890ABCD
Email: tester.beta@example.com
Request: https://example.internal/sync?token=secret123&password=pass456
#0      NotesTab._sync (package:week5_offline_notes/main.dart:260:11)
''';

      final sanitized = sanitizeLogForAi(rawLog);

      expect(
        sanitized,
        isNot(contains('eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9')),
      );
      expect(sanitized, isNot(contains('AIzaSyDummyKeyValue1234567890ABCD')));
      expect(sanitized, isNot(contains('tester.beta@example.com')));
      expect(sanitized, isNot(contains('secret123')));
      expect(sanitized, isNot(contains('pass456')));
      expect(sanitized, isNot(contains('244107020001')));
      expect(sanitized, isNot(contains('fb_user_99')));

      expect(sanitized, contains('Bearer [REDACTED_TOKEN]'));
      expect(sanitized, contains('[REDACTED_API_KEY]'));
      expect(sanitized, contains('[REDACTED_EMAIL]'));
      expect(sanitized, contains('token=[REDACTED]'));
      expect(sanitized, contains('password=[REDACTED]'));
      expect(sanitized, contains('user_id=[REDACTED_UID]'));
      expect(sanitized, contains('uid: [REDACTED_UID]'));
      expect(
        sanitized,
        contains(
          '#0      NotesTab._sync (package:week5_offline_notes/main.dart:260:11)',
        ),
      );
    });
  });

  group('Widget Test - Pengaturan Telemetry & NotesTab Analytics', () {
    testWidgets(
      'SettingsTab mengirim beta_feedback_sent, non-fatal error, dan konfirmasi crash uji',
      (tester) async {
        final telemetry = FakeTelemetryService();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [telemetryServiceProvider.overrideWithValue(telemetry)],
            child: const MaterialApp(home: SettingsTab()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Versi Beta ($appReleaseVersion)'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('send_analytics_event_tile')),
        );
        await tester.tap(find.byKey(const Key('send_analytics_event_tile')));
        await tester.pumpAndSettle();
        expect(telemetry.betaFeedbackScreens, ['settings']);
        expect(find.text('Event beta_feedback_sent tercatat.'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('send_nonfatal_error_tile')),
        );
        await tester.tap(find.byKey(const Key('send_nonfatal_error_tile')));
        await tester.pumpAndSettle();
        expect(telemetry.nonFatalReasons, ['Manual beta telemetry check']);
        expect(
          find.text('Non-fatal error uji dikirim ke Crashlytics.'),
          findsOneWidget,
        );

        ScaffoldMessenger.of(tester.element(find.byType(SettingsTab)))
            .hideCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('trigger_fatal_crash_tile')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('trigger_fatal_crash_tile')));
        await tester.pumpAndSettle();
        expect(find.text('Konfirmasi Crash Uji'), findsOneWidget);

        await tester.tap(find.byKey(const Key('confirm_test_crash_button')));
        await tester.pumpAndSettle();
        expect(telemetry.testCrashCalls, 1);
      },
    );

    testWidgets(
      'NotesTab mencatat event note_created tanpa mengirim isi catatan sensitif',
      (tester) async {
        final telemetry = FakeTelemetryService();
        final repo = _FakeNoteRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              telemetryServiceProvider.overrideWithValue(telemetry),
              noteRepositoryProvider.overrideWithValue(repo),
            ],
            child: const MaterialApp(home: NotesTab()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('add_note_field')),
          'Catatan Rahasia Beta',
        );
        await tester.tap(find.byKey(const Key('add_note_button')));
        await tester.pumpAndSettle();

        expect(telemetry.noteCreatedOfflineFlags, [false]);
      },
    );
  });
}
