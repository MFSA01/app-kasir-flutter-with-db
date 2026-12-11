<?php
/**
 * Helper produk & varian (dipakai store/update/delete).
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';

/**
 * Ambil 1 produk beserta variannya.
 */
function fetch_product(mysqli $conn, int $id, bool $activeOnly = true, bool $activeVariantsOnly = true): ?array
{
    $sql = 'SELECT p.id, p.category_id, p.name, p.description, p.is_active,
                   p.created_at, p.updated_at, c.name AS category_name
            FROM products p
            LEFT JOIN categories c ON c.id = p.category_id
            WHERE p.id = ?';
    if ($activeOnly) {
        $sql .= ' AND p.is_active = 1';
    }
    $sql .= ' LIMIT 1';

    $stmt = mysqli_prepare($conn, $sql);
    if (!$stmt) {
        return null;
    }
    mysqli_stmt_bind_param($stmt, 'i', $id);
    mysqli_stmt_execute($stmt);
    $row = mysqli_fetch_assoc(mysqli_stmt_get_result($stmt));
    mysqli_stmt_close($stmt);

    if (!$row) {
        return null;
    }

    $vsql = 'SELECT id, product_id, variant_name, sku, cost_price, sell_price, stock, is_active, created_at, updated_at
             FROM product_variants WHERE product_id = ?';
    if ($activeVariantsOnly) {
        $vsql .= ' AND is_active = 1';
    }
    $vsql .= ' ORDER BY id ASC';

    $vstmt = mysqli_prepare($conn, $vsql);
    mysqli_stmt_bind_param($vstmt, 'i', $id);
    mysqli_stmt_execute($vstmt);
    $vres = mysqli_stmt_get_result($vstmt);

    $variants = [];
    while ($v = mysqli_fetch_assoc($vres)) {
        $variants[] = [
            'id'           => (int)$v['id'],
            'product_id'   => (int)$v['product_id'],
            'variant_name' => $v['variant_name'],
            'sku'          => $v['sku'],
            'cost_price'   => (float)$v['cost_price'],
            'sell_price'   => (float)$v['sell_price'],
            'stock'        => (int)$v['stock'],
            'is_active'    => (bool)(int)$v['is_active'],
            'created_at'   => $v['created_at'],
            'updated_at'   => $v['updated_at'],
        ];
    }
    mysqli_stmt_close($vstmt);

    return [
        'id'            => (int)$row['id'],
        'category_id'   => $row['category_id'] === null ? null : (int)$row['category_id'],
        'category_name' => $row['category_name'],
        'name'          => $row['name'],
        'description'   => $row['description'],
        'is_active'     => (bool)(int)$row['is_active'],
        'created_at'    => $row['created_at'],
        'updated_at'    => $row['updated_at'],
        'variants'      => $variants,
    ];
}

/**
 * Validasi & normalisasi 1 varian dari body request.
 * Mengembalikan array [data, error|null].
 */
function normalize_variant_input(array $v, bool $isNew): array
{
    $name = trim((string)($v['variant_name'] ?? ''));

    if ($name === '') {
        $name = 'Standar';
    }
    if (mb_strlen($name) > 100) {
        return [null, 'Nama varian maksimal 100 karakter.'];
    }

    $sku = isset($v['sku']) && trim((string)$v['sku']) !== '' ? trim((string)$v['sku']) : null;
    if ($sku !== null && mb_strlen($sku) > 60) {
        return [null, 'SKU maksimal 60 karakter.'];
    }

    $cost = $v['cost_price'] ?? 0;
    $sell = $v['sell_price'] ?? 0;
    $stock = $v['stock'] ?? 0;

    if (!is_numeric($cost) || (float)$cost < 0) {
        return [null, 'Harga modal tidak valid.'];
    }
    if (!is_numeric($sell) || (float)$sell < 0) {
        return [null, 'Harga jual tidak valid.'];
    }
    if (!is_numeric($stock) || (int)$stock < 0) {
        return [null, 'Stok tidak valid.'];
    }

    return [[
        'id'           => isset($v['id']) ? (int)$v['id'] : 0,
        'variant_name' => $name,
        'sku'          => $sku,
        'cost_price'   => round((float)$cost, 2),
        'sell_price'   => round((float)$sell, 2),
        'stock'        => (int)$stock,
        'is_active'    => isset($v['is_active']) ? (int)(bool)$v['is_active'] : 1,
        'is_new'       => $isNew,
    ], null];
}
