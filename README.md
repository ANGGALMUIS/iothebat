# DripOMeter Mobile

Aplikasi Flutter untuk memantau infus lewat Firebase Realtime Database.
Estimasi waktu habis infus (ETA) dihitung **di dalam aplikasi** dari model
yang dibundel sebagai asset; aplikasi tidak memanggil API prediksi.

## Menjalankan aplikasi

    flutter pub get
    flutter run

Perintah biasa menghubungkan aplikasi ke Firebase yang dikonfigurasi pada
`.env` dan `firebase_options.dart`. Untuk kembali dari Emulator ke Firebase
asli, hentikan Emulator lalu jalankan tanpa
`--dart-define=FIREBASE_DATABASE_EMULATOR_HOST=...` dan tanpa `adb reverse`.
Pastikan `FIREBASE_DATABASE_URL` di `.env` menunjuk ke Realtime Database
produksi.

## Model ETA on-device

Model ETA dibundel di `assets/model/model_eta.json` dan diproses langsung
oleh aplikasi. Prediksi tidak memerlukan API model atau proses backend
terpisah. Model memakai enam fitur; baseline fisik menjadi offset, sehingga
`ETA = baseline + koreksi`. Model saat ini dilatih menggunakan data
**simulasi**; akurasinya pada alat sungguhan belum tervalidasi. Tes otomatis
menjaga hasil ETA untuk skenario demo tetap konsisten.

## Alur data ETA

1. Firebase `infusion/monitoring` dan `infusion/history` dibaca aplikasi.
2. `EtaLokalService` merapikan history, menghitung fitur, lalu menjalankan
   model dari asset langsung di Dart.
3. `EtaBackgroundService` menghitung ETA tiap 30 detik, mencatat log, dan
   menulis ambang notifikasi ke `infusion/pengaturan/lead_time_menit`.
4. Jika `infusion/history` kosong atau lebih pendek, `EtaBackgroundService`
   menyusun history lokal sendiri dari `infusion/monitoring` tiap 2 detik
   (`ir_volume_ml = drop_count / drop_factor`, `weight_volume_ml` dari
   `weight` dikurangi tara model). Riwayat lokal ini hanya ada di memori
   aplikasi dan mulai dihitung ulang saat aplikasi dibuka.
5. Hasil terbaru dipublikasikan lewat `ValueNotifier`, sehingga layar detail
   ikut diperbarui tanpa permintaan jaringan tambahan.

Bila data belum cukup (minimal sekitar 90 detik history) atau aliran berhenti,
status `belum_cukup_data` / `aliran_berhenti` ditampilkan tanpa angka rekaan.
Data sensor, akun, dan event dibaca dari Firebase. Model ETA dan asset model
berjalan lokal; ambang ETA disimpan di preferensi lokal dan disalin ke Firebase.

Agar ETA muncul tanpa menunggu aplikasi terbuka, perangkat tetap disarankan
menulis `infusion/history` tiap 2 detik dengan skema di atas; history Firebase
lebih diutamakan daripada riwayat lokal.

### Makna data sensor

- `infusion/monitoring/weight` adalah pembacaan load cell dalam gram. Model
  menganggapnya massa total dan pada data simulasi mengurangi tara kantong
  20 g dengan asumsi cairan 1 g/mL. Tara alat sungguhan harus dikalibrasi;
  aplikasi tidak mengubah angka gram itu menjadi level mL di Home.
- Grafik membaca langsung `infusion/history` (30 titik terbaru):
  `ir_volume_ml` (volume yang sudah terinfus) dan `weight_volume_ml` (perkiraan
  volume tersisa dari load cell). Keduanya dikirim sebagai mL oleh
  perangkat/pengirim data, tetapi maknanya berbeda sehingga arahnya di grafik
  memang berlawanan; grafik bukan pengukuran independen untuk membuktikan
  kalibrasi sensor.
- Kartu perangkat, faktor tetes dan laju tetes terbaca menggunakan data
  `infusion/monitoring`. Volume target dan setpoint laju belum tersedia pada
  skema monitoring saat ini.

### Event alarm dan pengaturan

Riwayat alarm membaca `infusion/events`. Aplikasi dapat menulis
`handled: true`, `handled_at_ms`, dan UID `handled_by` saat pengguna menandai
alarm telah ditangani. Producer perangkat/backend tetap harus membuat event
alarm ke node tersebut; kode firmware pengirim event tidak ada di repository
aplikasi ini.

Di Pengaturan, faktor tetes dan laju yang terbaca berasal dari monitoring.
Volume target belum dikirim perangkat; deteksi aliran berhenti belum
diterapkan; ambang selisih 20 mL hanya indikator visual grafik. Ambang ETA
(5–30 menit) memang dapat diubah, disimpan lokal, lalu disinkronkan ke
`infusion/pengaturan/lead_time_menit`. Telegram hanya ditampilkan dari flag
event; kontrol buzzer terhubung melalui detail perangkat saat status alarm.

## Notifikasi ETA (Firebase Cloud Messaging)

Notifikasi memakai **FCM**, bukan timer lokal. Aplikasi berlangganan topik
FCM yang dikonfigurasi dan menampilkan pesan yang masuk. Aplikasi tidak
mengirim push FCM sendiri: pengiriman push berdasarkan perubahan data Firebase
membutuhkan sender tepercaya, misalnya Cloud Functions atau server, dengan
kredensial FCM yang disimpan di sisi server.

- Saat aplikasi di latar belakang/tertutup, Android/iOS menampilkan notifikasi
  dari payload FCM secara otomatis.
- Saat aplikasi di depan, `FirebaseMessaging.onMessage` menangkap pesan dan
  `flutter_local_notifications` menampilkannya.
- Ambang dapat diubah di **Pengaturan → Ambang alarm → Beri tahu sebelum
  habis** (5, 10, 15, 20, atau 30 menit). Aplikasi menyimpannya secara lokal
  dan menulisnya ke `infusion/pengaturan/lead_time_menit` agar pemantau FCM
  memakai angka yang sama.
- Izin notifikasi diminta saat aplikasi dijalankan (Android 13+ dan iOS).
- Token FCM dan topik ditampilkan di halaman **Uji model & notifikasi** untuk
  keperluan tes dari Firebase Console.

Jangan simpan service account key di aplikasi. Untuk iOS, tambahkan
`GoogleService-Info.plist`, kemampuan Push Notifications, Background Modes,
dan APNs key lewat Xcode.

## Menguji ML tanpa alat IoT

Buka **Pengaturan → Pengujian → Uji model & notifikasi**. Di build debug,
tombol **Uji model ETA tanpa akun** juga tersedia di layar login. Halaman ini:

1. Membuat riwayat sensor sintetis: volume terinfus dari IR bertambah,
   sedangkan perkiraan volume tersisa dari load cell berkurang dengan noise
   pembacaan kecil.
2. Menjalankan `EtaLokalService` yang sama dengan jalur produksi.
3. Menampilkan ETA model, baseline fisik, sumber, volume, serta acuan sisa
   waktu simulasi dan selisihnya.
4. Menyediakan tombol untuk menjalankan semua skenario atau memilih sesi
   normal dan hampir habis (< 10 menit) satu per satu.
5. Menyediakan tombol notifikasi lokal umum dan tombol per skenario untuk
   menampilkan peringatan berdasarkan ETA hasil model.
6. Menampilkan token/topik FCM untuk membantu pengujian push melalui Firebase
   Console atau sender FCM yang tepercaya.

Model lokal dan notifikasi lokal dapat diuji tanpa alat IoT. Push FCM tetap
memerlukan koneksi Firebase dan sender yang tepercaya. Data demo tetap
**simulasi**, bukan pengukuran alat sungguhan; angka acuan adalah waktu sampai
kantong kosong pada simulasi lengkap, bukan dari alat.

## Menguji alur Firebase → model dengan Emulator

Uji ini hanya tersedia pada build debug dan tidak menulis ke Firebase
produksi. Aturan terbuka di `database.emulator.rules.json` hanya untuk emulator;
jangan deploy file aturan tersebut.

Firebase CLI memerlukan JDK 21 atau lebih baru. Pada Windows dengan Android
Studio terpasang, gunakan JBR Android Studio di PowerShell:

       $env:JAVA_HOME='C:\Program Files\Android\Android Studio\jbr'
       $env:PATH="$env:JAVA_HOME\bin;$env:PATH"

1. Jalankan Realtime Database Emulator dari root project:

       firebase emulators:start --only database --project dripometer-app --config firebase.emulator.json

2. Di terminal lain, jalankan app dengan alamat emulator yang sesuai target.
   Untuk Android Emulator:

       flutter run --dart-define=FIREBASE_DATABASE_EMULATOR_HOST=10.0.2.2

   Untuk Windows desktop:

       flutter run -d windows --dart-define=FIREBASE_DATABASE_EMULATOR_HOST=127.0.0.1

   Untuk HP Android fisik yang terhubung lewat ADB, teruskan port emulator
   melalui USB/Wi-Fi debugging, lalu gunakan:

       adb devices -l
       adb -s <adb-serial> reverse tcp:9200 tcp:9200
       flutter run -d <device-id> --dart-define=FIREBASE_DATABASE_EMULATOR_HOST=127.0.0.1

   `10.0.2.2` hanya untuk Android Emulator; HP fisik harus memakai forwarding
   ADB seperti di atas. Gunakan serial yang sama dengan target perangkat.

   Port default emulator adalah `9200`; jika diubah, samakan dengan
   `--dart-define=FIREBASE_DATABASE_EMULATOR_PORT=<port>`.

3. Buka **Pengaturan → Pengujian → Uji model & notifikasi**, lalu tekan
   **Jalankan semua simulasi ETA**, **Sesi normal**, atau **Hampir habis**
   untuk model lokal. Login diperlukan untuk membuka tab Home, Grafik, dan
   Riwayat; tombol uji ETA lokal di layar login hanya menguji model/notifikasi
   lokal. Untuk aliran sensor yang berubah otomatis, tekan **Mulai simulator
   real-time**. Simulator mengirim data tiap 2 detik, mulai dari 100 mL dan
   80 tetes/menit. Model membutuhkan sekitar 90 detik history; status berubah
   menjadi Peringatan saat ETA model (atau estimasi fisik jika data belum
   cukup) melewati ambang, lalu Alarm saat sisa simulasi <= 1 mL. Ini sesi
   demo sintetis (dapat berjalan sekitar puluhan menit), bukan data alat.
   Simulator tetap berjalan saat pindah ke tab lain;
   kembali ke halaman uji untuk menghentikannya. Simulator berhenti saat app
   ditutup.

   Tombol **Uji status Normal/Peringatan/Alarm** tetap tersedia untuk
   pemeriksaan cepat. Untuk alur lengkap, status Peringatan/Alarm membuat
   event baru di `infusion/events` dan menampilkan notifikasi lokal. Buka tab
   Riwayat lalu tandai alarm sebagai ditangani untuk menguji update Firebase.
   Notifikasi ini lokal, bukan push FCM. Seed mengganti data di
   `infusion/history` dan `infusion/monitoring`; gunakan hanya di Emulator.
   Home menganggap perangkat offline setelah 15 detik tanpa pembaruan.

Tes otomatis: `flutter test`.

## Integrasi buzzer ESP32

Kontrol buzzer pada detail perangkat muncul saat status monitoring adalah alarm.
Aplikasi membaca status aktual dari `infusion/monitoring/buzzer_active` (boolean)
dan mengirim perintah mati dengan menulis `false` ke
`infusion/commands/buzzer_enabled`. Agar status UI akurat dan perintah berfungsi,
firmware ESP32 perlu membaca node perintah tersebut, mengendalikan buzzer, lalu
menulis status aktualnya ke `buzzer_active`. Jika status aktual belum dikirim,
aplikasi menampilkan "Belum diketahui".
