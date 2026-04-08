
class Item {
  final String itemCode;
  final String itemName;
  final String? barcode;
  final String? description;
  final String? itemGroup;
  final String? brand;
  final String? uom;
  final double? valuationRate;
  final double? standardRate;

  const Item({
    required this.itemCode,
    required this.itemName,
    this.barcode,
    this.description,
    this.itemGroup,
    this.brand,
    this.uom,
    this.valuationRate,
    this.standardRate,
  });

  factory Item.fromJson(Map<String, dynamic> json) {
    // Extract primary barcode from barcode list if present
    String? barcodeValue;
    if (json['barcodes'] is List && (json['barcodes'] as List).isNotEmpty) {
      barcodeValue = (json['barcodes'] as List).first['barcode']?.toString();
    }
    barcodeValue ??= json['barcode']?.toString();

    return Item(
      itemCode: json['item_code']?.toString() ?? '',
      itemName: json['item_name']?.toString() ?? '',
      barcode: barcodeValue ?? json['item_code']?.toString(),
      description: json['description']?.toString(),
      itemGroup: json['item_group']?.toString(),
      brand: json['brand']?.toString(),
      uom: json['stock_uom']?.toString(),
      valuationRate: _toDouble(json['valuation_rate']),
      standardRate: _toDouble(json['standard_rate']),
    );
  }

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString());
  }

  Map<String, dynamic> toJson() => {
        'item_code': itemCode,
        'item_name': itemName,
        'barcode': barcode,
        'description': description,
        'item_group': itemGroup,
        'brand': brand,
        'uom': uom,
        'valuation_rate': valuationRate,
        'standard_rate': standardRate,
      };

  @override
  String toString() => 'Item($itemCode: $itemName)';
}
