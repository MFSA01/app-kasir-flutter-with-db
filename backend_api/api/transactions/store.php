<?php
/**
 * POST /api/transactions/store.php
 * Body JSON:
 * {
 *   "items": [
 *     { "product_variant_id": 5, "qty": 2 },
 *     { "product_variant_id": 9, "qty": 1 }
 *   ],
 *   "discount_type": "percent",   // none | nominal | percent
 *   "discount_value": 5,
 *   "tax_percent": 11,
 *   "payment_method": "cash",     // cash | qris | transfer
 *   "cash_received": 50000
 * }
 *
 * Harga, diskon, pajak, grand_total, cost, dan profit DIHITUNG ULANG di server
 * dari data database. Stok dipotong atomik memakai SELECT ... FOR UPDATE.
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';
require_once __DIR__ . '/helpers.php';

require_method('POST');
$admin = require_auth();

$body = read_json_body();
$rawItems = $body['items'] ?? null;
$discountType = (string)($body['discount_type'] ?? 'none');
$discountValue = $body['discount_value'] ?? 0;
$taxPercent = $body['tax_percent'] ?? 0;
$paymentMethod = (string)($body['payment_method'] ?? '');
$cashReceived = $body['cash_received'] ?? 0;

if (!is_array($rawItems) || count($rawItems) === 0) {
    json_error('Keranjang tidak boleh kosong.', 422);
}
if (!in_array($discountType, ['none', 'nominal', 'percent'], true)) {
    json_error('discount_type harus none, nominal, atau percent.', 422);
}
if (!is_numeric($discountValue) || (float)$discountValue < 0) {
    json_error('discount_value tidak valid.', 422);
}
if (!is_numeric($taxPercent) || (float)$taxPercent < 0 || (float)$taxPercent > 100) {
    json_error('tax_percent harus di antara 0 dan 100.', 422);
}
if (!in_array($paymentMethod, ['cash', 'qris', 'transfer'], true)) {
    json_error('payment_method harus cash, qris, atau transfer.', 422);
}
if (!is_numeric($cashReceived) || (float)$cashReceived < 0) {
    json_error('cash_received tidak valid.', 422);
}

$discountType = $discountType;
$discountValue = $discountType === 'none' ? 0.0 : round((float)$discountValue, 2);
$taxPercent = round((float)$taxPercent, 2);
$cashReceived = round((float)$cashReceived, 2);

// Gabungkan qty untuk varian yang sama.
$qtyByVariant = [];
$variantOrder = [];
foreach ($rawItems as $item) {
    if (!is_array($item)) {
        json_error('Format item tidak valid.', 422);
    }
    $variantId = (int)($item['product_variant_id'] ?? 0);
    $qty = (int)($item['qty'] ?? 0);
    if ($variantId <= 0) {
        json_error('product_variant_id wajib diisi pada setiap item.', 422);
    }
    if ($qty <= 0) {
        json_error('Qty harus lebih dari 0.', 422);
    }
    if (!isset($qtyByVariant[$variantId])) {
        $qtyByVariant[$variantId] = 0;
        $variantOrder[] = $variantId;
    }
    $qtyByVariant[$variantId] += $qty;
}

$conn = db();
mysqli_begin_transaction($conn);

$conflictData = null;

try {
    $lines = [];
    $subtotal = 0.0;
    $totalCost = 0.0;

    $lockSql = 'SELECT v.id, v.variant_name, v.cost_price, v.sell_price, v.stock,
                       v.is_active AS variant_active,
                       p.name AS product_name, p.is_active AS product_active
                FROM product_variants v
                JOIN products p ON p.id = v.product_id
                WHERE v.id = ?
                FOR UPDATE';
    $lockStmt = mysqli_prepare($conn, $lockSql);
    if (!$lockStmt) {
        throw new RuntimeException('Gagal menyiapkan query stok.', 500);
    }

    foreach ($variantOrder as $variantId) {
        $qty = (int)$qtyByVariant[$variantId];

        mysqli_stmt_bind_param($lockStmt, 'i', $variantId);
        if (!mysqli_stmt_execute($lockStmt)) {
            throw new RuntimeException('Gagal membaca stok varian.', 500);
        }
        $row = mysqli_fetch_assoc(mysqli_stmt_get_result($lockStmt));

        if (!$row) {
            throw new RuntimeException('Varian ID ' . $variantId . ' tidak ditemukan.', 404);
        }
        if (!(int)$row['variant_active'] || !(int)$row['product_active']) {
            throw new RuntimeException('Produk/varian "' . $row['product_name'] . '" sudah tidak aktif.', 409);
        }

        $available = (int)$row['stock'];
        if ($available < $qty) {
            $conflictData = [
                'product_variant_id' => $variantId,
                'product_name'       => $row['product_name'],
                'variant_name'       => $row['variant_name'],
                'available_stock'    => $available,
                'requested_qty'      => $qty,
            ];
            mysqli_stmt_close($lockStmt);
            throw new RuntimeException(
                'Stok "' . $row['product_name'] . ' - ' . $row['variant_name'] . '" tidak mencukupi. ' .
                'Tersedia ' . $available . ', diminta ' . $qty . '.',
                409
            );
        }

        $sellPrice = round((float)$row['sell_price'], 2);
        $costPrice = round((float)$row['cost_price'], 2);
        $lineSubtotal = round($sellPrice * $qty, 2);

        $lines[] = [
            'variant_id'   => $variantId,
            'product_name' => $row['product_name'],
            'variant_name' => $row['variant_name'],
            'qty'          => $qty,
            'cost_price'   => $costPrice,
            'sell_price'   => $sellPrice,
            'subtotal'     => $lineSubtotal,
            'profit'       => round(($sellPrice - $costPrice) * $qty, 2),
        ];

        $subtotal = round($subtotal + $lineSubtotal, 2);
        $totalCost = round($totalCost + ($costPrice * $qty), 2);
    }
    mysqli_stmt_close($lockStmt);

    // ---- Kalkulasi ulang total di server ----
    $discountAmount = 0.0;
    if ($discountType === 'nominal') {
        $discountAmount = min($discountValue, $subtotal);
    } elseif ($discountType === 'percent') {
        $discountAmount = round($subtotal * ($discountValue / 100), 2);
        if ($discountAmount > $subtotal) {
            $discountAmount = $subtotal;
        }
    }
    $discountAmount = round($discountAmount, 2);

    $taxableAmount = round($subtotal - $discountAmount, 2);
    $taxAmount = round($taxableAmount * ($taxPercent / 100), 2);
    $grandTotal = round($taxableAmount + $taxAmount, 2);
    $totalProfit = round($taxableAmount - $totalCost, 2);

    if ($paymentMethod === 'cash') {
        if ($cashReceived + 0.00001 < $grandTotal) {
            $conflictData = [
                'grand_total'   => $grandTotal,
                'cash_received' => $cashReceived,
            ];
            throw new RuntimeException('Uang diterima kurang dari grand total.', 422);
        }
        $changeAmount = round($cashReceived - $grandTotal, 2);
    } else {
        $cashReceived = 0.0;
        $changeAmount = 0.0;
    }

    // ---- Nomor invoice unik ----
    $invoiceNumber = '';
    $checkStmt = mysqli_prepare($conn, 'SELECT id FROM transactions WHERE invoice_number = ? LIMIT 1');
    for ($attempt = 0; $attempt < 5; $attempt++) {
        $candidate = 'INV-' . date('Ymd-His') . '-' . strtoupper(bin2hex(random_bytes(2)));
        mysqli_stmt_bind_param($checkStmt, 's', $candidate);
        mysqli_stmt_execute($checkStmt);
        $exists = mysqli_fetch_assoc(mysqli_stmt_get_result($checkStmt));
        if (!$exists) {
            $invoiceNumber = $candidate;
            break;
        }
    }
    mysqli_stmt_close($checkStmt);

    if ($invoiceNumber === '') {
        throw new RuntimeException('Gagal membuat nomor invoice unik. Coba lagi.', 500);
    }

    // ---- Simpan header transaksi ----
    $headerSql = 'INSERT INTO transactions
        (invoice_number, admin_id, subtotal, discount_type, discount_value, discount_amount,
         tax_percent, tax_amount, grand_total, total_cost, total_profit,
         payment_method, cash_received, change_amount)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)';
    $headerStmt = mysqli_prepare($conn, $headerSql);
    if (!$headerStmt) {
        throw new RuntimeException('Gagal menyiapkan query transaksi.', 500);
    }

    $adminId = (int)$admin['id'];
    mysqli_stmt_bind_param(
        $headerStmt,
        'sidsdddddddsdd',
        $invoiceNumber,
        $adminId,
        $subtotal,
        $discountType,
        $discountValue,
        $discountAmount,
        $taxPercent,
        $taxAmount,
        $grandTotal,
        $totalCost,
        $totalProfit,
        $paymentMethod,
        $cashReceived,
        $changeAmount
    );
    if (!mysqli_stmt_execute($headerStmt)) {
        throw new RuntimeException('Gagal menyimpan transaksi: ' . mysqli_error($conn), 500);
    }
    $transactionId = (int)mysqli_insert_id($conn);
    mysqli_stmt_close($headerStmt);

    // ---- Simpan item + potong stok ----
    $itemStmt = mysqli_prepare($conn, 'INSERT INTO transaction_items
        (transaction_id, product_variant_id, product_name_snapshot, variant_name_snapshot,
         qty, cost_price_snapshot, sell_price_snapshot, subtotal, profit)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)');
    $stockStmt = mysqli_prepare($conn, 'UPDATE product_variants SET stock = stock - ? WHERE id = ?');

    if (!$itemStmt || !$stockStmt) {
        throw new RuntimeException('Gagal menyiapkan query item transaksi.', 500);
    }

    foreach ($lines as $line) {
        mysqli_stmt_bind_param(
            $itemStmt,
            'iissidddd',
            $transactionId,
            $line['variant_id'],
            $line['product_name'],
            $line['variant_name'],
            $line['qty'],
            $line['cost_price'],
            $line['sell_price'],
            $line['subtotal'],
            $line['profit']
        );
        if (!mysqli_stmt_execute($itemStmt)) {
            throw new RuntimeException('Gagal menyimpan item transaksi: ' . mysqli_error($conn), 500);
        }

        mysqli_stmt_bind_param($stockStmt, 'ii', $line['qty'], $line['variant_id']);
        if (!mysqli_stmt_execute($stockStmt)) {
            throw new RuntimeException('Gagal mengurangi stok: ' . mysqli_error($conn), 500);
        }
    }
    mysqli_stmt_close($itemStmt);
    mysqli_stmt_close($stockStmt);

    mysqli_commit($conn);
} catch (Throwable $e) {
    mysqli_rollback($conn);
    $code = (int)$e->getCode();
    if ($code < 400 || $code > 599) {
        $code = 500;
    }
    json_error($e->getMessage(), $code, $conflictData);
}

$transaction = fetch_transaction($conn, $transactionId);
json_ok('Transaksi berhasil disimpan.', $transaction, 201);
