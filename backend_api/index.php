<?php
/**
 * Kasir Toko API - entry point / health check.
 */

require_once __DIR__ . '/config/response.php';

json_ok('Kasir Toko API aktif', [
    'name'    => 'Kasir Toko REST API',
    'version' => '1.0.0',
    'base_url' => (isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] === 'on' ? 'https' : 'http')
        . '://' . ($_SERVER['HTTP_HOST'] ?? 'localhost')
        . rtrim(dirname($_SERVER['SCRIPT_NAME'] ?? '/'), '/\\'),
    'endpoints' => [
        'POST /api/auth/login.php',
        'POST /api/auth/logout.php',
        'GET  /api/auth/me.php',
        'GET  /api/categories/index.php',
        'POST /api/categories/store.php',
        'POST /api/categories/update.php',
        'POST /api/categories/delete.php',
        'GET  /api/products/index.php',
        'POST /api/products/store.php',
        'POST /api/products/update.php',
        'POST /api/products/delete.php',
        'GET  /api/transactions/index.php',
        'GET  /api/transactions/show.php?id=1',
        'POST /api/transactions/store.php',
        'GET  /api/reports/summary.php',
        'GET  /api/settings/show.php',
        'POST /api/settings/update.php',
    ],
]);
