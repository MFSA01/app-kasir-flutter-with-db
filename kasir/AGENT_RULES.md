# Agent Rules — Proyek Kasir Toko

1. **Source of Truth:** Selalu rujuk `PRD.md` sebelum membuat file, tabel, endpoint, atau halaman UI. Jangan menambah fitur di luar ruang lingkup (misal: payment gateway, multi-role user, atau iOS config).
2. **Backend Conventions (PHP 8.3):**
   - Gunakan **procedural `mysqli`** (`mysqli_connect`, `mysqli_prepare`, `mysqli_stmt_bind_param`, `mysqli_stmt_execute`, `mysqli_stmt_get_result`). Jangan gunakan PDO atau framework.
   - Semua endpoint wajib menyertakan header `Content-Type: application/json; charset=UTF-8` dan header CORS dasar.
   - Jangan pernah mempercayai kalkulasi `grand_total`, `total_cost`, atau `total_profit` dari client; hitung ulang dari harga database di `transactions/store.php` menggunakan MySQL Transaction (`mysqli_begin_transaction`) dan `SELECT ... FOR UPDATE`.
   - Sediakan akun seed admin default di `schema.sql` atau `seed.php`: username `admin`, password `admin123` (di-hash memakai `password_hash`).
3. **Flutter & Android Conventions:**
   - Gunakan `provider` untuk state management. Hindari package yang memerlukan code generation (`build_runner`) agar build tetap cepat dan stabil.
   - **UI/UX:** Wajib dominan putih (`#FFFFFF` / `#F8F9FA`) dengan aksen maroon (`#801828`). **Dilarang memakai `LinearGradient` / `RadialGradient`**.
   - Semua nominal uang wajib diformat Rupiah (`Rp 15.000`) menggunakan helper `CurrencyFormatter`.
   - Konfigurasikan `android/app/src/main/AndroidManifest.xml` dengan:
     - `android:usesCleartextTraffic="true"` (agar bisa akses IP lokal Laragon via HTTP)
     - Permissions: `INTERNET`, `BLUETOOTH`, `BLUETOOTH_ADMIN`, `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT` (dengan penanganan runtime permission Android 12+).
   - Jika perangkat belum terhubung ke printer atau sedang dites di emulator tanpa Bluetooth, aplikasi tidak boleh crash—tampilkan pesan status yang jelas.
4. **Verifikasi Mandiri:**
   - Setelah menulis kode PHP, jalankan `php -l` pada setiap file untuk memastikan nol syntax error.
   - Setelah menulis/mengubah kode Flutter, jalankan `flutter analyze` dan perbaiki semua error/warning kritikal sebelum melapor selesai.