import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:glowup/creative_effects.dart';
void main() {
  Uint8List photo() {
    final image=img.Image(width:32,height:40);
    for(final p in image) {p.setRgb(p.x*7,p.y*5,100);}
    return img.encodePng(image);
  }
  test('local art preserves dimensions and produces distinct pixel effects',() {
    final source=photo();
    for(final mode in ['comic','pop','sketch']) {
      final output=img.decodePng(renderArt({'bytes':source,'mode':mode}))!;
      expect(output.width,32);expect(output.height,40);
      expect(output.getPixel(10,10).r,isNot(img.decodePng(source)!.getPixel(10,10).r));
    }
  });
  test('all motion exports contain 24 equal-sized looping GIF frames',() {
    for(final mode in ['pulse','drift','orbit']) {
      final output=renderMotion({'bytes':photo(),'mode':mode,'width':32});
      final animation=img.decodeGif(output)!;
      expect(animation.numFrames,24);
      expect(animation.width,32);expect(animation.height,40);
      expect(animation.frames.every((f)=>f.width==32 && f.height==40),isTrue);
    }
  });
  test('invalid photos and modes fail without output',() {
    expect(()=>renderArt({'bytes':Uint8List(0),'mode':'comic'}),throwsFormatException);
    expect(()=>renderMotion({'bytes':photo(),'mode':'unknown'}),throwsArgumentError);
  });
}
