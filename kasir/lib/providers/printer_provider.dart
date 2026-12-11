import 'package:flutter/foundation.dart';

import '../data/models/store_settings_model.dart';
import '../data/models/transaction_model.dart';
import '../data/services/bluetooth_printer_service.dart';

/// Provider status & konfigurasi printer thermal Bluetooth.
class PrinterProvider extends ChangeNotifier {
  PrinterProvider({BluetoothPrinterService? service})
    : _service = service ?? BluetoothPrinterService();

  final BluetoothPrinterService _service;

  PrinterConfig? _config;
  List<PrinterDevice> _devices = <PrinterDevice>[];
  bool _loading = false;
  bool _scanning = false;
  bool _printing = false;
  String? _error;

  PrinterConfig? get config => _config;
  List<PrinterDevice> get devices => _devices;
  bool get loading => _loading;
  bool get scanning => _scanning;
  bool get printing => _printing;
  String? get error => _error;
  bool get hasPrinter => _config != null;

  Future<void> init() async {
    _loading = true;
    notifyListeners();
    try {
      _config = await _service.loadConfig();
      _error = null;
    } catch (_) {
      _error = 'Gagal memuat pengaturan printer.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<List<PrinterDevice>> scanPrinters() async {
    _scanning = true;
    _error = null;
    notifyListeners();
    try {
      _devices = await _service.getPairedPrinters();
      return _devices;
    } on PrinterException catch (e) {
      _error = e.message;
      return <PrinterDevice>[];
    } catch (_) {
      _error = 'Gagal memindai printer Bluetooth.';
      return <PrinterDevice>[];
    } finally {
      _scanning = false;
      notifyListeners();
    }
  }

  Future<bool> selectPrinter(
    PrinterDevice device, {
    PrinterPaperSize? paperSize,
  }) async {
    final PrinterPaperSize size =
        paperSize ?? _config?.paperSize ?? PrinterPaperSize.mm58;
    _error = null;
    notifyListeners();
    try {
      final PrinterConfig config = PrinterConfig(
        name: device.name,
        macAddress: device.macAddress,
        paperSize: size,
      );
      await _service.saveConfig(config);
      _config = config;
      return true;
    } catch (_) {
      _error = 'Gagal menyimpan printer.';
      return false;
    } finally {
      notifyListeners();
    }
  }

  Future<bool> setPaperSize(PrinterPaperSize paperSize) async {
    final PrinterConfig? current = _config;
    if (current == null) {
      return false;
    }
    _error = null;
    try {
      await _service.savePaperSize(paperSize);
      _config = current.copyWith(paperSize: paperSize);
      notifyListeners();
      return true;
    } catch (_) {
      _error = 'Gagal menyimpan ukuran kertas.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> removePrinter() async {
    try {
      await _service.clearConfig();
      _config = null;
      _error = null;
      notifyListeners();
      return true;
    } catch (_) {
      _error = 'Gagal menghapus printer.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> printTransaction({
    required TransactionModel transaction,
    required StoreSettingsModel settings,
  }) async {
    _printing = true;
    _error = null;
    notifyListeners();
    try {
      await _service.printTransaction(
        transaction: transaction,
        settings: settings,
      );
      return true;
    } on PrinterException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Gagal mencetak struk ke printer.';
      return false;
    } finally {
      _printing = false;
      notifyListeners();
    }
  }

  Future<bool> printTest({required StoreSettingsModel settings}) async {
    _printing = true;
    _error = null;
    notifyListeners();
    try {
      await _service.printTest(settings: settings);
      return true;
    } on PrinterException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Test print gagal. Periksa printer Bluetooth.';
      return false;
    } finally {
      _printing = false;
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
