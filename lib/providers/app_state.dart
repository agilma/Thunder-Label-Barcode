// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/printer_service.dart';

/// Central app-wide state via ChangeNotifier (Provider).
class AppState extends ChangeNotifier {
  // ── Settings keys ──────────────────────────────────────────────────────────
  static const _kBaseUrl = 'setting_base_url';
  static const _kApiKey = 'setting_api_key';
  static const _kApiSecret = 'setting_api_secret';
  static const _kPrinterName = 'setting_printer_name';
  static const _kLabelWidth = 'setting_label_width';
  static const _kLabelHeight = 'setting_label_height';
  static const _kLabelColumns = 'setting_label_columns';
  static const _kDarkness = 'setting_darkness';
  static const _kSpeed = 'setting_speed';
  static const _kPrintMode = 'setting_print_mode';
  static const _kLabelGap = 'setting_label_gap';
  static const _kPageWidth = 'setting_page_width';
  static const _kXOffset = 'setting_x_offset';
  static const _kMultiline = 'setting_multiline';
  static const _kPrice = 'setting_price';

  // ── Settings fields ────────────────────────────────────────────────────────
  String baseUrl = '';
  String apiKey = '';
  String apiSecret = '';
  String selectedPrinter = '';
  double labelWidth = 57;
  double labelHeight = 32;
  int labelColumns = 1;
  int darkness = 8;
  double printSpeed = 4;
  String printMode = 'tspl';
  double labelGap = 2; // gap between labels in mm
  double pageWidth = 0; // total paper width in mm (0 = auto-calculate)
  double xOffset = 0; // manual X offset in mm
  bool allowMultiline = false; // allow item name and price to be 2 lines
  bool allowPrice = false;

  // ── API service ────────────────────────────────────────────────────────────
  late ApiService apiService;

  // ── Printer list ───────────────────────────────────────────────────────────
  List<String> availablePrinters = [];
  bool isLoaded = false;

  AppState() {
    apiService = ApiService(baseUrl: '', apiKey: '', apiSecret: '');
    _loadSettings();
  }

  // ── Persistence ───────────────────────────────────────────────────────────

  File get _settingsFile {
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'] ?? '';
      return File('$appData\\barcode_printer_settings.json');
    } else {
      final home = Platform.environment['HOME'] ?? '';
      return File('$home/.barcode_printer_settings.json');
    }
  }

  Future<void> _loadSettings() async {
    try {
      final file = _settingsFile;
      if (file.existsSync()) {
        final jsonStr = await file.readAsString();
        final map = jsonDecode(jsonStr) as Map<String, dynamic>;

        baseUrl = map[_kBaseUrl]?.toString() ?? '';
        apiKey = map[_kApiKey]?.toString() ?? '';
        apiSecret = map[_kApiSecret]?.toString() ?? '';
        selectedPrinter = map[_kPrinterName]?.toString() ?? '';
        labelWidth = (map[_kLabelWidth] ?? 57).toDouble();
        labelHeight = (map[_kLabelHeight] ?? 32).toDouble();
        labelColumns = (map[_kLabelColumns] ?? 1).toInt();
        darkness = (map[_kDarkness] ?? 8).toInt();
        printSpeed = (map[_kSpeed] ?? 4).toDouble();
        printMode = map[_kPrintMode]?.toString() ?? 'tspl';
        labelGap = (map[_kLabelGap] ?? 2).toDouble();
        pageWidth = (map[_kPageWidth] ?? 0).toDouble();
        xOffset = (map[_kXOffset] ?? 0).toDouble();
        allowMultiline = map[_kMultiline] ?? false;
        allowPrice = map[_kPrice] ?? false;
      }
    } catch (e) {
      print('Error loading settings from file: $e');
    }

    apiService.configure(
      baseUrl: baseUrl,
      apiKey: apiKey,
      apiSecret: apiSecret,
    );

    _refreshPrinterList();
    isLoaded = true;
    notifyListeners();
  }

  Future<void> saveSettings({
    required String baseUrl,
    required String apiKey,
    required String apiSecret,
    required String printer,
    required double width,
    required double height,
    required int columns,
    required int darkness,
    required double speed,
    required String printMode,
    required double labelGap,
    required double pageWidth,
    required double xOffset,
    bool? multiline,
    bool? price,
  }) async {
    try {
      final map = {
        _kBaseUrl: baseUrl,
        _kApiKey: apiKey,
        _kApiSecret: apiSecret,
        _kPrinterName: printer,
        _kLabelWidth: width,
        _kLabelHeight: height,
        _kLabelColumns: columns,
        _kDarkness: darkness,
        _kSpeed: speed,
        _kPrintMode: printMode,
        _kLabelGap: labelGap,
        _kPageWidth: pageWidth,
        _kXOffset: xOffset,
        _kMultiline: multiline ?? allowMultiline,
        _kPrice: price ?? allowPrice,
      };
      await _settingsFile.writeAsString(jsonEncode(map));
    } catch (e) {
      print('Error saving settings to file: $e');
    }

    this.baseUrl = baseUrl;
    this.apiKey = apiKey;
    this.apiSecret = apiSecret;
    selectedPrinter = printer;
    labelWidth = width;
    labelHeight = height;
    labelColumns = columns;
    this.darkness = darkness;
    printSpeed = speed;
    this.printMode = printMode;
    this.labelGap = labelGap;
    this.pageWidth = pageWidth;
    this.xOffset = xOffset;
    if (multiline != null) allowMultiline = multiline;
    if (price != null) allowPrice = price;

    apiService.configure(
      baseUrl: baseUrl,
      apiKey: apiKey,
      apiSecret: apiSecret,
    );

    notifyListeners();
  }

  // ── Printers ──────────────────────────────────────────────────────────────

  void _refreshPrinterList() {
    try {
      availablePrinters = PrinterService.getInstalledPrinters();
    } catch (e) {
      availablePrinters = [];
    }
    notifyListeners();
  }

  void refreshPrinters() => _refreshPrinterList();

  bool get isConfigured =>
      baseUrl.isNotEmpty && apiKey.isNotEmpty && selectedPrinter.isNotEmpty;
}
