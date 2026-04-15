import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/item.dart';
import '../providers/app_state.dart';
import '../services/printer_service.dart';
import '../utils/tspl_builder.dart';
import '../widgets/label_preview.dart';

class PrintPreviewScreen extends StatefulWidget {
  final Item item;
  final bool autoPrint;

  const PrintPreviewScreen({
    super.key,
    required this.item,
    this.autoPrint = false,
  });

  @override
  State<PrintPreviewScreen> createState() => _PrintPreviewScreenState();
}

class _PrintPreviewScreenState extends State<PrintPreviewScreen> {
  int _copies = 1;
  bool _printing = false;
  String? _printError;
  bool _printSuccess = false;

  double? _realtimePrice;
  bool _loadingPrice = false;

  @override
  void initState() {
    super.initState();
    _fetchPrice();
    if (widget.autoPrint) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _print());
    }
  }

  Future<void> _fetchPrice() async {
    // Stick with manual print data if it's not a real ERPNext item
    if (widget.item.itemCode == widget.item.barcode && widget.item.itemGroup == null) {
      return; 
    }

    setState(() => _loadingPrice = true);
    try {
      final price = await context.read<AppState>().apiService.fetchItemPrice(widget.item.itemCode);
      if (mounted) {
        setState(() {
          _realtimePrice = price;
          _loadingPrice = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadingPrice = false);
    }
  }

  String get _barcodeVal => widget.item.barcode ?? widget.item.itemCode;
  String get _priceVal {
    final format = NumberFormat.decimalPattern('id');
    if (_realtimePrice != null) return format.format(_realtimePrice);
    if (widget.item.standardRate != null) return format.format(widget.item.standardRate);
    return '';
  }

  Future<void> _print() async {
    final state = context.read<AppState>();
    if (!state.isConfigured) {
      setState(() => _printError = 'Printer not configured. Go to Settings.');
      return;
    }

    if (_barcodeVal.trim().isEmpty) {
      setState(() => _printError = 'Barcode value cannot be empty.');
      return;
    }

    setState(() {
      _printing = true;
      _printError = null;
      _printSuccess = false;
    });

    try {
      if (state.printMode == 'tspl') {
        // TSPL raw commands — for Postek, TSC, Godex, etc.
        final tspl = TsplBuilder.buildItemLabel(
          itemCode: widget.item.itemCode,
          itemName: widget.item.itemName,
          barcode: _barcodeVal.trim(),
          price: _priceVal.isEmpty ? null : _priceVal,
          widthMm: state.labelWidth,
          heightMm: state.labelHeight,
          columns: state.labelColumns,
          copies: _copies,
          speed: state.printSpeed,
          darkness: state.darkness,
          allowMultiline: state.allowMultiline,
          allowPrice: state.allowPrice,
        );

        PrinterService.printTspl(
          printerName: state.selectedPrinter,
          tsplCommands: tspl,
          docName: 'Label-${widget.item.itemCode}',
        );
      } else {
        // GDI image-based — for Niimbot and other non-TSPL printers
        await PrinterService.printLabelGdi(
          printerName: state.selectedPrinter,
          itemCode: widget.item.itemCode,
          itemName: widget.item.itemName,
          barcode: _barcodeVal.trim(),
          price: _priceVal.isEmpty ? null : _priceVal,
          widthMm: state.labelWidth,
          heightMm: state.labelHeight,
          columns: state.labelColumns,
          copies: _copies,
          gapMm: state.labelGap,
          pageWidthMm: state.pageWidth,
          xOffsetMm: state.xOffset,
          allowMultiline: state.allowMultiline,
          allowPrice: state.allowPrice,
        );
      }

      setState(() {
        _printing = false;
        _printSuccess = true;
      });
    } catch (e) {
      setState(() {
        _printing = false;
        _printError = e.toString();
      });
    }
  }

  // Build a current preview item based on fields
  Item get _previewItem => Item(
        itemCode: widget.item.itemCode,
        itemName: widget.item.itemName,
        barcode: _barcodeVal,
        itemGroup: widget.item.itemGroup,
        uom: widget.item.uom,
        standardRate: _realtimePrice ?? widget.item.standardRate,
      );

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.item.itemCode} - ${widget.item.itemName}'),
        actions: [
          FilledButton.icon(
            icon: _printing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.print),
            label: Text(_printing ? 'Printing…' : 'Print $_copies copy(s)'),
            onPressed: _printing ? null : _print,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Left panel: options ───────────────────────────────────
          SizedBox(
            width: 340,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _sectionHeader('Item Information', Icons.info_outline),
                const SizedBox(height: 18),
                _buildInfoRow('Item Name', widget.item.itemName, Icons.label_outline),
                const SizedBox(height: 16),
                _buildInfoRow('Barcode Value', _barcodeVal, Icons.qr_code),
                const SizedBox(height: 16),
                _buildInfoRow('Brand', widget.item.brand ?? '-', Icons.branding_watermark_outlined),
                const SizedBox(height: 16),
                _buildInfoRow('Category', widget.item.itemGroup ?? '-', Icons.folder_outlined),
                const SizedBox(height: 16),
                _buildInfoRow(
                  'Selling Price',
                  _loadingPrice ? 'Loading...' : (_priceVal.isNotEmpty ? 'Rp $_priceVal' : '-'),
                  Icons.payments_outlined,
                  trailing: _loadingPrice
                      ? const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                ),

                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),

                _sectionHeader('Print Options', Icons.print_outlined),
                const SizedBox(height: 12),

                // Copies stepper
                Row(
                  children: [
                    const Text('Copies:'),
                    const Spacer(),
                    IconButton.outlined(
                      icon: const Icon(Icons.remove),
                      onPressed: _copies > 1
                          ? () => setState(() => _copies--)
                          : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '$_copies',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton.outlined(
                      icon: const Icon(Icons.add),
                      onPressed: () => setState(() => _copies++),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Printer info
                if (state.selectedPrinter.isNotEmpty)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.print_outlined),
                    title: Text(state.selectedPrinter),
                    subtitle: const Text('Selected printer'),
                    contentPadding: EdgeInsets.zero,
                  )
                else
                  Text(
                    'No printer selected. Configure in Settings.',
                    style: TextStyle(color: colorScheme.error),
                  ),

                // Status feedback
                if (_printSuccess)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline,
                            color: Colors.green, size: 20),
                        const SizedBox(width: 8),
                        const Text('Print sent successfully!'),
                      ],
                    ),
                  ),
                if (_printError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline,
                            color: colorScheme.error, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _printError!,
                            style: TextStyle(color: colorScheme.error),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          const VerticalDivider(width: 1),

          // ── Right panel: label preview ─────────────────────────────────────
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Label Preview (${state.labelWidth.toStringAsFixed(0)} × '
                    '${state.labelHeight.toStringAsFixed(0)} mm)',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 24),
                  LabelPreview(
                    item: _previewItem,
                    widthMm: state.labelWidth,
                    heightMm: state.labelHeight,
                    scale: 4.0,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Actual size: ${state.labelWidth} × ${state.labelHeight} mm',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(
                  fontWeight: FontWeight.bold, color: colorScheme.primary),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon, {Widget? trailing}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: colorScheme.outline),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (trailing != null) trailing,
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
