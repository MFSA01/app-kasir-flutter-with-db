<?php
/**
 * POST /api/auth/login.php
 * Body JSON: { "username": "admin", "password": "admin123" }
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';

require_method('POST');

$body = read_json_body();
$username = trim((string)($body['username'] ?? ''));
$password = (string)($body['password'] ?? '');

if ($username === '' || $password === '') {
    json_error('Username dan password wajib diisi.', 422);
}

$conn = db();
$stmt = mysqli_prepare($conn, 'SELECT id, name, username, password_hash FROM admins WHERE username = ? LIMIT 1');
if (!$stmt) {
    json_error('Gagal menyiapkan query login.', 500);
}

mysqli_stmt_bind_param($stmt, 's', $username);
mysqli_stmt_execute($stmt);
$result = mysqli_stmt_get_result($stmt);
$admin = $result ? mysqli_fetch_assoc($result) : null;
mysqli_stmt_close($stmt);

if (!$admin || !password_verify($password, $admin['password_hash'])) {
    json_error('Username atau password salah.', 401);
}

$token = bin2hex(random_bytes(24));

$update = mysqli_prepare($conn, 'UPDATE admins SET api_token = ? WHERE id = ?');
if (!$update) {
    json_error('Gagal membuat sesi login.', 500);
}

$adminId = (int)$admin['id'];
mysqli_stmt_bind_param($update, 'si', $token, $adminId);
if (!mysqli_stmt_execute($update)) {
    mysqli_stmt_close($update);
    json_error('Gagal menyimpan token login.', 500);
}
mysqli_stmt_close($update);

json_ok('Login berhasil.', [
    'api_token' => $token,
    'token_type' => 'Bearer',
    'admin' => [
        'id'       => $adminId,
        'name'     => $admin['name'],
        'username' => $admin['username'],
    ],
]);
