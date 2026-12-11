<?php
/**
 * Helper transaksi: mengambil detail transaksi + item.
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';

function fetch_transaction(mysqli $conn, int $id): ?array
{
    $sql = 'SELECT t.*, a.name AS admin_name
            FROM transactions t
            LEFT JOIN admins a ON a.id = t.admin_id
            WHERE t.id = ? LIMIT 1';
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

    $istmt = mysqli_prepare($conn, 'SELECT id, transaction_id, product_variant_id, product_name_snapshot,
            variant_name_snapshot, qty, cost_price_snapshot, sell_price_snapshot, subtotal, profit
            FROM transaction_items WHERE transaction_id = ? ORDER BY id ASC');
    mysqli_stmt_bind_param($istmt, 'i', $id);
    mysqli_stmt_execute($istmt);
    $ires = mysqli_stmt_get_result($istmt);

    $items = [];
    while ($item = mysqli_fetch_assoc($ires)) {
        $items[] = [
            'id'                   => (int)$item['id'],
            'transaction_id'       => (int)$item['transaction_id'],
            'product_variant_id'   => $item['product_variant_id'] === null ? null : (int)$item['product_variant_id'],
            'product_name_snapshot' => $item['product_name_snapshot'],
            'variant_name_snapshot' => $item['variant_name_snapshot'],
            'qty'                  => (int)$item['qty'],
            'cost_price_snapshot'  => (float)$item['cost_price_snapshot'],
            'sell_price_snapshot'  => (float)$item['sell_price_snapshot'],
            'subtotal'             => (float)$item['subtotal'],
            'profit'               => (float)$item['profit'],
        ];
    }
    mysqli_stmt_close($istmt);

    return [
        'id'              => (int)$row['id'],
        'invoice_number'  => $row['invoice_number'],
        'admin_id'        => (int)$row['admin_id'],
        'admin_name'      => $row['admin_name'],
        'subtotal'        => (float)$row['subtotal'],
        'discount_type'   => $row['discount_type'],
        'discount_value'  => (float)$row['discount_value'],
        'discount_amount' => (float)$row['discount_amount'],
        'tax_percent'     => (float)$row['tax_percent'],
        'tax_amount'      => (float)$row['tax_amount'],
        'grand_total'     => (float)$row['grand_total'],
        'total_cost'      => (float)$row['total_cost'],
        'total_profit'    => (float)$row['total_profit'],
        'payment_method'  => $row['payment_method'],
        'cash_received'   => (float)$row['cash_received'],
        'change_amount'   => (float)$row['change_amount'],
        'created_at'      => $row['created_at'],
        'items'           => $items,
    ];
}
