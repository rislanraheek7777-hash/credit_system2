// Procedurally renders the app launcher icon and emits every platform size.
//
// Design: brand-blue full-bleed square, centered gold coin with a navy
// checkmark (reads as "approved credit"). No network or external art needed.
//
// Run:  dart run tool/generate_app_icons.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const int kMasterSize = 1024;

// Brand palette (matches app theme Color(0xFF1565C0)).
final img.Color brandBlue = img.ColorUint8.rgba(0x15, 0x65, 0xC0, 0xFF);

// Rich background gradient (deep navy -> indigo) + accent.
final img.Color bgTop = img.ColorUint8.rgba(0x0B, 0x2A, 0x4A, 0xFF);
final img.Color bgBottom = img.ColorUint8.rgba(0x1B, 0x4E, 0x8C, 0xFF);

// Glossy gold coin palette.
final img.Color goldLight = img.ColorUint8.rgba(0xFF, 0xE9, 0xA8, 0xFF);
final img.Color gold = img.ColorUint8.rgba(0xE8, 0xB9, 0x3C, 0xFF);
final img.Color goldDark = img.ColorUint8.rgba(0xB8, 0x86, 0x0B, 0xFF);
final img.Color rimDark = img.ColorUint8.rgba(0x8A, 0x65, 0x08, 0xFF);
final img.Color shadow = img.ColorUint8.rgba(0x00, 0x00, 0x00, 0x66);
final img.Color gloss = img.ColorUint8.rgba(0xFF, 0xFF, 0xFF, 0x88);
final img.Color checkColor = img.ColorUint8.rgba(0xFF, 0xFF, 0xFF, 0xFF);

// Credit-card emblem palette.
final img.Color cardWhite = img.ColorUint8.rgba(0xF5, 0xF7, 0xFA, 0xFF);
final img.Color lineColor = img.ColorUint8.rgba(0xC3, 0xCC, 0xD8, 0xFF);
final img.Color checkGreen = img.ColorUint8.rgba(0x1E, 0x9E, 0x5A, 0xFF);

int _lerp(int a, int b, double t) => (a + (b - a) * t).round();

void _fillRoundedRect(img.Image image, int x1, int y1, int x2, int y2, int r,
    img.Color color) {
  final rr = r.clamp(0, ((x2 - x1) / 2).floor()).clamp(0, ((y2 - y1) / 2).floor());
  if (rr <= 0) {
    img.fillRect(image, x1: x1, y1: y1, x2: x2, y2: y2, color: color);
    return;
  }
  img.fillRect(image, x1: x1 + rr, y1: y1, x2: x2 - rr, y2: y2, color: color);
  img.fillRect(image, x1: x1, y1: y1 + rr, x2: x2, y2: y2 - rr, color: color);
  img.fillCircle(image, x: x1 + rr, y: y1 + rr, radius: rr, color: color);
  img.fillCircle(image, x: x2 - rr, y: y1 + rr, radius: rr, color: color);
  img.fillCircle(image, x: x1 + rr, y: y2 - rr, radius: rr, color: color);
  img.fillCircle(image, x: x2 - rr, y: y2 - rr, radius: rr, color: color);
}

img.Image renderMaster(int size) {
  final image = img.Image(width: size, height: size, numChannels: 4);

  // Full-bleed vertical gradient background + subtle top-left glow.
  for (var y = 0; y < size; y++) {
    final ty = size > 1 ? y / (size - 1) : 0.0;
    for (var x = 0; x < size; x++) {
      final r = _lerp(bgTop.r.toInt(), bgBottom.r.toInt(), ty);
      final g = _lerp(bgTop.g.toInt(), bgBottom.g.toInt(), ty);
      final b = _lerp(bgTop.b.toInt(), bgBottom.b.toInt(), ty);
      // Subtle corner glow top-left.
      final dx = x - size * 0.18;
      final dy = y - size * 0.16;
      final dist = (dx * dx + dy * dy) / (size * size);
      final glow = (1.0 - dist).clamp(0.0, 1.0) * 0.10;
      image.setPixelRgb(
        x,
        y,
        (r + (255 - r) * glow).round().clamp(0, 255),
        (g + (255 - g) * glow).round().clamp(0, 255),
        (b + (255 - b) * glow).round().clamp(0, 255),
      );
    }
  }

  // ---- Clean credit-card emblem ----
  final cardW = (size * 0.62).round();
  final cardH = (size * 0.40).round();
  final cardX = (size - cardW) ~/ 2;
  final cardY = (size - cardH) ~/ 2;
  final radius = (size * 0.045).round();

  // Card shadow.
  _fillRoundedRect(image, cardX + (size * 0.012).round(),
      cardY + (size * 0.02).round(), cardX + cardW + (size * 0.012).round(),
      cardY + cardH + (size * 0.02).round(), radius, shadow);

  // Card face.
  _fillRoundedRect(image, cardX, cardY, cardX + cardW, cardY + cardH, radius, cardWhite);

  // Gold chip.
  final chipW = (cardW * 0.22).round();
  final chipH = (cardH * 0.30).round();
  final chipX = cardX + (cardW * 0.08).round();
  final chipY = cardY + (cardH * 0.18).round();
  _fillRoundedRect(image, chipX, chipY, chipX + chipW, chipY + chipH,
      (size * 0.012).round(), gold);
  _fillRoundedRect(image, chipX + (chipW * 0.14).round(),
      chipY + (chipH * 0.20).round(), chipX + (chipW * 0.86).round(),
      chipY + (chipH * 0.80).round(), (size * 0.008).round(), goldDark);

  // Card line (name strip).
  img.fillRect(image,
      x1: cardX + (cardW * 0.08).round(),
      y1: cardY + (cardH * 0.80).round(),
      x2: cardX + (cardW * 0.58).round(),
      y2: cardY + (cardH * 0.88).round(),
      color: lineColor);

  // "Approved" check badge overlapping the card's bottom-right corner.
  final bx = cardX + cardW - (size * 0.015).round();
  final by = cardY + cardH - (size * 0.015).round();
  final br = (size * 0.095).round();
  img.fillCircle(image, x: bx, y: by, radius: br + (size * 0.008).round(),
      color: cardWhite, antialias: true);
  img.fillCircle(image, x: bx, y: by, radius: br, color: checkGreen, antialias: true);

  final stroke = (size * 0.03).round().clamp(2, size);
  final q1x = bx - (br * 0.42).round();
  final q1y = by + (br * 0.02).round();
  final q2x = bx - (br * 0.08).round();
  final q2y = by + (br * 0.36).round();
  final q3x = bx + (br * 0.45).round();
  final q3y = by - (br * 0.38).round();
  img.drawLine(image, x1: q1x, y1: q1y, x2: q2x, y2: q2y,
      color: cardWhite, thickness: stroke, antialias: true);
  img.drawLine(image, x1: q2x, y1: q2y, x2: q3x, y2: q3y,
      color: cardWhite, thickness: stroke, antialias: true);
  img.fillCircle(image, x: q2x, y: q2y, radius: (stroke / 2).round(),
      color: cardWhite, antialias: true);

  return image;
}

Uint8List pngBytes(img.Image image) =>
    Uint8List.fromList(img.PngEncoder().encode(image));

img.Image resized(img.Image src, int size) =>
    img.copyResize(src, width: size, height: size);

// Maskable web icon: full-bleed background + artwork inside an 80% safe zone.
img.Image maskable(img.Image master, int size) {
  final out = img.Image(width: size, height: size, numChannels: 4);
  img.fill(out, color: bgBottom);
  final inner = (size * 0.8).round();
  final offset = ((size - inner) / 2).round();
  img.compositeImage(out, resized(master, inner),
      dstX: offset, dstY: offset, dstW: inner, dstH: inner);
  return out;
}

void writePng(img.Image image, String path) {
  File(path).createSync(recursive: true);
  File(path).writeAsBytesSync(pngBytes(image));
}

// Minimal multi-resolution PNG-compressed ICO writer (Windows Vista+).
void writeIco(List<img.Image> images, String path) {
  final pngs = images.map(pngBytes).toList();
  final count = images.length;
  final headerLen = 6 + 16 * count;
  var offset = headerLen;

  final builder = BytesBuilder();
  final header = ByteData(6)
    ..setUint16(0, 0, Endian.little)
    ..setUint16(2, 1, Endian.little)
    ..setUint16(4, count, Endian.little);
  builder.add(header.buffer.asUint8List());

  for (var i = 0; i < count; i++) {
    final size = images[i].width;
    final entry = ByteData(16)
      ..setUint8(0, size >= 256 ? 0 : size)
      ..setUint8(1, size >= 256 ? 0 : size)
      ..setUint8(2, 0)
      ..setUint8(3, 0)
      ..setUint16(4, 1, Endian.little)
      ..setUint16(6, 32, Endian.little)
      ..setUint32(8, pngs[i].length, Endian.little)
      ..setUint32(12, offset, Endian.little);
    builder.add(entry.buffer.asUint8List());
    offset += pngs[i].length;
  }
  for (final p in pngs) {
    builder.add(p);
  }

  File(path).createSync(recursive: true);
  File(path).writeAsBytesSync(builder.toBytes());
}

void main() {
  final master = renderMaster(kMasterSize);

  // Keep the master artwork as a real asset too.
  writePng(master, 'assets/app_icon.png');

  // ---- Android launcher icons ----
  const androidSizes = <String, int>{
    'mipmap-mdpi': 48,
    'mipmap-hdpi': 72,
    'mipmap-xhdpi': 96,
    'mipmap-xxhdpi': 144,
    'mipmap-xxxhdpi': 192,
  };
  androidSizes.forEach((folder, size) {
    writePng(resized(master, size),
        'android/app/src/main/res/$folder/ic_launcher.png');
  });

  // ---- Web ----
  writePng(resized(master, 192), 'web/icons/Icon-192.png');
  writePng(resized(master, 512), 'web/icons/Icon-512.png');
  writePng(maskable(master, 192), 'web/icons/Icon-maskable-192.png');
  writePng(maskable(master, 512), 'web/icons/Icon-maskable-512.png');
  writePng(resized(master, 32), 'web/favicon.png');

  // ---- Windows ----
  writeIco(
    [16, 24, 32, 48, 64, 128, 256].map((s) => resized(master, s)).toList(),
    'windows/runner/resources/app_icon.ico',
  );

  // Keep in-app branding in sync with the launcher icon.
  writePng(resized(master, 256), 'assets/logo.png');

  stdout.writeln('App icons generated.');
}
