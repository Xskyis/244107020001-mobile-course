# Week 14 - Deployment dan Monitoring (`Firebase`)

## Deskripsi
Praktikum Minggu 14 melanjutkan pipeline CI/CD Minggu 13 pada proyek Flutter **Offline First Notes** ([`05-week-5-local-storage-offline-first`](../05-week-5-local-storage-offline-first)) ke tahap **Deployment Terbatas (Beta)** dan **Monitoring Pasca-Rilis** menggunakan layanan **Firebase**:
- **Firebase App Distribution** untuk distribusi build beta internal (`1.2.0 (3)`).
- **Firebase Crashlytics** untuk pelacakan error non-fatal dan crash fatal (`FlutterError.onError` & `PlatformDispatcher.instance.onError`).
- **Firebase Analytics** untuk pencatatan event penggunaan yang non-sensitif (`beta_feedback_sent`, `note_created`, `notes_sync_completed`).
- **Log Sanitization (`sanitizeLogForAi`)** untuk menyamarkan token, API key, email, query secret, dan pengenal pengguna sebelum log dianalisis oleh AI.

> Laporan rilis lengkap tersedia pada [`docs/release-report.md`](docs/release-report.md).

---

## Ringkasan Kandidat Rilis & Konfigurasi Firebase

| Item | Detail |
| :--- | :--- |
| **Aplikasi / Package** | `Offline Notes Beta` (`com.example.week5_app`) |
| **Versi Kandidat** | `1.2.0+3` (`pubspec.yaml`, naik dari `1.1.0+2`) |
| **Base Commit & Branch** | `main` (berbasis commit [`95a56ec`](https://github.com/Xskyis/244107020001-mobile-course/commit/95a56ec3265c7e7b119a1633a549c3b911350a36)) |
| **Firebase Project** | `campus-notify-e8752` (`campus notify`) |
| **Firebase Android App ID** | `1:59812325621:android:99068f713110a48c65fdbc` |
| **Firebase App Distribution Release** | `1.2.0 (3)` • Release ID `0cn2safihpqgo` |
| **Artefak Rilis Android** | `app-release.apk` (`52.2 MB` / `54.709.673` bytes) & `app-release.aab` (`52.0 MB` / `54.518.068` bytes) |
| **Perangkat Uji** | LDPlayer (`Google G576D`, Android `14`, `x86_64`) |

### Implementasi Kode & Konfigurasi
1. **FlutterFire & Gradle**
   - Menambahkan `firebase_core`, `firebase_crashlytics`, dan `firebase_analytics` pada [`pubspec.yaml`](../05-week-5-local-storage-offline-first/pubspec.yaml).
   - Mendaftarkan plugin `com.google.gms.google-services` (`4.5.0`) dan `com.google.firebase.crashlytics` (`3.0.8`) di [`android/settings.gradle.kts`](../05-week-5-local-storage-offline-first/android/settings.gradle.kts), lalu menerapkannya secara kondisional jika `google-services.json` tersedia di [`android/app/build.gradle.kts`](../05-week-5-local-storage-offline-first/android/app/build.gradle.kts) agar workflow CI tetap dapat berjalan tanpa membocorkan konfigurasi privat.
2. **Telemetry & Sanitasi Log**
   - [`lib/data/telemetry.dart`](../05-week-5-local-storage-offline-first/lib/data/telemetry.dart): inisialisasi `Firebase.initializeApp()`, pengaktifan koleksi Crashlytics dengan custom keys (`release_channel`, `build_version`), handler `FlutterError.onError` & `PlatformDispatcher.instance.onError`, event non-sensitif (`beta_feedback_sent`, `note_created`, `notes_sync_completed`), serta fungsi `sanitizeLogForAi`.
   - [`lib/data/providers.dart`](../05-week-5-local-storage-offline-first/lib/data/providers.dart) & [`lib/main.dart`](../05-week-5-local-storage-offline-first/lib/main.dart): penyuntikan `telemetryServiceProvider`, pencatatan event saat menambah/sinkronisasi catatan tanpa isi teks, dan panel **Beta Monitoring & Telemetry** di tab **Pengaturan**.
   - [`test/telemetry_test.dart`](../05-week-5-local-storage-offline-first/test/telemetry_test.dart): unit test sanitasi log AI serta widget test interaksi `SettingsTab` dan `NotesTab`.

---

## Pemeriksaan Kualitas & Verifikasi Telemetry

| Tahap | Perintah / Aksi | Hasil |
| :--- | :--- | :--- |
| **Format Check** | `dart format --output=none --set-exit-if-changed lib test integration_test` | `Formatted 29 files (0 changed) in 0.10 seconds.` |
| **Static Analysis** | `flutter analyze --fatal-infos` | `No issues found! (ran in 4.9s)` |
| **Unit & Widget Tests** | `flutter test` | `00:03 +34: All tests passed!` |
| **Build APK & AAB** | `flutter build apk --release` & `flutter build appbundle --release` | `app-release.apk` (`52.2MB`) & `app-release.aab` (`52.0MB`) |
| **Distribusi Beta** | `npx -y firebase-tools@latest appdistribution:distribute ...` | Rilis `1.2.0 (3)` (`0cn2safihpqgo`) terunggah dan didistribusikan ke tester (`Invited: 1`) |
| **Analytics DebugView** | Uji di `Google G576D` (Android 14) | `note_created`, `beta_feedback_sent` (`screen_name`, `release_channel`), `app_exception`, `screen_view`, `first_open` tampil live |
| **Crashlytics Console** | Uji non-fatal & fatal test crash + relaunch | DataTransport upload `HTTP 200`; 1 Non-fatal (`SettingsTab._sendNonFatalError`) & 1 Crash (`q2.run` / `FirebaseCrashlyticsTestCrash`) tercatat di versi `1.2.0` |

---

## Dokumentasi Screenshot

### 1. Terminal — `flutter test`, `dart format`, dan `flutter analyze --fatal-infos`
![Terminal Flutter Test, Format, dan Analyze](screenshots/terminal_analyze_test.png)

### 2. Terminal — `flutter build apk --release` dan `flutter build appbundle --release`
![Terminal Build APK dan AAB Release](screenshots/terminal_build_aab_apk.png)

### 3. Terminal — Unggah & Distribusi via Firebase App Distribution
![Terminal Firebase App Distribution](screenshots/terminal_firebase_distribute.png)

### 4. Aplikasi Beta (`G576D`, Android 14) — Tab Catatan & Event `note_created`
![Aplikasi Beta Tab Catatan](screenshots/app_notes_beta.png)

### 5. Aplikasi Beta (`G576D`, Android 14) — Tab Pengaturan Telemetry & Event `beta_feedback_sent`
![Aplikasi Beta Tab Pengaturan Telemetry](screenshots/app_settings_telemetry.png)

### 6. Firebase Console — App Distribution Releases (`1.2.0 (3)`)
![Firebase Console App Distribution](screenshots/firebase_app_distribution.png)

### 7. Firebase Console — Crashlytics Issues (Non-fatal & Fatal Test Crash pada `1.2.0`)
![Firebase Console Crashlytics Issues](screenshots/firebase_crashlytics.png)

### 8. Firebase Console — Analytics DebugView (`Google G576D`, `beta_feedback_sent` & `note_created`)
![Firebase Console Analytics DebugView](screenshots/firebase_analytics_debugview.png)

### 9. Firebase Console — Analytics DebugView (`app_exception` setelah Crash Uji Fatal)
![Firebase Console Analytics DebugView app_exception](screenshots/firebase_analytics_exception.png)

---

## Refleksi

1. **Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
   - **Kualitas Build & Keterlacakan:** hasil lulus `dart format`, `flutter analyze --fatal-infos`, seluruh `flutter test` (`+34`), commit SHA/tag yang jelas, serta artefak AAB/APK yang ditandatangani dengan upload keystore produksi (bukan *debug keystore*).
   - **Bukti Pengujian Perangkat Nyata:** catatan uji alur utama (Posts, Catatan, Pengaturan) pada target perangkat/OS beserta bukti instalasi tester (`Downloaded >= 1`) melalui track distribusi resmi (Firebase App Distribution / Google Play Internal Testing).
   - **Bukti Sinyal Telemetry Bersih:** event Analytics non-sensitif tercatat akurat di DebugView/Events tanpa data pribadi, dan metrik Crashlytics menunjukkan `Crash-free users` tinggi (misalnya ≥ 99% selama periode *soak test*) tanpa crash baru pada alur inti.

2. **Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?**
   - Bandingkan sinyal agregat Crashlytics (`Crash-free users`, `Crash-free sessions`, issue baru, jumlah pengguna terdampak, serta versi/OS terdampak) dengan laporan reproduksi tester.
   - Jika ditemukan crash yang memengaruhi alur utama (startup, simpan/baca catatan, atau sinkronisasi), kebocoran kredensial/PII pada telemetry, atau artefak rilis belum memakai *production release signing*, maka **tahan perluasan rilis** (atau lakukan rollback track), catat bukti dan penanggung jawab pada `docs/release-report.md`, lalu siapkan versi perbaikan (`1.2.1+4`).
   - Pada kandidat `1.2.0+3` ini, rilis **dilanjutkan terbatas untuk verifikasi internal beta** namun **ditahan untuk perluasan ke Play Store / produksi** karena release signing masih memakai debug key dan opsi simulasi crash uji di `SettingsTab` perlu dibatasi dengan build flag.

3. **Data apa yang tidak perlu dikirim ke layanan monitoring?**
   - **Kredensial & Rahasia:** API key (`GEMINI_API_KEY`, Google API key `AIza...`), Bearer/JWT token, refresh token, dan password.
   - **Data Pribadi Pengguna (PII):** alamat email, nama lengkap, nomor telepon, `user_id` mentah, atau alamat IP/URL privat yang memuat parameter sensitif.
   - **Konten Buatan Pengguna:** judul/isi catatan pribadi, riwayat prompt percakapan AI, serta payload permintaan/respons penuh yang berisiko menyimpan data privat pengguna. Yang cukup dikirim hanyalah metadata operasional non-sensitif seperti `screen_name`, `release_channel`, `offline_mode`, atau `synced_count`.
