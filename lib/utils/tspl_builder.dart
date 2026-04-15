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
    _buf.writeln(
      'TEXT $x,$y,"$font",$rotation,$xMultiplier,$yMultiplier,"$escaped"',
    );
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
      'BARCODE $x,$y,"$codeType",$height,$read,$rotation,$narrow,$wide,"$data"',
    );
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
    _buf.writeln('QRCODE $x,$y,$eccLevel,$cellWidth,A,$rotation,"$data"');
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

  /// Build a standard item label.
  ///
  /// [widthMm] is the width of a SINGLE label column (not total paper width).
  /// [heightMm] is the height of a single label row.
  /// For 3 columns of 30mm each, pass widthMm=30, columns=3 → total 90mm.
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
    bool allowMultiline = false,
    bool allowPrice = false,
  }) {
    // 203 dpi → 8 dots per mm
    const dpi = 8;

    // Total paper width = single column width × number of columns
    final double totalWidthMm = widthMm * columns;

    final builder = TsplBuilder()
        .size(widthMm: totalWidthMm, heightMm: heightMm)
        .gap(gapMm: 3)
        .speed(speed)
        .darkness(darkness)
        .direction();

    // Column width in dots — widthMm IS the per-column width
    final int colWidthDots = (widthMm * dpi).toInt();

    for (int i = 0; i < copies; i += columns) {
      builder.cls(); // Form feed blank slate
      int countThisRow = (copies - i) < columns ? (copies - i) : columns;

      for (int c = 0; c < countThisRow; c++) {
        int offsetX = c * colWidthDots;
        // The safe draw area for text
        int safeX = offsetX + 10;

        // Item name – truncate heavily if columns > 1 unless multiline is on
        if (allowMultiline && itemName.length > (columns > 1 ? 15 : 28)) {
          // Split into 2 lines for TSPL
          String line1 = itemName;
          String? line2;
          int splitAt = columns > 1 ? 15 : 28;

          if (itemName.length > splitAt) {
            // Find last space before splitAt
            int lastSpace = itemName.lastIndexOf(' ', splitAt);
            if (lastSpace == -1) lastSpace = splitAt;
            line1 = itemName.substring(0, lastSpace);
            line2 = itemName.substring(lastSpace).trim();
            if (line2.length > splitAt)
              line2 = '${line2.substring(0, splitAt - 3)}...';
          }

          builder.text(
            x: safeX,
            y: 10,
            content: line1,
            font: columns > 1 ? '3' : '4',
          );
          if (line2 != null) {
            builder.text(
              x: safeX,
              y: columns > 1 ? 30 : 40,
              content: line2,
              font: columns > 1 ? '3' : '4',
            );
          }
        } else {
          int maxNameLen = columns > 1 ? 15 : 28;
          String truncName = itemName.length > maxNameLen
              ? '${itemName.substring(0, maxNameLen)}...'
              : itemName;

          builder.text(
            x: safeX,
            y: 10,
            content: truncName,
            font: columns > 1 ? '3' : '4',
            xMultiplier: 1,
            yMultiplier: 1,
          );
        }

        builder
            .text(
              x: safeX,
              y: allowMultiline ? (columns > 1 ? 55 : 75) : 35,
              content: itemCode,
              font: '3',
              xMultiplier: 1,
              yMultiplier: 1,
            )
            .barcode(
              x: safeX,
              y: allowMultiline ? (columns > 1 ? 80 : 105) : 60,
              data: barcode,
              codeType: '128',
              height: columns > 1 ? (allowMultiline ? 30 : 40) : 60,
              readable: true,
            );

        if ((price != null) && (allowPrice)) {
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
