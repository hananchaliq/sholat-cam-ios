# SholatCam iOS

Native **SwiftUI (iOS 17+)** companion app untuk **SholatCam** (`https://sholat.naan.my.id`) — dibangun dengan desain **60 · 30 · 10**, animasi spring 120Hz, kamera `AVFoundation` + watermark GPS Map Camera HD, Face ID + PIN yang bisa diganti di Pengaturan, dan sinkronisasi penuh ke 8 tab Google Docs.

## Fitur Utama

- **Keamanan Native iOS (Face ID → PIN)**:
  - Saat aplikasi dibuka, **Face ID / Touch ID** berjalan otomatis sebagai default (mengikuti jumlah percobaan bawaan iOS Apple), lalu otomatis bergeser halus ke **PIN Keypad iOS** jika gagal / dibatalkan / tidak tersedia.
  - PIN default: `10101` — disimpan aman di **iOS Keychain** dan **bisa diganti kapan saja di Pengaturan → Keamanan**.
- **Jadwal Ibadah & 8 Tab Google Docs**:
  - Architectural Timepiece Hero dengan countdown real-time per detik (`TimelineView`), bar progres 5 segmen Sholat Wajib, 3 chip Sunnah (`Dhuha`, `Mengaji`, `Tahajjud`), pita kalender 7 hari, dan sinkronisasi langsung ke 8 tab Google Docs (`SUBUH`, `DHUHUR&JUMAT`, `ASHAR`, `MAGRIB`, `ISYA`, `DHUHA`, `MENGAJI`, `TAHAJJUD`).
  - **Notifikasi Adzan Lokal Asli (`UNUserNotificationCenter`)**: berjalan offline di iPhone tanpa perlu Apple Push berbayar.
- **Kamera GPS Native + Panel Waktu Real-time**:
  - Kamera `AVFoundation` (`0.5x–3x`, tap-to-focus, rasio `1:1 / 3:4 / 9:16`, kompresi otomatis `≤ 1 MB`) dengan live watermark Liquid Glass GPS Map Camera + peta satelit Esri.
  - **Panel Waktu Kamera Real-time** di bagian bawah: default **Sinkron Waktu HP (ON)**, bisa dimatikan untuk mengatur tanggal & jam custom yang terus berjalan real-time (`-5m / -1m / +1m / +5m`), plus edit **Catatan Watermark** langsung yang ikut tercetak pada foto & halaman Kirim.
- **Galeri Batch & AI Gemini OCR**:
  - Multi-import foto dari Galeri iPhone (`PhotosPicker`), baca EXIF native (`ImageIO`), analisis watermark 24 jam via AI Gemini, filter duplikat terhadap Google Docs, edit/hapus 1 per 1, dan kirim massal urut tanggal lama → baru.
- **4 Tema 60 · 30 · 10**:
  - `Nocturne Gold`, `Porcelain Cobalt`, `Obsidian Bronze`, dan `Stone Teal`.

## Instalasi `.ipa` ke iPhone

1. Buka tab **Actions** (atau **Releases**) di repository GitHub ini dan unduh **`SholatCam-unsigned.ipa`**.
2. Instal ke iPhone menggunakan **SideStore**, **AltStore**, **Sideloadly**, **LiveContainer**, atau penandatangan sertifikat P12 favoritmu.
3. Tidak ada secret/API key yang tersimpan di dalam `.ipa` — seluruh komunikasi Google Docs & Gemini diproses aman melalui endpoint HTTPS `https://sholat.naan.my.id/api/*`.
