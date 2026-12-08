import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:week5_offline_notes/ai/ai_service.dart';
import 'package:week5_offline_notes/data/models/post.dart';
import 'package:week5_offline_notes/data/providers.dart';
import 'package:week5_offline_notes/data/repositories/post_repository.dart';
import 'package:week5_offline_notes/data/security/app_config.dart';
import 'package:week5_offline_notes/data/security/secret_store.dart';
import 'package:week5_offline_notes/data/security/secure_http.dart';
import 'package:week5_offline_notes/data/telemetry.dart';
import 'package:week5_offline_notes/main.dart';

class _ErrorPostRepository extends PostRepository {
  _ErrorPostRepository(this.errorToThrow) : super(Dio());

  final Object errorToThrow;

  @override
  Future<List<Post>> fetchPosts() async => throw errorToThrow;

  @override
  Future<List<Post>> fetchPostsPage({int page = 1, int limit = 20}) async =>
      throw errorToThrow;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Security Unit Tests - AppConfig & HTTPS Enforcement', () {
    test('menerima URL HTTPS yang valid', () {
      final uri = AppConfig.requireHttpsUri('https://api.example.ac.id/v1');
      expect(uri.scheme, 'https');
      expect(uri.host, 'api.example.ac.id');
    });

    test('menolak URL HTTP cleartext dan URL tidak valid', () {
      expect(
        () => AppConfig.requireHttpsUri('http://api.example.ac.id'),
        throwsArgumentError,
      );
      expect(
        () => AppConfig.requireHttpsUri('file:///etc/passwd'),
        throwsArgumentError,
      );
      expect(() => AppConfig.requireHttpsUri('not-a-url'), throwsArgumentError);
    });

    test('buildPinnedDio menolak baseUrl non-HTTPS', () {
      expect(
        () => buildPinnedDio(baseUrl: 'http://insecure.example.com'),
        throwsArgumentError,
      );
    });
  });

  group('Security Unit Tests - SecretStore & Credential Lifecycle', () {
    test('FakeSecretStore menyimpan, membaca, dan menghapus rahasia', () async {
      final store = FakeSecretStore();
      expect(await store.readSecret(AiService.apiKeyStorageKey), isNull);

      await store.saveSecret(AiService.apiKeyStorageKey, '  secret-val-123  ');
      expect(
        await store.readSecret(AiService.apiKeyStorageKey),
        'secret-val-123',
      );

      await store.deleteSecret(AiService.apiKeyStorageKey);
      expect(await store.readSecret(AiService.apiKeyStorageKey), isNull);
    });

    test(
      'AiService mengirim API key via header x-goog-api-key bukan query URL',
      () async {
        Uri? capturedUri;
        Map<String, String>? capturedHeaders;
        final mockClient = MockClient((request) async {
          capturedUri = request.url;
          capturedHeaders = request.headers;
          return http.Response(
            '{"candidates":[{"content":{"parts":[{"text":"JUDUL: Aman\\nISI:\\n- Header only"}]}}]}',
            200,
          );
        });

        final store = FakeSecretStore({
          AiService.apiKeyStorageKey: 'stored-secret-key',
        });
        final ai = AiService(secretStore: store, client: mockClient);

        final result = await ai.generateNote('Keamanan API');
        expect(result.title, 'Aman');
        expect(capturedUri?.scheme, 'https');
        expect(capturedUri?.queryParameters.containsKey('key'), isFalse);
        expect(capturedHeaders?['x-goog-api-key'], 'stored-secret-key');
      },
    );

    test(
      'AiService menolak prompt dengan data sensitif sebelum memanggil API',
      () async {
        var httpCalled = false;
        final mockClient = MockClient((_) async {
          httpCalled = true;
          return http.Response('{}', 200);
        });

        final ai = AiService(
          secretStore: FakeSecretStore({
            AiService.apiKeyStorageKey: 'stored-secret-key',
          }),
          client: mockClient,
        );

        await expectLater(
          () => ai.generateNote('Tolong simpan password=rahasia123'),
          throwsA(isA<AiPrivacyException>()),
        );
        expect(httpCalled, isFalse);
      },
    );
  });

  group('Security Unit Tests - Redaksi Log & Error UI', () {
    test(
      'sanitizeLogForAi menyamarkan x-goog-api-key, sk-key, dan NIK 16-digit',
      () {
        const raw =
            'x-goog-api-key: AIzaSyDummyHeaderKey1234567890ABCD '
            'openai=sk-DummySecretKey123456789012345 '
            'nik=3507123456789012 '
            'email=mhs@polinema.ac.id';

        final clean = sanitizeLogForAi(raw);
        expect(clean, isNot(contains('AIzaSyDummyHeaderKey1234567890ABCD')));
        expect(clean, isNot(contains('sk-DummySecretKey123456789012345')));
        expect(clean, isNot(contains('3507123456789012')));
        expect(clean, isNot(contains('mhs@polinema.ac.id')));
        expect(clean, contains('[REDACTED_API_KEY]'));
        expect(clean, contains('[REDACTED_SECRET_KEY]'));
        expect(clean, contains('[REDACTED_ID_16]'));
        expect(clean, contains('[REDACTED_EMAIL]'));
      },
    );

    test('sanitizeErrorForUi mencegah kebocoran token pada UI error', () {
      final err = StateError(
        'Request gagal: https://api.example.com?token=rahasia999\n#0 main',
      );
      final uiText = sanitizeErrorForUi(err);
      expect(uiText, isNot(contains('rahasia999')));
      expect(uiText, isNot(contains('#0 main')));
      expect(uiText, contains('token=[REDACTED]'));
    });
  });

  group('Security Widget & Negative Tests', () {
    testWidgets(
      'SettingsTab menyembunyikan tombol crash uji saat showBetaDiagnostics false (mode rilis)',
      (tester) async {
        final store = FakeSecretStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [secretStoreProvider.overrideWithValue(store)],
            child: const MaterialApp(
              home: SettingsTab(showBetaDiagnostics: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('configure_ai_key_tile')), findsOneWidget);
        expect(find.byKey(const Key('trigger_fatal_crash_tile')), findsNothing);
        expect(find.byKey(const Key('send_nonfatal_error_tile')), findsNothing);
        expect(
          find.byKey(const Key('send_analytics_event_tile')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'SettingsTab menyimpan dan menghapus API key melalui SecretStore dengan input tertutup',
      (tester) async {
        final store = FakeSecretStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [secretStoreProvider.overrideWithValue(store)],
            child: const MaterialApp(
              home: SettingsTab(showBetaDiagnostics: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Belum diatur (mode fallback offline aktif)'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('configure_ai_key_tile')));
        await tester.pumpAndSettle();

        final inputFinder = find.byKey(const Key('api_key_dialog_input'));
        final textField = tester.widget<TextField>(inputFinder);
        expect(textField.obscureText, isTrue);

        await tester.enterText(inputFinder, 'user-private-gemini-key');
        await tester.tap(find.byKey(const Key('save_api_key_dialog_button')));
        await tester.pumpAndSettle();

        expect(
          await store.readSecret(AiService.apiKeyStorageKey),
          'user-private-gemini-key',
        );
        expect(
          find.text('Tersimpan terenkripsi di Keystore/Keychain'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('clear_security_data_tile')));
        await tester.pumpAndSettle();

        expect(await store.readSecret(AiService.apiKeyStorageKey), isNull);
        expect(
          find.text('Belum diatur (mode fallback offline aktif)'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PostsTab menyamarkan kredensial apabila pesan error jaringan mengandung token',
      (tester) async {
        final repo = _ErrorPostRepository(
          Exception('HTTP 401 Bearer secret-jwt-token-xyz'),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [postRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: PostsTab()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('secret-jwt-token-xyz'), findsNothing);
        expect(find.textContaining('Bearer [REDACTED_TOKEN]'), findsOneWidget);
      },
    );
  });
}
