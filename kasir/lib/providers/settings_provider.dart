import 'package:flutter/foundation.dart';

import '../data/models/store_settings_model.dart';
import '../data/services/api_service.dart';

/// Provider pengaturan toko (dipakai untuk pajak default & identitas struk).
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._api);

  ApiService _api;

  StoreSettingsModel? _settings;
  bool _loading = false;
  bool _saving = false;
  String? _error;
  bool _initialized = false;

  StoreSettingsModel? get settings => _settings;
  bool get loading => _loading;
  bool get saving => _saving;
  String? get error => _error;
  double get defaultTaxPercent => _settings?.defaultTaxPercent ?? 0;

  void attachApi(ApiService api) {
    _api = api;
  }

  Future<void> ensureLoaded() async {
    if (_initialized && _settings != null) {
      return;
    }
    _initialized = true;
    await load();
  }

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      _settings = await _api.fetchStoreSettings();
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Gagal memuat pengaturan toko.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> save({
    required String storeName,
    String? storeAddress,
    String? storePhone,
    String? receiptFooter,
    required double defaultTaxPercent,
  }) async {
    _saving = true;
    _error = null;
    notifyListeners();

    try {
      final StoreSettingsModel payload = StoreSettingsModel(
        storeName: storeName,
        storeAddress: storeAddress,
        storePhone: storePhone,
        receiptFooter: receiptFooter,
        defaultTaxPercent: defaultTaxPercent,
      );
      _settings = await _api.updateStoreSettings(payload.toUpdatePayload());
      _initialized = true;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Gagal menyimpan pengaturan toko.';
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }
}
