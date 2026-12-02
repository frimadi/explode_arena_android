# Bomb Arena: Dokumen Desain Awal

Game arena bom top-down untuk Android. Terinspirasi gameplay klasik game arena bom,
dengan karakter, warna, peta, dan nama buatan sendiri.

## Mekanik inti
- Peta berbentuk grid, ada tembok tetap dan batu yang bisa dihancurkan.
- Pemain mulai dengan 1 bom. Bom punya jeda sebelum meledak.
- Ledakan berbentuk plus (+) dengan jangkauan terbatas.
- Batu yang hancur kadang memunculkan item:
  - tambah jumlah bom
  - tambah jangkauan ledakan
  - detonator (meledakkan bom sendiri)
- Kena ledakan: respawn, semua item kembali ke awal.

## Kontrol
- Joystick virtual di kiri, tombol bom di kanan.
- Tombol detonator hanya muncul jika pemain punya item detonator.

## Mode
- **Battle**: berbasis waktu (sekitar 3 menit), 2-4 pemain lewat Bluetooth. Paling banyak mengalahkan lawan menang.
- **Arcade**: satu pemain melawan musuh dan boss, bertahap (boss didesain sendiri).

## Jaringan
- Prioritas Bluetooth (supaya internet HP tetap bebas). Wi-Fi/hotspot sebagai cadangan.
- Satu HP jadi host (menghitung permainan), lainnya mengirim tombol.
- Logika game dipisah dari jalur kirim data, supaya jalurnya bisa ditukar.

## Urutan kerja
1. Repositori + build APK otomatis (tes kotak bergerak)
2. Arena, bom, ledakan plus, batu hancur
3. Item dan respawn
4. Musuh bot, lalu boss pertama
5. Tes Bluetooth mini (dua HP)
6. Mode battle multiplayer
7. Boss dan stage tambahan
