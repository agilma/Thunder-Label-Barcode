// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:ffi';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Windows printer service.
///
/// Primary method: [printLabelGdi] — renders a PDF label and sends it through
/// the Windows GDI print pipeline (works with ALL printers including Niimbot B1).
///
/// Legacy method: [printRaw] / [printTspl] — sends raw TSPL bytes directly
/// (only works with printers that support TSPL such as TSC, Godex, etc.).
class PrinterService {
  // ── Printer enumeration ───────────────────────────────────────────────────

  /// Returns a list of installed printer names on the system.
  static List<String> getInstalledPrinters() {
    if (!Platform.isWindows) {
      final printers = <String>[];
      // macOS/Linux: Look for USB modems (serial ports) commonly used by Niimbot/thermal printers
      try {
        final dir = Directory('/dev');
        if (dir.existsSync()) {
          final entities = dir.listSync();
          for (var entity in entities) {
            final path = entity.path;
            if (path.contains('cu.usbmodem') ||
                path.contains('cu.usbserial') ||
                path.contains('cu.Niimbot')) {
              printers.add(path);
            }
          }
        }
      } catch (e) {
        print('[PrinterService] Error reading /dev: $e');
      }

      // Look for standard CUPS printers
      try {
        final result = Process.runSync('lpstat', ['-a']);
        if (result.exitCode == 0) {
          final lines = result.stdout.toString().split('\n');
          for (var line in lines) {
            final parts = line.split(' ');
            if (parts.isNotEmpty && parts[0].trim().isNotEmpty) {
              final name = parts[0].trim();
              if (!printers.contains(name)) {
                printers.add(name);
              }
            }
          }
        }
      } catch (e) {
        print('[PrinterService] Error running lpstat: $e');
      }

      if (printers.isEmpty) {
        printers.add('Mock Printer (macOS)');
      }
      return printers;
    }

    final printers = <String>[];

    // Determine required buffer size
    final needed = calloc<DWORD>();
    final returned = calloc<DWORD>();

    try {
      // First call: get needed size (will fail with ERROR_INSUFFICIENT_BUFFER)
      EnumPrinters(
        PRINTER_ENUM_LOCAL | PRINTER_ENUM_CONNECTIONS,
        nullptr,
        4, // PRINTER_INFO_4
        nullptr,
        0,
        needed,
        returned,
      );

      final bufferSize = needed.value;
      if (bufferSize == 0) return printers;

      final buffer = calloc<Uint8>(bufferSize);
      try {
        final ok = EnumPrinters(
          PRINTER_ENUM_LOCAL | PRINTER_ENUM_CONNECTIONS,
          nullptr,
          4,
          buffer,
          bufferSize,
          needed,
          returned,
        );

        if (ok == 0) return printers;

        final count = returned.value;
        for (var i = 0; i < count; i++) {
          // PRINTER_INFO_4 structure: pPrinterName (LPWSTR), pServerName (LPWSTR), Attributes (DWORD)
          final offset = i * sizeOf<PRINTER_INFO_4>();
          final info = Pointer<PRINTER_INFO_4>.fromAddress(
            buffer.address + offset,
          );
          final name = info.ref.pPrinterName;
          if (name != nullptr) {
            printers.add(name.toDartString());
          }
        }
      } finally {
        calloc.free(buffer);
      }
    } finally {
      calloc.free(needed);
      calloc.free(returned);
    }

    return printers;
  }

  // ── GDI-based PDF printing (works with ALL printers) ─────────────────────

  /// Print a label via the Windows GDI pipeline.
  ///
  /// Builds a PDF to match the physical label dimensions and sends it through
  /// the Windows printer driver — the same path as "Test Page".
  static Future<bool> printLabelGdi({
    required String printerName,
    required String itemCode,
    required String itemName,
    required String barcode,
    String? price,
    double widthMm = 57,
    double heightMm = 32,
    int columns = 1,
    int copies = 1,
    double gapMm = 2,
    double pageWidthMm = 0, // 0 = auto-calculate from columns
    double xOffsetMm = 0, // manual X offset in mm
    bool allowMultiline = false,
    bool allowPrice = false,
  }) async {
    // Load Unicode-compatible fonts
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final fontName = await PdfGoogleFonts.robotoCondensedBold();

    // Find the target printer
    final printers = await Printing.listPrinters();
    final targetPrinter = printers
        .where((p) => p.name == printerName)
        .firstOrNull;

    if (targetPrinter == null) {
      throw PrinterException(
        'Printer "$printerName" not found. Available: ${printers.map((p) => p.name).join(", ")}',
      );
    }

    // Cell dimensions
    final double cellW = widthMm;
    final double cellH = heightMm;
    final bool isSmall = cellH <= 20 || cellW <= 40;

    // Adaptive font sizes
    final double nameFontSize = isSmall ? 6.5 : 8.0;
    final double codeFontSize = isSmall ? 6.0 : 7.0;
    final double barcodeFontSize = isSmall ? 3.5 : 6.0;
    final double paddingMm = isSmall ? 1.0 : 2.0;
    final double barcodeH = isSmall ? (cellH * 0.30) : (cellH * 0.35);
    final int nameMaxLines = allowMultiline ? 2 : (isSmall ? 1 : 2);
    final int priceMaxLines = 1;

    // Total content width (labels + gaps between them)
    final double contentW = columns * cellW + (columns - 1) * gapMm;

    // Page width: use user-specified total paper width, or auto-calc
    final double finalPageW = pageWidthMm > 0 ? pageWidthMm : contentW;

    // Page height: exactly 1 row height (prevents over-feeding)
    final double finalPageH = cellH;

    // Horizontal offset to center labels within the page
    final double leftOffset = (finalPageW - contentW) / 2 + xOffsetMm;

    print(
      '[PrinterService] Page: ${finalPageW.toStringAsFixed(1)} x ${finalPageH.toStringAsFixed(1)} mm',
    );
    print(
      '[PrinterService] Content: ${contentW.toStringAsFixed(1)} mm, leftOffset: ${leftOffset.toStringAsFixed(1)} mm',
    );
    print(
      '[PrinterService] Cell: ${cellW}x${cellH} mm, gap: ${gapMm} mm, cols: $columns, copies: $copies',
    );

    // Page format — our exact dimensions, zero margins
    final pageFormat = PdfPageFormat(
      finalPageW * PdfPageFormat.mm,
      finalPageH * PdfPageFormat.mm,
      marginAll: 0,
    );

    // Build a single label cell widget
    pw.Widget buildLabelCell() {
      return pw.Container(
        width: cellW * PdfPageFormat.mm,
        height: cellH * PdfPageFormat.mm,
        // padding: pw.EdgeInsets.all(paddingMm * PdfPageFormat.mm),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisAlignment: pw.MainAxisAlignment.start,
          mainAxisSize: pw.MainAxisSize.max,
          children: [
            pw.SizedBox(height: 2.5 * PdfPageFormat.mm),
            // Item name
            pw.Padding(
              padding: pw.EdgeInsets.only(left: 1 * PdfPageFormat.mm),
              child: pw.Text(
                itemName,
                style: pw.TextStyle(
                  font: fontName,
                  fontBold: fontBold,
                  fontSize: nameFontSize,
                  fontWeight: pw.FontWeight.bold,
                ),
                maxLines: nameMaxLines,
                overflow: pw.TextOverflow.clip,
                textAlign: pw.TextAlign.left,
              ),
            ),
            pw.SizedBox(height: isSmall ? 0.2 : 1),

            // Item code
            pw.Padding(
              padding: pw.EdgeInsets.only(left: 1 * PdfPageFormat.mm),
              child: pw.Text(
                itemCode,
                style: pw.TextStyle(font: fontBold, fontSize: codeFontSize),
                textAlign: pw.TextAlign.left,
              ),
            ),
            pw.SizedBox(height: isSmall ? 0.2 : 0.5),
            // Barcode — centered within full available width
            pw.Center(
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: barcode,
                drawText: false,
                textStyle: pw.TextStyle(
                  font: fontRegular,
                  fontSize: barcodeFontSize,
                ),
                height: barcodeH * PdfPageFormat.mm,
                width: (cellW - paddingMm * 2) * PdfPageFormat.mm,
              ),
            ),
            if (price != null && price.isNotEmpty && allowPrice) ...[
              pw.SizedBox(height: isSmall ? 0.2 : 0.5),
              pw.Padding(
                padding: pw.EdgeInsets.only(left: 1 * PdfPageFormat.mm),
                child: pw.Text(
                  'Rp $price',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontBold: fontBold,
                    fontSize: codeFontSize + 0.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  maxLines: priceMaxLines,
                  overflow: pw.TextOverflow.clip,
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Build the PDF — one page per row of labels
    final pdf = pw.Document();

    // Each page = 1 row of labels. Fill all columns per copy.
    final int totalLabels = copies * columns;
    final int totalPages = (totalLabels + columns - 1) ~/ columns;

    for (int p = 0; p < totalPages; p++) {
      final int startIdx = p * columns;
      final int countThisRow = (totalLabels - startIdx).clamp(0, columns);

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          build: (pw.Context context) {
            final cells = <pw.Widget>[];

            // Left padding for centering
            if (leftOffset > 0.5) {
              cells.add(pw.SizedBox(width: leftOffset * PdfPageFormat.mm));
            }

            for (int c = 0; c < countThisRow; c++) {
              if (c > 0) {
                // Gap between columns
                cells.add(pw.SizedBox(width: gapMm * PdfPageFormat.mm));
              }
              cells.add(buildLabelCell());
            }

            return pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: cells,
            );
          },
        ),
      );
    }

    final pdfBytes = await pdf.save();

    // Send to the printer using our page format
    final result = await Printing.directPrintPdf(
      printer: targetPrinter,
      onLayout: (_) => pdfBytes,
      name: 'Label-$itemCode',
      format: pageFormat,
      usePrinterSettings: false,
    );

    if (!result) {
      throw PrinterException('Printer "$printerName" rejected the print job.');
    }

    print('[PrinterService] GDI print sent to "$printerName" successfully.');
    return true;
  }

  // ── Raw print (legacy, for TSPL-compatible printers only) ────────────────

  /// Send raw bytes (TSPL commands) to the named printer.
  /// NOTE: This does NOT work with Niimbot B1. Use [printLabelGdi] instead.
  static void printRaw({
    required String printerName,
    required Uint8List data,
    String docName = 'Label',
  }) {
    // Execute on Mac (direct write to serial or lp raw)
    if (!Platform.isWindows) {
      if (printerName.startsWith('/dev/')) {
        try {
          final file = File(printerName);
          file.writeAsBytesSync(data);
          print(
            '[PrinterService] Successfully printed to serial device $printerName',
          );
        } catch (e) {
          throw PrinterException('Failed to write to $printerName: $e');
        }
      } else if (printerName != 'Mock Printer (macOS)') {
        try {
          final tempDir = Directory.systemTemp;
          final file = File('${tempDir.path}/$docName.tspl');
          file.writeAsBytesSync(data);
          final result = Process.runSync('lp', [
            '-d',
            printerName,
            '-o',
            'raw',
            file.path,
          ]);
          if (result.exitCode != 0) {
            throw PrinterException(
              'Failed to print via CUPS: ${result.stderr}',
            );
          }
          print(
            '[PrinterService] Successfully sent to CUPS printer $printerName',
          );
        } catch (e) {
          throw PrinterException('Error printing to $printerName: $e');
        }
      } else {
        print(
          '[PrinterService] Simulated print raw on macOS to $printerName. Data length: ${data.length}',
        );
      }
      return;
    }

    final hPrinter = calloc<HANDLE>();
    final printerNamePtr = printerName.toNativeUtf16();

    try {
      final opened = OpenPrinter(printerNamePtr, hPrinter, nullptr);
      if (opened == 0) {
        throw PrinterException(
          'Failed to open printer "$printerName". Error: ${GetLastError()}',
        );
      }

      final docInfo = calloc<DOC_INFO_1>();
      final docNamePtr = docName.toNativeUtf16();
      final rawPtr = 'RAW'.toNativeUtf16();

      try {
        docInfo.ref.pDocName = docNamePtr;
        docInfo.ref.pOutputFile = nullptr;
        docInfo.ref.pDatatype = rawPtr;

        final jobId = StartDocPrinter(hPrinter.value, 1, docInfo.cast());
        if (jobId == 0) {
          throw PrinterException(
            'StartDocPrinter failed. Error: ${GetLastError()}',
          );
        }

        try {
          if (StartPagePrinter(hPrinter.value) == 0) {
            throw PrinterException('StartPagePrinter failed.');
          }

          // Copy data into native buffer
          final nativeData = calloc<Uint8>(data.length);
          final written = calloc<DWORD>();

          try {
            for (var i = 0; i < data.length; i++) {
              nativeData[i] = data[i];
            }

            final ok = WritePrinter(
              hPrinter.value,
              nativeData.cast(),
              data.length,
              written,
            );

            if (ok == 0 || written.value != data.length) {
              throw PrinterException(
                'WritePrinter failed. Wrote ${written.value}/${data.length} bytes.',
              );
            }
          } finally {
            calloc.free(nativeData);
            calloc.free(written);
          }

          EndPagePrinter(hPrinter.value);
        } finally {
          EndDocPrinter(hPrinter.value);
        }
      } finally {
        calloc.free(docInfo);
        calloc.free(docNamePtr);
        calloc.free(rawPtr);
      }
    } finally {
      ClosePrinter(hPrinter.value);
      calloc.free(hPrinter);
      calloc.free(printerNamePtr);
    }
  }

  /// Print raw TSPL string to the named printer.
  /// NOTE: This does NOT work with Niimbot B1. Use [printLabelGdi] instead.
  static void printTspl({
    required String printerName,
    required String tsplCommands,
    String docName = 'Label',
    int copies = 1,
  }) {
    if (!Platform.isWindows && printerName == 'Mock Printer (macOS)') {
      print('====== MOCK PRINT (macOS) ======');
      print('Printer: $printerName');
      print('Copies: $copies');
      print('Command:\n$tsplCommands');
      print('================================');
      return;
    }

    // TSPL uses Windows-1252 encoding; fall back to UTF-8 for extended chars
    final bytes = Uint8List.fromList(tsplCommands.codeUnits);
    // Kita hapus loop 'copies' di sini karena perintah TSPL sudah menyertakan 'PRINT <copies>'
    // Jika loop dibiarkan, maka printer akan mencetak copies x copies.
    printRaw(printerName: printerName, data: bytes, docName: docName);
  }
}

class PrinterException implements Exception {
  final String message;
  PrinterException(this.message);

  @override
  String toString() => 'PrinterException: $message';
}
