# Release Report — Week 14 Beta Candidate (`v1.2.0+3`)

## 1. Ringkasan Kandidat Rilis

| Atribut | Nilai |
| :--- | :--- |
| **Nama Aplikasi** | Offline First Notes (`Offline Notes Beta`) |
| **Package / Application ID** | `com.example.week5_app` |
| **Proyek Sumber** | [`05-week-5-local-storage-offline-first`](../../05-week-5-local-storage-offline-first) |
| **Versi Kandidat (`pubspec.yaml`)** | `1.2.0+3` (`versionName: 1.2.0`, `versionCode: 3`, naik dari `1.1.0+2`) |
| **Branch & Base Commit** | `main` (di atas base commit [`95a56ec`](https://github.com/Xskyis/244107020001-mobile-course/commit/95a56ec3265c7e7b119a1633a549c3b911350a36) + perubahan integrasi Week 14) |
| **Firebase Project** | `campus-notify-e8752` (`campus notify`, Project Number `59812325621`) |
| **Firebase Android App ID** | `1:59812325621:android:99068f713110a48c65fdbc` |
| **Artefak APK Rilis** | `05-week-5-local-storage-offline-first/build/app/outputs/flutter-apk/app-release.apk` (`52.2 MB` / `54.709.673` bytes) |
| **Artefak AAB Rilis** | `05-week-5-local-storage-offline-first/build/app/outputs/bundle/release/app-release.aab` (`52.0 MB` / `54.518.068` bytes) |

### Hasil Quality Gates (Pra-Distribusi)

| Pemeriksaan | Perintah | Hasil |
| :--- | :--- | :--- |
| **Format Kode** | `dart format --output=none --set-exit-if-changed lib test integration_test` | `Formatted 29 files (0 changed) in 0.10 seconds.` |
| **Analisis Statis** | `flutter analyze --fatal-infos` | `No issues found! (ran in 4.9s)` |
| **Unit & Widget Test** | `flutter test` | `00:03 +34: All tests passed!` (31 test sebelumnya + 3 test baru di `test/telemetry_test.dart`) |
| **Build APK Rilis** | `flutter build apk --release` | `Built build\app\outputs\flutter-apk\app-release.apk (52.2MB)` |
| **Build AAB Rilis** | `flutter build appbundle --release` | `Built build\app\outputs\bundle\release\app-release.aab (52.0MB)` |

---

## 2. Bukti Distribusi Beta & Perangkat Uji

### Firebase App Distribution
- **Saluran Distribusi:** Firebase App Distribution (dipilih sebagai jalur privat sesuai jobsheet karena Google Play Console berbayar tidak digunakan).
- **Perintah CLI:**
  ```powershell
  npx -y firebase-tools@latest appdistribution:distribute `
    "build\app\outputs\flutter-apk\app-release.apk" `
    --app "1:59812325621:android:99068f713110a48c65fdbc" `
    --release-notes "Week 14 Beta Candidate v1.2.0+3: Integrasi Firebase Crashlytics, Firebase Analytics (beta_feedback_sent, note_created), dan utilitas sanitasi log." `
    --testers "<MASKED_TESTER_EMAIL>" --non-interactive
  ```
- **ID Rilis:** `0cn2safihpqgo` (Versi `1.2.0 (3)`)
- **Waktu Unggah:** `8 Desember 2026, 10:51:14 UTC+7`
- **Status di Firebase Console:** `Releases (1)`, `Invited: 1` (`n***@gmail.com`), `Accepted: 0`, `Downloaded: 0`, `Feedback: 0`.
- **Catatan AAB vs APK:** Artefak `app-release.aab` dibangun dan diverifikasi untuk kesiapan track Play Console, sedangkan `app-release.apk` diunggah ke Firebase App Distribution dan dipasang langsung pada perangkat uji untuk verifikasi telemetry.

### Spesifikasi Perangkat Uji
- **Perangkat:** Emulator Android LDPlayer (`Google G576D`, serial ADB `emulator-5554`)
- **Sistem Operasi & ABI:** Android `14` (`x86_64`)
- **Mode Debug Telemetry:** `debug.firebase.analytics.app = com.example.week5_app`, `log.tag.FirebaseCrashlytics = DEBUG`, `log.tag.FA = VERBOSE`

---

## 3. Hasil Uji Fungsional & Verifikasi Telemetry

### A. Pengujian Alur Utama pada Perangkat
| Skenario Uji | Langkah Reproduksi | Hasil Diharapkan | Hasil Aktual | Status |
| :--- | :--- | :--- | :--- | :---: |
| **Inisialisasi Firebase & UI Beta** | Buka aplikasi `com.example.week5_app` lalu buka tab **Pengaturan** | Status `Versi Beta (1.2.0+3)` menampilkan `Firebase: Aktif` | `Channel: beta-internal • Firebase: Aktif` tampil sesuai | Lulus |
| **Cache-First Posts** | Buka tab **Posts** saat aplikasi baru dijalankan | Daftar post termuat tanpa crash | Daftar post termuat normal | Lulus |
| **Tambah Catatan & Event Non-Sensitif** | Buka tab **Catatan**, isi `"Uji Beta Week 14"`, tekan tombol `+` | Catatan tersimpan lokal (`belum tersinkron`), event `note_created` terkirim tanpa isi teks | Catatan tampil di daftar, badge sync bertambah ke `4`, `note_created` tercatat di DebugView (`11:22:49 AM`) | Lulus |
| **Event Analytics `beta_feedback_sent`** | Di tab **Pengaturan**, tekan **Kirim Event Analytics (`beta_feedback_sent`)** | SnackBar konfirmasi muncul dan event masuk ke DebugView | SnackBar tampil, `beta_feedback_sent` muncul di DebugView (`11:23:03 AM`) dengan parameter `screen_name` dan `release_channel` | Lulus |
| **Crashlytics Non-Fatal Error** | Tekan **Kirim Non-Fatal Error (Crashlytics)** di tab **Pengaturan** | Exception non-fatal dicatat dan dikirim ke Crashlytics | Muncul di Crashlytics Issues: `SettingsTab._sendNonFatalError` (`package:week5_offline_notes/main.dart:458`, `1.2.0`, Events: `1`) | Lulus |
| **Crashlytics Fatal Test Crash** | Tekan **Simulasi Crash Fatal (Perangkat Uji)** → **Picu Crash**, lalu buka ulang aplikasi | Aplikasi berhenti karena `FirebaseCrashlyticsTestCrash` dan laporan terkirim saat peluncuran ulang | `DataTransport` mengirim laporan ke `crashlyticsreports-pa.googleapis.com` (`HTTP 200`), muncul issue `q2.run` (`Fresh issue`, `1.2.0`, Events: `1`) dan `app_exception` di DebugView (`11:23:25 AM`) | Lulus |

### B. Katalog Event Analytics Non-Sensitif (`lib/data/telemetry.dart`)
| Nama Event | Parameter | Tujuan Evaluasi | Data Sensitif yang Dikecualikan |
| :--- | :--- | :--- | :--- |
| `beta_feedback_sent` | `screen_name`, `release_channel` | Memverifikasi jalur pengiriman umpan balik/telemetry beta | Tidak memuat isi umpan balik, email tester, atau kredensial |
| `note_created` | `offline_mode` (`"true"` / `"false"`) | Mengukur penggunaan fitur tambah catatan pada mode online vs offline | Tidak memuat judul, isi catatan, atau ID pengguna |
| `notes_sync_completed` | `synced_count` (`int`) | Memantau jumlah catatan yang tersinkron dalam satu siklus | Tidak memuat payload catatan maupun token sesi |

### C. Ringkasan Sinyal Crashlytics (`Last 7 days`, Filter `Device = "Phone: G576D"`)
- **Crash-free users:** `0%` (1 pengguna uji memang memicu simulasi crash fatal)
- **Crash-free sessions:** `50%` (1 sesi berjalan normal tanpa crash fatal; 1 sesi diakhiri simulasi crash fatal)
- **Trends:** `Crashes: 1` (`Users: 1`), `Non-fatals: 1` (`Users: 1`), `ANRs: - - -`
- **Issue Non-fatal:** `SettingsTab._sendNonFatalError` (`package:week5_offline_notes/main.dart:458`) — `io.flutter.plugins.firebase.crashlytics.FlutterError - Bad state: Beta telemetry verification non-fatal error. Error thrown Manual beta telemetry check.`
- **Issue Fatal:** `q2.run` (`Fresh issue`, `r8-map-id-...`) — `io.flutter.plugins.firebase.crashlytics.FirebaseCrashlyticsTestCrash - This is a test crash caused by calling .crash() in Dart.`
- **Verifikasi Privasi:** Tidak ada email, token Bearer, API key Gemini, maupun isi catatan pengguna yang tercatat pada event Analytics maupun custom key Crashlytics (`release_channel`, `build_version`).

---

## 4. Temuan, Dampak, Keputusan Rilis & Tindak Lanjut

### Tabel Temuan & Dampak
| ID | Temuan | Sumber Bukti | Dampak | Status / Catatan |
| :---: | :--- | :--- | :--- | :--- |
| **F-01** | Konfigurasi `buildTypes.release` masih memakai `signingConfig = signingConfigs.getByName("debug")` | `android/app/build.gradle.kts` | AAB/APK belum bisa diunggah ke track **Google Play Internal testing** atau produksi | Terbuka — wajib ditangani sebelum distribusi Play Console |
| **F-02** | Tombol **Simulasi Crash Fatal** dan trigger telemetry pada `SettingsTab` masih tampil di build rilis | `lib/main.dart` (`SettingsTab`) | Pengguna akhir berisiko menekan simulasi crash bila build dibuka ke audiens lebih luas | Terbuka — perlu dibatasi di balik flag compile-time (`--dart-define`) atau dihapus sebelum rilis publik |
| **F-03** | `1` fatal crash & `1` non-fatal error pada dashboard Crashlytics (`1.2.0+3`) | Firebase Crashlytics Console (`G576D`) | Menurunkan `Crash-free users` menjadi `0%` pada perangkat uji | Terjelaskan — dipicu sengaja sebagai verifikasi pipeline telemetry (bukan bug fitur utama) |
| **F-04** | Metrik App Distribution masih menunjukkan `Invited: 1`, `Downloaded: 0` | Firebase App Distribution Console | Alur unduh opt-in via aplikasi Firebase App Tester di HP fisik belum diverifikasi oleh tester eksternal | Terbuka — perlu konfirmasi unduh/instal oleh tester pada perangkat fisik |

### Keputusan Rilis
- **Keputusan:** **LANJUT TERBATAS pada jalur Firebase App Distribution (Internal Beta) / TAHAN (HOLD) perluasan ke Google Play Internal Testing dan Produksi.**
- **Alasan Berbasis Bukti:**
  1. Seluruh 34 unit & widget test, format check, dan static analyzer (`--fatal-infos`) lulus tanpa error, serta alur inti (Posts, Catatan offline, Analytics, Crashlytics) terbukti berfungsi di perangkat Android `14` (`G576D`).
  2. Namun, build masih ditandatangani dengan *debug keystore* (`F-01`) dan masih menyediakan menu simulasi crash uji di layar Pengaturan (`F-02`), sehingga belum aman untuk didistribusikan ke pengguna umum atau Google Play Store.

### Langkah Berikutnya (Target Versi `1.2.1+4`)
| No | Tindak Lanjut | Penanggung Jawab | Target |
| :---: | :--- | :--- | :--- |
| 1 | Membuat upload keystore produksi (`.jks`) dan menyimpannya di GitHub Actions Secrets (`ANDROID_KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`) | Release Maintainer (Mahasiswa) | Sebelum rilis `1.2.1+4` |
| 2 | Membatasi tampilan *Simulasi Crash Fatal* di `SettingsTab` menggunakan `const bool.fromEnvironment('ENABLE_BETA_DIAGNOSTICS')` | Mobile Developer (Mahasiswa) | Sebelum rilis `1.2.1+4` |
| 3 | Melakukan *soak test* instalasi langsung dari tautan Firebase App Distribution pada perangkat Android fisik dan memastikan `Crash-free users >= 99%` selama 48 jam tanpa simulasi crash | QA / Tester Internal | Sebelum perluasan ke Play Internal Testing |

---

## 5. Penggunaan AI & Sanitasi Log

### Aturan Penyamaran (Sanitasi) Sebelum Analisis AI
Sebelum log dibagikan ke asisten AI untuk triage atau analisis akar masalah, seluruh data sensitif disamarkan menggunakan fungsi `sanitizeLogForAi(String rawLog)` di [`lib/data/telemetry.dart`](../../05-week-5-local-storage-offline-first/lib/data/telemetry.dart).

**Contoh Log Mentah (Disimulasikan untuk Pengujian Sanitasi):**
```text
[ERROR] SyncException: HTTP 401 for user_id=244107020001 uid: fb_user_99
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.abc123.sig
FirebaseKey: AIzaSyDummyKeyValue1234567890ABCD
Email: tester.beta@example.com
Request: https://example.internal/sync?token=secret123&password=pass456
#0      NotesTab._sync (package:week5_offline_notes/main.dart:260:11)
```

**Output Setelah Sanitasi (`sanitizeLogForAi`):**
```text
[ERROR] SyncException: HTTP 401 for user_id=[REDACTED_UID] uid: [REDACTED_UID]
Authorization: Bearer [REDACTED_TOKEN]
FirebaseKey: [REDACTED_API_KEY]
Email: [REDACTED_EMAIL]
Request: https://example.internal/sync?token=[REDACTED]&password=[REDACTED]
#0      NotesTab._sync (package:week5_offline_notes/main.dart:260:11)
```

### Hipotesis AI & Langkah Verifikasi
- **Konteks yang Diberikan ke AI:** Hanya pesan tipe error (`SyncException: HTTP 401`, `StateError: Beta telemetry verification non-fatal error`), stack trace yang sudah disamarkan, versi aplikasi (`1.2.0+3`), dan konteks alur (`NotesTab._sync` / `SettingsTab`).
- **Hipotesis & Saran AI:**
  1. Memastikan urutan regex pada `sanitizeLogForAi` tidak menimpa pola API key atau token query secara tidak konsisten, serta menjaga informasi stack trace (`package:week5_offline_notes/...`) tetap utuh agar lokasi baris tetap terlacak.
  2. Memisahkan kontrak `TelemetryService` (`FirebaseTelemetryService` vs `NoopTelemetryService`) agar unit/widget test tetap deterministik saat Firebase tidak diinisialisasi.
  3. Memverifikasi unggahan Crashlytics melalui `DataTransport` setelah peluncuran ulang aplikasi ketika sesi sebelumnya dihentikan oleh crash fatal.
- **Verifikasi Mandiri yang Dilakukan:**
  1. **Verifikasi Kode:** Meninjau langsung [`lib/data/telemetry.dart`](../../05-week-5-local-storage-offline-first/lib/data/telemetry.dart), [`lib/main.dart`](../../05-week-5-local-storage-offline-first/lib/main.dart), dan [`lib/data/providers.dart`](../../05-week-5-local-storage-offline-first/lib/data/providers.dart).
  2. **Verifikasi Test Otomatis:** Menulis dan menjalankan [`test/telemetry_test.dart`](../../05-week-5-local-storage-offline-first/test/telemetry_test.dart) (`flutter test` → `34/34` test lulus) yang memverifikasi penyamaran token, API key, email, query secret, user ID, serta pemanggilan telemetry tanpa mengirim teks catatan.
  3. **Verifikasi Perangkat & Dashboard Nyata:** Menginstal `app-release.apk` di perangkat `G576D`, memicu event dan crash uji, memverifikasi respons `Status Code: 200` di `logcat` (`TRuntime.CctTransportBackend`), dan memeriksa langsung hasil issue & event di Firebase Console.
