<?php
/**
 * Konfigurasi & koneksi database MySQL (procedural mysqli).
 * Sesuaikan DB_USER / DB_PASS dengan pengaturan Laragon Anda.
 */

require_once __DIR__ . '/response.php';

define('DB_HOST', '127.0.0.1');
define('DB_PORT', 3306);
define('DB_USER', 'root');
define('DB_PASS', '');
define('DB_NAME', 'kasir_toko');

// Jangan lempar exception mysqli mentah agar respons tetap JSON.
mysqli_report(MYSQLI_REPORT_OFF);

/**
 * Koneksi database singleton.
 */
function db(): mysqli
{
    static $conn = null;

    if ($conn instanceof mysqli) {
        return $conn;
    }

    $conn = @mysqli_connect(DB_HOST, DB_USER, DB_PASS, DB_NAME, DB_PORT);
    if (!$conn) {
        json_error('Koneksi database gagal: ' . mysqli_connect_error(), 500);
    }

    mysqli_set_charset($conn, 'utf8mb4');
    return $conn;
}

/**
 * Bind parameter dinamis (jumlah parameter tidak tetap) ke prepared statement.
 */
function db_bind(mysqli_stmt $stmt, string $types, array $params): void
{
    if ($types === '' || count($params) === 0) {
        return;
    }

    $refs = [$types];
    foreach ($params as $key => $value) {
        $refs[] = &$params[$key];
    }
    call_user_func_array([$stmt, 'bind_param'], $refs);
}
