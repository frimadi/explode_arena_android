# Bomb Arena: Dokumen Desain

Game arena bom top-down untuk Android. Terinspirasi gameplay klasik game arena bom,
dengan karakter, warna, peta, dan nama buatan sendiri.

## Mekanik inti
- Arena luas 25x17 kotak, kamera mengikuti karakter.
- Peta acak dari satu angka (seed), simetris 4 arah. Rintangan permanen berbentuk acak
  dan dicek agar tidak memutus jalan.
- Sel: kosong, rintangan permanen, batu hancur, air.
- Air bisa dilewati pemain dan musuh, tetapi menghalangi ledakan biasa.
  Bom tidak bisa dipasang di atas air.
- Bom: jeda sebelum meledak. Bentuk ledakan: plus (bawaan), horizontal, vertikal, kotak.
- Pemain punya bar darah (100). Ledakan 40, sentuhan musuh 15-30. Darah habis = nyawa
  berkurang, respawn, semua item kembali ke awal. Nyawa 3.

## Item (dari batu hancur dan musuh yang kalah)
- B tambah bom, A tambah jangkauan, D detonator
- H / V / K bentuk ledakan horizontal / vertikal / kotak (sampai respawn)
- T tembus: ledakan menembus air dan semua batu di jalurnya
- S sepatu (kecepatan, maksimal 3 tingkat), P perisai (menahan 1 serangan), N tendang bom

## Musuh (darah tersembunyi, hanya berkedip putih saat terkena)
- Pengembara (1 darah), Pelari (1, cepat), Pengejar (2, mencari jalur ke pemain),
  Pemasang bom (2, memasang bom lalu menjauh), Tank (4, lambat dan kuat)

## Kontrol
- Joystick virtual kiri bawah, tombol BOM kanan bawah, tombol DET muncul bila punya detonator.
- Keyboard untuk tes: panah, Spasi (bom), E (detonator).

## Efek
- Getaran HP dan layar bergoyang saat ledakan dekat atau terkena serangan.
- Suara dibuat dari kode (tanpa file), bebas hak cipta.

## Mode
- **Battle**: berbasis waktu, 2-4 pemain lewat Bluetooth (belum dibuat).
- **Arcade**: satu pemain melawan musuh dan boss (boss belum dibuat).

## Jaringan (rencana)
- Prioritas Bluetooth, Wi-Fi/hotspot sebagai cadangan.
- Satu HP jadi host, lainnya mengirim tombol. Peta cukup dikirim sebagai seed.
- Logika game dipisah dari jalur kirim data supaya jalurnya bisa ditukar.

## Urutan kerja berikutnya
1. Boss untuk mode arcade dan sistem stage
2. Tes Bluetooth mini (dua HP)
3. Mode battle multiplayer berbasis waktu
