<?php
/**
 * POST /api/settings/update.php
 * Body JSON (semua field opsional):
 * {
 *   "store_name": "Toko Kelontong",
 *   "store_address": "Jl. Contoh No. 1",
 *   "store_phone": "081234567890",
 *   "receipt_footer": "Terima kasih telah berbelanja!",
 *   "default_tax_percent": 11
 * }
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('POST');
require_auth();

$body = read_json_body();
$conn = db();

$result = mysqli_query($conn, 'SELECT * FROM store_settings WHERE id = 1 LIMIT 1');
$current = $result ? mysqli_fetch_assoc($result) : null;

if (!$current) {
    mysqli_query($conn, 'INSERT INTO store_settings (id) VALUES (1)');
    $result = mysqli_query($conn, 'SELECT * FROM store_settings WHERE id = 1 LIMIT 1');
    $current = $result ? mysqli_fetch_assoc($result) : null;
    if (!$current) {
        json_error('Gagal mengambil pengaturan toko.', 500);
    }
}

$storeName = array_key_exists('store_name', $body) ? trim((string)$body['store_name']) : $current['store_name'];
if ($storeName === '') {
    json_error('Nama toko wajib diisi.', 422);
}
if (mb_strlen($storeName) > 120) {
    json_error('Nama toko maksimal 120 karakter.', 422);
}

$storeAddress = array_key_exists('store_address', $body)
    ? ($body['store_address'] === null ? null : trim((string)$body['store_address']))
    : $current['store_address'];
if ($storeAddress === '') {
    $storeAddress = null;
}

$storePhone = array_key_exists('store_phone', $body)
    ? ($body['store_phone'] === null ? null : trim((string)$body['store_phone']))
    : $current['store_phone'];
if ($storePhone === '') {
    $storePhone = null;
}
if ($storePhone !== null && mb_strlen($storePhone) > 30) {
    json_error('Nomor HP maksimal 30 karakter.', 422);
}

$receiptFooter = array_key_exists('receipt_footer', $body)
    ? ($body['receipt_footer'] === null ? null : trim((string)$body['receipt_footer']))
    : $current['receipt_footer'];
if ($receiptFooter !== null && mb_strlen($receiptFooter) > 255) {
    json_error('Footer struk maksimal 255 karakter.', 422);
}

$taxPercent = array_key_exists('default_tax_percent', $body)
    ? $body['default_tax_percent']
    : $current['default_tax_percent'];
if (!is_numeric($taxPercent) || (float)$taxPercent < 0 || (float)$taxPercent > 100) {
    json_error('default_tax_percent harus di antara 0 dan 100.', 422);
}
$taxPercent = round((float)$taxPercent, 2);

$stmt = mysqli_prepare($conn, 'UPDATE store_settings
    SET store_name = ?, store_address = ?, store_phone = ?, receipt_footer = ?, default_tax_percent = ?
    WHERE id = 1');
if (!$stmt) {
    json_error('Gagal menyiapkan query pengaturan.', 500);
}

mysqli_stmt_bind_param($stmt, 'ssssd', $storeName, $storeAddress, $storePhone, $receiptFooter, $taxPercent);
if (!mysqli_stmt_execute($stmt)) {
    mysqli_stmt_close($stmt);
    json_error('Gagal menyimpan pengaturan: ' . mysqli_error($conn), 500);
}
mysqli_stmt_close($stmt);

json_ok('Pengaturan toko berhasil disimpan.', [
    'id'                  => 1,
    'store_name'          => $storeName,
    'store_address'       => $storeAddress,
    'store_phone'         => $storePhone,
    'receipt_footer'      => $receiptFooter,
    'default_tax_percent' => $taxPercent,
]);
