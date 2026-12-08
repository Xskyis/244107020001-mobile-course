# Threat Model & Privacy Review — Offline First Notes (`v1.2.1+4`)

## 1. Ruang Lingkup Sistem
- **Aplikasi:** Offline First Notes (`week5_offline_notes` / `com.example.week5_app`)
- **Proyek Sumber:** [`05-week-5-local-storage-offline-first`](../../05-week-5-local-storage-offline-first)
- **Target Platform:** Android (uji pada `emulator-5554` Android `14` `x86_64`)
- **Fitur Utama:**
  1. Cache-first `Posts` dari REST API (`https://jsonplaceholder.typicode.com/posts`) via `Dio`.
  2. Catatan offline (`notes`) dan cache post (`cached_posts`) pada SQLite (`week5_offline.db`).
  3. Asisten AI Chat (`AiService`) terhubung ke Gemini API (`https://generativelanguage.googleapis.com/v1beta/models/...`) dengan fallback lokal.
  4. Telemetry & monitoring beta via Firebase Analytics dan Firebase Crashlytics.

---

## 2. Empat Pertanyaan Threat Modeling

| Pertanyaan | Analisis pada Aplikasi |
| :--- | :--- |
| **1. Apa yang dilindungi?** | 1. **Kredensial AI:** `GEMINI_API_KEY` milik pengguna/pengembang.<br>2. **Data Catatan Pengguna:** Judul dan isi catatan lokal pada SQLite (`week5_offline.db`).<br>3. **Integritas Telemetry & Konfigurasi:** Pengaturan aplikasi, konfigurasi endpoint `API_BASE_URL`, dan sinyal Crashlytics/Analytics.<br>4. **Reputasi & Kuota API:** Mencegah penyalahgunaan kuota Gemini API akibat kebocoran kunci dari APK. |
| **2. Siapa yang berpotensi menyalahgunakan?** | 1. **Penyerang pasif/aktif pada jaringan publik (MITM):** Menyadap lalu lintas atau menyuntikkan sertifikat palsu.<br>2. **Pihak dengan akses fisik / perangkat ter-root:** Membaca `shared_prefs`, database lokal, backup ADB, atau menangkap layar.<br>3. **Pelaku reverse engineering APK:** Membongkar `app-release.apk` untuk mengambil aset `.env` atau simbol kode Dart/Kotlin.<br>4. **Risiko rantai pasok (supply chain):** Paket pihak ketiga pada `pubspec.yaml` yang usang atau bermasalah. |
| **3. Bagaimana jalur serangannya?** | - Ekstraksi aset APK (`assets/flutter_assets/.env`).<br>- Akses file preferensi & backup (`adb backup`, `run-as` pada build debug).<br>- Kebocoran kunci API lewat URL query parameter (`?key=...`), pesan error UI, atau log crash.<br>- Penggunaan tombol diagnostik/simulasi crash di build rilis (`SettingsTab`).<br>- Pengiriman prompt berisi data pribadi sensitif (NIK/password) ke layanan AI cloud. |
| **4. Kontrol apa yang tersedia?** | - Penyimpanan kredensial di `SecretStore` (`FlutterSecureStorage` dengan Keystore AES-GCM).<br>- Pemisahan konfigurasi eksplisit via `--dart-define` (`AppConfig`) dan penghapusan aset `.env`.<br>- Penegakan HTTPS (`AppConfig.requireHttpsUri`, `network_security_config.xml`, `buildPinnedDio` dengan `badCertificateCallback => false`).<br>- Sanitasi log & UI (`sanitizeLogForAi`, `sanitizeErrorForUi`, `AiService.containsSensitiveData`).<br>- Hardening rilis (`allowBackup="false"`, `FLAG_SECURE`, gate `showBetaDiagnostics`, `--obfuscate --split-debug-info`, R8). |

---

## 3. Inventaris Aset, Endpoint, Penyimpanan, dan Permission

### A. Aset & Penyimpanan Lokal
| Aset | Lokasi Sebelum Hardening | Lokasi / Status Sesudah Hardening | Klasifikasi |
| :--- | :--- | :--- | :--- |
| Gemini API Key (`ai_api_key`) | `FlutterSecureStorage()` default + fallback `assets/flutter_assets/.env` | `SecureSecretStore` (`week5_secure_store.xml` terenkripsi Android Keystore) + optional dev `--dart-define` | **Terbatas** |
| Catatan Pengguna (`notes`) | SQLite `week5_offline.db` (`allowBackup` implisit `true`) | SQLite `week5_offline.db` dengan `android:allowBackup="false"` | **Konfidensial** |
| Cache Posts (`cached_posts`) | SQLite `week5_offline.db` & `TtlCacheInterceptor` RAM | SQLite & RAM cache dengan tombol hapus manual di Pengaturan | **Publik** |
| Preferensi UI (`dark_mode`, `force_offline`, `last_opened_at`) | `FlutterSharedPreferences.xml` | `FlutterSharedPreferences.xml` (diverifikasi bebas kredensial) | **Internal** |
| Kuota Harian AI (`ai_daily_request_count`, `ai_daily_request_date`) | `FlutterSharedPreferences.xml` | `FlutterSharedPreferences.xml` (angka & tanggal lokal, non-sensitif) | **Internal** |

### B. Endpoint Jaringan & Permission Android
- **Endpoint Eksternal:**
  1. `https://jsonplaceholder.typicode.com/posts` (GET — daftar post publik).
  2. `https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent` (POST — generasi catatan AI, autentikasi via header `x-goog-api-key`).
  3. Layanan telemetry Firebase (`crashlyticsreports-pa.googleapis.com`, Firebase Analytics).
- **Permission Android (`AndroidManifest.xml`):**
  - `main/AndroidManifest.xml`: tidak meminta permission berbahaya (seperti lokasi, kamera, kontak, penyimpanan eksternal).
  - `debug/AndroidManifest.xml`: `android.permission.INTERNET` (dan permission jaringan standar dari dependensi Firebase pada merged manifest release).

---

## 4. Pemetaan OWASP Mobile Top 10 (2024)

| Kode | Kategori OWASP (2024) | Relevansi pada Aplikasi & Risiko Awal | Kontrol / Mitigasi | Risiko Awal |
| :---: | :--- | :--- | :--- | :---: |
| **M1** | Improper Credential Usage | File `.env` dibundel ke APK (`assets: - .env`) dan API key dikirim pada query string `?key=...`. | Hapus `.env` dari `pubspec.yaml`, pakai `SecretStore` (Keystore), kirim key via header `x-goog-api-key`. | **Tinggi** |
| **M2** | Inadequate Supply Chain Security | 26 dependensi di `pubspec.lock` memiliki versi lebih baru; `flutter_dotenv` tidak diperlukan. | Hapus `flutter_dotenv`, dokumentasikan `flutter pub outdated` & `flutter pub deps --style=compact`. | **Sedang** |
| **M3** | Insecure Authentication / Authorization | Aplikasi tidak memiliki login multi-pengguna (single-user lokal), namun panggilan Gemini memakai API key pengguna. | API key divalidasi hanya di sisi server Google; klien memblokir prompt kosong/sensitif sebelum request. | **Rendah** |
| **M4** | Insufficient Input / Output Validation | Error mentah dari Dio/SQLite ditampilkan langsung ke UI (`postsState.error`, `$error`) dan prompt bebas. | `isValidNoteTitle`, `AppConfig.requireHttpsUri`, `AiService.containsSensitiveData`, `sanitizeErrorForUi`. | **Sedang** |
| **M5** | Insecure Communication | `dioProvider` belum menolak URL non-HTTPS secara programatik dan Android belum punya `network_security_config.xml`. | `AppConfig.requireHttpsUri`, `buildPinnedDio` (`badCertificateCallback => false`), `cleartextTrafficPermitted="false"`. | **Sedang** |
| **M6** | Inadequate Privacy Controls | Layar aplikasi dapat ditangkap saat di task-switcher; `sanitizeLogForAi` belum menyamarkan `x-goog-api-key`, `sk-...`, & NIK; belum ada tombol hapus kunci/cache. | `FLAG_SECURE` di `MainActivity.kt` untuk build non-debug, perluasan `sanitizeLogForAi`, tombol `Hapus Kunci AI & Cache Jaringan`. | **Sedang** |
| **M7** | Insufficient Binary Protections | Build rilis sebelumnya belum memakai `--obfuscate --split-debug-info` dan R8 `isMinifyEnabled = true`. | Aktifkan R8 `isMinifyEnabled` + `isShrinkResources` di `build.gradle.kts` dan build rilis dengan `--obfuscate --split-debug-info=build/symbols`. | **Tinggi** |
| **M8** | Security Misconfiguration | `allowBackup` implisit `true`, `usesCleartextTraffic` belum dikunci, dan tombol **Simulasi Crash Fatal** tampil di build rilis. | Set `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, gate `showBetaDiagnostics` dengan `kDebugMode || AppConfig.enableBetaDiagnostics`. | **Tinggi** |
| **M9** | Insecure Data Storage | `FlutterSecureStorage()` belum mengisolasi namespace/backup dan belum dibungkus abstraksi yang dapat diuji (`SecretStore`). | Implementasi `SecureSecretStore` (`storageNamespace: 'week5_secure_store'`, `migrateWithBackup: false`) + `FakeSecretStore`. | **Sedang** |
| **M10** | Insufficient Cryptography | Aplikasi tidak menulis kriptografi buatan sendiri; enkripsi kunci didelegasikan ke Android Keystore (`RSA_ECB_OAEPwithSHA_256andMGF1Padding` + `AES_GCM_NoPadding`). | Pertahankan delegasi penuh ke OS Keystore/Keychain melalui `flutter_secure_storage 11.2.0` tanpa algoritma custom. | **Rendah** |

---

## 5. Privacy, Data Minimization, dan Kepatuhan (UU No. 27 Tahun 2022 tentang PDP)

1. **Tujuan Terbatas (*Purpose Limitation*):** Telemetry hanya mengirim metadata operasional (`screen_name`, `release_channel`, `offline_mode`, `synced_count`) tanpa judul/isi catatan maupun kunci API.
2. **Transparansi:** Layar **Pengaturan** secara eksplisit menjelaskan lokasi penyimpanan kunci API (`Tersimpan terenkripsi di Keystore/Keychain`) dan cakupan data telemetry non-PII.
3. **Persetujuan & Kontrol Pengguna (*Data Minimization*):** Pengguna dapat memutuskan apakah akan memasukkan API key cloud atau memakai mode **Offline Fallback**, serta dapat menghapus kunci API dan cache jaringan kapan saja melalui tombol **Hapus Kunci AI & Cache Jaringan**.
4. **Retensi:** Cache HTTP di memori dibatasi TTL 60 detik (`TtlCacheInterceptor`) dan dapat dibersihkan manual; log debug disamarkan dengan `sanitizeLogForAi` dan dinonaktifkan pada rilis (`logDebugRedacted`).
5. **Klasifikasi Data:**

| Klasifikasi | Contoh Data pada Aplikasi | Perlakuan Teknis |
| :--- | :--- | :--- |
| **Publik** | Daftar `Post` dari JSONPlaceholder (`cached_posts`) | Boleh di-cache di SQLite (`cached_posts`) & RAM (`TtlCacheInterceptor`, TTL 60s). |
| **Internal** | `dark_mode`, `force_offline`, `last_opened_at`, kuota harian AI | Disimpan di `SharedPreferences`; diverifikasi bebas kredensial melalui `adb shell run-as`. |
| **Konfidensial** | Judul & isi catatan lokal (`notes` di `week5_offline.db`) | Tidak dikirim ke Analytics/Crashlytics; `android:allowBackup="false"` & `FLAG_SECURE` di rilis. |
| **Terbatas** | `ai_api_key` (Gemini API Key), prompt dengan pola NIK/password/token | Wajib di `SecureSecretStore` (Android Keystore AES-GCM); prompt sensitif diblokir `AiPrivacyException` sebelum keluar perangkat. |
