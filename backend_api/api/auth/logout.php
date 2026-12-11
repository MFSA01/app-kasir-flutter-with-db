<?php
/**
 * POST /api/auth/logout.php
 * Header: Authorization: Bearer <token>
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('POST');
$admin = require_auth();

$conn = db();
$stmt = mysqli_prepare($conn, 'UPDATE admins SET api_token = NULL WHERE id = ?');
if (!$stmt) {
    json_error('Gagal menyiapkan query logout.', 500);
}

$adminId = (int)$admin['id'];
mysqli_stmt_bind_param($stmt, 'i', $adminId);

if (!mysqli_stmt_execute($stmt)) {
    mysqli_stmt_close($stmt);
    json_error('Gagal menghapus token login.', 500);
}
mysqli_stmt_close($stmt);

json_ok('Logout berhasil.');
