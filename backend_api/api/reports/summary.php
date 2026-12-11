<?php
/**
 * GET /api/reports/summary.php
 * Query:
 *   period=daily&date=YYYY-MM-DD
 *   period=monthly&month=YYYY-MM
 * Header: Authorization: Bearer <token>
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';

require_method('GET');
require_auth();

$period = strtolower(trim((string)($_GET['period'] ?? 'daily')));

if ($period === 'daily') {
    $date = trim((string)($_GET['date'] ?? date('Y-m-d')));
    if (!preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $date, $m) || !checkdate((int)$m[2], (int)$m[3], (int)$m[1])) {
        json_error('Format date harus YYYY-MM-DD yang valid.', 422);
    }
    $startAt = $date . ' 00:00:00';
    $endAt = $date . ' 23:59:59';
    $label = date('d F Y', strtotime($date));
    $range = ['start' => $date, 'end' => $date];
} elseif ($period === 'monthly') {
    $month = trim((string)($_GET['month'] ?? date('Y-m')));
    if (!preg_match('/^(\d{4})-(\d{2})$/', $month, $m) || (int)$m[2] < 1 || (int)$m[2] > 12) {
        json_error('Format month harus YYYY-MM yang valid.', 422);
    }
    $monthStart = $month . '-01';
    $daysInMonth = (int)date('t', strtotime($monthStart));
    $monthEnd = $month . '-' . str_pad((string)$daysInMonth, 2, '0', STR_PAD_LEFT);
    $startAt = $monthStart . ' 00:00:00';
    $endAt = $monthEnd . ' 23:59:59';
    $label = date('F Y', strtotime($monthStart));
    $range = ['start' => $monthStart, 'end' => $monthEnd];
} else {
    json_error('period harus daily atau monthly.', 422);
}

$conn = db();

// ---- Ringkasan utama ----
$sumSql = 'SELECT COALESCE(SUM(grand_total), 0) AS total_revenue,
                  COALESCE(SUM(total_profit), 0) AS total_profit,
                  COALESCE(SUM(total_cost), 0) AS total_cost,
                  COUNT(*) AS transaction_count
           FROM transactions
           WHERE created_at BETWEEN ? AND ?';
$stmt = mysqli_prepare($conn, $sumSql);
mysqli_stmt_bind_param($stmt, 'ss', $startAt, $endAt);
mysqli_stmt_execute($stmt);
$summaryRow = mysqli_fetch_assoc(mysqli_stmt_get_result($stmt));
mysqli_stmt_close($stmt);

// ---- Total item terjual ----
$itemSql = 'SELECT COALESCE(SUM(ti.qty), 0) AS items_sold,
                   COALESCE(SUM(ti.subtotal), 0) AS items_revenue
            FROM transaction_items ti
            JOIN transactions t ON t.id = ti.transaction_id
            WHERE t.created_at BETWEEN ? AND ?';
$stmt = mysqli_prepare($conn, $itemSql);
mysqli_stmt_bind_param($stmt, 'ss', $startAt, $endAt);
mysqli_stmt_execute($stmt);
$itemRow = mysqli_fetch_assoc(mysqli_stmt_get_result($stmt));
mysqli_stmt_close($stmt);

// ---- Breakdown metode pembayaran ----
$paySql = 'SELECT payment_method, COUNT(*) AS transaction_count, COALESCE(SUM(grand_total), 0) AS total
           FROM transactions
           WHERE created_at BETWEEN ? AND ?
           GROUP BY payment_method';
$stmt = mysqli_prepare($conn, $paySql);
mysqli_stmt_bind_param($stmt, 'ss', $startAt, $endAt);
mysqli_stmt_execute($stmt);
$payRes = mysqli_stmt_get_result($stmt);

$paymentMap = [
    'cash'     => ['method' => 'cash', 'label' => 'Tunai', 'transaction_count' => 0, 'total' => 0.0],
    'qris'     => ['method' => 'qris', 'label' => 'QRIS', 'transaction_count' => 0, 'total' => 0.0],
    'transfer' => ['method' => 'transfer', 'label' => 'Transfer', 'transaction_count' => 0, 'total' => 0.0],
];
while ($row = mysqli_fetch_assoc($payRes)) {
    $method = $row['payment_method'];
    if (isset($paymentMap[$method])) {
        $paymentMap[$method]['transaction_count'] = (int)$row['transaction_count'];
        $paymentMap[$method]['total'] = (float)$row['total'];
    }
}
mysqli_stmt_close($stmt);

// ---- Top 5 produk/varian terlaris ----
$topSql = 'SELECT ti.product_name_snapshot AS product_name,
                  ti.variant_name_snapshot AS variant_name,
                  SUM(ti.qty) AS qty_sold,
                  SUM(ti.subtotal) AS revenue
           FROM transaction_items ti
           JOIN transactions t ON t.id = ti.transaction_id
           WHERE t.created_at BETWEEN ? AND ?
           GROUP BY ti.product_name_snapshot, ti.variant_name_snapshot
           ORDER BY qty_sold DESC, revenue DESC
           LIMIT 5';
$stmt = mysqli_prepare($conn, $topSql);
mysqli_stmt_bind_param($stmt, 'ss', $startAt, $endAt);
mysqli_stmt_execute($stmt);
$topRes = mysqli_stmt_get_result($stmt);

$topProducts = [];
while ($row = mysqli_fetch_assoc($topRes)) {
    $topProducts[] = [
        'product_name' => $row['product_name'],
        'variant_name' => $row['variant_name'],
        'qty_sold'     => (int)$row['qty_sold'],
        'revenue'      => (float)$row['revenue'],
    ];
}
mysqli_stmt_close($stmt);

json_ok('OK', [
    'period' => [
        'type'  => $period,
        'label' => $label,
        'start' => $range['start'],
        'end'   => $range['end'],
    ],
    'summary' => [
        'total_revenue'     => (float)$summaryRow['total_revenue'],
        'total_profit'      => (float)$summaryRow['total_profit'],
        'total_cost'        => (float)$summaryRow['total_cost'],
        'transaction_count' => (int)$summaryRow['transaction_count'],
        'items_sold'        => (int)$itemRow['items_sold'],
        'items_revenue'     => (float)$itemRow['items_revenue'],
    ],
    'payment_methods' => array_values($paymentMap),
    'top_products'    => $topProducts,
]);
