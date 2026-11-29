# Week 13 - CI/CD dan Otomatisasi (`Flutter CI`)

## Deskripsi
Praktikum Minggu 13 menerapkan pipeline **Continuous Integration / Continuous Delivery (CI/CD)** menggunakan **GitHub Actions** pada proyek Flutter **Offline-First Notes + AI Note Assistant** ([05-week-5-local-storage-offline-first](../05-week-5-local-storage-offline-first)).

Tujuan utama pipeline ini adalah memastikan setiap `push` ke branch `main` maupun `pull_request` ke `main` secara otomatis menjalankan pemeriksaan format, analisis statis, pengujian unit/widget beserta *coverage*, serta membangun artefak rilis Android (`app-release.apk` dan `app-release.aab`) yang dapat diunduh dan ditinjau dari tab **Actions**.

---

## Implementasi Workflow CI/CD

- **Workflow Aktif (Root Repository):** [`.github/workflows/flutter-ci.yml`](../.github/workflows/flutter-ci.yml)
- **Salinan Dokumentasi Week 13:** [`.github/workflows/flutter-ci.yml`](.github/workflows/flutter-ci.yml)

### Konfigurasi & Tahapan Pipeline (`test-and-build`)
Workflow `Flutter CI` berjalan di runner `ubuntu-latest` dengan `permissions: contents: read`, `concurrency` per workflow + ref (`cancel-in-progress: true`), dan `working-directory: ./05-week-5-local-storage-offline-first`:

1. **Checkout & Setup Environment**
   - `actions/checkout@v4` mengambil source code repository.
   - `actions/setup-java@v4` (`temurin`, Java `21`) menyiapkan JDK untuk Gradle `9.3.1` / AGP `9.1.0`.
   - `subosito/flutter-action@v2` (`flutter-version: '3.47.5'`, `channel: stable`, `cache: true`) memastikan versi Flutter pada CI identik dengan environment pengembangan lokal.
2. **Penyiapan Konfigurasi Non-Rahasia**
   - Menyalin `.env.example` menjadi `.env` jika file `.env` tidak tersedia (karena `.env` masuk `.gitignore` sementara `pubspec.yaml` mendaftarkan `.env` di bagian `assets`).
3. **Quality Gates (Pemeriksaan Kualitas)**
   - `flutter pub get` — mengunduh dependensi sesuai `pubspec.lock`.
   - `dart format --output=none --set-exit-if-changed .` — memastikan seluruh file Dart terformat rapi.
   - `flutter analyze --fatal-infos` — memastikan tidak ada error, warning, maupun info lint.
   - `flutter test --coverage` — menjalankan seluruh unit & widget test dan menghasilkan laporan cakupan.
4. **Build Artefak Rilis & Upload**
   - `flutter build apk --release` — menghasilkan `build/app/outputs/flutter-apk/app-release.apk`.
   - `flutter build appbundle --release` — menghasilkan `build/app/outputs/bundle/release/app-release.aab`.
   - `actions/upload-artifact@v4` — mengunggah kedua berkas dalam artefak bernama `android-builds` (`if-no-files-found: error`, `retention-days: 7`).

---

## Bukti Hasil Pipeline, Build, dan Commit

### 1. Pemeriksaan Lokal (`05-week-5-local-storage-offline-first`)
Sebelum dan sesudah penyelarasan format (8 berkas Dart dirapikan dengan `dart format`), seluruh perintah berikut dijalankan dan lulus di lokal:

| Pemeriksaan | Perintah | Hasil Lokal |
| :--- | :--- | :--- |
| **Format** | `dart format --output=none --set-exit-if-changed lib test integration_test` | `Formatted 27 files (0 changed) in 0.14 seconds.` |
| **Static Analysis** | `flutter analyze --fatal-infos` | `No issues found! (ran in 38.4s)` |
| **Unit & Widget Test** | `flutter test --coverage` | `00:03 +31: All tests passed!` |
| **Build APK Rilis** | `flutter build apk --release` | `Built build\app\outputs\flutter-apk\app-release.apk (50.9MB)` |
| **Build AAB Rilis** | `flutter build appbundle --release` | `Built build\app\outputs\bundle\release\app-release.aab (49.9MB)` |

### 2. Eksekusi GitHub Actions & Riwayat Commit

| Commit | Workflow Run | Status | Catatan Evaluasi |
| :--- | :--- | :---: | :--- |
| [`b9c7094`](https://github.com/Xskyis/244107020001-mobile-course/commit/b9c70944e1683877dc32777b67ab70ce1692be8b) | [`46281464416`](https://github.com/Xskyis/244107020001-mobile-course/actions/runs/46281464416) | Failure | `dart format` lulus, namun `flutter analyze --fatal-infos` gagal karena runner mengunduh Flutter `3.50.1` (Dart `3.14.0`) sementara proyek dikembangkan pada `3.47.5` (Dart `3.13.4`). |
| [`e6818e7`](https://github.com/Xskyis/244107020001-mobile-course/commit/e6818e7426188e60a333c2f5eb2f11652fe95929) | [`46281736972`](https://github.com/Xskyis/244107020001-mobile-course/actions/runs/46281736972) | **Success** | Setelah mematok `flutter-version: '3.47.5'`, seluruh step (`pub get`, `dart format`, `flutter analyze --fatal-infos`, `flutter test --coverage`, `build apk`, `build appbundle`, `upload-artifact`) **berhasil** dan mengunggah artefak **`android-builds` (`73.2 MB`)**. |

---

## Versioning & Rencana Versi Berikutnya

- **Versi Saat Ini:** `1.1.0+2` pada [`05-week-5-local-storage-offline-first/pubspec.yaml`](../05-week-5-local-storage-offline-first/pubspec.yaml) (naik dari `1.0.0+1` — kenaikan **minor** untuk menandai kelengkapan fitur pencarian, integrasi AI, optimasi performa, QA test suite, dan otomasi CI/CD serta kenaikan `build number` menjadi `2`).
- **Versi Berikutnya yang Direncanakan:**
  - `1.1.1+3` untuk rilis *patch* perbaikan konfigurasi *release signing* atau perbaikan bug minor.
  - `1.2.0+3` (atau `+4`) jika terdapat penambahan fitur baru yang kompatibel ke belakang.
- **Keterlacakan Rilis:** Setiap kandidat rilis ditandai dengan Git tag semantik (misalnya `v1.1.0`) pada commit yang telah lulus workflow `Flutter CI` (seperti commit `e6818e7` / commit dokumentasi final).

---

## Secrets & Risiko Keamanan yang Masih Perlu Ditangani

1. **Release Signing Masih Menggunakan Debug Keystore**
   - Pada [`android/app/build.gradle.kts`](../05-week-5-local-storage-offline-first/android/app/build.gradle.kts), blok `buildTypes.release` masih memakai `signingConfig = signingConfigs.getByName("debug")`.
   - **Mitigasi yang diperlukan:** Buat upload keystore produksi (`.jks`), simpan di **GitHub Actions Secrets** (`ANDROID_KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`), dan hanya decode/injeksikan keystore pada workflow rilis khusus (`push` tag atau `workflow_dispatch` yang dilindungi), **bukan** pada workflow `pull_request`.
2. **Asset `.env` di Bundle Aplikasi**
   - `pubspec.yaml` memuat `.env` sebagai *asset*. Pada CI, file dibuat dari `.env.example` (placeholder non-rahasia). Namun jika di lokal atau environment rilis diisi `GEMINI_API_KEY` asli, nilai di `.env` maupun `--dart-define` tetap dapat diekstrak dari APK/AAB oleh pengguna.
   - **Mitigasi yang diperlukan:** Gunakan input key per pengguna di *secure storage* (`FlutterSecureStorage`) sebagaimana diterapkan di aplikasi, atau alihkan pemanggilan AI melalui *backend proxy* untuk produksi.
3. **Perlindungan Branch & Pull Request Fork**
   - Pastikan aturan *Branch Protection* pada `main` mewajibkan status check `test-and-build` lulus sebelum merge, dan pertahankan izin minimum (`permissions: contents: read`).

---

## Dokumentasi Screenshot

### 1. Terminal — `dart format`, `flutter analyze --fatal-infos`, & `flutter test --coverage`
![Terminal Flutter Analyze dan Test](screenshots/terminal_analyze_test.png)

### 2. Terminal — `flutter build apk --release` & `flutter build appbundle --release`
![Terminal Flutter Build APK dan AAB](screenshots/terminal_build_apk_aab.png)

### 3. GitHub Actions — Hasil Workflow Run `Flutter CI` (`46281736972`)
![GitHub Actions Workflow Run Success](screenshots/github_actions_run.png)

### 4. GitHub Actions — Artefak `android-builds` (APK & AAB)
![GitHub Actions Artifacts android-builds](screenshots/github_actions_artifacts.png)

---

## Refleksi

1. **Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?**
   - Di lokal, `dart format --output=none --set-exit-if-changed` mendeteksi 8 file Dart yang belum mengikuti format standar Dart sehingga langsung dirapikan sebelum commit.
   - Di GitHub Actions, run pertama (`46281464416`) mendeteksi perbedaan hasil `flutter analyze --fatal-infos` akibat perbedaan versi Flutter SDK (`3.50.1` di runner vs `3.47.5` di lokal) serta mengingatkan bahwa file yang terabaikan oleh `.gitignore` (`android/`, `.env`) dapat menggagalkan build CI jika tidak dikelola secara eksplisit.
2. **Informasi apa yang Anda butuhkan untuk menyelidiki build yang gagal?**
   - Commit SHA yang memicu run (`b9c7094`, `e6818e7`), versi Flutter/Dart & JDK yang terpasang di step setup, pesan error persis pada step yang gagal (`flutter analyze --fatal-infos`), serta riwayat perubahan konfigurasi (`pubspec.yaml`, `.gitignore`, `build.gradle.kts`).
3. **Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum rilis?**
   - Peninjauan *release signing* dengan keystore produksi, verifikasi tidak adanya kredensial rahasia di aset `.env`, pengujian manual APK/AAB hasil unduhan artefak `android-builds` pada perangkat Android nyata, serta persetujuan *code review* sebelum membuat tag rilis atau mengunggah AAB ke Google Play Console.
