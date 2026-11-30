import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

const adjustmentDefaults = <String,double>{'exposure':0,'brightness':0,'contrast':1,'saturation':1,'warmth':0,'tint':0,'shadows':0,'highlights':0,'gamma':1,'sharpness':0,'vignette':0};
Uint8List adjustPortrait(Map<String,Object> request) {
  final source=img.decodeImage(request['bytes'] as Uint8List);
  if(source==null) throw const FormatException('Invalid photo');
  final settings=Map<String,double>.from(request['settings'] as Map);
  double v(String key)=>settings[key]??adjustmentDefaults[key]!;
  final output=img.Image.from(source);
  for(final pixel in source) {
    final l=(pixel.r*.299+pixel.g*.587+pixel.b*.114)/255;
    final shadow=v('shadows')*math.pow(1-l,2)*.35;
    final highlight=v('highlights')*math.pow(l,2)*.35;
    final dx=(pixel.x-source.width/2)/(source.width/2),dy=(pixel.y-source.height/2)/(source.height/2);
    final vignette=1-v('vignette')*((dx*dx+dy*dy)/2).clamp(0,1)*.8;
    double channel(num c,double balance) {
      var value=c/255*math.pow(2,v('exposure'))+v('brightness')*.3+shadow+highlight;
      value=(value-.5)*v('contrast')+.5;
      value=l+(value-l)*v('saturation')+balance;
      return (math.pow(value.clamp(0,1),1/v('gamma').clamp(.2,3))*255*vignette).clamp(0,255).toDouble();
    }
    output.setPixelRgba(pixel.x,pixel.y,channel(pixel.r,v('warmth')*.1+v('tint')*.04),channel(pixel.g,-v('tint')*.08),channel(pixel.b,-v('warmth')*.1+v('tint')*.04),pixel.a);
  }
  final sharp=v('sharpness').clamp(0,1);
  if(sharp>0) img.convolution(output,filter:[0,-1,0,-1,5,-1,0,-1,0],amount:sharp);
  return img.encodePng(output);
}
