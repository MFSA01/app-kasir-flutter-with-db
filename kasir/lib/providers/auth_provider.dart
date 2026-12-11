import 'package:flutter/foundation.dart';

import '../data/models/admin.dart';
import '../data/services/api_service.dart';

/// Provider autentikasi admin (single role).
class AuthProvider extends ChangeNotifier {
  AuthProvider({ApiService? apiService}) : _api = apiService ?? ApiService();

  final ApiService _api;

  bool _initializing = true;
  bool _loading = false;
  bool _authenticated = false;
  Admin? _admin;
  String? _error;
  String _baseUrl = ApiService.defaultBaseUrl;

  ApiService get api => _api;
  bool get initializing => _initializing;
  bool get isLoading => _loading;
  bool get isAuthenticated => _authenticated;
  Admin? get admin => _admin;
  String? get error => _error;
  String get baseUrl => _baseUrl;

  /// Muat sesi tersimpan lalu validasi token ke server.
  Future<void> init() async {
    try {
      await _api.load();
      _baseUrl = _api.baseUrl;

      if (_api.token != null) {
        try {
          final Map<String, dynamic> data = await _api.me();
          _admin = Admin.fromJson(data);
          _authenticated = true;
        } on ApiException catch (e) {
          if (e.isUnauthorized) {
            await _api.saveToken(null);
          }
        } catch (_) {
          // Biarkan pengguna login ulang bila sesi tidak dapat divalidasi.
        }
      }
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  /// Login dan simpan token. Mengembalikan true bila berhasil.
  Future<bool> login(String username, String password) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final Map<String, dynamic> data = await _api.login(username, password);

      final String token = (data['api_token'] ?? '').toString();
      if (token.isEmpty) {
        throw ApiException('Token login tidak diterima dari server.');
      }
      await _api.saveToken(token);

      final dynamic adminJson = data['admin'];
      _admin = adminJson is Map<String, dynamic>
          ? Admin.fromJson(adminJson)
          : Admin(id: 0, name: 'Admin', username: username);

      _authenticated = true;
      _baseUrl = _api.baseUrl;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Login gagal. Silakan coba lagi.';
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Logout dari server (best-effort) dan hapus sesi lokal.
  Future<void> logout() async {
    _loading = true;
    notifyListeners();

    try {
      await _api.logout();
    } catch (_) {
      // Tetap logout lokal walau server tidak dapat dihubungi.
    }

    await _api.saveToken(null);
    _authenticated = false;
    _admin = null;
    _error = null;
    _loading = false;
    notifyListeners();
  }

  /// Ubah Server URL dan simpan ke shared_preferences.
  Future<void> updateBaseUrl(String value) async {
    _baseUrl = await _api.saveBaseUrl(value);
    notifyListeners();
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }
}
