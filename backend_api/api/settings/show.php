<?php
/**
 * GET /api/settings/show.php
 * Header: Authorization: Bearer <token>
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('GET');
require_auth();

$conn = db();

$result = mysqli_query($conn, 'SELECT * FROM store_settings WHERE id = 1 LIMIT 1');
$row = $result ? mysqli_fetch_assoc($result) : null;

if (!$row) {
    mysqli_query($conn, "INSERT INTO store_settings (id) VALUES (1)");
    $result = mysqli_query($conn, 'SELECT * FROM store_settings WHERE id = 1 LIMIT 1');
    $row = $result ? mysqli_fetch_assoc($result) : null;
}

if (!$row) {
    json_error('Gagal mengambil pengaturan toko.', 500);
}

json_ok('OK', [
    'id'                  => (int)$row['id'],
    'store_name'          => $row['store_name'],
    'store_address'       => $row['store_address'],
    'store_phone'         => $row['store_phone'],
    'receipt_footer'      => $row['receipt_footer'],
    'default_tax_percent' => (float)$row['default_tax_percent'],
    'updated_at'          => $row['updated_at'],
]);
