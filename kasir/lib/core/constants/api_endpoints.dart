/// Endpoint REST API Kasir Toko.
/// Semua path relatif terhadap base URL (mis. http://10.0.2.2/kasir-toko-api).
class ApiEndpoints {
  ApiEndpoints._();

  static const String login = '/api/auth/login.php';
  static const String logout = '/api/auth/logout.php';
  static const String me = '/api/auth/me.php';

  static const String categories = '/api/categories/index.php';
  static const String categoryStore = '/api/categories/store.php';
  static const String categoryUpdate = '/api/categories/update.php';
  static const String categoryDelete = '/api/categories/delete.php';

  static const String products = '/api/products/index.php';
  static const String productStore = '/api/products/store.php';
  static const String productUpdate = '/api/products/update.php';
  static const String productDelete = '/api/products/delete.php';

  static const String transactions = '/api/transactions/index.php';
  static const String transactionShow = '/api/transactions/show.php';
  static const String transactionStore = '/api/transactions/store.php';

  static const String reportSummary = '/api/reports/summary.php';

  static const String settings = '/api/settings/show.php';
  static const String settingsUpdate = '/api/settings/update.php';
}
