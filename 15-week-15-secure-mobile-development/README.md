# Week 15 - Secure Mobile Development

## Deskripsi & Ruang Lingkup
Praktikum Minggu 15 melakukan **security review**, **hardening**, **privacy & data minimization review**, **AI-assisted security review dengan verifikasi manual**, serta penyusunan **risk register** pada proyek Flutter **Offline First Notes** ([`05-week-5-local-storage-offline-first`](../05-week-5-local-storage-offline-first)) menuju rilis `1.2.1+4`.

### Dokumen Deliverable
- [`docs/threat-model.md`](docs/threat-model.md) — Threat modeling, inventaris aset/endpoint, pemetaan OWASP Mobile Top 10 (2024), klasifikasi data, dan kepatuhan UU PDP (UU No. 27 Tahun 2022).
- [`docs/security-review.md`](docs/security-review.md) — Hasil pemeriksaan awal, daftar temuan `SEC-001`–`SEC-007` lengkap dengan bukti sebelum/sesudah, AI Challenge & Verification Checklist, serta Refactoring Challenge.
- [`docs/risk-register.md`](docs/risk-register.md) — Ringkasan risiko pasca-hardening dan justifikasi eksplisit untuk risiko sisa yang diterima (`RES-01`–`RES-04`).

---

## Ringkasan Hardening yang Diterapkan

| Area Hardening | Perubahan Nyata pada Proyek [`05-week-5-local-storage-offline-first`](../05-week-5-local-storage-offline-first) | Temuan Terkait |
| :--- | :--- | :---: |
| **Secrets & Config** | Menghapus `assets: - .env` dan `flutter_dotenv` dari `pubspec.yaml`, `lib/main.dart`, dan `lib/ai/ai_service.dart`; menambahkan [`lib/data/security/app_config.dart`](../05-week-5-local-storage-offline-first/lib/data/security/app_config.dart) berbasis `--dart-define`; memindahkan pengiriman API key Gemini dari URL query `?key=` ke header `x-goog-api-key`. | `SEC-001` |
| **Secure Storage** | Membuat abstraksi [`lib/data/security/secret_store.dart`](../05-week-5-local-storage-offline-first/lib/data/security/secret_store.dart) (`SecretStore`, `SecureSecretStore` dengan `AndroidOptions(storageNamespace: 'week5_secure_store', migrateWithBackup: false, resetOnError: true)` sesuai `flutter_secure_storage 11.2.0`, dan `FakeSecretStore` untuk test); menambahkan dialog konfigurasi API key tertutup (`obscureText: true`) di `SettingsTab`. | `SEC-005` |
| **Komunikasi & Network** | Membuat [`lib/data/security/secure_http.dart`](../05-week-5-local-storage-offline-first/lib/data/security/secure_http.dart) (`buildPinnedDio` dengan `AppConfig.requireHttpsUri`, dukungan `SecurityContext` pinning, `badCertificateCallback => false`, serta `sanitizeErrorForUi`); membuat [`network_security_config.xml`](../05-week-5-local-storage-offline-first/android/app/src/main/res/xml/network_security_config.xml) (`cleartextTrafficPermitted="false"`). | `SEC-002`, `SEC-004` |
| **Hardening Manifest & Build** | Mengatur `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, dan `@xml/network_security_config` pada [`AndroidManifest.xml`](../05-week-5-local-storage-offline-first/android/app/src/main/AndroidManifest.xml); mengaktifkan R8 (`isMinifyEnabled = true`, `isShrinkResources = true`, [`proguard-rules.pro`](../05-week-5-local-storage-offline-first/android/app/proguard-rules.pro)) di [`build.gradle.kts`](../05-week-5-local-storage-offline-first/android/app/build.gradle.kts); membungkus tombol simulasi crash beta di `SettingsTab` dengan `kDebugMode \|\| AppConfig.enableBetaDiagnostics`; build rilis dengan `--obfuscate --split-debug-info=build/symbols`. | `SEC-002`, `SEC-003` |
| **Privasi & Redaksi Log** | Menambahkan `FLAG_SECURE` di [`MainActivity.kt`](../05-week-5-local-storage-offline-first/android/app/src/main/kotlin/com/example/week5_app/MainActivity.kt) untuk build non-debug; memperluas `sanitizeLogForAi` (`x-goog-api-key`, `sk-...`, NIK 16-digit) dan menambahkan `logDebugRedacted` di [`telemetry.dart`](../05-week-5-local-storage-offline-first/lib/data/telemetry.dart); menambahkan tombol **Hapus Kunci AI & Cache Jaringan** di `SettingsTab`. | `SEC-006` |
| **Pengujian Keamanan** | Menambahkan [`test/security_test.dart`](../05-week-5-local-storage-offline-first/test/security_test.dart) (11 unit, widget, & negative test) serta memperbarui [`test/ai_chat_test.dart`](../05-week-5-local-storage-offline-first/test/ai_chat_test.dart) dan [`test/telemetry_test.dart`](../05-week-5-local-storage-offline-first/test/telemetry_test.dart). | `SEC-001`–`SEC-006` |

---

## Ringkasan Hasil Verifikasi

| Pemeriksaan | Perintah / Target | Hasil Terverifikasi |
| :--- | :--- | :--- |
| **Unit, Widget & Security Tests** | `flutter test` | `00:04 +45: All tests passed!` (34 test sebelumnya + 11 test baru di `test/security_test.dart`) |
| **Format Check** | `dart format --output=none --set-exit-if-changed lib test integration_test` | `Formatted 33 files (0 changed) in 0.13 seconds.` |
| **Static Analysis** | `flutter analyze --fatal-infos` | `No issues found! (ran in 4.9s)` |
| **Hardened Release Build** | `flutter build apk --release --obfuscate --split-debug-info=build/symbols --dart-define=API_BASE_URL=https://jsonplaceholder.typicode.com` | `Built build\app\outputs\flutter-apk\app-release.apk (49.2MB)` (turun dari `52.2MB`), `build/symbols/` terbentuk (`arm`, `arm64`, `x64`), **`APK .env asset count: 0`** |
| **Verifikasi `adb run-as` & `FLAG_SECURE`** | Uji di `emulator-5554` (Android `14`, `x86_64`) | Debug: `FlutterSharedPreferences.xml` bebas kredensial, `week5_secure_store.xml` terenkripsi AES-GCM.<br>Release: `run-as` ditolak (`package not debuggable`), `screencap` terblokir `FLAG_SECURE` (`0 bytes`), dan tile simulasi crash tidak tampil di UI Pengaturan. |

---

## Dokumentasi Screenshot

### 1. Terminal — `flutter test`, `dart format`, dan `flutter analyze --fatal-infos`
![Terminal Flutter Test, Format, dan Analyze](screenshots/terminal_test_analyze.png)

### 2. Terminal — Hardened Release Build (`--obfuscate`, `--split-debug-info`, dan Audit `.env` di APK)
![Terminal Hardened Release Build dan APK Audit](screenshots/terminal_build_hardening.png)

### 3. Terminal — Perbandingan `adb shell run-as` (`FlutterSharedPreferences.xml` vs `week5_secure_store.xml`)
![Terminal ADB SharedPrefs vs SecureStorage](screenshots/terminal_adb_shared_prefs.png)

### 4. Emulator Android (`emulator-5554`) — Dialog Input API Key Tertutup (`obscureText: true`)
![Dialog Input API Key Secure Storage](screenshots/app_api_key_dialog.png)

### 5. Emulator Android (`emulator-5554`) — Pengaturan Keamanan & Privasi (`SecretStore` Aktif & Kontrol Hapus Data)
![Pengaturan Keamanan dan Privasi](screenshots/app_settings_secure_storage.png)

### 6. Emulator Android (`emulator-5554`) — Proteksi Privasi AI (`AiPrivacyException` Memblokir Input Sensitif)
![AI Privacy Guard Memblokir Data Sensitif](screenshots/app_ai_privacy_guard.png)

---

## Mini Project / Industry Challenge: Security Review Aplikasi Layanan Akademik Kampus

**Skenario:** Aplikasi mobile kampus untuk mahasiswa melihat jadwal, nilai KHS, presensi QR, dan catatan kuliah offline yang terhubung ke REST API kampus.

1. **Tiga Aset Paling Kritis & Ancaman Relevan:**
   - **Access & Refresh Token Mahasiswa (`JWT`):** Ancaman pencurian sesi melalui `SharedPreferences` pada perangkat ter-root, backup Android, atau kebocoran lewat log/URL.
   - **Data Akademik & Identitas Mahasiswa (NIM, KHS, Transkrip):** Ancaman IDOR (`GET /api/students/{nim}/grades` tanpa cek otorisasi server), penyadapan MITM di Wi-Fi publik kampus, dan tangkapan layar tidak sah.
   - **Integritas Presensi QR / API Kampus:** Ancaman manipulasi payload klien (*tampering*), replay token QR, atau penyalahgunaan endpoint tanpa rate limit.
2. **Dua Kontrol Wajib Diterapkan:**
   - **Penyimpanan Token di Keystore/Keychain + Siklus Hidup & Otorisasi Server:** Token disimpan di `SecretStore` (`FlutterSecureStorage`), akses data akademik diverifikasi di server berdasarkan klaim `sub` token (bukan parameter `nim` dari klien) dengan validasi input dan rate limit.
   - **Komunikasi HTTPS + Certificate Pinning Domain Kampus + Hardening Build:** Karena backend kampus dikendalikan oleh institusi sendiri, wajib menerapkan `network_security_config.xml`, `buildPinnedDio` dengan minimal 1 *backup pin*, `allowBackup="false"`, `FLAG_SECURE` di layar KHS/QR, serta `--obfuscate --split-debug-info` + R8.
3. **Dua Risiko yang Secara Sadar Diterima:**
   - **Perangkat Ter-root/Jailbreak Tetap Bisa Dimodifikasi Secara Runtime:** Deteksi root di sisi klien tidak 100% kebal terhadap hooking (Frida), sehingga diterima sebagai *defense-in-depth* sekunder sementara penegakan otorisasi absolut berada di server kampus.
   - **Cache Jadwal Kuliah Non-Sensitif di SQLite Lokal Tanpa Enkripsi Penuh:** Jadwal mata kuliah umum di-cache agar aplikasi tetap cepat saat offline di area kampus minim sinyal, dengan batas retensi jelas dan terpisah dari data KHS/token.
4. **Rencana Verifikasi 1 Sprint (2 Minggu):**
   - *Hari 1–3:* Threat modeling, audit `AndroidManifest.xml`, pembersihan secret dari repo/asset, dan implementasi `SecretStore`.
   - *Hari 4–7:* Implementasi `buildPinnedDio` + backup pin staging/prod, otorisasi server anti-IDOR, dan `FLAG_SECURE`.
   - *Hari 8–10:* Penulisan unit/widget/integration negative test (token kedaluwarsa `401`, akses NIM lain `403`, sertifikat palsu ditolak, `flutter analyze --fatal-infos`).
   - *Hari 11–14:* Uji dinamis pada emulator/perangkat uji (`adb run-as`, APK inspection, uji fallback & rotasi pin) dan pembaruan *risk register*.
5. **Trade-off Keamanan, Kegunaan, dan Jadwal:**
   - Pinning ketat + `FLAG_SECURE` meningkatkan keamanan tetapi menuntut kedisiplinan tim DevOps saat rotasi sertifikat SSL kampus (agar tidak memicu *outage* bagi seluruh mahasiswa) dan menyulitkan mahasiswa mengambil screenshot KHS secara bebas (perlu fitur ekspor PDF resmi dari server). Pembatasan SQLite terenkripsi hanya pada data sensitif menjaga jadwal sprint 2 minggu tetap realistis tanpa mengorbankan performa startup.

---

## Refleksi

1. **Risiko keamanan apa yang paling berdampak pada aplikasi Anda dan mengapa?**
   - **`SEC-001` (File `.env` ter-bundle di `assets/flutter_assets/.env` dan pengiriman kunci via query string `?key=`)** serta **`SEC-003` (menu simulasi crash fatal terbuka di build rilis)**. Siapa pun yang mengunduh dan mengekstrak `app-release.apk` dapat langsung membaca `.env` yang ada di aset aplikasi, sementara menu crash uji memungkinkan pengguna mana pun menjatuhkan aplikasi rilis secara sengaja.
2. **Kontrol mana yang gagal atau belum ada, dan bagaimana Anda memprioritaskan perbaikannya?**
   - Kontrol yang belum ada sebelum Minggu 15 adalah pemisahan secrets dari asset APK, kebijakan `allowBackup="false"` dan `network_security_config.xml`, enkapsulasi `SecretStore` & `buildPinnedDio`, gating fitur diagnostik beta, serta proteksi layar rilis (`FLAG_SECURE`) + R8/obfuscation. Prioritas perbaikan mengikuti kombinasi *impact × likelihood*: menangani kebocoran `.env` & akses debug/crash di rilis (`SEC-001`, `SEC-002`, `SEC-003` — *High*) lebih dahulu, lalu memperkuat transport HTTPS, `SecretStore`, dan privasi (`SEC-004`, `SEC-005`, `SEC-006` — *Medium*).
3. **Bagian mana dari hasil AI yang Anda tolak setelah verifikasi, dan apa alasannya?**
   - **Menolak `AndroidOptions(encryptedSharedPreferences: true)`:** Setelah memeriksa langsung kode sumber paket `flutter_secure_storage 11.2.0` di pub cache, opsi `encryptedSharedPreferences` sudah dihapus di v11 dan akan menyebabkan gagal kompilasi; implementasi diganti memakai `AndroidOptions(storageNamespace: 'week5_secure_store', migrateWithBackup: false, resetOnError: true)`.
   - **Menolak hardcode certificate pinning ke domain pihak ketiga (`jsonplaceholder.typicode.com` & Gemini):** Aplikasi tidak mengendalikan rotasi sertifikat pihak ketiga sehingga pinning statis berisiko menyebabkan kegagalan koneksi massal saat CA berubah. Sebagai gantinya, disediakan helper `buildPinnedDio` yang siap dipakai untuk backend milik sendiri serta `badCertificateCallback => false` + `network_security_config.xml`.
4. **Risiko sisa apa yang Anda terima, dan dengan justifikasi apa?**
   - **`RES-01` (Debug signing key pada `build.gradle.kts`):** Diterima sementara selama distribusi hanya sebatas portofolio/uji lokal, karena keystore produksi harus dikelola lewat CI/CD secret vault sebelum masuk Google Play Console.
   - **`RES-02` (SQLite catatan lokal tanpa SQLCipher) & `RES-03` (tanpa pinning domain pihak ketiga):** Diterima dengan kontrol kompensasi (`allowBackup="false"`, `FLAG_SECURE`, pemisahan kunci AI ke Android Keystore) serta justifikasi keseimbangan kompleksitas, ukuran biner, dan reliabilitas layanan pihak ketiga.
