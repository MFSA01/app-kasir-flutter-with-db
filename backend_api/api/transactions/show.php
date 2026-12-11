<?php
/**
 * GET /api/transactions/show.php?id=1
 * Header: Authorization: Bearer <token>
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';
require_once __DIR__ . '/helpers.php';

require_method('GET');
require_auth();

$id = (int)($_GET['id'] ?? 0);
if ($id <= 0) {
    json_error('Parameter id wajib diisi.', 422);
}

$conn = db();
$transaction = fetch_transaction($conn, $id);

if ($transaction === null) {
    json_error('Transaksi tidak ditemukan.', 404);
}

json_ok('OK', $transaction);
