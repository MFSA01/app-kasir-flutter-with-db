<?php
/**
 * POST /api/categories/delete.php
 * Body JSON: { "id": 1 }
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('POST');
require_auth();

$body = read_json_body();
$id = (int)($body['id'] ?? 0);

if ($id <= 0) {
    json_error('ID kategori wajib diisi.', 422);
}

$conn = db();

$find = mysqli_prepare($conn, 'SELECT id FROM categories WHERE id = ? LIMIT 1');
mysqli_stmt_bind_param($find, 'i', $id);
mysqli_stmt_execute($find);
$row = mysqli_fetch_assoc(mysqli_stmt_get_result($find));
mysqli_stmt_close($find);

if (!$row) {
    json_error('Kategori tidak ditemukan.', 404);
}

$stmt = mysqli_prepare($conn, 'DELETE FROM categories WHERE id = ?');
mysqli_stmt_bind_param($stmt, 'i', $id);
if (!mysqli_stmt_execute($stmt)) {
    mysqli_stmt_close($stmt);
    json_error('Gagal menghapus kategori: ' . mysqli_error($conn), 500);
}
mysqli_stmt_close($stmt);

json_ok('Kategori berhasil dihapus.', ['id' => $id]);
