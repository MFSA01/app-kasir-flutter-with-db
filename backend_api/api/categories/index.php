<?php
/**
 * GET /api/categories/index.php
 * Header: Authorization: Bearer <token>
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('GET');
require_auth();

$conn = db();
$sql = 'SELECT c.id, c.name, c.created_at,
               (SELECT COUNT(*) FROM products p WHERE p.category_id = c.id AND p.is_active = 1) AS product_count
        FROM categories c
        ORDER BY c.name ASC';
$result = mysqli_query($conn, $sql);
if ($result === false) {
    json_error('Gagal mengambil kategori: ' . mysqli_error($conn), 500);
}

$categories = [];
while ($row = mysqli_fetch_assoc($result)) {
    $row['id'] = (int)$row['id'];
    $row['product_count'] = (int)$row['product_count'];
    $categories[] = $row;
}

json_ok('OK', $categories);
