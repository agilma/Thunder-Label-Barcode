import 'package:flutter/material.dart';
import 'package:barcode_widget/barcode_widget.dart';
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
                  fontSize: 7 * scale / 3,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                item.itemCode,
                style: TextStyle(
                  fontSize: 5.5 * scale / 3,
                  color: Colors.black54,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              // Barcode
              Expanded(
                flex: 5,
                child: Center(
                  child: BarcodeWidget(
                    barcode: Barcode.code128(),
                    data: barcode,
                    drawText: true,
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
            ],
          ),
        ),
      ),
    );
  }
}
