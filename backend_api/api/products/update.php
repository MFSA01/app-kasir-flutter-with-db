<?php
/**
 * POST /api/products/update.php
 * Body JSON:
 * {
 *   "id": 1,
 *   "name": "Kopi Kapal Api",
 *   "category_id": 2,
 *   "description": "Kopi sachet",
 *   "is_active": true,
 *   "variants": [
 *     { "id": 5, "variant_name": "Pedas", "sku": "SKU-1", "cost_price": 1000, "sell_price": 1500, "stock": 40, "is_active": true },
 *     { "variant_name": "Original", "cost_price": 1000, "sell_price": 1500, "stock": 20 }
 *   ],
 *   "deleted_variant_ids": [7, 8]
 * }
 * Varian tanpa "id" akan ditambahkan; varian di deleted_variant_ids di-soft-delete.
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';
require_once __DIR__ . '/helpers.php';

require_method('POST');
require_auth();

$body = read_json_body();
$productId = (int)($body['id'] ?? 0);

if ($productId <= 0) {
    json_error('ID produk wajib diisi.', 422);
}

$conn = db();

$current = fetch_product($conn, $productId, false);
if ($current === null) {
    json_error('Produk tidak ditemukan.', 404);
}

// ---- Merge field produk ----
$name = array_key_exists('name', $body) ? trim((string)$body['name']) : $current['name'];
if ($name === '') {
    json_error('Nama produk wajib diisi.', 422);
}
if (mb_strlen($name) > 150) {
    json_error('Nama produk maksimal 150 karakter.', 422);
}

if (array_key_exists('description', $body)) {
    $description = $body['description'] !== null ? trim((string)$body['description']) : null;
    if ($description === '') {
        $description = null;
    }
} else {
    $description = $current['description'];
}

if (array_key_exists('is_active', $body)) {
    $isActive = (int)(bool)$body['is_active'];
} else {
    $isActive = $current['is_active'] ? 1 : 0;
}

if (array_key_exists('category_id', $body)) {
    $categoryId = ($body['category_id'] === '' || $body['category_id'] === null) ? null : (int)$body['category_id'];
} else {
    $categoryId = $current['category_id'];
}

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

// ---- Siapkan data varian ----
$variantsToUpsert = null;
if (array_key_exists('variants', $body)) {
    if (!is_array($body['variants'])) {
        json_error('Format variants tidak valid.', 422);
    }
    $variantsToUpsert = [];
    foreach ($body['variants'] as $raw) {
        if (!is_array($raw)) {
            json_error('Format varian tidak valid.', 422);
        }
        $isNew = !isset($raw['id']) || (int)$raw['id'] <= 0;
        [$variant, $error] = normalize_variant_input($raw, $isNew);
        if ($error !== null) {
            json_error($error, 422);
        }
        $variantsToUpsert[] = $variant;
    }
}

$deletedIds = [];
if (array_key_exists('deleted_variant_ids', $body) && is_array($body['deleted_variant_ids'])) {
    foreach ($body['deleted_variant_ids'] as $vid) {
        $vid = (int)$vid;
        if ($vid > 0) {
            $deletedIds[] = $vid;
        }
    }
}

mysqli_begin_transaction($conn);

try {
    // Update produk
    $stmt = mysqli_prepare($conn, 'UPDATE products
        SET category_id = ?, name = ?, description = ?, is_active = ?
        WHERE id = ?');
    if (!$stmt) {
        throw new RuntimeException('Gagal menyiapkan query produk.');
    }
    mysqli_stmt_bind_param($stmt, 'issii', $categoryId, $name, $description, $isActive, $productId);
    if (!mysqli_stmt_execute($stmt)) {
        throw new RuntimeException('Gagal mengubah produk: ' . mysqli_error($conn));
    }
    mysqli_stmt_close($stmt);

    // Soft-delete varian yang diminta
    if (count($deletedIds) > 0) {
        $dstmt = mysqli_prepare($conn, 'UPDATE product_variants SET is_active = 0 WHERE product_id = ? AND id = ?');
        if (!$dstmt) {
            throw new RuntimeException('Gagal menyiapkan query hapus varian.');
        }
        foreach ($deletedIds as $vid) {
            mysqli_stmt_bind_param($dstmt, 'ii', $productId, $vid);
            if (!mysqli_stmt_execute($dstmt)) {
                throw new RuntimeException('Gagal menghapus varian: ' . mysqli_error($conn));
            }
        }
        mysqli_stmt_close($dstmt);
    }

    // Upsert varian
    if ($variantsToUpsert !== null) {
        foreach ($variantsToUpsert as $v) {
            if ($v['is_new']) {
                $istmt = mysqli_prepare($conn, 'INSERT INTO product_variants
                    (product_id, variant_name, sku, cost_price, sell_price, stock, is_active)
                    VALUES (?, ?, ?, ?, ?, ?, ?)');
                if (!$istmt) {
                    throw new RuntimeException('Gagal menyiapkan query tambah varian.');
                }
                mysqli_stmt_bind_param(
                    $istmt,
                    'issddii',
                    $productId,
                    $v['variant_name'],
                    $v['sku'],
                    $v['cost_price'],
                    $v['sell_price'],
                    $v['stock'],
                    $v['is_active']
                );
                if (!mysqli_stmt_execute($istmt)) {
                    throw new RuntimeException('Gagal menambah varian: ' . mysqli_error($conn));
                }
                mysqli_stmt_close($istmt);
            } else {
                $fstmt = mysqli_prepare($conn, 'SELECT id FROM product_variants WHERE id = ? AND product_id = ? LIMIT 1');
                $variantId = (int)$v['id'];
                mysqli_stmt_bind_param($fstmt, 'ii', $variantId, $productId);
                mysqli_stmt_execute($fstmt);
                $owned = mysqli_fetch_assoc(mysqli_stmt_get_result($fstmt));
                mysqli_stmt_close($fstmt);
                if (!$owned) {
                    throw new RuntimeException('Varian ID ' . $variantId . ' bukan milik produk ini.');
                }

                $ustmt = mysqli_prepare($conn, 'UPDATE product_variants
                    SET variant_name = ?, sku = ?, cost_price = ?, sell_price = ?, stock = ?, is_active = ?
                    WHERE id = ? AND product_id = ?');
                if (!$ustmt) {
                    throw new RuntimeException('Gagal menyiapkan query ubah varian.');
                }
                mysqli_stmt_bind_param(
                    $ustmt,
                    'ssddiiii',
                    $v['variant_name'],
                    $v['sku'],
                    $v['cost_price'],
                    $v['sell_price'],
                    $v['stock'],
                    $v['is_active'],
                    $variantId,
                    $productId
                );
                if (!mysqli_stmt_execute($ustmt)) {
                    throw new RuntimeException('Gagal mengubah varian: ' . mysqli_error($conn));
                }
                mysqli_stmt_close($ustmt);
            }
        }
    }

    // Wajib menyisakan minimal 1 varian aktif
    $cstmt = mysqli_prepare($conn, 'SELECT COUNT(*) AS total FROM product_variants WHERE product_id = ? AND is_active = 1');
    mysqli_stmt_bind_param($cstmt, 'i', $productId);
    mysqli_stmt_execute($cstmt);
    $countRow = mysqli_fetch_assoc(mysqli_stmt_get_result($cstmt));
    mysqli_stmt_close($cstmt);

    if ((int)($countRow['total'] ?? 0) < 1) {
        mysqli_rollback($conn);
        json_error('Produk wajib memiliki minimal 1 varian aktif.', 422);
    }

    mysqli_commit($conn);
} catch (Throwable $e) {
    mysqli_rollback($conn);
    json_error($e->getMessage(), 500);
}

$product = fetch_product($conn, $productId, false, true);
json_ok('Produk berhasil diubah.', $product);
