# Risk Register & Residual Risk — Offline First Notes (`v1.2.1+4`)

Dokumen ini mencatat status seluruh risiko setelah proses *hardening* Minggu 15 beserta risiko sisa (*residual risk*) dan keputusan penerimaannya (*risk acceptance*).

---

## 1. Ringkasan Status Risiko

| Risk ID | Terkait Temuan | Deskripsi Risiko | Kontrol yang Diterapkan | Likelihood Pasca-Kontrol | Impact | Residual Risk | Status |
| :---: | :---: | :--- | :--- | :---: | :---: | :---: | :---: |
| **RISK-01** | `SEC-001` | Kebocoran `GEMINI_API_KEY` dari dalam APK atau URL query log. | Penghapusan `.env` & `flutter_dotenv`; penyimpanan di `SecureSecretStore` (Android Keystore AES-GCM); pengiriman via header `x-goog-api-key`. | Sangat Rendah | Tinggi | **Rendah** | **Mitigated** |
| **RISK-02** | `SEC-002` | Ekstraksi data aplikasi via backup ADB/cloud dan lalu lintas HTTP tidak terenkripsi. | `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, `network_security_config.xml` (`cleartextTrafficPermitted="false"`, system CA only). | Rendah | Tinggi | **Rendah** | **Mitigated** |
| **RISK-03** | `SEC-003` | Penyalahgunaan menu crash uji di rilis & kemudahan analisis balik biner APK. | Gate `showBetaDiagnostics` (`false` di rilis), R8 `isMinifyEnabled` + `isShrinkResources`, `--obfuscate --split-debug-info=build/symbols`. | Rendah | Sedang | **Rendah** | **Mitigated** |
| **RISK-04** | `SEC-004` | Koneksi ke endpoint HTTP salah konfigurasi atau kebocoran token pada UI error. | `AppConfig.requireHttpsUri`, `buildPinnedDio` (`badCertificateCallback => false`), `sanitizeErrorForUi`. | Sangat Rendah | Sedang | **Rendah** | **Mitigated** |
| **RISK-05** | `SEC-005`, `SEC-006` | Kebocoran layar di task-switcher rilis, prompt berisi PII ke AI, atau log triage tidak tersamarkan. | `FLAG_SECURE` di `MainActivity.kt` (build non-debug), `AiService.containsSensitiveData`, perluasan `sanitizeLogForAi`, tombol `Hapus Kunci AI & Cache Jaringan`. | Rendah | Sedang | **Rendah** | **Mitigated** |

---

## 2. Risiko Sisa yang Diterima Secara Terdokumentasi (*Accepted Residual Risks*)

| Residual ID | Risiko Sisa | Alasan / Justifikasi Eksplisit | Syarat & Rencana Peninjauan Ulang | Pemilik |
| :---: | :--- | :--- | :--- | :--- |
| **RES-01** | **Release Signing Masih Memakai Debug Keystore (`build.gradle.kts`)** | Proyek ini masih berada pada tahap portofolio akademik / internal beta dan belum didaftarkan ke Google Play Console berbayar. Menyimpan keystore produksi di repositori lokal tanpa secret vault CI justru berisiko membocorkan private key penandatanganan. | Wajib diganti ke upload keystore produksi (`.jks`) yang disimpan di GitHub Actions Secrets (`ANDROID_KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`) sebelum distribusi Play Store / publik. | Release Maintainer |
| **RES-02** | **Database SQLite Lokal (`week5_offline.db`) Tidak Dienkripsi Penuh (Tanpa SQLCipher)** | Data yang disimpan hanya berupa catatan belajar pribadi tanpa kredensial, token, atau data finansial/kesehatan. Menambahkan SQLCipher berimplikasi pada penambahan ukuran biner native (`~4–6 MB`), kompleksitas manajemen kunci dekripsi offline, serta risiko kehilangan data saat migrasi skema. Risiko akses dari aplikasi lain sudah ditekan dengan sandbox OS Android + `android:allowBackup="false"`, sedangkan kredensial AI dipisahkan ke Android Keystore (`SecureSecretStore`). | Apabila aplikasi berkembang untuk menyimpan data akademik/pribadi terklasifikasi *Terbatas* (mis. transkrip nilai atau rekam medis), migrasi tabel sensitif ke penyimpanan terenkripsi atau SQLCipher dengan kunci dari Keystore. | Mobile Developer |
| **RES-03** | **Certificate Pinning Tidak Dipaksakan pada Domain Pihak Ketiga (`jsonplaceholder.typicode.com` & `generativelanguage.googleapis.com`)** | Aplikasi tidak mengendalikan rotasi sertifikat/CA milik layanan pihak ketiga publik. Memasang pin statis pada domain eksternal berisiko menyebabkan kegagalan koneksi permanen (*denial of service*) ketika sertifikat diperbarui. Infrastruktur pinning (`buildPinnedDio`) sudah disiapkan agar dapat langsung diaktifkan begitu aplikasi memiliki backend internal yang dikendalikan sendiri (dengan minimal 1 *backup pin*). | Aktifkan `pinnedCaBytes` pada `buildPinnedDio` dan siapkan prosedur rotasi CA + *backup pin* saat backend kampus/internal mulai digunakan. | Mobile & Backend Engineer |
| **RES-04** | **26 Paket Terkunci pada Versi Sebelumnya di `pubspec.lock` (`SEC-007`)** | Pembaruan mayor langsung (seperti `go_router 16 -> 18` atau `cupertino_icons 1 -> 2`) menjelang akhir proyek berisiko memunculkan *breaking changes* pada navigasi dan UI tanpa manfaat keamanan mendesak untuk skenario saat ini. | Jalankan `flutter pub outdated` secara berkala di pipeline CI dan lakukan pembaruan minor/patch bertahap pada sprint berikutnya dengan regresi penuh (`flutter test`). | Maintainer |
