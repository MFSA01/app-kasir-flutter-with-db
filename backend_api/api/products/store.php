<?php
/**
 * POST /api/products/store.php
 * Body JSON:
 * {
 *   "name": "Kopi Kapal Api",
 *   "category_id": 2,
 *   "description": "Kopi sachet",
 *   "variants": [
 *     { "variant_name": "Standar", "sku": "KOPI-01", "cost_price": 1000, "sell_price": 1500, "stock": 50 }
 *   ]
 * }
 * Jika "variants" kosong, otomatis dibuat 1 varian "Standar".
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';
require_once __DIR__ . '/helpers.php';

require_method('POST');
require_auth();

$body = read_json_body();
$name = trim((string)($body['name'] ?? ''));
$description = isset($body['description']) ? trim((string)$body['description']) : null;
if ($description === '') {
    $description = null;
}
$categoryId = isset($body['category_id']) && $body['category_id'] !== '' && $body['category_id'] !== null
    ? (int)$body['category_id']
    : null;

if ($name === '') {
    json_error('Nama produk wajib diisi.', 422);
}
if (mb_strlen($name) > 150) {
    json_error('Nama produk maksimal 150 karakter.', 422);
}

$conn = db();

if ($categoryId !== null) {
    $cstmt = mysqli_prepare($conn, 'SELECT id FROM categories WHERE id = ? LIMIT 1');
    mysqli_stmt_bind_param($cstmt, 'i', $categoryId);
    mysqli_stmt_execute($cstmt);
    $cat = mysqli_fetch_assoc(mysqli_stmt_get_result($cstmt));
    mysqli_stmt_close($cstmt);
    if (!$cat) {
        json_error('Kategori tidak ditemukan.', 422);
    }
}

$rawVariants = $body['variants'] ?? [];
if (!is_array($rawVariants) || count($rawVariants) === 0) {
    $rawVariants = [['variant_name' => 'Standar', 'cost_price' => 0, 'sell_price' => 0, 'stock' => 0]];
}

$variants = [];
foreach ($rawVariants as $raw) {
    if (!is_array($raw)) {
        json_error('Format varian tidak valid.', 422);
    }
    [$variant, $error] = normalize_variant_input($raw, true);
    if ($error !== null) {
        json_error($error, 422);
    }
    $variants[] = $variant;
}

mysqli_begin_transaction($conn);

try {
    $stmt = mysqli_prepare($conn, 'INSERT INTO products (category_id, name, description) VALUES (?, ?, ?)');
    if (!$stmt) {
        throw new RuntimeException('Gagal menyiapkan query produk.');
    }
    mysqli_stmt_bind_param($stmt, 'iss', $categoryId, $name, $description);
    if (!mysqli_stmt_execute($stmt)) {
        throw new RuntimeException('Gagal menyimpan produk: ' . mysqli_error($conn));
    }
    $productId = (int)mysqli_insert_id($conn);
    mysqli_stmt_close($stmt);

    $vstmt = mysqli_prepare($conn, 'INSERT INTO product_variants
        (product_id, variant_name, sku, cost_price, sell_price, stock)
        VALUES (?, ?, ?, ?, ?, ?)');
    if (!$vstmt) {
        throw new RuntimeException('Gagal menyiapkan query varian.');
    }

    foreach ($variants as $v) {
        mysqli_stmt_bind_param(
            $vstmt,
            'issddi',
            $productId,
            $v['variant_name'],
            $v['sku'],
            $v['cost_price'],
            $v['sell_price'],
            $v['stock']
        );
        if (!mysqli_stmt_execute($vstmt)) {
            throw new RuntimeException('Gagal menyimpan varian: ' . mysqli_error($conn));
        }
    }
    mysqli_stmt_close($vstmt);

    mysqli_commit($conn);
} catch (Throwable $e) {
    mysqli_rollback($conn);
    json_error($e->getMessage(), 500);
}

$product = fetch_product($conn, $productId);
json_ok('Produk berhasil ditambahkan.', $product, 201);
