import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/store_settings_model.dart';
import '../../data/services/bluetooth_printer_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/printer_provider.dart';
import '../../providers/settings_provider.dart';
import '../widgets/server_url_dialog.dart';

/// Pengaturan toko, printer thermal, server, dan akun.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _storeNameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _footerController = TextEditingController();
  final TextEditingController _taxController = TextEditingController();

  bool _populated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _load();
    });
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _footerController.dispose();
    _taxController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final SettingsProvider settings = context.read<SettingsProvider>();
    await settings.ensureLoaded();
    if (!mounted) {
      return;
    }
    _populateControllers(settings.settings);
  }

  void _populateControllers(StoreSettingsModel? settings) {
    if (settings == null || _populated) {
      return;
    }
    _storeNameController.text = settings.storeName;
    _addressController.text = settings.storeAddress ?? '';
    _phoneController.text = settings.storePhone ?? '';
    _footerController.text = settings.receiptFooter ?? '';
    _taxController.text = _numberText(settings.defaultTaxPercent);
    setState(() => _populated = true);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveStore() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final SettingsProvider provider = context.read<SettingsProvider>();
    final bool ok = await provider.save(
      storeName: _storeNameController.text.trim(),
      storeAddress: _emptyToNull(_addressController.text),
      storePhone: _emptyToNull(_phoneController.text),
      receiptFooter: _emptyToNull(_footerController.text),
      defaultTaxPercent: _parseDecimal(_taxController.text) ?? 0,
    );
    if (!mounted) {
      return;
    }
    if (ok) {
      _showMessage('Pengaturan toko berhasil disimpan.');
    } else {
      _showMessage(provider.error ?? 'Gagal menyimpan pengaturan toko.');
    }
  }

  Future<void> _scanPrinter(PrinterProvider printer) async {
    final List<PrinterDevice> devices = await printer.scanPrinters();
    if (!mounted) {
      return;
    }
    if (devices.isEmpty) {
      _showMessage(
        printer.error ??
            'Tidak ada printer Bluetooth yang dipasangkan. '
                'Pasangkan printer dari pengaturan Bluetooth Android.',
      );
      printer.clearError();
      return;
    }

    final PrinterDevice? selected = await showModalBottomSheet<PrinterDevice>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 4, 8, 10),
                child: Text(
                  'Pilih Printer Bluetooth',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              for (final PrinterDevice device in devices)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  leading: const Icon(
                    Icons.print_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    device.name.trim().isEmpty
                        ? 'Printer Bluetooth'
                        : device.name,
                    style: const TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    device.macAddress,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(device),
                ),
            ],
          ),
        );
      },
    );

    if (selected == null || !mounted) {
      return;
    }
    final bool ok = await printer.selectPrinter(selected);
    if (!mounted) {
      return;
    }
    _showMessage(
      ok
          ? 'Printer ${selected.displayName} disimpan.'
          : printer.error ?? 'Gagal menyimpan printer.',
    );
    printer.clearError();
  }

  Future<void> _testPrint(
    PrinterProvider printer,
    SettingsProvider settings,
  ) async {
    final StoreSettingsModel store =
        settings.settings ?? StoreSettingsModel.fallback;
    final bool ok = await printer.printTest(settings: store);
    if (!mounted) {
      return;
    }
    _showMessage(
      ok
          ? 'Test print dikirim ke printer.'
          : printer.error ?? 'Test print gagal.',
    );
    printer.clearError();
  }

  Future<void> _removePrinter(PrinterProvider printer) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Printer'),
          content: const Text(
            'Printer tersimpan akan dihapus dari aplikasi. '
            'Pasangan Bluetooth di Android tidak berubah.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await printer.removePrinter();
    }
  }

  Future<void> _openServerUrl(SettingsProvider settings) async {
    final bool saved = await showServerUrlDialog(context);
    if (!saved || !mounted) {
      return;
    }
    await settings.load();
    if (mounted) {
      _showMessage('Server URL diperbarui.');
    }
  }

  Future<void> _confirmLogout() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Anda akan keluar dari sesi admin ini.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final PrinterProvider printer = context.watch<PrinterProvider>();

    if (settings.settings != null && !_populated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _populateControllers(settings.settings);
        }
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Muat ulang pengaturan',
            onPressed: settings.loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          _AccountCard(
            name: auth.admin?.name ?? 'Admin',
            username: auth.admin?.username ?? '-',
          ),
          const SizedBox(height: 20),
          const _SectionLabel('Pengaturan Toko'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: settings.settings == null && settings.loading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  : Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          TextFormField(
                            controller: _storeNameController,
                            textInputAction: TextInputAction.next,
                            maxLength: 120,
                            decoration: const InputDecoration(
                              labelText: 'Nama Toko',
                              prefixIcon: Icon(Icons.storefront_outlined),
                              counterText: '',
                            ),
                            validator: (String? value) {
                              if ((value ?? '').trim().isEmpty) {
                                return 'Nama toko wajib diisi.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _addressController,
                            textInputAction: TextInputAction.next,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Alamat',
                              alignLabelWithHint: true,
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            maxLength: 30,
                            decoration: const InputDecoration(
                              labelText: 'Nomor HP',
                              prefixIcon: Icon(Icons.phone_outlined),
                              counterText: '',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _footerController,
                            maxLength: 255,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Footer Struk',
                              hintText: 'Terima kasih telah berbelanja!',
                              alignLabelWithHint: true,
                              prefixIcon: Icon(Icons.notes_outlined),
                              counterText: '',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _taxController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Pajak Default',
                              prefixIcon: Icon(Icons.percent_rounded),
                              suffixText: '%',
                            ),
                            validator: (String? value) {
                              final double? parsed = _parseDecimal(value ?? '');
                              if (parsed == null ||
                                  parsed < 0 ||
                                  parsed > 100) {
                                return 'Pajak harus 0–100%.';
                              }
                              return null;
                            },
                          ),
                          if (settings.error != null) ...<Widget>[
                            const SizedBox(height: 12),
                            _ErrorBanner(message: settings.error!),
                          ],
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: settings.saving ? null : _saveStore,
                              child: settings.saving
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.white,
                                      ),
                                    )
                                  : const Text('Simpan Pengaturan Toko'),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 20),
          const _SectionLabel('Printer Bluetooth'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primaryTint,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.print_outlined,
                          color: AppColors.primary,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              printer.config?.name.trim().isNotEmpty == true
                                  ? printer.config!.name
                                  : 'Belum ada printer',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              printer.config == null
                                  ? 'Pilih printer yang sudah dipasangkan.'
                                  : printer.config!.macAddress,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final PrinterPaperSize size
                          in PrinterPaperSize.values)
                        ChoiceChip(
                          label: Text(
                            'Kertas ${size.label}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          selected:
                              (printer.config?.paperSize ??
                                  PrinterPaperSize.mm58) ==
                              size,
                          showCheckmark: false,
                          selectedColor: AppColors.primaryTint,
                          side: BorderSide(
                            color:
                                (printer.config?.paperSize ??
                                        PrinterPaperSize.mm58) ==
                                    size
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                          onSelected: printer.config == null
                              ? null
                              : (_) => printer.setPaperSize(size),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: printer.scanning
                              ? null
                              : () => _scanPrinter(printer),
                          icon: printer.scanning
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.bluetooth_searching, size: 18),
                          label: Text(
                            printer.config == null
                                ? 'Pilih Printer'
                                : 'Ganti Printer',
                            style: const TextStyle(fontSize: 12),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                        ),
                      ),
                      if (printer.config != null) ...<Widget>[
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: printer.printing
                                ? null
                                : () => _testPrint(printer, settings),
                            icon: printer.printing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.white,
                                    ),
                                  )
                                : const Icon(Icons.print_rounded, size: 18),
                            label: const Text(
                              'Test Print',
                              style: TextStyle(fontSize: 12),
                            ),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (printer.config != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _removePrinter(printer),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                        ),
                        label: const Text('Hapus Printer'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                  if (printer.error != null) ...<Widget>[
                    const SizedBox(height: 8),
                    _ErrorBanner(message: printer.error!),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const _SectionLabel('Koneksi Server'),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.dns_outlined, color: AppColors.primary),
              title: const Text('Server URL'),
              subtitle: Text(
                auth.baseUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _openServerUrl(settings),
            ),
          ),
          const SizedBox(height: 20),
          const _SectionLabel('Akun'),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Logout'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'Kasir Toko v1.0.0',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.name, required this.username});

  final String name;
  final String username;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.primaryTint,
              child: const Icon(
                Icons.person_outline_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    username,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: AppColors.textSecondary,
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _emptyToNull(String value) {
  final String trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

double? _parseDecimal(String value) {
  final String normalized = value.trim().replaceAll(',', '.');
  if (normalized.isEmpty) {
    return null;
  }
  return double.tryParse(normalized);
}

String _numberText(num value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value.toString();
}
