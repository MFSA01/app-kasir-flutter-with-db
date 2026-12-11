<?php
/**
 * POST /api/categories/update.php
 * Body JSON: { "id": 1, "name": "Sembako Baru" }
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('POST');
require_auth();

$body = read_json_body();
$id = (int)($body['id'] ?? 0);
$name = trim((string)($body['name'] ?? ''));

if ($id <= 0) {
    json_error('ID kategori wajib diisi.', 422);
}
if ($name === '') {
    json_error('Nama kategori wajib diisi.', 422);
}
if (mb_strlen($name) > 100) {
    json_error('Nama kategori maksimal 100 karakter.', 422);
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

$check = mysqli_prepare($conn, 'SELECT id FROM categories WHERE name = ? AND id <> ? LIMIT 1');
mysqli_stmt_bind_param($check, 'si', $name, $id);
mysqli_stmt_execute($check);
$dupe = mysqli_fetch_assoc(mysqli_stmt_get_result($check));
mysqli_stmt_close($check);

if ($dupe) {
    json_error('Nama kategori sudah dipakai.', 409);
}

$stmt = mysqli_prepare($conn, 'UPDATE categories SET name = ? WHERE id = ?');
mysqli_stmt_bind_param($stmt, 'si', $name, $id);
if (!mysqli_stmt_execute($stmt)) {
    mysqli_stmt_close($stmt);
    json_error('Gagal mengubah kategori: ' . mysqli_error($conn), 500);
}
mysqli_stmt_close($stmt);

json_ok('Kategori berhasil diubah.', [
    'id'   => $id,
    'name' => $name,
]);
