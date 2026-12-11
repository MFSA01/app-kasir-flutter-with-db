# Kasir Toko

**Aplikasi Point of Sale (POS) dan manajemen toko kelontong berbasis Flutter + REST API PHP/MySQL.**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.13.5-0175C2?logo=dart&logoColor=white)
![PHP](https://img.shields.io/badge/PHP-8.3-777BB4?logo=php&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-MariaDB-4479A1?logo=mysql&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)
![License](https://img.shields.io/badge/License-Private-lightgrey)

Kasir Toko adalah aplikasi mobile Android untuk mengelola produk dan varian, mencatat transaksi penjualan, mencetak struk ke printer thermal Bluetooth, membagikan struk digital (PNG/PDF), serta memantau omzet dan profit harian/bulanan. Aplikasi menggunakan satu peran admin dan terhubung ke backend REST API JSON yang berjalan di Laragon.

---

## Daftar Isi

- [Fitur Utama](#fitur-utama)
- [Arsitektur](#arsitektur)
- [Tech Stack](#tech-stack)
- [Struktur Direktori](#struktur-direktori)
- [Skema Database](#skema-database)
- [Kontrak REST API](#kontrak-rest-api)
- [Prasyarat](#prasyarat)
- [Instalasi & Menjalankan Backend](#instalasi--menjalankan-backend)
- [Instalasi & Menjalankan Aplikasi Flutter](#instalasi--menjalankan-aplikasi-flutter)
- [Akun Default](#akun-default)
- [Perhitungan Transaksi](#perhitungan-transaksi)
- [Pengujian](#pengujian)
- [Keamanan & Catatan Produksi](#keamanan--catatan-produksi)
- [Troubleshooting](#troubleshooting)
- [Batasan & Pengembangan Lanjutan](#batasan--pengembangan-lanjutan)
- [Lisensi](#lisensi)

---

## Fitur Utama

### Autentikasi Admin
- Login menggunakan `username` dan `password` dengan verifikasi `password_verify()`.
- Sesi disimpan sebagai Bearer token di `shared_preferences`, sehingga admin tidak perlu login ulang.
- Token aktif disimpan di database dan dihapus saat logout.
- Server URL dapat diubah dari halaman Login maupun Pengaturan.

### Manajemen Produk, Varian & Stok
- CRUD kategori (Sembako, Minuman, Snack, Kebutuhan Rumah, dan lainnya).
- CRUD produk dengan dukungan banyak varian (ukuran, rasa, kemasan).
- Setiap varian menyimpan SKU opsional, harga modal, harga jual, dan stok.
- Produk tanpa varian khusus otomatis dibuatkan satu varian bernama `Standar`.
- Pencarian nama produk dan filter kategori.
- Indikator stok menipis (`<= 5`) dan stok habis (`0`).
- Penyesuaian stok/restock langsung dari form produk.
- Penghapusan produk bersifat *soft-delete* (`is_active = 0`).

### Kasir (POS) & Checkout
- Katalog cepat dengan pencarian dan tab kategori.
- Pemilihan varian melalui *bottom sheet* jika produk memiliki lebih dari satu varian.
- Keranjang dengan validasi qty terhadap stok, tambah/kurang, dan hapus item.
- Diskon `none`, `nominal` (Rp), atau `percent` (%).
- Pajak/PPN per transaksi dengan nilai awal dari Pengaturan Toko.
- Metode pembayaran **Tunai**, **QRIS**, dan **Transfer** (pencatatan, tanpa payment gateway).
- Perhitungan uang diterima dan kembalian otomatis untuk pembayaran tunai.
- Nomor invoice unik dengan format `INV-YYYYMMDD-HHMMSS-XXXX`.
- Pengurangan stok atomik di server; transaksi di-*rollback* jika stok tidak mencukupi (`409 Conflict`).

### Struk Digital & Printer Thermal
- Halaman struk menampilkan identitas toko, nomor invoice, tanggal, item, diskon, pajak, total, metode bayar, dan footer.
- Cetak langsung ke printer thermal Bluetooth menggunakan ESC/POS.
- Dukungan kertas **58 mm** dan **80 mm**.
- Scan/pilih printer yang sudah dipasangkan, simpan printer default, dan test print.
- Bagikan struk sebagai **PNG** atau **PDF** melalui share sheet (WhatsApp dan aplikasi lain).
- Cetak ulang dan bagikan struk dari riwayat transaksi.

### Riwayat & Laporan
- Riwayat transaksi dengan filter tanggal, metode pembayaran, dan pencarian nomor invoice.
- Detail transaksi lengkap beserta item.
- Laporan **harian** dan **bulanan**:
  - Total omzet, profit bersih, total biaya, jumlah transaksi, dan item terjual.
  - Rincian omzet per metode pembayaran.
  - 5 produk/varian terlaris pada periode terpilih.

### Pengaturan Toko
- Nama toko, alamat, nomor HP, footer struk, dan default pajak.
- Pengaturan printer thermal Bluetooth.
- Pengaturan Server URL API dan logout.

---

## Arsitektur

```mermaid
flowchart LR
    subgraph Mobile["Aplikasi Flutter (Android)"]
        UI["UI Screens & Widgets"]
        P["Provider<br/>(Auth, Product, Cart, POS,<br/>Transaction, Report, Settings, Printer)"]
        S["Services<br/>(ApiService, BluetoothPrinter,<br/>PdfReceipt)"]
        SP["SharedPreferences<br/>(token, base URL, printer)"]
    end

    subgraph Backend["backend_api (Laragon)"]
        R["REST API PHP 8.3<br/>procedural mysqli"]
        A["Middleware<br/>Bearer Token"]
    end

    DB[("MySQL<br/>kasir_toko")]

    UI --> P --> S
    P --> SP
    S -- "HTTP JSON + Bearer Token" --> R
    R --> A --> DB
```

Alur utama:

1. Flutter memuat token dan Base URL dari `SharedPreferences`, lalu memvalidasi sesi dengan `GET /api/auth/me.php`.
2. Semua request data dikirim sebagai JSON melalui `http` dengan header `Authorization: Bearer <token>`.
3. Backend memvalidasi input, menjalankan *prepared statement*, dan mengembalikan respons JSON standar.
4. Saat checkout, backend menghitung ulang seluruh nominal, mengunci baris stok dengan `SELECT ... FOR UPDATE`, menyimpan transaksi, memotong stok, lalu `COMMIT` atau `ROLLBACK`.

---

## Tech Stack

### Backend

| Komponen | Detail |
| :--- | :--- |
| Bahasa | PHP 8.3 (procedural, tanpa framework) |
| Database | MySQL / MariaDB (Laragon) |
| Driver | `mysqli` + *prepared statements* |
| Format API | REST API JSON |
| Autentikasi | Bearer token (`admins.api_token`) |
| CORS | Header dasar di `config/response.php` |

### Mobile

| Komponen | Detail |
| :--- | :--- |
| Framework | Flutter (Dart SDK `^3.13.5`) |
| Target | Android (`minSdk 24`, `targetSdk 34`, portrait) |
| State Management | `provider` |
| Networking | `http` |
| Local Storage | `shared_preferences` |
| Formatting | `intl` (Rupiah & tanggal Indonesia) |
| Printer | `print_bluetooth_thermal`, `esc_pos_utils_plus`, `permission_handler` |
| Struk Digital | `pdf`, `screenshot`, `path_provider`, `share_plus` |

Dependensi Flutter utama (lihat [`kasir/pubspec.yaml`](kasir/pubspec.yaml)):

```yaml
provider: ^6.1.5+1
http: ^1.6.0
shared_preferences: ^2.5.6
intl: ^0.20.3
print_bluetooth_thermal: ^1.2.5
esc_pos_utils_plus: ^2.0.4
permission_handler: ^13.0.2
pdf: ^3.13.1
screenshot: ^3.0.0
path_provider: ^2.1.6
share_plus: ^13.3.1
```

---

## Struktur Direktori

```text
kasir-toko/
├── README.md
├── backend_api/                     # REST API PHP (dijalankan di Laragon)
│   ├── api/
│   │   ├── auth/                    # login.php, logout.php, me.php
│   │   ├── categories/              # index, store, update, delete
│   │   ├── products/                # helpers, index, store, update, delete
│   │   ├── reports/                 # summary.php
│   │   ├── settings/                # show.php, update.php
│   │   └── transactions/            # helpers, index, show, store
│   ├── config/
│   │   ├── database.php             # Koneksi mysqli + helper bind
│   │   └── response.php             # JSON response & CORS
│   ├── database/
│   │   └── schema.sql               # Skema + seed data
│   ├── middleware/
│   │   └── auth.php                 # Middleware Bearer token
│   ├── index.php                    # Health check / daftar endpoint
│   └── .htaccess                    # Forward header Authorization
└── kasir/                           # Aplikasi Flutter Android
    ├── lib/
    │   ├── core/
    │   │   ├── constants/           # app_colors.dart, api_endpoints.dart
    │   │   ├── theme/               # app_theme.dart
    │   │   └── utils/               # currency & date formatter
    │   ├── data/
    │   │   ├── models/              # admin, category, product, variant,
    │   │   │                        # cart, transaction, report, settings
    │   │   └── services/            # api_service, bluetooth_printer, pdf_receipt
    │   ├── providers/               # auth, product, cart, pos, transaction,
    │   │                            # report, settings, printer
    │   ├── ui/
    │   │   ├── screens/             # login, dashboard, POS, checkout, produk,
    │   │   │                        # form produk, struk, riwayat, laporan, pengaturan
    │   │   └── widgets/             # komponen reusable
    │   └── main.dart                # Entry point & MultiProvider
    ├── test/                        # Unit/widget test
    ├── android/                     # Konfigurasi Android
    ├── PRD.md                       # Dokumen kebutuhan produk
    ├── AGENT_RULES.md               # Aturan pengembangan
    └── pubspec.yaml
```

> Catatan: `PRD.md` dan `AGENT_RULES.md` berada di dalam folder `kasir/` dan menjadi acuan desain serta aturan pengembangan proyek ini.

---

## Skema Database

Database: `kasir_toko` (utf8mb4). Skema lengkap tersedia di [`backend_api/database/schema.sql`](backend_api/database/schema.sql).

| Tabel | Fungsi | Relasi Utama |
| :--- | :--- | :--- |
| `admins` | Akun admin dan token API | — |
| `store_settings` | Pengaturan toko (single row, `id = 1`) | — |
| `categories` | Kategori produk | — |
| `products` | Data produk | `category_id → categories.id` (`ON DELETE SET NULL`) |
| `product_variants` | Varian, harga, dan stok | `product_id → products.id` (`ON DELETE CASCADE`) |
| `transactions` | Header transaksi dan ringkasan nominal | `admin_id → admins.id` |
| `transaction_items` | Item transaksi (snapshot) | `transaction_id → transactions.id` (`ON DELETE CASCADE`), `product_variant_id → product_variants.id` (`ON DELETE SET NULL`) |

### Catatan desain

- `transaction_items` menyimpan **snapshot** nama produk, nama varian, harga modal, dan harga jual. Perubahan harga produk di kemudian hari tidak mengubah akurasi laporan profit historis.
- `product_variants.stock` adalah sumber kebenaran stok; pengurangan dilakukan secara atomik saat transaksi.
- `transactions.total_profit` dihitung dari `taxable_amount - total_cost`, sehingga pajak tidak dianggap profit dan diskon mengurangi profit bersih.
- Produk dihapus dengan `is_active = 0`; varian yang dihapus dari form juga di-*soft-delete* (`is_active = 0`) melalui `deleted_variant_ids`.

---

## Kontrak REST API

### Base URL

```text
http://localhost/kasir-toko-api
```

Semua endpoint mengembalikan JSON dengan format standar:

```json
{
  "success": true,
  "message": "OK",
  "data": {}
}
```

### Autentikasi

Endpoint bertanda **Ya** memerlukan header:

```http
Authorization: Bearer <api_token>
Content-Type: application/json; charset=UTF-8
Accept: application/json
```

### Daftar Endpoint

| Method | Endpoint | Auth | Fungsi |
| :--- | :--- | :---: | :--- |
| `POST` | `/api/auth/login.php` | Tidak | Login admin, mengembalikan `api_token` dan profil |
| `POST` | `/api/auth/logout.php` | Ya | Menghapus token aktif |
| `GET` | `/api/auth/me.php` | Ya | Profil admin aktif / validasi token |
| `GET` | `/api/categories/index.php` | Ya | Daftar kategori |
| `POST` | `/api/categories/store.php` | Ya | Tambah kategori |
| `POST` | `/api/categories/update.php` | Ya | Ubah kategori |
| `POST` | `/api/categories/delete.php` | Ya | Hapus kategori |
| `GET` | `/api/products/index.php` | Ya | Daftar produk + varian (`?search=&category_id=`) |
| `POST` | `/api/products/store.php` | Ya | Tambah produk beserta varian |
| `POST` | `/api/products/update.php` | Ya | Ubah produk, varian, dan stok |
| `POST` | `/api/products/delete.php` | Ya | Soft-delete produk |
| `GET` | `/api/transactions/index.php` | Ya | Riwayat transaksi + filter & pagination |
| `GET` | `/api/transactions/show.php?id=1` | Ya | Detail transaksi + item |
| `POST` | `/api/transactions/store.php` | Ya | Simpan transaksi POS |
| `GET` | `/api/reports/summary.php` | Ya | Ringkasan laporan harian/bulanan |
| `GET` | `/api/settings/show.php` | Ya | Ambil pengaturan toko |
| `POST` | `/api/settings/update.php` | Ya | Simpan pengaturan toko |

### Kode Status

| Kode | Arti |
| :--- | :--- |
| `200` | Berhasil |
| `201` | Data berhasil dibuat |
| `204` | Preflight CORS (`OPTIONS`) |
| `401` | Token tidak ada / tidak valid / kredensial salah |
| `404` | Data tidak ditemukan |
| `405` | Method HTTP tidak sesuai |
| `409` | Konflik stok atau data duplikat |
| `422` | Validasi input gagal |
| `500` | Kesalahan server / database |

---

### Contoh: Login

**Request**

```http
POST /api/auth/login.php
Content-Type: application/json

{
  "username": "admin",
  "password": "admin123"
}
```

**Response `200`**

```json
{
  "success": true,
  "message": "Login berhasil.",
  "data": {
    "api_token": "a1b2c3d4e5f6...",
    "token_type": "Bearer",
    "admin": {
      "id": 1,
      "name": "Administrator",
      "username": "admin"
    }
  }
}
```

### Contoh: Tambah Produk + Varian

**Request**

```http
POST /api/products/store.php
Authorization: Bearer <token>
Content-Type: application/json

{
  "name": "Kopi Kapal Api",
  "category_id": 2,
  "description": "Kopi sachet",
  "variants": [
    {
      "variant_name": "Standar",
      "sku": "KOPI-01",
      "cost_price": 10000,
      "sell_price": 15000,
      "stock": 50
    }
  ]
}
```

Jika `variants` kosong atau tidak dikirim, backend otomatis membuat varian `Standar` dengan harga dan stok `0`.

**Response `201`**

```json
{
  "success": true,
  "message": "Produk berhasil ditambahkan.",
  "data": {
    "id": 12,
    "category_id": 2,
    "category_name": "Minuman",
    "name": "Kopi Kapal Api",
    "description": "Kopi sachet",
    "is_active": true,
    "created_at": "2026-12-11 09:15:00",
    "updated_at": "2026-12-11 09:15:00",
    "variants": [
      {
        "id": 24,
        "product_id": 12,
        "variant_name": "Standar",
        "sku": "KOPI-01",
        "cost_price": 10000,
        "sell_price": 15000,
        "stock": 50,
        "is_active": true,
        "created_at": "2026-12-11 09:15:00",
        "updated_at": "2026-12-11 09:15:00"
      }
    ]
  }
}
```

### Contoh: Simpan Transaksi

Harga, diskon, pajak, total, biaya, dan profit **dihitung ulang di server** dari data database. Client hanya mengirim ID varian dan qty.

**Request**

```http
POST /api/transactions/store.php
Authorization: Bearer <token>
Content-Type: application/json

{
  "items": [
    { "product_variant_id": 24, "qty": 2 }
  ],
  "discount_type": "percent",
  "discount_value": 5,
  "tax_percent": 11,
  "payment_method": "cash",
  "cash_received": 50000
}
```

**Response `201` (ringkas)**

```json
{
  "success": true,
  "message": "Transaksi berhasil disimpan.",
  "data": {
    "id": 101,
    "invoice_number": "INV-20261211-091530-A1B2",
    "admin_id": 1,
    "admin_name": "Administrator",
    "subtotal": 30000,
    "discount_type": "percent",
    "discount_value": 5,
    "discount_amount": 1500,
    "tax_percent": 11,
    "tax_amount": 3135,
    "grand_total": 31635,
    "total_cost": 20000,
    "total_profit": 8500,
    "payment_method": "cash",
    "cash_received": 50000,
    "change_amount": 18365,
    "created_at": "2026-12-11 09:15:30",
    "items": [
      {
        "id": 201,
        "transaction_id": 101,
        "product_variant_id": 24,
        "product_name_snapshot": "Kopi Kapal Api",
        "variant_name_snapshot": "Standar",
        "qty": 2,
        "cost_price_snapshot": 10000,
        "sell_price_snapshot": 15000,
        "subtotal": 30000,
        "profit": 10000
      }
    ]
  }
}
```

**Response `409` — stok tidak mencukupi**

```json
{
  "success": false,
  "message": "Stok \"Kopi Kapal Api - Standar\" tidak mencukupi. Tersedia 1, diminta 2.",
  "data": {
    "product_variant_id": 24,
    "product_name": "Kopi Kapal Api",
    "variant_name": "Standar",
    "available_stock": 1,
    "requested_qty": 2
  }
}
```

### Contoh: Laporan Ringkasan

**Request**

```http
GET /api/reports/summary.php?period=daily&date=2026-12-11
Authorization: Bearer <token>
```

Untuk bulanan: `?period=monthly&month=2026-12`.

**Response `200`**

```json
{
  "success": true,
  "message": "OK",
  "data": {
    "period": {
      "type": "daily",
      "label": "11 December 2026",
      "start": "2026-12-11",
      "end": "2026-12-11"
    },
    "summary": {
      "total_revenue": 1250000,
      "total_profit": 310000,
      "total_cost": 940000,
      "transaction_count": 18,
      "items_sold": 64,
      "items_revenue": 1245000
    },
    "payment_methods": [
      { "method": "cash", "label": "Tunai", "transaction_count": 12, "total": 800000 },
      { "method": "qris", "label": "QRIS", "transaction_count": 4, "total": 300000 },
      { "method": "transfer", "label": "Transfer", "transaction_count": 2, "total": 150000 }
    ],
    "top_products": [
      {
        "product_name": "Kopi Kapal Api",
        "variant_name": "Standar",
        "qty_sold": 24,
        "revenue": 36000
      }
    ]
  }
}
```

### Contoh: Pengaturan Toko

**Request**

```http
POST /api/settings/update.php
Authorization: Bearer <token>
Content-Type: application/json

{
  "store_name": "Toko Berkah",
  "store_address": "Jl. Merdeka No. 10",
  "store_phone": "081234567890",
  "receipt_footer": "Terima kasih telah berbelanja!",
  "default_tax_percent": 11
}
```

Semua field bersifat opsional; field yang tidak dikirim akan mempertahankan nilai sebelumnya.

---

## Prasyarat

- **PHP 8.3** (disarankan melalui [Laragon](https://laragon.org/)) dengan ekstensi `mysqli`.
- **MySQL / MariaDB** berjalan.
- **Apache** dengan `mod_rewrite` dan `mod_headers` aktif (untuk `.htaccess`).
- **Flutter SDK** yang mendukung Dart `^3.13.5`.
- **Android Studio / Android SDK** dan perangkat/emulator Android.
- Printer thermal Bluetooth (opsional untuk pengembangan; aplikasi tetap berjalan tanpa printer).

---

## Instalasi & Menjalankan Backend

1. **Letakkan folder backend di web root Laragon**

   Salin atau buat junction `backend_api` ke:

   ```text
   C:\laragon\www\kasir-toko-api
   ```

2. **Jalankan Laragon**

   Start **Apache** dan **MySQL**.

3. **Impor database**

   Melalui HeidiSQL/phpMyAdmin, jalankan file `backend_api/database/schema.sql`. Atau melalui CLI:

   ```bash
   mysql -u root -p < backend_api/database/schema.sql
   ```

   Skema akan membuat database `kasir_toko`, seluruh tabel, akun admin default, pengaturan toko, dan contoh kategori.

4. **Sesuaikan koneksi database**

   Edit [`backend_api/config/database.php`](backend_api/config/database.php):

   ```php
   define('DB_HOST', '127.0.0.1');
   define('DB_PORT', 3306);
   define('DB_USER', 'root');
   define('DB_PASS', '');
   define('DB_NAME', 'kasir_toko');
   ```

5. **Pastikan `.htaccess` terbaca**

   Apache harus mengizinkan `AllowOverride All` pada direktori tersebut agar header `Authorization` diteruskan ke PHP. File `.htaccess` sudah berisi `CGIPassAuth On`, `SetEnvIf`, dan rewrite untuk header Authorization.

6. **Verifikasi API**

   Buka:

   ```text
   http://localhost/kasir-toko-api/
   ```

   Respons yang diharapkan:

   ```json
   {
     "success": true,
     "message": "Kasir Toko API aktif",
     "data": { "name": "Kasir Toko REST API", "version": "1.0.0" }
   }
   ```

---

## Instalasi & Menjalankan Aplikasi Flutter

1. **Masuk ke folder aplikasi dan ambil dependensi**

   ```bash
   cd kasir
   flutter pub get
   ```

2. **Atur Base URL API**

   Default Base URL ditentukan otomatis oleh `ApiService`:

   | Lingkungan | Base URL default |
   | :--- | :--- |
   | Emulator Android | `http://10.0.2.2/kasir-toko-api` |
   | Windows / Web | `http://localhost/kasir-toko-api` |

   Untuk perangkat fisik, gunakan IP LAN komputer (contoh `http://192.168.1.10/kasir-toko-api`) atau URL ngrok. Base URL dapat diubah dari halaman **Login** atau **Pengaturan → Server URL** tanpa rebuild.

3. **Jalankan aplikasi**

   ```bash
   flutter run
   ```

4. **Build APK release**

   ```bash
   flutter build apk --release
   ```

   Hasil build berada di `kasir/build/app/outputs/flutter-apk/app-release.apk`.

5. **Konfigurasi printer Bluetooth**

   - Pasangkan printer thermal melalui pengaturan Bluetooth Android terlebih dahulu.
   - Buka **Pengaturan → Printer Bluetooth → Pilih Printer**.
   - Pilih perangkat, tentukan ukuran kertas (58 mm / 80 mm), lalu gunakan **Test Print**.
   - Pada Android 12+, izinkan permission `BLUETOOTH_SCAN` dan `BLUETOOTH_CONNECT` saat diminta.

> `AndroidManifest.xml` sudah mengaktifkan `android:usesCleartextTraffic="true"` agar dapat mengakses API HTTP lokal, serta permission Bluetooth untuk Android 11 ke bawah maupun Android 12+.

---

## Akun Default

Dari seed `schema.sql`:

| Field | Nilai |
| :--- | :--- |
| Username | `admin` |
| Password | `admin123` |
| Nama | Administrator |

> **Penting:** Ganti password default sebelum aplikasi digunakan di lingkungan nyata. Belum tersedia endpoint ubah password; gunakan hash baru melalui PHP:
>
> ```bash
> php -r "echo password_hash('password_baru', PASSWORD_DEFAULT), PHP_EOL;"
> ```
>
> Lalu perbarui kolom `admins.password_hash` melalui HeidiSQL/phpMyAdmin.

---

## Perhitungan Transaksi

Perhitungan dilakukan di **client** untuk tampilan keranjang dan **dihitung ulang di server** saat transaksi disimpan.

| Komponen | Rumus |
| :--- | :--- |
| Subtotal | `SUM(sell_price × qty)` |
| Diskon nominal | `min(discount_value, subtotal)` |
| Diskon persen | `subtotal × (discount_value / 100)` |
| Nominal kena pajak | `subtotal − discount_amount` |
| Pajak | `taxable_amount × (tax_percent / 100)` |
| Grand total | `taxable_amount + tax_amount` |
| Total biaya | `SUM(cost_price × qty)` |
| Profit bersih | `taxable_amount − total_cost` |
| Kembalian (tunai) | `cash_received − grand_total` |

Ketentuan:

- `discount_amount` tidak boleh melebihi `subtotal`.
- `cash_received >= grand_total` untuk pembayaran tunai; jika kurang, server mengembalikan `422`.
- Pajak tidak dihitung sebagai profit; diskon mengurangi profit bersih.
- Jika salah satu varian tidak aktif atau stoknya kurang, seluruh transaksi di-*rollback*.

---

## Pengujian

### Flutter

```bash
cd kasir
flutter analyze
flutter test
```

Unit test yang tersedia mencakup perhitungan diskon, pajak, grand total, profit, validasi qty terhadap stok, dan penyesuaian qty saat konflik stok (`kasir/test/cart_provider_test.dart`).

### PHP

Periksa sintaks seluruh file backend:

```powershell
Get-ChildItem -Recurse -Filter *.php backend_api | ForEach-Object { php -l $_.FullName }
```

Atau satu per satu:

```bash
php -l backend_api/api/transactions/store.php
```

---

## Keamanan & Catatan Produksi

- **Prepared statements:** seluruh query yang melibatkan input pengguna menggunakan `mysqli_prepare` dan `mysqli_stmt_bind_param`.
- **Validasi server-side:** nominal transaksi tidak pernah dipercaya dari client; server menghitung ulang dari harga di database.
- **Transaksi atomik:** `mysqli_begin_transaction`, `SELECT ... FOR UPDATE`, `COMMIT`, dan `ROLLBACK` mencegah stok minus saat terjadi transaksi bersamaan.
- **Token Bearer:** token 48 karakter hex disimpan di database dan dihapus saat logout. Gunakan HTTPS pada lingkungan produksi.
- **CORS:** saat ini `Access-Control-Allow-Origin: *`. Batasi origin untuk produksi.
- **Cleartext traffic:** `usesCleartextTraffic="true"` hanya cocok untuk LAN/ngrok. Untuk produksi, gunakan HTTPS dan pertimbangkan menonaktifkan cleartext.
- **Kredensial default:** segera ganti `admin` / `admin123`.
- **Backup database:** lakukan backup rutin, terutama tabel `transactions` dan `transaction_items`.

---

## Troubleshooting

| Masalah | Penyebab & Solusi |
| :--- | :--- |
| Emulator tidak bisa terhubung | Gunakan `10.0.2.2`, bukan `localhost`. `localhost` di emulator menunjuk ke perangkat emulator sendiri. |
| Perangkat fisik tidak bisa terhubung | Gunakan IP LAN komputer, pastikan satu jaringan, dan izinkan Apache/PHP di Windows Firewall. |
| `401 Token tidak ditemukan` di Laragon | Header Authorization tidak diteruskan. Pastikan `.htaccess` terbaca, `mod_rewrite`/`mod_headers` aktif, dan `AllowOverride All`. |
| Respons bukan JSON / error 500 | Periksa `DB_USER`, `DB_PASS`, dan `DB_NAME`. Pastikan MySQL berjalan dan database sudah diimpor. |
| `Koneksi database gagal` | Jalankan MySQL Laragon dan sesuaikan konfigurasi di `config/database.php`. |
| Timeout 20 detik | Periksa Server URL, koneksi jaringan, dan status Apache. |
| Printer tidak terdeteksi | Pasangkan printer lewat Bluetooth Android, aktifkan Bluetooth, dan berikan permission Android 12+. |
| Test print gagal | Pastikan printer menyala, terpasang sebagai printer default di aplikasi, dan ukuran kertas sesuai. |
| Aplikasi crash tanpa printer | Tidak seharusnya terjadi; service printer menampilkan pesan error. Jika terjadi, laporkan stack trace dari `flutter run`. |

---

## Batasan & Pengembangan Lanjutan

Batasan saat ini:

- Hanya satu peran **admin** (single role).
- QRIS dan Transfer hanya dicatat sebagai metode pembayaran; tidak ada integrasi payment gateway atau verifikasi otomatis.
- Target platform hanya **Android**.
- Belum ada UI ubah password dan belum ada fitur multi-toko.
- Stok dikelola per varian, bukan per gudang/lokasi.

Ide pengembangan:

- Multi-user dengan peran kasir/admin.
- Integrasi QRIS dinamis dan payment gateway.
- Sinkronisasi/backup cloud.
- Dukungan barcode scanner.
- Ekspor laporan ke Excel/PDF.
- Dukungan multi-outlet dan manajemen gudang.

---

## Lisensi

Proyek ini bersifat privat dan belum memiliki lisensi publik. Seluruh hak penggunaan diserahkan kepada pemilik proyek. Tambahkan file `LICENSE` jika proyek akan dipublikasikan.
