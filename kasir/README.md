# Kasir Toko — Mobile App (Flutter)

Aplikasi Android untuk Point of Sale (POS) dan manajemen toko kelontong. Aplikasi ini merupakan klien Flutter yang terhubung ke REST API di folder [`../backend_api`](../backend_api).

## Ringkasan

- **Platform:** Android (`minSdk 24`, portrait)
- **State management:** `provider`
- **Networking:** `http` + Bearer token
- **Fitur:** login admin, produk & varian, POS, diskon/pajak, pembayaran tunai/QRIS/transfer, struk thermal Bluetooth 58/80 mm, share struk PNG/PDF, riwayat, laporan omzet & profit, pengaturan toko.

## Menjalankan

```bash
flutter pub get
flutter run
```

Base URL API default:

| Lingkungan | Base URL |
| :--- | :--- |
| Emulator Android | `http://10.0.2.2/kasir-toko-api` |
| Windows / Web | `http://localhost/kasir-toko-api` |

Base URL dapat diubah dari halaman **Login** atau **Pengaturan → Server URL**.

## Pengujian

```bash
flutter analyze
flutter test
```

## Dokumentasi Lengkap

Instalasi backend, skema database, kontrak API, perhitungan transaksi, keamanan, dan troubleshooting tersedia di:

**[README Utama Proyek](../README.md)**

Dokumen perencanaan ada di [`PRD.md`](PRD.md) dan aturan pengembangan di [`AGENT_RULES.md`](AGENT_RULES.md).
