import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

/// Dialog untuk mengatur Server URL API.
/// Mengembalikan true bila URL berhasil disimpan.
Future<bool> showServerUrlDialog(BuildContext context) async {
  final AuthProvider auth = context.read<AuthProvider>();
  final TextEditingController controller = TextEditingController(
    text: auth.baseUrl,
  );
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  final bool? saved = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('Server URL'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Alamat API Laragon (IP lokal) atau URL ngrok.',
                style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Base URL',
                  hintText: 'http://10.0.2.2/kasir-toko-api',
                ),
                validator: (String? value) {
                  final String url = (value ?? '').trim();
                  if (url.isEmpty) {
                    return 'Base URL wajib diisi.';
                  }
                  if (!url.startsWith('http://') &&
                      !url.startsWith('https://')) {
                    return 'Harus diawali http:// atau https://';
                  }
                  return null;
                },
                onFieldSubmitted: (_) {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.of(dialogContext).pop(true);
                  }
                },
              ),
            ],
          ),
        ),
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
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      );
    },
  );

  if (saved != true) {
    controller.dispose();
    return false;
  }

  final String value = controller.text.trim();
  await auth.updateBaseUrl(value);
  controller.dispose();

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Server URL disimpan: ${auth.baseUrl}')),
    );
  }
  return true;
}
