# Modul Key System untuk Odoo

Modul ini menyediakan manajemen key lisensi (1 key = 1 HWID) di dalam Odoo, plus endpoint
`/api/verify` untuk dipanggil script Lua.

## Struktur
```
odoo_keysystem/
├── __init__.py
├── __manifest__.py
├── controllers/main.py       # endpoint /api/verify dan /api/status
├── models/keysystem_key.py   # model key, logika HWID, validasi
├── models/keysystem_wizard.py# wizard generate key massal
├── security/ir.model.access.csv
└── views/keysystem_views.xml # dashboard, form, menu
```

## Instalasi di Odoo.sh
1. Buat proyek di Odoo.sh dengan versi **18.0** (sesuaikan manifest jika memakai versi lain).
2. Salin folder `odoo_keysystem/` ke repository Git proyek, di folder addons (misalnya `addons/odoo_keysystem/`).
3. Tambahkan path addons tersebut di `addons_path` jika Odoo.sh belum mendeteksinya otomatis.
4. Commit dan push. Odoo.sh akan membuild staging.
5. Di Odoo, buka **Apps**, cari **Key System**, lalu klik **Install**.
   Aktifkan mode developer jika modul tidak muncul, lalu **Update Apps List**.

## Mengisi script asli
Script Lua asli disimpan sebagai parameter sistem:
1. Buka **Settings → Technical → System Parameters** (aktifkan mode developer).
2. Buat parameter baru:
   - Key: `keysystem.script_lua`
   - Value: isi lengkap script asli Anda (bukan loader terenkripsi).

## Cara pakai
- **Generate key**: menu **Key System → Generate Key**. Atur jumlah dan masa berlaku, lalu salin key yang muncul. Key asli hanya tampil sekali.
- **Kelola key**: menu **Key System → Key Lisensi**. Dari sini bisa Reset HWID, Cabut, atau Aktifkan kembali.
- **Pengguna pertama kali**: script klien mengirim `key` + `hwid` ke endpoint verifikasi. HWID diikat ke key.

## Endpoint
Base URL: alamat Odoo.sh Anda, misalnya `https://nama-proyek.odoo.com`.

`POST /api/verify`
```json
{ "key": "XXXX-XXXX-XXXX-XXXX", "hwid": "ID-PERANGKAT" }
```
Respons sukses berisi `{"ok": true, "script": "..."}`. Respons gagal berisi `{"ok": false, "reason": "..."}`.

`POST /api/status`
```json
{ "key": "XXXX-XXXX-XXXX-XXXX" }
```

## Catatan penting
- Endpoint dibuka untuk publik, tetapi key asli tidak pernah disimpan, hanya hash SHA-256-nya.
- Script dikirim ke klien setelah validasi. Siapa pun yang sudah punya akses bisa menyalinnya, jadi batasi penyebaran key.
- Tidak ada rate limit bawaan. Untuk produksi, pertimbangkan membatasi request per IP di level proxy atau Cloudflare.
- Semua perubahan key tercatat di data Odoo. Jika ingin riwayat penggunaan, tambahkan `mail.thread` pada model `keysystem.key`.
- Modul ini belum saya jalankan di instance Odoo. Jika ada error saat install, kirimkan pesan errornya.
