/// TSPL (TSC Printer Language) command builder.
///
/// Generates a TSPL command string for label printers (e.g., TSC, Godex).
/// TSPL documentation: https://www.tscprinters.com/cms/upload/download_en/TSPL_TSPL2_Programming.pdf
class TsplBuilder {
  final StringBuffer _buf = StringBuffer();

  // ── Label size (mm), gap, speed, darkness ─────────────────────────────────
  /// Set label dimensions in dots (203 dpi default).
  TsplBuilder size({required double widthMm, required double heightMm}) {
    _buf.writeln('SIZE $widthMm mm,$heightMm mm');
    return this;
  }

  TsplBuilder gap({double gapMm = 3, double offsetMm = 0}) {
    _buf.writeln('GAP $gapMm mm,$offsetMm mm');
    return this;
  }

  TsplBuilder speed(double speed) {
    _buf.writeln('SPEED $speed');
    return this;
  }

  TsplBuilder darkness(int level) {
    _buf.writeln('DENSITY $level');
    return this;
  }

  TsplBuilder direction({int value = 0}) {
    _buf.writeln('DIRECTION $value');
    return this;
  }

  TsplBuilder cls() {
    _buf.writeln('CLS');
    return this;
  }

  // ── Text ───────────────────────────────────────────────────────────────────
  /// Print text at (x, y) using TSPL TEXT command.
  TsplBuilder text({
    required int x,
    required int y,
    required String content,
    String font = '4',
    int rotation = 0,
    int xMultiplier = 1,
    int yMultiplier = 1,
  }) {
    final escaped = content.replaceAll('"', '\\"');
    _buf.writeln('TEXT $x,$y,"$font",$rotation,$xMultiplier,$yMultiplier,"$escaped"');
    return this;
  }

  // ── Barcode ────────────────────────────────────────────────────────────────
  /// Print a 1D barcode at (x, y).
  TsplBuilder barcode({
    required int x,
    required int y,
    required String data,
    String codeType = '128',
    int height = 80,
    int rotation = 0,
    bool readable = true,
    int narrow = 2,
    int wide = 2,
  }) {
    final read = readable ? 1 : 0;
    _buf.writeln(
        'BARCODE $x,$y,"$codeType",$height,$read,$rotation,$narrow,$wide,"$data"');
    return this;
  }

  /// Print a QR code at (x, y).
  TsplBuilder qrcode({
    required int x,
    required int y,
    required String data,
    int cellWidth = 4,
    String eccLevel = 'M',
    int rotation = 0,
  }) {
    _buf.writeln(
        'QRCODE $x,$y,$eccLevel,$cellWidth,A,$rotation,"$data"');
    return this;
  }

  // ── Box / Line ─────────────────────────────────────────────────────────────
  TsplBuilder box({
    required int x,
    required int y,
    required int endX,
    required int endY,
    int thickness = 2,
  }) {
    _buf.writeln('BOX $x,$y,$endX,$endY,$thickness');
    return this;
  }

  // ── Print ──────────────────────────────────────────────────────────────────
  TsplBuilder print({int copies = 1, int sets = 1}) {
    _buf.writeln('PRINT $copies,$sets');
    return this;
  }

  /// Return completed TSPL command string.
  String build() => _buf.toString();

  // ── Factory helpers ────────────────────────────────────────────────────────

  /// Build a standard item label (57 × 32 mm, 203 dpi).
  static String buildItemLabel({
    required String itemCode,
    required String itemName,
    required String barcode,
    String? price,
    double widthMm = 57,
    double heightMm = 32,
    int columns = 1,
    int copies = 1,
    double speed = 4,
    int darkness = 8,
  }) {
    // 203 dpi → 8 dots per mm
    const dpi = 8;
    
    final builder = TsplBuilder()
        .size(widthMm: widthMm, heightMm: heightMm)
        .gap(gapMm: 3)
        .speed(speed)
        .darkness(darkness)
        .direction();

    final double colWidthMm = widthMm / columns;
    final int colWidthDots = (colWidthMm * dpi).toInt();

    for (int i = 0; i < copies; i += columns) {
      builder.cls(); // Form feed blank slate
      int countThisRow = (copies - i) < columns ? (copies - i) : columns;

      for (int c = 0; c < countThisRow; c++) {
        int offsetX = c * colWidthDots;
        // The safe draw area for text
        int safeX = offsetX + 10;
        
        // Item name – truncate heavily if columns > 1
        int maxNameLen = columns > 1 ? 15 : 28;
        String truncName = itemName.length > maxNameLen ? '${itemName.substring(0, maxNameLen)}...' : itemName;

        builder.text(
          x: safeX,
          y: 10,
          content: truncName,
          font: columns > 1 ? '3' : '4', // Smaller font if grid is small
          xMultiplier: 1,
          yMultiplier: 1,
        )
        .text(
          x: safeX,
          y: 35,
          content: itemCode,
          font: '3',
          xMultiplier: 1,
          yMultiplier: 1,
        )
        .barcode(
          x: safeX,
          y: 60,
          data: barcode,
          codeType: '128',
          height: columns > 1 ? 40 : 60,
          readable: true,
        );

        if (price != null) {
          builder.text(
            x: safeX,
            y: (heightMm * dpi).toInt() - 28, // Near bottom edge
            content: 'Rp $price',
            font: '3',
            xMultiplier: 1,
            yMultiplier: 1,
          );
        }
      }
      builder.print(copies: 1); // execute print for this horizontal slice
    }

    return builder.build();
  }
}
