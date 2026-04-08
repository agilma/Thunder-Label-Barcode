import 'package:flutter/material.dart';
import '../models/item.dart';

/// A card widget for displaying an item in the list.
class ItemCard extends StatelessWidget {
  final Item item;
  final VoidCallback? onTap;
  final VoidCallback? onPrintQuick;

  const ItemCard({
    super.key,
    required this.item,
    this.onTap,
    this.onPrintQuick,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  color: colorScheme.onPrimaryContainer,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),

              // Item info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.itemName,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        _chip(context, item.itemCode, Icons.tag),
                        if (item.barcode != null && item.barcode != item.itemCode) ...[
                          const SizedBox(width: 8),
                          _chip(context, item.barcode!, Icons.qr_code),
                        ],
                        if (item.itemGroup != null) ...[
                          const SizedBox(width: 8),
                          _chip(context, item.itemGroup!, Icons.folder_outlined),
                        ],
                        if (item.brand != null) ...[
                          const SizedBox(width: 8),
                          _chip(context, item.brand!, Icons.branding_watermark_outlined),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // Quick print button
              if (onPrintQuick != null)
                Tooltip(
                  message: 'Quick print (1 copy)',
                  child: IconButton(
                    icon: const Icon(Icons.print_outlined),
                    onPressed: onPrintQuick,
                    color: colorScheme.primary,
                  ),
                ),

              // Arrow
              Icon(Icons.chevron_right, color: colorScheme.outline),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String label, IconData icon) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 12, color: colorScheme.outline),
        const SizedBox(width: 3),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
