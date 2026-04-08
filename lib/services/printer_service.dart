import 'dart:io';
import 'dart:ffi';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// Windows raw printer service using Win32 API (StartDocPrinter / WritePrinter).
/// Sends raw TSPL bytes directly to the printer without GDI rendering.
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

  // ── Raw print ─────────────────────────────────────────────────────────────

  /// Send raw bytes (TSPL commands) to the named printer.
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
