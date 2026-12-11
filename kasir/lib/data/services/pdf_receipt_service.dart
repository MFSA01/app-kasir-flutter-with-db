import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

import '../../ui/widgets/receipt_document_widget.dart';
import '../models/store_settings_model.dart';
import '../models/transaction_model.dart';

/// Service capture struk menjadi PNG, generate PDF, dan share via share sheet.
class PdfReceiptService {
  static const double _receiptWidth = 360;

  Future<Uint8List> capturePng({
    required BuildContext context,
    required TransactionModel transaction,
    required StoreSettingsModel settings,
  }) {
    final ScreenshotController controller = ScreenshotController();
    return controller.captureFromLongWidget(
      Material(
        color: Colors.white,
        child: SizedBox(
          width: _receiptWidth,
          child: ReceiptDocumentWidget(
            transaction: transaction,
            settings: settings,
          ),
        ),
      ),
      context: context,
      constraints: const BoxConstraints(maxWidth: _receiptWidth),
      pixelRatio: 2.5,
      delay: const Duration(milliseconds: 350),
    );
  }

  Future<void> sharePng({
    required BuildContext context,
    required TransactionModel transaction,
    required StoreSettingsModel settings,
  }) async {
    final Uint8List pngBytes = await capturePng(
      context: context,
      transaction: transaction,
      settings: settings,
    );
    final String fileName = _fileName(transaction, 'png');
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(pngBytes, mimeType: 'image/png', name: fileName),
        ],
        fileNameOverrides: <String>[fileName],
        text: _shareText(transaction, settings),
      ),
    );
  }

  Future<void> sharePdf({
    required BuildContext context,
    required TransactionModel transaction,
    required StoreSettingsModel settings,
  }) async {
    final Uint8List pngBytes = await capturePng(
      context: context,
      transaction: transaction,
      settings: settings,
    );
    final Uint8List pdfBytes = await _buildPdf(pngBytes);
    final String fileName = _fileName(transaction, 'pdf');
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(pdfBytes, mimeType: 'application/pdf', name: fileName),
        ],
        fileNameOverrides: <String>[fileName],
        text: _shareText(transaction, settings),
      ),
    );
  }

  Future<Uint8List> _buildPdf(Uint8List pngBytes) async {
    final ui.Codec codec = await ui.instantiateImageCodec(pngBytes);
    final ui.FrameInfo frame = await codec.getNextFrame();
    final int imageWidth = frame.image.width;
    final int imageHeight = frame.image.height;
    frame.image.dispose();
    codec.dispose();

    final double pageWidth = 80 * PdfPageFormat.mm;
    final double pageHeight = imageWidth == 0
        ? pageWidth
        : pageWidth * (imageHeight / imageWidth);

    final pw.Document document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(pageWidth, pageHeight),
        build: (pw.Context pdfContext) {
          return pw.Image(pw.MemoryImage(pngBytes), fit: pw.BoxFit.fill);
        },
      ),
    );
    return document.save();
  }

  String _fileName(TransactionModel transaction, String extension) {
    final String invoice = transaction.invoiceNumber
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-')
        .trim();
    final String base = invoice.isEmpty ? 'struk' : 'struk-$invoice';
    return '$base.$extension';
  }

  String _shareText(TransactionModel transaction, StoreSettingsModel settings) {
    return 'Struk ${transaction.invoiceNumber} - ${settings.storeName}';
  }
}
