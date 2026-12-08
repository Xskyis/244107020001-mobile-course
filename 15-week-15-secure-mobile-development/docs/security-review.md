# Security Review & Hardening Report — Week 15

## 1. Ringkasan Pemeriksaan Awal (Baseline Audit)

Pemeriksaan awal dilakukan pada proyek [`05-week-5-local-storage-offline-first`](../../05-week-5-local-storage-offline-first) versi baseline `1.2.0+3` (hasil Week 14):

1. **Static Analysis & Unit/Widget Test Awal:**
   - `flutter analyze --fatal-infos` → `No issues found! (ran in 4.3s)`.
   - `flutter test` → `00:03 +34: All tests passed!`.
2. **Pemindaian Kata Kunci Sensitif di `lib/`:**
   - Ditemukan `dotenv.env['GEMINI_API_KEY']` (`lib/ai/ai_service.dart:102`) dan `Uri.parse('$endpoint?key=${apiKey.trim()}')` (`lib/ai/ai_service.dart:247`) yang menaruh API key di URL query string.
   - Ditemukan `dotenv.load(fileName: '.env')` (`lib/main.dart:22`) dan `assets: - .env` (`pubspec.yaml:74-75`).
3. **Inspeksi Artefak `app-release.apk` Baseline (`52.2 MB`):**
   - Pemeriksaan entri ZIP `build/app/outputs/flutter-apk/app-release.apk` menemukan file **`assets/flutter_assets/.env` (`107 bytes`)** terkemas langsung di dalam APK rilis!
4. **Audit Dependensi (`flutter pub outdated` & `flutter pub deps --style=compact`):**
   - `26 upgradable dependencies` terkunci di `pubspec.lock` (antara lain `flutter_riverpod 3.4.3 -> 3.5.0`, `shared_preferences 2.5.5 -> 2.5.6`, `sqflite 2.4.4 -> 2.4.6`, `crypto 3.0.7 -> 3.0.8`, `go_router 16.3.0 -> 18.2.0`).
   - Paket `flutter_dotenv 6.0.2` digunakan untuk memuat `.env` dari asset bundle.
5. **Uji Dinamis (`adb shell run-as com.example.week5_app`):**
   - Build rilis menolak `run-as` (`run-as: package not debuggable: com.example.week5_app`).
   - Build debug menunjukkan `FlutterSharedPreferences.xml` menyimpan `flutter.last_opened_at` dan `flutter.dark_mode` dalam XML teks biasa (sesuai peruntukannya karena non-sensitif), sehingga kunci AI wajib dipisahkan ke `FlutterSecureStorage`.

---

## 2. Daftar Temuan & Mitigasi (`SEC-001` – `SEC-007`)

### `SEC-001` — Bundling `.env` di Asset APK & API Key pada Query String URL
- **Kategori OWASP:** `M1: Improper Credential Usage`, `M8: Security Misconfiguration`
- **Temuan:** File `.env` dibundel ke dalam APK rilis melalui `pubspec.yaml` (`assets: - .env`), dan `AiService.generateNote()` mengirim API key melalui URL query parameter `?key=...`.
- **Bukti:**
  - `pubspec.yaml:74-75` (`assets: - .env`), `lib/main.dart:22` (`dotenv.load(fileName: '.env')`).
  - Inspeksi `app-release.apk` baseline menampilkan entri `assets/flutter_assets/.env` (`Length: 107`).
  - `lib/ai/ai_service.dart:247` (`Uri.parse('$endpoint?key=${apiKey.trim()}')`).
- **Dampak:** Siapa pun yang mengekstrak APK dapat membaca isi `.env` dalam hitungan detik; kunci pada query URL berisiko tercatat di proxy log atau pesan error HTTP.
- **Kemungkinan:** Tinggi.
- **Severity:** **Tinggi**
- **Mitigasi:**
  1. Menghapus `- .env` dan dependensi `flutter_dotenv` dari `pubspec.yaml`, `lib/main.dart`, dan `lib/ai/ai_service.dart`.
  2. Menambahkan [`lib/data/security/app_config.dart`](../../05-week-5-local-storage-offline-first/lib/data/security/app_config.dart) untuk konfigurasi eksplisit berbasis `--dart-define` (`API_BASE_URL`, `GEMINI_MODEL`, `ENABLE_BETA_DIAGNOSTICS`).
  3. Memindahkan pengiriman Gemini API key ke header HTTP `x-goog-api-key` dan menyediakan dialog input aman (`obscureText: true`) di `SettingsTab` yang menyimpan kunci ke `SecretStore` (`FlutterSecureStorage`).
- **Verifikasi Sesudah Hardening:**
  - Inspeksi ulang `app-release.apk` hasil build baru: `APK .env asset count: 0` (lihat `screenshots/terminal_build_hardening.png`).
  - Unit test di `test/ai_chat_test.dart` dan `test/security_test.dart` memverifikasi `calledUri?.queryParameters.containsKey('key')` bernilai `false` dan `headers['x-goog-api-key']` berisi kunci yang tersimpan.
- **Status:** **Diperbaiki**

---

### `SEC-002` — Konfigurasi Android Manifest & Network Security Config Belum Diperketat
- **Kategori OWASP:** `M8: Security Misconfiguration`, `M5: Insecure Communication`
- **Temuan:** `AndroidManifest.xml` belum menetapkan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, maupun `android:networkSecurityConfig`.
- **Bukti:** `android/app/src/main/AndroidManifest.xml:2-5` pada versi baseline tidak memiliki atribut proteksi backup maupun kebijakan TLS Android.
- **Dampak:** Backup Android (`adb backup` / cloud backup) berpotensi mengekspor SQLite `week5_offline.db` dan `SharedPreferences`; lalu lintas HTTP cleartext atau CA tambahan pengguna tidak dibatasi pada level OS.
- **Kemungkinan:** Sedang.
- **Severity:** **Tinggi**
- **Mitigasi:**
  1. Membuat [`android/app/src/main/res/xml/network_security_config.xml`](../../05-week-5-local-storage-offline-first/android/app/src/main/res/xml/network_security_config.xml) dengan `cleartextTrafficPermitted="false"` dan hanya mempercayai sertifikat sistem (`<certificates src="system" />`).
  2. Menambahkan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, dan `android:networkSecurityConfig="@xml/network_security_config"` pada [`AndroidManifest.xml`](../../05-week-5-local-storage-offline-first/android/app/src/main/AndroidManifest.xml).
- **Verifikasi Sesudah Hardening:**
  - Build release APK (`flutter build apk --release --obfuscate --split-debug-info=build/symbols`) lulus dan terpasang bersih di `emulator-5554`.
- **Status:** **Diperbaiki**

---

### `SEC-003` — Simulasi Crash Beta Terbuka di Build Rilis & Build Belum Ter-obfuscate / Minified
- **Kategori OWASP:** `M7: Insufficient Binary Protections`, `M8: Security Misconfiguration`
- **Temuan:** Tombol diagnostik (`Simulasi Crash Fatal`, `Kirim Non-Fatal Error`, `Kirim Event Analytics`) di `SettingsTab` tampil di build rilis (temuan `F-02` dari Week 14), dan build rilis belum memakai R8 `isMinifyEnabled` maupun `--obfuscate --split-debug-info`.
- **Bukti:** `lib/main.dart:525-568` & `android/app/build.gradle.kts:32-38` pada versi `1.2.0+3`.
- **Dampak:** Pengguna akhir dapat memicu crash aplikasi secara sengaja pada build rilis, dan simbol kode Java/Kotlin serta Dart lebih mudah dibaca saat dekompilasi.
- **Kemungkinan:** Tinggi (untuk menu diagnostik yang terlihat di UI).
- **Severity:** **Tinggi**
- **Mitigasi:**
  1. Membatasi tampilan tombol diagnostik beta pada `SettingsTab` menggunakan `showBetaDiagnostics ?? (kDebugMode || AppConfig.enableBetaDiagnostics)` (`--dart-define=ENABLE_BETA_DIAGNOSTICS=false` secara default di rilis).
  2. Mengaktifkan `isMinifyEnabled = true`, `isShrinkResources = true`, dan [`android/app/proguard-rules.pro`](../../05-week-5-local-storage-offline-first/android/app/proguard-rules.pro) di [`android/app/build.gradle.kts`](../../05-week-5-local-storage-offline-first/android/app/build.gradle.kts).
  3. Membangun rilis dengan `flutter build apk --release --obfuscate --split-debug-info=build/symbols`.
- **Verifikasi Sesudah Hardening:**
  - Negative widget test di `test/security_test.dart` memverifikasi `SettingsTab(showBetaDiagnostics: false)` menyembunyikan seluruh tile diagnostik/crash.
  - Verifikasi langsung pada APK rilis di `emulator-5554` via `uiautomator dump`: daftar Pengaturan berhenti setelah `Versi Beta (1.2.1+4)` tanpa tombol simulasi crash.
  - Folder `build/symbols/` menghasilkan 3 berkas simbol (`app.android-arm.symbols`, `app.android-arm64.symbols`, `app.android-x64.symbols`) dan ukuran APK menyusut dari `52.2 MB` menjadi `49.2 MB`.
- **Status:** **Diperbaiki**

---

### `SEC-004` — Validasi HTTPS, Dukungan Certificate Pinning, & Sanitasi Error UI
- **Kategori OWASP:** `M5: Insecure Communication`, `M4: Insufficient Input/Output Validation`
- **Temuan:** `dioProvider` memakai `Dio()` standar tanpa pemeriksaan skema HTTPS pada `baseUrl` dan tanpa penolakan eksplisit `badCertificateCallback => false`; pesan error mentah (`postsState.error`, `$error`) ditampilkan langsung di UI.
- **Bukti:** `lib/data/providers.dart:24-37`, `lib/main.dart:153,239` pada versi baseline.
- **Dampak:** Salah konfigurasi `API_BASE_URL` menjadi `http://` dapat lolos diam-diam, dan error jaringan yang memuat query token/header berisiko tercetak di layar pengguna.
- **Kemungkinan:** Sedang.
- **Severity:** **Sedang**
- **Mitigasi:**
  1. Membuat [`lib/data/security/secure_http.dart`](../../05-week-5-local-storage-offline-first/lib/data/security/secure_http.dart) berisi `buildPinnedDio` (memanggil `AppConfig.requireHttpsUri(baseUrl)`, mendukung `SecurityContext(withTrustedRoots: false)..setTrustedCertificatesBytes(pinnedCaBytes)` untuk backend yang dikendalikan sendiri, serta mengunci `client.badCertificateCallback = (_, _, _) => false;`).
  2. Menambahkan `sanitizeErrorForUi(error)` dan menerapkannya pada `PostsTab` serta `NotesTab._addNote` di `lib/main.dart`.
- **Verifikasi Sesudah Hardening:**
  - Unit test di `test/security_test.dart` membuktikan `http://...`, `file:///...`, dan `buildPinnedDio(baseUrl: 'http://...')` melempar `ArgumentError`.
  - Widget test di `test/security_test.dart` memverifikasi `PostsTab` menyamarkan `Bearer secret-jwt-token-xyz` menjadi `Bearer [REDACTED_TOKEN]`.
- **Status:** **Diperbaiki** *(Catatan: live pinning CA pihak ketiga untuk `jsonplaceholder.typicode.com` & Gemini tidak dipaksakan demi menghindari outage rotasi sertifikat — lihat `risk-register.md`)*

---

### `SEC-005` — Abstraksi Secure Storage & Isolasi Namespace Keystore
- **Kategori OWASP:** `M9: Insecure Data Storage`
- **Temuan:** `AiService` menggunakan `const FlutterSecureStorage()` secara langsung tanpa abstraksi yang mudah diganti saat pengujian dan tanpa konfigurasi `AndroidOptions` yang membatasi migrasi backup.
- **Bukti:** `lib/ai/ai_service.dart:84` pada versi baseline.
- **Dampak:** Pengujian isolasi kredensial bergantung pada subclass `FlutterSecureStorage`, dan namespace penyimpanan tidak terisolasi eksplisit.
- **Kemungkinan:** Rendah–Sedang.
- **Severity:** **Sedang**
- **Mitigasi:**
  1. Membuat [`lib/data/security/secret_store.dart`](../../05-week-5-local-storage-offline-first/lib/data/security/secret_store.dart) dengan kontrak `abstract interface class SecretStore`, `SecureSecretStore` (memakai `AndroidOptions(storageNamespace: 'week5_secure_store', migrateWithBackup: false, resetOnError: true)` sesuai API `flutter_secure_storage 11.2.0`), dan `FakeSecretStore` untuk test.
  2. Mengintegrasikan `secretStoreProvider` ke `lib/data/providers.dart` dan `AiService`.
- **Verifikasi Sesudah Hardening:**
  - Uji dinamis `adb shell run-as com.example.week5_app` pada build debug menunjukkan `FlutterSharedPreferences.xml` hanya berisi `flutter.last_opened_at` dan `flutter.dark_mode`, sedangkan `week5_secure_store.xml` berisi ciphertext terenkripsi AES-GCM (`screenshots/terminal_adb_shared_prefs.png`).
  - Unit & widget test `FakeSecretStore` pada `test/security_test.dart` lulus seluruhnya.
- **Status:** **Diperbaiki**

---

### `SEC-006` — Kontrol Privasi Layar (`FLAG_SECURE`), Perluasan Redaksi Log, & Hapus Data Lokal
- **Kategori OWASP:** `M6: Inadequate Privacy Controls`
- **Temuan:** Build rilis tidak memasang `FLAG_SECURE` terhadap cuplikan task-switcher/screenshot; `sanitizeLogForAi` belum menyamarkan header `x-goog-api-key`, kunci `sk-...`, atau NIK 16-digit; serta belum ada kontrol di Pengaturan bagi pengguna untuk menghapus kunci API dan cache jaringan.
- **Bukti:** `android/app/src/main/kotlin/com/example/week5_app/MainActivity.kt` hanya berisi `FlutterActivity()` kosong; `lib/data/telemetry.dart:151-186` belum mencakup `x-goog-api-key` dan `sk-...`.
- **Dampak:** Kebocoran tampilan data sensitif melalui preview recent-apps/screenshot pada build rilis, serta sisa pola sensitif pada log triage.
- **Kemungkinan:** Sedang.
- **Severity:** **Sedang**
- **Mitigasi:**
  1. Mengaktifkan `WindowManager.LayoutParams.FLAG_SECURE` di [`MainActivity.kt`](../../05-week-5-local-storage-offline-first/android/app/src/main/kotlin/com/example/week5_app/MainActivity.kt) ketika `(applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) == 0` (build rilis/non-debug).
  2. Memperluas `sanitizeLogForAi` dan menambahkan `logDebugRedacted` (`if (kDebugMode)`) di [`lib/data/telemetry.dart`](../../05-week-5-local-storage-offline-first/lib/data/telemetry.dart).
  3. Menambahkan aksi **Hapus Kunci AI & Cache Jaringan** (`clear_security_data_tile`) pada `SettingsTab`.
- **Verifikasi Sesudah Hardening:**
  - `adb shell screencap -p /sdcard/release_test.png` pada APK rilis yang berjalan di `emulator-5554` menghasilkan berkas `0 bytes` (diblokir oleh `FLAG_SECURE`).
  - Unit test di `test/security_test.dart` memverifikasi redaksi `x-goog-api-key`, `sk-...`, NIK 16-digit, dan email; widget test memverifikasi tombol hapus mengosongkan `SecretStore`.
- **Status:** **Diperbaiki**

---

### `SEC-007` — Dependensi Usang pada `pubspec.lock` (Supply Chain)
- **Kategori OWASP:** `M2: Inadequate Supply Chain Security`
- **Temuan:** `flutter pub outdated` melaporkan 26 dependensi terkunci di `pubspec.lock` memiliki versi lebih baru (2 di antaranya tertahan constraint mayor: `cupertino_icons 1.0.9 -> 2.0.0`, `go_router 16.3.0 -> 18.2.0`).
- **Bukti:** Output perintah `flutter pub outdated` pada `05-week-5-local-storage-offline-first`.
- **Dampak:** Potensi tertinggal perbaikan bug atau patch keamanan minor pada dependensi transitif/langsung bila tidak diaudit berkala.
- **Kemungkinan:** Rendah.
- **Severity:** **Rendah**
- **Mitigasi & Keputusan:** Menghapus `flutter_dotenv` yang tidak lagi diperlukan; mempertahankan versi `pubspec.lock` yang stabil untuk rilis `1.2.1+4` agar tidak memicu breaking change menjelang evaluasi akhir, disertai jadwal audit dependensi di CI (`docs/risk-register.md`).
- **Status:** **Diterima (dengan rencana pemantauan)**

---

## 3. AI Challenge: Review Keamanan dengan Verifikasi

### A. Prompt & Kode yang Disamarkan (Redacted)
```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter (week5_offline_notes), integrasi Gemini REST API, Dio, SharedPreferences, FlutterSecureStorage, Firebase Crashlytics/Analytics.
Tugas: petakan potongan kode berikut ke OWASP Mobile Top 10 (2024).
Untuk setiap temuan, berikan: kategori, alasan, dampak, bukti yang perlu diperiksa,
dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang API atau perilaku paket.

Kode (sudah disamarkan):
1) pubspec.yaml:
   assets:
     - .env
2) ai_service.dart:
   AiService({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();
   final endpoint = 'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent';
   await _client.post(Uri.parse('$endpoint?key=[REDACTED_KEY]'), ...);
3) providers.dart:
   final dio = Dio(BaseOptions(baseUrl: 'https://[PUBLIC_API_HOST]'));
4) AndroidManifest.xml:
   <application android:label="week5_app" android:name="${applicationName}"> ...
5) main.dart:
   ListTile(key: const Key('trigger_fatal_crash_tile'), onTap: () => _confirmTestCrash(context, ref))
```

### B. Hipotesis Temuan AI & Hasil Verifikasi Manual

| No | Hipotesis / Saran AI | Kategori OWASP | Verifikasi Manual (Checklist) | Keputusan Akhir |
| :---: | :--- | :---: | :--- | :---: |
| **1** | Hapus `.env` dari `pubspec.yaml` assets dan pindahkan API key dari query `?key=` ke header `x-goog-api-key`. | M1, M8 | Terbukti nyata: `app-release.apk` baseline memuat `assets/flutter_assets/.env` (`107 bytes`). Gemini REST API mendukung header `x-goog-api-key`. | **Diterima & Diterapkan (`SEC-001`)** |
| **2** | Tambahkan `AndroidOptions(encryptedSharedPreferences: true)` pada `FlutterSecureStorage`. | M9 | **False / Outdated API!** Pemeriksaan langsung kode sumber `flutter_secure_storage-11.2.0/lib/options/android_options.dart` membuktikan parameter `encryptedSharedPreferences` **sudah dihapus** di v11; opsi yang valid adalah `AndroidOptions(storageNamespace: 'week5_secure_store', migrateWithBackup: false, resetOnError: true)` dengan default `RSA_ECB_OAEPwithSHA_256andMGF1Padding` + `AES_GCM_NoPadding`. | **Ditolak (Dikoreksi sesuai API v11.2.0)** |
| **3** | Pasang certificate pinning dengan menyematkan sertifikat leaf/CA milik `jsonplaceholder.typicode.com` dan `generativelanguage.googleapis.com` ke aset aplikasi. | M5 | **Risiko baru!** Kedua domain adalah layanan pihak ketiga yang rotasi sertifikatnya di luar kendali pengembang. Jika di-pin keras, aplikasi akan gagal total saat CA/sertifikat Google atau Cloudflare berubah. | **Ditolak (Diganti helper `buildPinnedDio` + `badCertificateCallback => false` + `network_security_config.xml`)** |
| **4** | Nonaktifkan backup Android (`android:allowBackup="false"`), blokir cleartext HTTP, dan sembunyikan tombol crash simulasi pada build rilis (`--dart-define`). | M7, M8 | Terbukti nyata pada `AndroidManifest.xml` dan `SettingsTab` (`F-02` Week 14). Tidak menimbulkan regresi saat dites. | **Diterima & Diterapkan (`SEC-002`, `SEC-003`)** |
| **5** | Gunakan `FLAG_SECURE` di `MainActivity.kt` dan samarkan error jaringan yang tampil di UI. | M6, M4 | Valid, namun jika `FLAG_SECURE` aktif di debug build maka QA screenshot terblokir. Solusi: aktifkan `FLAG_SECURE` khusus saat `(applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) == 0`. | **Diterima dengan Penyesuaian (`SEC-006`)** |

### C. Ringkasan Refactoring Challenge
- **Temuan Prioritas Tinggi yang Di-refactor:** `SEC-001` (penghapusan `.env` asset & migrasi ke `SecretStore` + `x-goog-api-key`) dan `SEC-003` (gating `showBetaDiagnostics` + R8 + `--obfuscate --split-debug-info`).
- **Bukti Verifikasi:** `test/security_test.dart` (`11` test unit, widget, dan negatif baru), `test/ai_chat_test.dart`, `test/telemetry_test.dart` — total **`45/45` test lulus**, `flutter analyze --fatal-infos` **`No issues found!`**, serta APK rilis terverifikasi bebas `.env` (`APK .env asset count: 0`).
