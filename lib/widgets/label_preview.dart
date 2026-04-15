import 'package:flutter/material.dart';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/app_state.dart';
import '../models/item.dart';

/// Canvas-based label preview widget that simulates how the printed label
/// will look, rendered to scale (57×32 mm default).
class LabelPreview extends StatelessWidget {
  final Item item;
  final double widthMm;
  final double heightMm;
  final double scale;

  const LabelPreview({
    super.key,
    required this.item,
    this.widthMm = 57,
    this.heightMm = 32,
    this.scale = 3.0, // 1 mm = 3 logical pixels for preview
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final allowMultiline = state.allowMultiline;
    final allowPrice = state.allowPrice;

    final pxW = widthMm * scale;
    final pxH = heightMm * scale;
    final barcode = item.barcode ?? item.itemCode;

    return Container(
      width: pxW,
      height: pxH,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade400, width: 1.5),
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Item name
              Text(
                item.itemName,
                style: TextStyle(
                  fontSize: 6.5 * scale / 3,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  height: 1.1,
                ),
                maxLines: allowMultiline ? 2 : 1,
                overflow: TextOverflow.clip,
              ),
              Text(
                item.itemCode,
                style: TextStyle(fontSize: 6 * scale / 3, color: Colors.black),
                maxLines: 1,
              ),

              const SizedBox(height: 1),
              // Barcode
              Expanded(
                flex: 5,
                child: Center(
                  child: BarcodeWidget(
                    barcode: Barcode.code128(),
                    data: barcode,
                    drawText: false,
                    textPadding: 2,
                    style: TextStyle(
                      fontSize: 4.5 * scale / 3,
                      color: Colors.black,
                    ),
                    color: Colors.black,
                    backgroundColor: Colors.white,
                    width: pxW - 12,
                    height: pxH * 0.45,
                  ),
                ),
              ),
              if (item.standardRate != null && item.standardRate! > 0 && allowPrice) ...[
                const SizedBox(height: 1),
                Text(
                  'Rp ${NumberFormat.decimalPattern('id').format(item.standardRate)}',
                  style: TextStyle(
                    fontSize: 6.5 * scale / 3,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                  maxLines: allowMultiline ? 2 : 1,
                  overflow: TextOverflow.clip,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
