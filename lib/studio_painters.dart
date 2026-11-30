import 'dart:math' as math;
import 'package:flutter/material.dart';

class MakeupPainter extends CustomPainter {
  final List<Map<String,dynamic>> faces;
  final Color foundation, lips, shadow, blush;
  final double foundationPower,lipPower,shadowPower,blushPower,offsetX,offsetY;
  MakeupPainter({required this.faces,required this.foundation,required this.lips,required this.shadow,required this.blush,required this.foundationPower,required this.lipPower,required this.shadowPower,required this.blushPower,this.offsetX=0,this.offsetY=0});
  @override void paint(Canvas canvas,Size size) {
    Offset point(List p)=>Offset(((p[0] as num).toDouble()+offsetX)*size.width,((p[1] as num).toDouble()+offsetY)*size.height);
    Path polygon(dynamic raw) {
      final points=(raw as List? ?? []).cast<List>();
      final path=Path();
      if(points.isEmpty) return path;
      path.moveTo(point(points.first).dx,point(points.first).dy);
      for(final p in points.skip(1)) {path.lineTo(point(p).dx,point(p).dy);}
      return path..close();
    }
    for(final face in faces) {
      final b=(face['box'] as List).cast<num>();
      final rect=Rect.fromLTWH((b[0]+offsetX)*size.width,(b[1]+offsetY)*size.height,b[2]*size.width,b[3]*size.height);
      final left=polygon(face['leftEye']),right=polygon(face['rightEye']);
      final mouth=polygon(face['lips']),inner=polygon(face['inner']);
      if(foundationPower>0) {
        var area=Path()..addOval(rect.deflate(rect.width*.04));
        for(final hole in [left,right,mouth]) {area=Path.combine(PathOperation.difference,area,hole);}
        canvas.drawPath(area,Paint()..color=foundation.withValues(alpha:foundationPower*.55)..blendMode=BlendMode.softLight..maskFilter=MaskFilter.blur(BlurStyle.normal,rect.width*.025));
      }
      if(lipPower>0) canvas.drawPath(Path.combine(PathOperation.difference,mouth,inner),Paint()..color=lips.withValues(alpha:lipPower*.7)..blendMode=BlendMode.color..maskFilter=MaskFilter.blur(BlurStyle.normal,rect.width*.004));
      if(shadowPower>0) {
        for(final eye in [left,right]) {
          final bounds=eye.getBounds();
          if(bounds.width==0) continue;
          final area=Rect.fromCenter(center:bounds.center.translate(0,-bounds.height*.7),width:bounds.width*1.35,height:bounds.height*1.7);
          final shade=Path.combine(PathOperation.difference,Path()..addOval(area),eye);
          canvas.drawPath(shade,Paint()..color=shadow.withValues(alpha:shadowPower*.65)..blendMode=BlendMode.color..maskFilter=MaskFilter.blur(BlurStyle.normal,rect.width*.018));
        }
      }
      if(blushPower>0) {
        for(final x in [.23,.77]) {
          final area=Rect.fromCenter(center:Offset(rect.left+rect.width*x,rect.top+rect.height*.62),width:rect.width*.29,height:rect.height*.14);
          canvas.drawOval(area,Paint()..color=blush.withValues(alpha:blushPower*.55)..blendMode=BlendMode.color..maskFilter=MaskFilter.blur(BlurStyle.normal,rect.width*.04));
        }
      }
    }
  }
  @override bool shouldRepaint(covariant MakeupPainter oldDelegate)=>true;
}
class BackdropPainter extends CustomPainter {
  final String style;
  final Color color;
  BackdropPainter(this.style,this.color);
  @override void paint(Canvas c,Size s) {
    final bounds=Offset.zero&s;
    final sets=<String,List<Color>>{
      'Studio':[const Color(0xFFB9A9CA),const Color(0xFF39314A)],
      'Sunset':[const Color(0xFF602AAA),const Color(0xFFFF9261)],
      'Beach':[const Color(0xFF5EBBEA),const Color(0xFFFFE5AA)],
      'Mountain':[const Color(0xFF8CD6E4),const Color(0xFF1A4659)],
      'Tropical':[const Color(0xFF64DDC2),const Color(0xFF0F665B)],
      'Aurora':[const Color(0xFF151943),const Color(0xFF1ADBA8)],
      'Moon':[const Color(0xFF0F1333),const Color(0xFF8795BC)],
      'Mars':[const Color(0xFF4E142C),const Color(0xFFDF7249)],
      'Paris':[const Color(0xFFB79BC9),const Color(0xFFFFBAA2)],
      'New York':[const Color(0xFF193551),const Color(0xFFEA9A77)],
      'Tokyo':[const Color(0xFF211F5D),const Color(0xFFEE6BBD)],
    };
    if(style=='Solid') {c.drawRect(bounds,Paint()..color=color);return;}
    final colors=style=='Studio'?[color,const Color(0xFF211D30)]:sets[style]??[color,Colors.black];
    c.drawRect(bounds,Paint()..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:colors).createShader(bounds));
    final p=Paint()..color=Colors.white.withValues(alpha:.5);
    if(['Sunset','Beach','Moon','Mars'].contains(style)) c.drawCircle(Offset(s.width*.78,s.height*.2),s.width*.12,p);
    if(style=='Beach'||style=='Tropical') {
      c.drawRect(Rect.fromLTWH(0,s.height*.53,s.width,s.height*.28),Paint()..color=const Color(0xFF159DAF));
      c.drawRect(Rect.fromLTWH(0,s.height*.81,s.width,s.height*.19),Paint()..color=const Color(0xFFFFE0A1));
    }
    if(['Mountain','Moon','Mars','Tropical'].contains(style)) {
      for(var k=0;k<3;k++) {
        final path=Path()..moveTo(0,s.height);
        for(var i=0;i<=12;i++) {path.lineTo(s.width*i/12,s.height*(.6+k*.1-.14*math.sin(i*1.7+k)));}
        path..lineTo(s.width,s.height)..close();
        c.drawPath(path,Paint()..color=Colors.black.withValues(alpha:.12+k*.08));
      }
    }
    if(['Paris','New York','Tokyo'].contains(style)) {
      final rng=math.Random(43);
      for(var i=0;i<18;i++) {
        final h=s.height*(.08+rng.nextDouble()*.25),w=s.width/17;
        final r=Rect.fromLTWH(i*w,s.height-h,w*.85,h);
        c.drawRect(r,Paint()..color=const Color(0xFF1A1733));
        for(var y=r.top+8;y<r.bottom;y+=16) {c.drawRect(Rect.fromLTWH(r.left+4,y,w*.2,4),Paint()..color=Colors.amber.withValues(alpha:.7));}
      }
      if(style=='Paris') {
        final tower=Path()..moveTo(s.width*.2,s.height*.92)..lineTo(s.width*.35,s.height*.3)..lineTo(s.width*.5,s.height*.92)..lineTo(s.width*.41,s.height*.92)..lineTo(s.width*.35,s.height*.73)..lineTo(s.width*.29,s.height*.92)..close();
        c.drawPath(tower,Paint()..color=const Color(0xFF292038));
      }
    }
    if(style=='Aurora') {
      final path=Path()..moveTo(0,s.height*.2)..cubicTo(s.width*.3,s.height*.55,s.width*.6,0,s.width,s.height*.35);
      c.drawPath(path,Paint()..color=Colors.greenAccent.withValues(alpha:.5)..style=PaintingStyle.stroke..strokeWidth=s.width*.15..maskFilter=const MaskFilter.blur(BlurStyle.normal,30));
    }
  }
  @override bool shouldRepaint(covariant BackdropPainter oldDelegate)=>oldDelegate.style!=style||oldDelegate.color!=color;
}
