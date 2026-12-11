<?php
/**
 * POST /api/categories/store.php
 * Body JSON: { "name": "Sembako" }
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('POST');
require_auth();

$body = read_json_body();
$name = trim((string)($body['name'] ?? ''));

if ($name === '') {
    json_error('Nama kategori wajib diisi.', 422);
}
if (mb_strlen($name) > 100) {
    json_error('Nama kategori maksimal 100 karakter.', 422);
}

$conn = db();

$check = mysqli_prepare($conn, 'SELECT id FROM categories WHERE name = ? LIMIT 1');
mysqli_stmt_bind_param($check, 's', $name);
mysqli_stmt_execute($check);
$existing = mysqli_stmt_get_result($check);
if ($existing && mysqli_fetch_assoc($existing)) {
    mysqli_stmt_close($check);
    json_error('Nama kategori sudah dipakai.', 409);
}
mysqli_stmt_close($check);

$stmt = mysqli_prepare($conn, 'INSERT INTO categories (name) VALUES (?)');
if (!$stmt) {
    json_error('Gagal menyiapkan query.', 500);
}

mysqli_stmt_bind_param($stmt, 's', $name);
if (!mysqli_stmt_execute($stmt)) {
    mysqli_stmt_close($stmt);
    json_error('Gagal menyimpan kategori: ' . mysqli_error($conn), 500);
}
$newId = mysqli_insert_id($conn);
mysqli_stmt_close($stmt);

json_ok('Kategori berhasil ditambahkan.', [
    'id'   => (int)$newId,
    'name' => $name,
], 201);
