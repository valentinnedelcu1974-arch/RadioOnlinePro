import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:glowup/pro_adjustments.dart';
import 'package:glowup/studio_presets.dart';
void main() {
  test('neutral adjustments preserve pixel colors and alpha',() {
    final source=img.Image(width:4,height:4,numChannels:4);
    source.setPixelRgba(1,1,100,140,180,127);
    final out=img.decodePng(adjustPortrait({'bytes':img.encodePng(source),'settings':adjustmentDefaults}))!;
    final p=out.getPixel(1,1);
    expect(p.r,closeTo(100,1));expect(p.g,closeTo(140,1));expect(p.b,closeTo(180,1));expect(p.a,127);
  });
  test('exposure increases brightness and preserves transparent cutouts',() {
    final source=img.Image(width:4,height:4,numChannels:4);
    source.setPixelRgba(1,1,60,70,80,0);
    final out=img.decodePng(adjustPortrait({'bytes':img.encodePng(source),'settings':{...adjustmentDefaults,'exposure':1.0}}))!;
    expect(out.getPixel(1,1).r,greaterThan(60));expect(out.getPixel(1,1).a,0);
  });
  test('lighting includes all eight planets and requested scene presets',() {
    final names=lightPresets.map((v)=>v.name).toSet();
    expect(names.containsAll(['Mercury','Venus','Earth','Mars','Jupiter','Saturn','Uranus','Neptune','Club','Night','Street','Sunny','Moon','Cinema','Movie','Concert']),isTrue);
    expect(backgroundNames.toSet().length,backgroundNames.length);
  });
}
