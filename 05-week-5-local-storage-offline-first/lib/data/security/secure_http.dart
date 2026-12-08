import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../telemetry.dart';
import 'app_config.dart';

/// Membangun instance Dio dengan validasi HTTPS ketat dan dukungan certificate pinning.
Dio buildPinnedDio({
  String baseUrl = AppConfig.apiBaseUrl,
  List<int>? pinnedCaBytes,
  Duration connectTimeout = const Duration(seconds: 8),
  Duration receiveTimeout = const Duration(seconds: 8),
}) {
  final validatedUri = AppConfig.requireHttpsUri(baseUrl);
  final dio = Dio(
    BaseOptions(
      baseUrl: validatedUri.toString(),
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
    ),
  );

  if (!kIsWeb) {
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final HttpClient client;
        if (pinnedCaBytes != null && pinnedCaBytes.isNotEmpty) {
          final context = SecurityContext(withTrustedRoots: false)
            ..setTrustedCertificatesBytes(pinnedCaBytes);
          client = HttpClient(context: context);
        } else {
          client = HttpClient();
        }
        // Selalu tolak sertifikat yang tidak valid / tidak tepercaya.
        client.badCertificateCallback = (_, _, _) => false;
        return client;
      },
    );
  }

  return dio;
}

/// Menyamarkan pesan error sebelum ditampilkan ke UI agar tidak membocorkan token/URL sensitif.
String sanitizeErrorForUi(Object error) {
  final raw = error.toString().trim();
  if (raw.isEmpty) return 'Terjadi kesalahan sistem.';
  final sanitized = sanitizeLogForAi(raw).split('\n').first.trim();
  const maxLength = 160;
  if (sanitized.length <= maxLength) return sanitized;
  return '${sanitized.substring(0, maxLength)}...';
}
