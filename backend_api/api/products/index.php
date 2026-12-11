<?php
/**
 * GET /api/products/index.php
 * Query opsional: ?search=&category_id=
 * Header: Authorization: Bearer <token>
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';
require_once __DIR__ . '/helpers.php';

require_method('GET');
require_auth();

$search = trim((string)($_GET['search'] ?? ''));
$categoryId = isset($_GET['category_id']) && $_GET['category_id'] !== '' ? (int)$_GET['category_id'] : null;

$where = ['p.is_active = 1'];
$params = [];
$types = '';

if ($search !== '') {
    $where[] = 'p.name LIKE ?';
    $params[] = '%' . $search . '%';
    $types .= 's';
}
if ($categoryId !== null && $categoryId > 0) {
    $where[] = 'p.category_id = ?';
    $params[] = $categoryId;
    $types .= 'i';
}

$sql = 'SELECT p.id FROM products p WHERE ' . implode(' AND ', $where) . ' ORDER BY p.name ASC';
$conn = db();
$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    json_error('Gagal menyiapkan query produk.', 500);
}

db_bind($stmt, $types, $params);
mysqli_stmt_execute($stmt);
$result = mysqli_stmt_get_result($stmt);

$products = [];
while ($row = mysqli_fetch_assoc($result)) {
    $product = fetch_product($conn, (int)$row['id']);
    if ($product !== null) {
        $products[] = $product;
    }
}
mysqli_stmt_close($stmt);

json_ok('OK', $products);
