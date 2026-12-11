<?php
/**
 * Middleware autentikasi token Bearer.
 * Token disimpan di kolom admins.api_token.
 */

require_once __DIR__ . '/../config/response.php';
require_once __DIR__ . '/../config/database.php';

/**
 * Ambil token dari header Authorization.
 */
function bearer_token(): string
{
    $header = '';

    if (isset($_SERVER['HTTP_AUTHORIZATION'])) {
        $header = $_SERVER['HTTP_AUTHORIZATION'];
    } elseif (isset($_SERVER['REDIRECT_HTTP_AUTHORIZATION'])) {
        $header = $_SERVER['REDIRECT_HTTP_AUTHORIZATION'];
    } elseif (function_exists('getallheaders')) {
        foreach (getallheaders() as $key => $value) {
            if (strcasecmp($key, 'Authorization') === 0) {
                $header = $value;
                break;
            }
        }
    }

    if (preg_match('/Bearer\s+(.+)/i', trim($header), $m)) {
        return trim($m[1]);
    }

    return '';
}

/**
 * Wajib login. Mengembalikan baris admin aktif atau mengirim 401.
 */
function require_auth(): array
{
    $token = bearer_token();
    if ($token === '') {
        json_error('Token tidak ditemukan. Sertakan header Authorization: Bearer <token>.', 401);
    }

    $conn = db();
    $sql = 'SELECT id, name, username, created_at FROM admins WHERE api_token = ? LIMIT 1';
    $stmt = mysqli_prepare($conn, $sql);
    if (!$stmt) {
        json_error('Gagal menyiapkan query autentikasi.', 500);
    }

    mysqli_stmt_bind_param($stmt, 's', $token);
    mysqli_stmt_execute($stmt);
    $result = mysqli_stmt_get_result($stmt);
    $admin = $result ? mysqli_fetch_assoc($result) : null;
    mysqli_stmt_close($stmt);

    if (!$admin) {
        json_error('Token tidak valid atau sudah kedaluwarsa. Silakan login ulang.', 401);
    }

    return $admin;
}
