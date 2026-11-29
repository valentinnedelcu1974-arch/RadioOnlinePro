import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

// Runs in a background isolate. These are local artistic effects, not AI.
Uint8List renderArt(Map<String, Object> input) {
  final decoded = img.decodeImage(input['bytes'] as Uint8List);
  if (decoded == null) throw const FormatException('Unsupported photo');
  final oriented = img.bakeOrientation(decoded);
  final source = oriented.width > 1200 || oriented.height > 1200
      ? img.copyResize(oriented, width: oriented.width >= oriented.height ? 1200 : null,
          height: oriented.height > oriented.width ? 1200 : null)
      : oriented;
  final mode = input['mode'] as String;
  final output = img.Image.from(source);
  for (var y = 0; y < source.height; y++) {
    for (var x = 0; x < source.width; x++) {
      final p = source.getPixel(x, y);
      final right = source.getPixel(math.min(x + 1, source.width - 1), y);
      final below = source.getPixel(x, math.min(y + 1, source.height - 1));
      final edge = ((p.r - right.r).abs() + (p.g - right.g).abs() +
          (p.b - right.b).abs() + (p.r - below.r).abs() +
          (p.g - below.g).abs() + (p.b - below.b).abs()) / 6;
      if (mode == 'sketch') {
        final shade = (255 - edge * 7).clamp(0, 255).round();
        output.setPixelRgba(x, y, shade, shade, shade, p.a);
      } else if (mode == 'comic') {
        int tone(num c) => edge > 24 ? 24 : ((c / 51).round() * 51).clamp(0, 255);
        output.setPixelRgba(x, y, tone(p.r), tone(p.g), tone(p.b), p.a);
      } else if (mode == 'pop') {
        final light = (p.r * .299 + p.g * .587 + p.b * .114);
        final color = light < 85 ? [33, 16, 78] : light < 170 ? [255, 54, 137] : [255, 225, 79];
        output.setPixelRgba(x, y, color[0], color[1], color[2], p.a);
      } else {
        throw ArgumentError('Unknown local art effect');
      }
    }
  }
  return img.encodePng(output);
}

// 24 frames at 80 ms: a seamless 1.92-second motion poster, not facial animation.
Uint8List renderMotion(Map<String, Object> input) {
  final decoded = img.decodeImage(input['bytes'] as Uint8List);
  if (decoded == null) throw const FormatException('Unsupported photo');
  final width = (input['width'] as int? ?? 480).clamp(32, 480);
  final source = img.copyResize(decoded, width: width);
  final mode = input['mode'] as String;
  if (!['pulse', 'drift', 'orbit'].contains(mode)) throw ArgumentError('Unknown motion');
  final encoder = img.GifEncoder(repeat: 0, numColors: 128, samplingFactor: 20);
  for (var i = 0; i < 24; i++) {
    final phase = i * 2 * math.pi / 24;
    final zoom = mode == 'pulse' ? 1 + .07 * (1 - math.cos(phase)) : 1.12;
    final cropWidth = (source.width / zoom).floor().clamp(1, source.width);
    final cropHeight = (source.height / zoom).floor().clamp(1, source.height);
    final spanX = source.width - cropWidth, spanY = source.height - cropHeight;
    final x = (spanX * (mode == 'pulse' ? .5 : .5 + .48 * math.sin(phase))).round();
    final y = (spanY * (mode == 'orbit' ? .5 + .48 * math.cos(phase) : .5)).round();
    final crop = img.copyCrop(source, x: x, y: y, width: cropWidth, height: cropHeight);
    final frame = img.copyResize(crop, width: source.width, height: source.height);
    encoder.addFrame(frame, duration: 8);
  }
  final bytes = encoder.finish();
  if (bytes == null) throw StateError('GIF export failed');
  return bytes;
}
