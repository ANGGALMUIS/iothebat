# DripOMeter Mobile

Aplikasi Flutter untuk memantau infus lewat Firebase Realtime Database.
Estimasi waktu habis infus (ETA) dihitung **di dalam aplikasi** dari model
yang dibundel sebagai asset; aplikasi tidak memanggil API prediksi.

Perangkat keras yang didukung adalah ESP32 dengan:

- **Load cell (HX711)** untuk berat infus; volume sisa dihitung dari berat
  dikurangi tara kantong kosong.
- **Sensor tetes LDR (photodiode)** untuk menghitung jumlah tetesan dan laju
  tetes. Tidak ada sensor IR pada alat ini.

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
`ETA = baseline + koreksi`.

Asset saat ini adalah model **regresi Ridge (linear)** dengan tara
`massa_kosong_g = 100` g, dilatih dari data simulasi
`data/sesi_simulasi.csv` (MAE LOSO 2,84 menit; MAE 20% akhir 0,84 menit).
Akurasi pada alat sungguhan tetap perlu divalidasi ulang dengan data hasil
kalibrasi tara yang benar. Model gradient boosting masih didukung oleh
pemuat model (format `tree_ensemble`), tetapi asset yang dipakai sekarang
adalah model linear karena hasil GBR pada data asli sebelumnya menghasilkan
koreksi negatif besar dan terus jatuh ke baseline.

Bila koreksi model membuat ETA negatif/nol atau melompat di luar batas wajar
terhadap baseline fisik, aplikasi tetap memakai baseline sebagai pengaman
agar ETA tidak tampil 0 menit. Tes otomatis menjaga hasil ETA untuk skenario
demo tetap konsisten dan memastikan fallback hanya terjadi untuk koreksi
yang benar-benar tidak masuk akal.

## Alur data ETA

1. Firebase `infusion/monitoring` dan `infusion/history` dibaca aplikasi.
2. `EtaLokalService` merapikan history, menghitung fitur, lalu menjalankan
   model dari asset langsung di Dart. Nilai berat dari load cell disaring
   dengan median filter agar lonjakan singkat tidak membuat volume sisa
   terbaca nol. Drop count yang direset perangkat ditangani dengan offset
   kumulatif.
3. `EtaBackgroundService` menghitung ETA tiap 10 detik (minimal) saat data
   berubah, mencatat log, dan menulis ambang notifikasi ke
   `infusion/pengaturan/lead_time_menit`.
4. Jika `infusion/history` kosong atau lebih pendek, `EtaBackgroundService`
   menyusun history lokal sendiri dari `infusion/monitoring` tiap 2 detik:
   - `irVolumeMl = drop_count / drop_factor` (volume terinfus menurut LDR),
   - `weightVolumeMl = max(weight - tara, 0)` (volume sisa menurut load cell),
   - `massaG = weight` (berat mentah untuk fallback/verifikasi).
   Riwayat lokal ini hanya ada di memori aplikasi dan mulai dihitung ulang
   saat aplikasi dibuka. Data yang sama dipakai sebagai cadangan grafik
   monitoring dan verifikasi sensor di layar detail saat `infusion/history`
   Firebase belum terisi.
5. Hasil terbaru dipublikasikan lewat `ValueNotifier`, sehingga layar detail
   ikut diperbarui tanpa permintaan jaringan tambahan.

Saat history belum mencapai `min_baris` (sekitar 90 detik pada grid 2 detik),
aplikasi tidak menunggu diam-diam: `EtaLokalService` langsung menampilkan
estimasi fisik (`sumber: awal`) dari volume sisa load cell dan laju tetes.
Begitu history cukup, model ML mengambil alih secara otomatis. Bila aliran
berhenti, status `aliran_berhenti` ditampilkan tanpa angka rekaan.

Agar ETA muncul tanpa menunggu aplikasi terbuka dan tanpa menunggu 90 detik,
perangkat tetap disarankan menulis `infusion/history` tiap 2 detik dengan
skema di atas. History Firebase lebih diutamakan daripada riwayat lokal.

### Makna data sensor

- `infusion/monitoring/weight` adalah pembacaan load cell dalam gram. Model
  menganggapnya massa total dan mengurangi tara model (`massa_kosong_g`,
  saat ini 100 g) dengan asumsi cairan 1 g/mL.
- `infusion/monitoring/drop_count` berasal dari sensor tetes LDR. Volume
  terinfus = `drop_count / drop_factor`.
- `infusion/monitoring/drops_per_minute` dan `flow_rate` juga berasal dari
  LDR.
- Grafik membaca `infusion/history` (30 titik terbaru), atau riwayat lokal
  dari `infusion/monitoring` bila history Firebase kosong/basi. Grafik
  membandingkan **tren volume terinfus** dari LDR dan dari load cell
  (selisih volume awal-akhir), sehingga kedua garis bisa dibandingkan pada
  besaran yang sama.
- Kartu perangkat, faktor tetes, dan laju tetes terbaca menggunakan data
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
(5-30 menit) dapat diubah, disimpan lokal, lalu disinkronkan ke
`infusion/pengaturan/lead_time_menit`. Status notifikasi di Riwayat hanya
ditampilkan bila event Firebase memiliki flag pengiriman FCM yang bernilai
benar (`fcm_sent`, `notif_terkirim`, `notifikasi_terkirim`, atau
`notification_sent`). Buzzer perangkat di-mute lewat tombol fisik; aplikasi
hanya menampilkan statusnya bila firmware mengirim `buzzer_active`.

## Notifikasi ETA (Firebase Cloud Messaging)

Notifikasi memakai **FCM**, bukan Telegram dan bukan timer lokal. Aplikasi
berlangganan topik FCM yang dikonfigurasi dan menampilkan pesan yang masuk.
Aplikasi tidak mengirim push FCM sendiri: pengiriman push berdasarkan
perubahan data Firebase membutuhkan sender tepercaya, misalnya Cloud
Functions atau server, dengan kredensial FCM yang disimpan di sisi server.

- Saat aplikasi di latar belakang/tertutup, Android/iOS menampilkan notifikasi
  dari payload FCM secara otomatis.
- Saat aplikasi di depan, `FirebaseMessaging.onMessage` menangkap pesan dan
  `flutter_local_notifications` menampilkannya.
- Ambang dapat diubah di **Pengaturan -> Ambang alarm -> Beri tahu sebelum
  habis** (5, 10, 15, 20, atau 30 menit). Aplikasi menyimpannya secara lokal
  dan menulisnya ke `infusion/pengaturan/lead_time_menit` agar pemantau FCM
  memakai angka yang sama.
- Izin notifikasi diminta saat aplikasi dijalankan (Android 13+ dan iOS).
- Pengirim FCM tepercaya sebaiknya menulis flag `fcm_sent: true` pada event
  `infusion/events` setelah push berhasil dikirim, agar status
  **Notifikasi Firebase terkirim** di layar Riwayat menampilkan data asli.
  Event dari simulator lokal sengaja memakai `fcm_sent: false` karena hanya
  menampilkan notifikasi lokal.
- Token FCM dan topik ditampilkan di halaman **Uji model & notifikasi** untuk
  keperluan tes dari Firebase Console.

Selain pesan FCM, aplikasi memantau `infusion/monitoring` dan hasil ETA secara
otomatis. Saat status perangkat berubah menjadi `warning`/peringatan, aplikasi
menampilkan notifikasi lokal **Peringatan infus**; saat status menjadi
`alarm`/`bahaya`/`stopped`, aplikasi menampilkan **Bahaya! Alarm infus**.
Notifikasi juga muncul saat ETA melewati ambang atau aliran berhenti. Ini
berjalan selama proses aplikasi aktif (termasuk saat aplikasi di latar
belakang); push saat aplikasi ditutup total tetap memerlukan pengirim FCM
tepercaya.

Jangan simpan service account key di aplikasi. Untuk iOS, tambahkan
`GoogleService-Info.plist`, kemampuan Push Notifications, Background Modes,
dan APNs key lewat Xcode.

## Menguji ML tanpa alat IoT

Buka **Pengaturan -> Pengujian -> Uji model & notifikasi**. Di build debug,
tombol **Uji model ETA tanpa akun** juga tersedia di layar login. Halaman ini:

1. Membuat riwayat sensor sintetis: volume terinfus dari hitungan tetes LDR
   bertambah, sedangkan perkiraan volume tersisa dari load cell berkurang
   dengan noise pembacaan kecil.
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

## Menguji alur Firebase -> model dengan Emulator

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

3. Buka **Pengaturan -> Pengujian -> Uji model & notifikasi**, lalu tekan
   **Jalankan semua simulasi ETA**, **Sesi normal**, atau **Hampir habis**
   untuk model lokal. Login diperlukan untuk membuka tab Home, Grafik, dan
   Riwayat; tombol uji ETA lokal di layar login hanya menguji model/notifikasi
   lokal. Untuk aliran sensor yang berubah otomatis, tekan **Mulai simulator
   real-time**. Simulator mengirim data tiap 2 detik, mulai dari 100 mL dan
   80 tetes/menit. Estimasi fisik langsung muncul, lalu model ML mengambil
   alih setelah sekitar 90 detik history; status berubah menjadi Peringatan
   saat ETA model (atau estimasi fisik jika data belum cukup) melewati ambang,
   lalu Alarm saat sisa simulasi <= 1 mL. Ini sesi demo sintetis (dapat
   berjalan sekitar puluhan menit), bukan data alat.
   Simulator tetap berjalan saat pindah ke tab lain; kembali ke halaman uji
   untuk menghentikannya. Simulator berhenti saat app ditutup.

   Tombol **Uji status Normal/Peringatan/Alarm** tetap tersedia untuk
   pemeriksaan cepat. Untuk alur lengkap, status Peringatan/Alarm membuat
   event baru di `infusion/events` dan menampilkan notifikasi lokal. Buka tab
   Riwayat lalu tandai alarm sebagai ditangani untuk menguji update Firebase.
   Notifikasi ini lokal, bukan push FCM. Seed mengganti data di
   `infusion/history` dan `infusion/monitoring`; gunakan hanya di Emulator.
   Home menganggap perangkat offline setelah 15 detik tanpa pembaruan.

Tes otomatis: `flutter test`.

## Integrasi buzzer ESP32

Aplikasi **tidak memiliki tombol kontrol buzzer**. Status buzzer hanya
ditampilkan di Pengaturan dari `infusion/monitoring/buzzer_active` (boolean)
bila firmware mengirimkannya; jika belum ada, aplikasi menampilkan
"Belum diketahui". Buzzer dimatikan langsung di perangkat lewat tombol fisik
GPIO 32, atau otomatis mati saat berat infus kembali ke kondisi
normal/peringatan. Firmware terbaru juga menulis status aktual ke
`buzzer_active`.

## Catatan firmware yang perlu diselaraskan

Firmware terbaru (`Tubes/eta_infus/firmware/ETInfus/ETInfus.ino`) sudah
menulis `infusion/monitoring` dengan `weight`, `drop_count`,
`drops_per_minute`, `flow_rate`, `drop_factor`, `status`, `buzzer_active`,
`updated_at_ms`, dan me-mute buzzer dari tombol fisik. Yang belum didukung
firmware:

- menulis `infusion/history` tiap 2 detik (aplikasi sementara memakai riwayat
  lokal di memori),
- memakai `fcm_sent` pada event (masih ada field lama `telegram_sent`).

Sampai firmware diperbarui, aplikasi tetap berfungsi dengan riwayat lokal dan
notifikasi lokal selama aplikasi aktif; push FCM saat aplikasi ditutup total
memerlukan pengirim FCM tepercaya di sisi server/Cloud Functions.
