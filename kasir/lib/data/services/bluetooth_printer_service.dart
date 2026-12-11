import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../models/store_settings_model.dart';
import '../models/transaction_model.dart';

/// Ukuran kertas printer thermal.
enum PrinterPaperSize { mm58, mm80 }

extension PrinterPaperSizeX on PrinterPaperSize {
  String get storageValue {
    switch (this) {
      case PrinterPaperSize.mm58:
        return '58';
      case PrinterPaperSize.mm80:
        return '80';
    }
  }

  String get label {
    switch (this) {
      case PrinterPaperSize.mm58:
        return '58 mm';
      case PrinterPaperSize.mm80:
        return '80 mm';
    }
  }

  PaperSize get escPosSize {
    switch (this) {
      case PrinterPaperSize.mm58:
        return PaperSize.mm58;
      case PrinterPaperSize.mm80:
        return PaperSize.mm80;
    }
  }

  static PrinterPaperSize fromStorage(String? value) {
    return value == '80' ? PrinterPaperSize.mm80 : PrinterPaperSize.mm58;
  }
}

/// Printer Bluetooth yang sudah dipasangkan dengan perangkat.
class PrinterDevice {
  const PrinterDevice({required this.name, required this.macAddress});

  final String name;
  final String macAddress;

  String get displayName =>
      name.trim().isEmpty ? macAddress : '$name ($macAddress)';
}

/// Konfigurasi printer yang disimpan di perangkat.
class PrinterConfig {
  const PrinterConfig({
    required this.name,
    required this.macAddress,
    this.paperSize = PrinterPaperSize.mm58,
  });

  final String name;
  final String macAddress;
  final PrinterPaperSize paperSize;

  PrinterConfig copyWith({PrinterPaperSize? paperSize}) {
    return PrinterConfig(
      name: name,
      macAddress: macAddress,
      paperSize: paperSize ?? this.paperSize,
    );
  }
}

class PrinterException implements Exception {
  PrinterException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Service cetak struk ke printer thermal Bluetooth.
class BluetoothPrinterService {
  static const String _macKey = 'printer_mac_address';
  static const String _nameKey = 'printer_name';
  static const String _paperKey = 'printer_paper_size';

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<PrinterConfig?> loadConfig() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? mac = prefs.getString(_macKey);
    if (mac == null || mac.trim().isEmpty) {
      return null;
    }
    return PrinterConfig(
      name: prefs.getString(_nameKey) ?? 'Printer Bluetooth',
      macAddress: mac,
      paperSize: PrinterPaperSizeX.fromStorage(prefs.getString(_paperKey)),
    );
  }

  Future<void> saveConfig(PrinterConfig config) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_macKey, config.macAddress);
    await prefs.setString(_nameKey, config.name);
    await prefs.setString(_paperKey, config.paperSize.storageValue);
  }

  Future<void> savePaperSize(PrinterPaperSize paperSize) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paperKey, paperSize.storageValue);
  }

  Future<void> clearConfig() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_macKey);
    await prefs.remove(_nameKey);
    await prefs.remove(_paperKey);
  }

  /// Minta izin Bluetooth. Pada Android 12+ memakai permission_handler;
  /// pada versi lama plugin akan melaporkan izin sebagai tersedia.
  Future<void> requestPermissions() async {
    if (!isSupported) {
      throw PrinterException(
        'Printer thermal hanya tersedia di aplikasi Android.',
      );
    }

    try {
      final PermissionStatus scan = await Permission.bluetoothScan.request();
      final PermissionStatus connect = await Permission.bluetoothConnect
          .request();

      if (scan.isGranted && connect.isGranted) {
        return;
      }

      if (scan.isPermanentlyDenied || connect.isPermanentlyDenied) {
        throw PrinterException(
          'Izin Bluetooth ditolak permanen. Buka pengaturan aplikasi '
          'untuk mengaktifkan izin Bluetooth.',
        );
      }

      final bool legacyGranted =
          await PrintBluetoothThermal.isPermissionBluetoothGranted;
      if (!legacyGranted) {
        throw PrinterException(
          'Izin Bluetooth diperlukan untuk menghubungkan printer.',
        );
      }
    } on PrinterException {
      rethrow;
    } catch (_) {
      final bool legacyGranted =
          await PrintBluetoothThermal.isPermissionBluetoothGranted;
      if (!legacyGranted) {
        throw PrinterException(
          'Tidak dapat meminta izin Bluetooth. Periksa pengaturan aplikasi.',
        );
      }
    }
  }

  Future<bool> isBluetoothEnabled() async {
    if (!isSupported) {
      return false;
    }
    return PrintBluetoothThermal.bluetoothEnabled;
  }

  Future<List<PrinterDevice>> getPairedPrinters() async {
    await _ensureReady();
    final List<BluetoothInfo> devices =
        await PrintBluetoothThermal.pairedBluetooths;
    return devices
        .map(
          (BluetoothInfo device) =>
              PrinterDevice(name: device.name, macAddress: device.macAdress),
        )
        .toList();
  }

  Future<void> printTransaction({
    required TransactionModel transaction,
    required StoreSettingsModel settings,
  }) async {
    final PrinterConfig? config = await loadConfig();
    if (config == null) {
      throw PrinterException(
        'Printer belum dipilih. Atur printer di menu Pengaturan.',
      );
    }

    await _ensureReady();
    await _sendBytes(
      macAddress: config.macAddress,
      bytes: await _buildReceiptBytes(
        transaction: transaction,
        settings: settings,
        paperSize: config.paperSize,
      ),
    );
  }

  Future<void> printTest({required StoreSettingsModel settings}) async {
    final PrinterConfig? config = await loadConfig();
    if (config == null) {
      throw PrinterException(
        'Printer belum dipilih. Atur printer di menu Pengaturan.',
      );
    }

    await _ensureReady();
    await _sendBytes(
      macAddress: config.macAddress,
      bytes: await _buildReceiptBytes(
        transaction: null,
        settings: settings,
        paperSize: config.paperSize,
        isTest: true,
      ),
    );
  }

  Future<void> _ensureReady() async {
    if (!isSupported) {
      throw PrinterException(
        'Printer thermal hanya tersedia di aplikasi Android.',
      );
    }
    await requestPermissions();
    if (!await isBluetoothEnabled()) {
      throw PrinterException(
        'Bluetooth tidak aktif. Nyalakan Bluetooth lalu coba lagi.',
      );
    }
  }

  Future<void> _sendBytes({
    required String macAddress,
    required List<int> bytes,
  }) async {
    final bool connected = await PrintBluetoothThermal.connect(
      macPrinterAddress: macAddress,
    );
    if (!connected) {
      throw PrinterException(
        'Gagal terhubung ke printer. Pastikan printer menyala dan '
        'sudah dipasangkan.',
      );
    }

    try {
      final bool written = await PrintBluetoothThermal.writeBytes(bytes);
      if (!written) {
        throw PrinterException('Gagal mengirim data struk ke printer.');
      }
    } finally {
      try {
        await PrintBluetoothThermal.disconnect;
      } catch (_) {
        // Koneksi akan dilepas otomatis oleh printer bila sudah selesai.
      }
    }
  }

  Future<List<int>> _buildReceiptBytes({
    required TransactionModel? transaction,
    required StoreSettingsModel settings,
    required PrinterPaperSize paperSize,
    bool isTest = false,
  }) async {
    final CapabilityProfile profile = await CapabilityProfile.load();
    final Generator generator = Generator(paperSize.escPosSize, profile);
    final int lineWidth = paperSize == PrinterPaperSize.mm80 ? 48 : 32;

    const PosStyles centerBold = PosStyles(align: PosAlign.center, bold: true);
    const PosStyles center = PosStyles(align: PosAlign.center);
    const PosStyles bold = PosStyles(bold: true);
    const PosStyles rightBold = PosStyles(align: PosAlign.right, bold: true);

    List<int> bytes = <int>[];
    bytes += generator.reset();

    bytes += generator.text(
      settings.storeName,
      styles: centerBold.copyWith(
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    );
    if ((settings.storeAddress ?? '').trim().isNotEmpty) {
      bytes += generator.text(settings.storeAddress!.trim(), styles: center);
    }
    if ((settings.storePhone ?? '').trim().isNotEmpty) {
      bytes += generator.text(settings.storePhone!.trim(), styles: center);
    }
    bytes += generator.text('-' * lineWidth, styles: center);

    if (isTest || transaction == null) {
      bytes += generator.text('TEST PRINT', styles: centerBold);
      bytes += generator.text('Printer berhasil terhubung.', styles: center);
      bytes += generator.text(
        'Ukuran kertas: ${paperSize.label}',
        styles: center,
      );
      bytes += generator.text(
        AppDateFormatter.dateTime(DateTime.now()),
        styles: center,
      );
      bytes += generator.text('-' * lineWidth, styles: center);
      bytes += generator.text(
        (settings.receiptFooter ?? '').trim().isEmpty
            ? 'Terima kasih telah berbelanja!'
            : settings.receiptFooter!.trim(),
        styles: center,
      );
      bytes += generator.feed(2);
      bytes += generator.cut();
      return bytes;
    }

    bytes += generator.text('No. ${transaction.invoiceNumber}');
    bytes += generator.text(
      'Tanggal: ${AppDateFormatter.fromApi(transaction.createdAt)}',
    );
    if ((transaction.adminName ?? '').trim().isNotEmpty) {
      bytes += generator.text('Kasir: ${transaction.adminName}');
    }
    bytes += generator.text('-' * lineWidth, styles: center);

    for (final TransactionItemModel item in transaction.items) {
      bytes += generator.row(<PosColumn>[
        PosColumn(text: item.displayName, width: 8, styles: bold),
        PosColumn(
          text: CurrencyFormatter.format(item.subtotal),
          width: 4,
          styles: rightBold,
        ),
      ]);
      bytes += generator.row(<PosColumn>[
        PosColumn(
          text:
              '${item.qty} x ${CurrencyFormatter.format(item.sellPriceSnapshot)}',
          width: 8,
        ),
        PosColumn(text: '', width: 4),
      ]);
    }

    bytes += generator.text('-' * lineWidth, styles: center);
    bytes += _amountRow(
      generator,
      label: 'Subtotal',
      value: CurrencyFormatter.format(transaction.subtotal),
    );
    if (transaction.discountAmount > 0) {
      bytes += _amountRow(
        generator,
        label: _discountLabel(transaction),
        value: '-${CurrencyFormatter.format(transaction.discountAmount)}',
      );
    }
    if (transaction.taxAmount > 0) {
      bytes += _amountRow(
        generator,
        label: 'Pajak (${_numberText(transaction.taxPercent)}%)',
        value: CurrencyFormatter.format(transaction.taxAmount),
      );
    }
    bytes += _amountRow(
      generator,
      label: 'Grand Total',
      value: CurrencyFormatter.format(transaction.grandTotal),
      bold: true,
    );
    bytes += _amountRow(
      generator,
      label: 'Metode',
      value: transaction.paymentMethodLabel,
    );
    if (transaction.isCash) {
      bytes += _amountRow(
        generator,
        label: 'Tunai',
        value: CurrencyFormatter.format(transaction.cashReceived),
      );
      bytes += _amountRow(
        generator,
        label: 'Kembalian',
        value: CurrencyFormatter.format(transaction.changeAmount),
      );
    }

    bytes += generator.text('-' * lineWidth, styles: center);
    bytes += generator.text(
      (settings.receiptFooter ?? '').trim().isEmpty
          ? 'Terima kasih telah berbelanja!'
          : settings.receiptFooter!.trim(),
      styles: center,
    );
    bytes += generator.feed(2);
    bytes += generator.cut();
    return bytes;
  }

  List<int> _amountRow(
    Generator generator, {
    required String label,
    required String value,
    bool bold = false,
  }) {
    final PosStyles style = bold
        ? const PosStyles(bold: true, align: PosAlign.right)
        : const PosStyles(align: PosAlign.right);
    return generator.row(<PosColumn>[
      PosColumn(
        text: label,
        width: 7,
        styles: bold ? const PosStyles(bold: true) : const PosStyles(),
      ),
      PosColumn(text: value, width: 5, styles: style),
    ]);
  }

  String _discountLabel(TransactionModel transaction) {
    if (transaction.discountType == 'percent') {
      return 'Diskon (${_numberText(transaction.discountValue)}%)';
    }
    return 'Diskon';
  }

  String _numberText(num value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }
}
