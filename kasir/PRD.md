# Product Requirements Document (PRD) — Aplikasi Mobile "Kasir Toko"

## 1. Ringkasan Proyek
Aplikasi mobile Point of Sale (POS) dan manajemen toko berbasis **Flutter (Android)** untuk **toko umum / kelontong**. Aplikasi ini berfungsi sebagai **Admin Dashboard** (single-role admin) untuk mengelola produk/varian/stok, mencatat transaksi kasir, mencetak struk ke printer thermal Bluetooth, membagikan struk digital (PDF/Gambar) ke WhatsApp, serta memantau laporan omzet dan profit harian/bulanan.

Backend menggunakan **REST API JSON (PHP 8.3 procedural `mysqli`)** yang terhubung ke database **MySQL di Laragon**.

---

## 2. Tech Stack & Struktur Proyek

### 2.1 Backend (Laragon)
- **Bahasa:** PHP 8.3 (native, procedural `mysqli`, tanpa framework berat)
- **Database:** MySQL / MariaDB (via Laragon)
- **Format API:** REST API JSON dengan autentikasi token (`Authorization: Bearer <token>`)
- **Keamanan Query:** Wajib menggunakan *prepared statements* (`mysqli_prepare`, `mysqli_stmt_bind_param`)

### 2.2 Mobile App (Flutter)
- **Target Platform:** Android only (`minSdkVersion 21`, `targetSdkVersion 34+`, orientasi *portrait*)
- **State Management:** `provider`
- **Networking:** `http` (Base URL dapat dikonfigurasi dari menu Pengaturan / file config agar fleksibel antara IP lokal LAN Laragon dan URL ngrok)
- **Local Storage:** `shared_preferences` (token login, base URL API, MAC address printer Bluetooth tersimpan)
- **Formatting:** `intl` (format mata uang Rupiah `Rp` dan tanggal lokal Indonesia)
- **Printer Thermal Bluetooth:** `print_bluetooth_thermal` + `esc_pos_utils_plus` + `permission_handler` (support kertas 58mm & 80mm)
- **Struk Digital & Share WA:** `pdf` + `screenshot` + `path_provider` + `share_plus`

### 2.3 Struktur Monorepo
```text
kasir-toko/
├── PRD.md
├── AGENT_RULES.md
├── backend_api/              # Dijalankan di Laragon (misal: C:\laragon\www\kasir-toko-api)
│   ├── config/
│   │   ├── database.php
│   │   └── response.php
│   ├── middleware/
│   │   └── auth.php
│   ├── database/
│   │   └── schema.sql
│   ├── api/
│   │   ├── auth/             # login.php, logout.php, me.php
│   │   ├── categories/       # index.php, store.php, update.php, delete.php
│   │   ├── products/         # index.php, store.php, update.php, delete.php
│   │   ├── transactions/     # index.php, show.php, store.php
│   │   ├── reports/          # summary.php
│   │   └── settings/         # show.php, update.php
│   └── index.php
└── mobile_app/               # Proyek Flutter Android
    └── lib/
        ├── main.dart
        ├── core/
        │   ├── constants/    # app_colors.dart, api_endpoints.dart
        │   ├── theme/        # app_theme.dart
        │   └── utils/        # currency_formatter.dart, receipt_builder.dart
        ├── data/
        │   ├── models/       # admin, category, product, variant, transaction, report
        │   └── services/     # api_service.dart, bluetooth_printer_service.dart, pdf_receipt_service.dart
        ├── providers/        # auth_provider, product_provider, cart_provider, transaction_provider, report_provider
        └── ui/
            ├── screens/      # login, dashboard, products, product_form, pos, checkout, receipt, history, reports, settings
            └── widgets/      # komponen reusable
```

---

## 3. Design System & UI/UX Guidelines
- **Gaya Visual:** Clean, modern, flat, minimalis, fokus keterbacaan data angka dan kecepatan input kasir.
- **Aturan Ketat:** **Dilarang menggunakan gradasi warna (no gradients)**. Gunakan warna solid dengan kontras jelas, border tipis (`1px`), dan *border radius* konsisten (`10–12px`).
- **Palet Warna (White-Dominant + Maroon Accent):**
  - Background Utama: `#F8F9FA` (Off-white bersih)
  - Surface / Card / AppBar: `#FFFFFF` (Putih solid)
  - Primary Accent (CTA, Active Tab, Tombol Bayar): `#801828` (Deep Maroon)
  - Primary Pressed / Dark Maroon: `#5E111D`
  - Soft Maroon Tint (Badge ringan, highlight item aktif): `#FDF2F4`
  - Border / Divider: `#E5E7EB`
  - Teks Utama: `#111827` (Charcoal gelap)
  - Teks Sekunder / Label: `#6B7280`
  - Status Sukses / Profit: `#15803D` (bg `#DCFCE7`)
  - Status Peringatan / Stok Menipis (`<= 5`): `#B45309` (bg `#FEF3C7`)
  - Status Error / Stok Habis: `#B91C1C` (bg `#FEE2E2`)

---

## 4. Fitur Utama & Spesifikasi Fungsional

### 4.1 Autentikasi Admin (Single Role)
- Login menggunakan `username` dan `password` (diverifikasi dengan `password_verify()` di PHP).
- Menyimpan token sesi di perangkat agar admin tidak perlu login ulang setiap membuka aplikasi.
- Tersedia tombol ubah **Server URL** (IP Laragon / ngrok) di halaman Login & Pengaturan untuk mempermudah koneksi lokal.

### 4.2 Manajemen Produk, Varian & Stok
- CRUD **Kategori** (contoh: Sembako, Minuman, Snack, Kebutuhan Rumah).
- CRUD **Produk** dengan dukungan **Varian** (ukuran/rasa/kemasan):
  - Setiap produk memiliki: Nama Produk, Kategori, Deskripsi opsional.
  - Setiap produk **wajib memiliki minimal 1 varian** di tabel `product_variants`. Jika produk tidak punya variasi khusus, sistem otomatis membuat 1 varian bernama `"Standar"`.
  - Setiap varian menyimpan: Nama Varian (misal: `Pedas`, `Original`, `600ml`, `1 Kg`), SKU (opsional), **Harga Modal (`cost_price`)**, **Harga Jual (`sell_price`)**, dan **Stok (`stock`)**.
- Fitur pencarian nama barang, filter kategori, dan indikator visual stok menipis (`<= 5`) / habis (`0`).
- Penyesuaian stok manual (restock) langsung dari halaman edit produk/varian.

### 4.3 Kasir (POS) & Checkout
- Katalog cepat dengan pencarian dan tab kategori.
- Jika produk punya >1 varian, tap produk memunculkan *bottom sheet* pilih varian (menampilkan harga & sisa stok). Jika hanya 1 varian ("Standar"), langsung masuk keranjang.
- **Keranjang Belanja:** Tambah/kurang qty (validasi tidak boleh melebihi stok tersedia), hapus item, lihat subtotal.
- **Diskon:** Pilihan tipe `Tanpa Diskon`, `Nominal (Rp)`, atau `Persen (%)`.
- **Pajak / PPN:** Input persentase pajak (mengambil nilai default dari Pengaturan Toko, misal `0%` atau `11%`, dan bisa diubah per transaksi).
- **Rumus Perhitungan Wajib:**
  - `subtotal = SUM(sell_price * qty)`
  - `discount_amount = (nominal) ? discount_value : (subtotal * discount_value / 100)` (batas maksimal `discount_amount <= subtotal`)
  - `taxable_amount = subtotal - discount_amount`
  - `tax_amount = taxable_amount * (tax_percent / 100)`
  - `grand_total = taxable_amount + tax_amount`
  - `total_cost = SUM(cost_price * qty)`
  - `total_profit = taxable_amount - total_cost` *(Pajak tidak dihitung sebagai profit; diskon mengurangi profit bersih)*
- **Metode Pembayaran (Pencatatan Saja — Tanpa Payment Gateway):**
  - **Tunai:** Input nominal uang diterima, preset tombol uang pas / pecahan cepat, hitung kembalian otomatis (`cash_received - grand_total`). Validasi `cash_received >= grand_total`.
  - **QRIS:** Hanya pencatatan status lunas via QRIS (opsional tampilkan gambar QRIS statis milik toko jika diunggah/diatur, atau langsung konfirmasi "Tandai Lunas via QRIS").
  - **Transfer:** Hanya pencatatan status lunas via Transfer Bank.
- **Pengurangan Stok Atomik:** Saat transaksi disimpan di backend, wajib memakai MySQL Transaction (`mysqli_begin_transaction` + `SELECT ... FOR UPDATE`). Jika stok varian tidak mencukupi, transaksi di-rollback dan kembalikan HTTP `409 Conflict`.

### 4.4 Struk Digital & Printer Thermal Bluetooth
- Setelah checkout berhasil, tampil halaman **Struk Transaksi** yang memuat: Nama Toko, Alamat, No. HP, No. Invoice, Tanggal/Jam, daftar item + varian + qty + harga, Subtotal, Diskon, Pajak, Grand Total, Metode Bayar, Uang Diterima & Kembalian (jika tunai), dan pesan footer.
- **Cetak Bluetooth (ESC/POS):**
  - Halaman Pengaturan Printer: scan perangkat Bluetooth ter-pair, pilih & simpan printer default, pilih ukuran kertas (`58mm` atau `80mm`), tombol *Test Print*.
  - Tombol **Cetak Struk** di halaman transaksi selesai & di detail riwayat transaksi.
- **Struk Digital (Share ke WhatsApp):**
  - Tombol **Bagikan Gambar (PNG)** dan **Bagikan PDF** menggunakan `share_plus` agar bisa langsung dikirim ke WhatsApp pembeli.

### 4.5 Riwayat Transaksi & Laporan Omzet/Profit
- **Riwayat Transaksi:** List transaksi terbaru dengan filter rentang tanggal, pencarian nomor invoice, dan filter metode bayar. Tap item membuka detail transaksi lengkap beserta tombol cetak ulang / share struk.
- **Laporan Ringkasan:**
  - Toggle periode: **Harian** (pilih tanggal, default hari ini) dan **Bulanan** (pilih bulan & tahun, default bulan ini).
  - Kartu metrik utama: **Total Omzet (`grand_total`)**, **Total Profit Bersih (`total_profit`)**, **Total Transaksi**, dan **Total Item Terjual**.
  - Rincian omzet per metode pembayaran (Tunai, QRIS, Transfer).
  - Daftar **5 Produk/Varian Terlaris** pada periode terpilih.

### 4.6 Pengaturan Toko
- Edit Nama Toko, Alamat, Nomor HP, Footer Struk, dan Default Pajak (%).
- Pengaturan Printer Thermal Bluetooth.
- Pengaturan URL Server API & tombol Logout.

---

## 5. Skema Database MySQL (`kasir_toko`)

```sql
CREATE DATABASE IF NOT EXISTS kasir_toko CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE kasir_toko;

CREATE TABLE admins (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    username VARCHAR(50) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    api_token VARCHAR(128) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE store_settings (
    id INT PRIMARY KEY DEFAULT 1,
    store_name VARCHAR(120) NOT NULL DEFAULT 'Toko Kelontong',
    store_address TEXT NULL,
    store_phone VARCHAR(30) NULL,
    receipt_footer VARCHAR(255) DEFAULT 'Terima kasih telah berbelanja!',
    default_tax_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE categories (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE products (
    id INT AUTO_INCREMENT PRIMARY KEY,
    category_id INT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_products_category FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE SET NULL
);

CREATE TABLE product_variants (
    id INT AUTO_INCREMENT PRIMARY KEY,
    product_id INT NOT NULL,
    variant_name VARCHAR(100) NOT NULL DEFAULT 'Standar',
    sku VARCHAR(60) NULL,
    cost_price DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    sell_price DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    stock INT NOT NULL DEFAULT 0,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_variants_product FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
);

CREATE TABLE transactions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    invoice_number VARCHAR(40) NOT NULL UNIQUE,
    admin_id INT NOT NULL,
    subtotal DECIMAL(15,2) NOT NULL,
    discount_type ENUM('none', 'nominal', 'percent') NOT NULL DEFAULT 'none',
    discount_value DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    discount_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    tax_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    tax_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    grand_total DECIMAL(15,2) NOT NULL,
    total_cost DECIMAL(15,2) NOT NULL,
    total_profit DECIMAL(15,2) NOT NULL,
    payment_method ENUM('cash', 'qris', 'transfer') NOT NULL,
    cash_received DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    change_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_transactions_created_at (created_at),
    CONSTRAINT fk_transactions_admin FOREIGN KEY (admin_id) REFERENCES admins(id)
);

CREATE TABLE transaction_items (
    id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_id INT NOT NULL,
    product_variant_id INT NULL,
    product_name_snapshot VARCHAR(150) NOT NULL,
    variant_name_snapshot VARCHAR(100) NOT NULL,
    qty INT NOT NULL,
    cost_price_snapshot DECIMAL(15,2) NOT NULL,
    sell_price_snapshot DECIMAL(15,2) NOT NULL,
    subtotal DECIMAL(15,2) NOT NULL,
    profit DECIMAL(15,2) NOT NULL,
    CONSTRAINT fk_items_transaction FOREIGN KEY (transaction_id) REFERENCES transactions(id) ON DELETE CASCADE,
    CONSTRAINT fk_items_variant FOREIGN KEY (product_variant_id) REFERENCES product_variants(id) ON DELETE SET NULL
);
```

*(Catatan: `transaction_items` menyimpan snapshot nama, harga modal, dan harga jual saat transaksi terjadi agar perubahan harga produk di masa depan tidak merusak akurasi laporan profit historis.)*

---

## 6. Kontrak REST API

Format respons standar:
```json
{
  "success": true,
  "message": "OK",
  "data": {}
}
```

| Method | Endpoint | Auth | Fungsi |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/auth/login.php` | Tidak | Login admin, mengembalikan `api_token` & profil admin |
| `POST` | `/api/auth/logout.php` | Ya | Hapus `api_token` aktif |
| `GET` | `/api/categories/index.php` | Ya | List semua kategori |
| `POST` | `/api/categories/store.php` | Ya | Tambah kategori |
| `POST` | `/api/categories/update.php` | Ya | Edit kategori (`id`, `name`) |
| `POST` | `/api/categories/delete.php` | Ya | Hapus kategori (`id`) |
| `GET` | `/api/products/index.php` | Ya | List produk + nested array `variants` (support `?search=&category_id=`) |
| `POST` | `/api/products/store.php` | Ya | Buat produk beserta array `variants` |
| `POST` | `/api/products/update.php` | Ya | Update produk beserta tambah/edit/hapus varian & stok |
| `POST` | `/api/products/delete.php` | Ya | Soft-delete produk (`is_active = 0`) |
| `GET` | `/api/transactions/index.php` | Ya | Riwayat transaksi (support `?start_date=&end_date=&payment_method=&search=`) |
| `GET` | `/api/transactions/show.php?id=1` | Ya | Detail transaksi + array `items` |
| `POST` | `/api/transactions/store.php` | Ya | Simpan transaksi POS, hitung ulang total di server, potong stok atomik |
| `GET` | `/api/reports/summary.php` | Ya | Laporan `?period=daily&date=YYYY-MM-DD` atau `?period=monthly&month=YYYY-MM` |
| `GET` | `/api/settings/show.php` | Ya | Ambil pengaturan toko |
| `POST` | `/api/settings/update.php` | Ya | Simpan pengaturan toko |