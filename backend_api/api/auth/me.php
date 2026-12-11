<?php
/**
 * GET /api/auth/me.php
 * Header: Authorization: Bearer <token>
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('GET');
$admin = require_auth();

json_ok('OK', [
    'id'         => (int)$admin['id'],
    'name'       => $admin['name'],
    'username'   => $admin['username'],
    'created_at' => $admin['created_at'],
]);
