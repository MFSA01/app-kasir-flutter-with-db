<?php
/**
 * Helper respons JSON standar + CORS.
 * Format: { "success": bool, "message": string, "data": mixed }
 */

header('Content-Type: application/json; charset=UTF-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');
header('Access-Control-Max-Age: 86400');

if (isset($_SERVER['REQUEST_METHOD']) && $_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

/**
 * Kirim respons JSON lalu hentikan eksekusi.
 */
function json_response(bool $success, string $message, $data = null, int $code = 200): void
{
    http_response_code($code);
    echo json_encode([
        'success' => $success,
        'message' => $message,
        'data'    => $data,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function json_ok(string $message = 'OK', $data = null, int $code = 200): void
{
    json_response(true, $message, $data, $code);
}

function json_error(string $message, int $code = 400, $data = null): void
{
    json_response(false, $message, $data, $code);
}

/**
 * Baca body JSON (fallback ke form-data bila bukan JSON).
 */
function read_json_body(): array
{
    $raw = file_get_contents('php://input');
    if ($raw !== false && trim($raw) !== '') {
        $decoded = json_decode($raw, true);
        if (is_array($decoded)) {
            return $decoded;
        }
    }
    return is_array($_POST) ? $_POST : [];
}

/**
 * Pastikan method HTTP sesuai, jika tidak kirim 405.
 */
function require_method(string $method): void
{
    $current = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    if (strtoupper($current) !== strtoupper($method)) {
        header('Allow: ' . strtoupper($method));
        json_error('Method tidak diizinkan. Gunakan ' . strtoupper($method) . '.', 405);
    }
}
