<?php
/**
 * GET /api/transactions/index.php
 * Query opsional:
 *   start_date=YYYY-MM-DD
 *   end_date=YYYY-MM-DD
 *   payment_method=cash|qris|transfer
 *   search=INV-...
 *   page=1&limit=100
 * Header: Authorization: Bearer <token>
 */

require_once __DIR__ . '/../../config/response.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../middleware/auth.php';
require_once __DIR__ . '/helpers.php';

require_method('GET');
require_auth();

$where = [];
$params = [];
$types = '';

$startDate = trim((string)($_GET['start_date'] ?? ''));
$endDate = trim((string)($_GET['end_date'] ?? ''));
$paymentMethod = trim((string)($_GET['payment_method'] ?? ''));
$search = trim((string)($_GET['search'] ?? ''));

if ($startDate !== '') {
    if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $startDate)) {
        json_error('Format start_date harus YYYY-MM-DD.', 422);
    }
    $where[] = 't.created_at >= ?';
    $params[] = $startDate . ' 00:00:00';
    $types .= 's';
}

if ($endDate !== '') {
    if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $endDate)) {
        json_error('Format end_date harus YYYY-MM-DD.', 422);
    }
    $where[] = 't.created_at <= ?';
    $params[] = $endDate . ' 23:59:59';
    $types .= 's';
}

if ($paymentMethod !== '') {
    if (!in_array($paymentMethod, ['cash', 'qris', 'transfer'], true)) {
        json_error('payment_method harus cash, qris, atau transfer.', 422);
    }
    $where[] = 't.payment_method = ?';
    $params[] = $paymentMethod;
    $types .= 's';
}

if ($search !== '') {
    $where[] = 't.invoice_number LIKE ?';
    $params[] = '%' . $search . '%';
    $types .= 's';
}

$page = isset($_GET['page']) ? max(1, (int)$_GET['page']) : 1;
$limit = isset($_GET['limit']) ? (int)$_GET['limit'] : 100;
if ($limit < 1) {
    $limit = 100;
}
if ($limit > 500) {
    $limit = 500;
}
$offset = ($page - 1) * $limit;

$sql = 'SELECT t.id, t.invoice_number, t.admin_id, a.name AS admin_name,
               t.subtotal, t.discount_type, t.discount_value, t.discount_amount,
               t.tax_percent, t.tax_amount, t.grand_total, t.total_cost, t.total_profit,
               t.payment_method, t.cash_received, t.change_amount, t.created_at,
               (SELECT COALESCE(SUM(ti.qty), 0) FROM transaction_items ti WHERE ti.transaction_id = t.id) AS item_qty
        FROM transactions t
        LEFT JOIN admins a ON a.id = t.admin_id';

if (count($where) > 0) {
    $sql .= ' WHERE ' . implode(' AND ', $where);
}

$sql .= ' ORDER BY t.created_at DESC, t.id DESC LIMIT ? OFFSET ?';
$params[] = $limit;
$params[] = $offset;
$types .= 'ii';

$conn = db();
$stmt = mysqli_prepare($conn, $sql);
if (!$stmt) {
    json_error('Gagal menyiapkan query transaksi.', 500);
}
db_bind($stmt, $types, $params);
mysqli_stmt_execute($stmt);
$result = mysqli_stmt_get_result($stmt);

$transactions = [];
while ($row = mysqli_fetch_assoc($result)) {
    $transactions[] = [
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
        'item_qty'        => (int)$row['item_qty'],
        'created_at'      => $row['created_at'],
    ];
}
mysqli_stmt_close($stmt);

json_ok('OK', $transactions);
