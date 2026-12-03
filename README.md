# DripOMeter Mobile

Cara menjalankan, dari dalam folder ini:

    flutter create . --project-name dripometer --platforms=android,ios
    flutter pub get
    flutter run

`flutter create .` hanya menambah folder android/ios, file lib/ dan pubspec.yaml tidak ditimpa.

## Integrasi buzzer ESP32

Kontrol buzzer pada detail perangkat muncul saat status monitoring adalah alarm.
Aplikasi membaca status aktual dari `infusion/monitoring/buzzer_active` (boolean)
dan mengirim perintah mati dengan menulis `false` ke
`infusion/commands/buzzer_enabled`. Agar status UI akurat dan perintah berfungsi,
firmware ESP32 perlu membaca node perintah tersebut, mengendalikan buzzer, lalu
menulis status aktualnya ke `buzzer_active`. Jika status aktual belum dikirim,
aplikasi menampilkan "Belum diketahui".
