import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'config.dart';
import 'creative_effects.dart';

const avatarThemes=['Modern','Comic','Cyberpunk','Space explorer','Moon princess','Neon city','Robot','Hologram','Pastel dream','Rose gold','Ocean','Solar','Retro Film','Candy','Arctic','Festival','Galaxy','Cherry Blossom'];
const avatarExpressions=['Smile','Laugh','Love','Wink','Surprise','Cool'];
const avatarPalette=[Color(0xFFFFD6B0),Color(0xFFE7AD83),Color(0xFFAE724F),Color(0xFF70452F),Color(0xFF35221E),Color(0xFFF5A1CF),Color(0xFF85E8EE),Color(0xFFB89BFF)];
class AvatarStudio extends StatefulWidget {
  final File? initialPhoto;
  const AvatarStudio({super.key,this.initialPhoto});
  @override State<AvatarStudio> createState()=>_AvatarStudioState();
}
class _AvatarStudioState extends State<AvatarStudio> {
  final capture=GlobalKey();
  int theme=0,expression=0,hair=0,accessory=0,skin=0,hairColor=4,seed=42;
  bool emoji=false,transparent=false,busy=false;
  Uint8List? photo;
  double photoScale=1,photoX=0,photoY=0;
  String photoEffect='comic';
  File? sourcePhoto;
  final random=math.Random();
  @override void initState() { super.initState(); sourcePhoto = widget.initialPhoto; if (sourcePhoto != null) { emoji = true; busy = true; processPhoto().catchError((_) { message(tr('Effect failed.','Efectul a eșuat.')); }).whenComplete(() { if (mounted) setState(() => busy = false); }); } }
  void message(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  void automatic(){setState((){seed=random.nextInt(1000000);theme=random.nextInt(avatarThemes.length);expression=random.nextInt(6);hair=random.nextInt(4);accessory=random.nextInt(4);skin=random.nextInt(8);hairColor=random.nextInt(8);});}
  Future<void> selectPhoto(ImageSource from) async {
    setState(()=>busy=true);
    try{final p=await ImagePicker().pickImage(source:from,maxWidth:1200,maxHeight:1200);if(p==null)return;sourcePhoto=File(p.path);await processPhoto();}
    catch(_){message(tr('Could not open this photo.','Nu am putut deschide fotografia.'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> processPhoto() async {
    final file=sourcePhoto;if(file==null)return;
    var data=await file.readAsBytes();bool cutout=false;
    try{final result=await const MethodChannel('glaw/portrait').invokeMapMethod<String,dynamic>('analyze',{'path':file.path});data=(result?['person']??result?['photo']??data) as Uint8List;cutout=result?['person']!=null;}catch(_){/* Full photo remains usable if local selection fails. */}
    if(photoEffect!='natural')data=await compute(renderArt,{'bytes':data,'mode':photoEffect});
    if(mounted)setState((){photo=data;photoScale=1;photoX=0;photoY=0;});
    if(!cutout)message(tr('Using the whole photo; person cutout was unavailable.','Folosesc fotografia întreagă; decuparea persoanei nu a fost disponibilă.'));
  }
  Future<void> export(bool share) async {
    if(busy)return;setState(()=>busy=true);
    try{await WidgetsBinding.instance.endOfFrame;final boundary=capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image=await boundary.toImage(pixelRatio:(emoji?512:1080)/boundary.size.width);
      late Uint8List bytes;try{bytes=(await image.toByteData(format:ui.ImageByteFormat.png))!.buffer.asUint8List();}finally{image.dispose();}
      final dir=await getTemporaryDirectory();final file=await File('${dir.path}/glaw_avatar_${DateTime.now().microsecondsSinceEpoch}.png').writeAsBytes(bytes);
      if(!mounted)return;
      if(share){final box=context.findRenderObject() as RenderBox;await Share.shareXFiles([XFile(file.path)],sharePositionOrigin:box.localToGlobal(Offset.zero)&box.size);}else{await Gal.putImage(file.path);message(tr('Saved to Photos.','Salvat în Poze.'));}
    }catch(_){message(tr('Export failed. Check Photos access.','Exportul a eșuat. Verifică accesul la Poze.'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget choices(List<String> names,int value,ValueChanged<int> change)=>Wrap(spacing:6,children:[for(var i=0;i<names.length;i++)ChoiceChip(label:Text(names[i]),selected:value==i,onSelected:busy?null:(_)=>setState(()=>change(i)))]);
  Widget slider(String label,double value,double min,double max,ValueChanged<double> change)=>Row(children:[SizedBox(width:90,child:Text(label)),Expanded(child:Slider(value:value,min:min,max:max,onChanged:busy?null:(v)=>setState(()=>change(v))))]);
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(tr('Emoji & Avatar Studio','Studio Emoji & Avatare'))),body:SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(16),child:Column(children:[
    Text(tr('Original illustrations and local photo stickers. No cloud AI.','Ilustrații originale și stickere foto locale. Fără AI în cloud.')),
    const SizedBox(height:12),
    Center(child:SizedBox(width:330,height:330,child:RepaintBoundary(key:capture,child:Stack(fit:StackFit.expand,children:[
      CustomPaint(painter:AvatarPainter(theme:theme,expression:expression,hair:hair,accessory:accessory,skin:skin,hairColor:hairColor,seed:seed,emoji:emoji,transparent:transparent,drawFace:photo==null)),
      if(photo!=null)Padding(padding:const EdgeInsets.all(24),child:ClipOval(child:Transform.translate(offset:Offset(photoX*250,photoY*250),child:Transform.scale(scale:photoScale,child:Image.memory(photo!,fit:BoxFit.contain))))),
      if(photo!=null)Align(alignment:Alignment.bottomRight,child:Padding(padding:const EdgeInsets.all(24),child:Text(['😊','😂','😍','😉','😮','😎'][expression],style:const TextStyle(fontSize:58)))),
    ])))),
    if(busy)const LinearProgressIndicator(),
    choices(['Avatar','Emoji / sticker'],emoji?1:0,(i)=>emoji=i==1),
    SwitchListTile(title:Text(tr('Transparent PNG','PNG transparent')),value:transparent,onChanged:busy?null:(v)=>setState(()=>transparent=v)),
    Wrap(spacing:8,children:[FilledButton.icon(onPressed:busy?null:automatic,icon:const Icon(Icons.auto_awesome),label:Text(tr('Surprise me','Generează automat'))),OutlinedButton.icon(onPressed:busy?null:()=>selectPhoto(ImageSource.gallery),icon:const Icon(Icons.photo_library),label:Text(tr('From photo','Din poză'))),OutlinedButton.icon(onPressed:busy?null:()=>selectPhoto(ImageSource.camera),icon:const Icon(Icons.camera_alt),label:Text(tr('Camera','Cameră'))),if(photo!=null)TextButton(onPressed:busy?null:()=>setState((){photo=null;sourcePhoto=null;}),child:Text(tr('Draw manually','Creează manual')))]),
    Text(tr('Themes','Teme'),style:Theme.of(context).textTheme.titleLarge),choices(avatarThemes,theme,(v)=>theme=v),
    Text(tr('Expressions / templates','Expresii / modele'),style:Theme.of(context).textTheme.titleLarge),choices(avatarExpressions,expression,(v)=>expression=v),
    if(photo!=null)...[
      choices(['Natural','Comic','Pop Art','Sketch'],['natural','comic','pop','sketch'].indexOf(photoEffect),(v){photoEffect=['natural','comic','pop','sketch'][v];setState(()=>busy=true);processPhoto().catchError((_){message(tr('Effect failed.','Efectul a eșuat.'));}).whenComplete((){if(mounted)setState(()=>busy=false);});}),
      slider(tr('Zoom','Mărire'),photoScale,.5,3,(v)=>photoScale=v),slider('X',photoX,-.5,.5,(v)=>photoX=v),slider('Y',photoY,-.5,.5,(v)=>photoY=v),
      Text(tr('Photo mode creates an artistic sticker, not a generated 3D character.','Modul foto creează un sticker artistic, nu un personaj 3D generat.')),
    ]else...[
      Text(tr('Skin / fantasy tone','Piele / nuanță fantastică')),Wrap(spacing:8,children:[for(var i=0;i<8;i++)IconButton(tooltip:'Tone ${i+1}',onPressed:busy?null:()=>setState(()=>skin=i),icon:Icon(skin==i?Icons.check_circle:Icons.circle,color:avatarPalette[i]))]),
      choices(['Short','Waves','Spikes','Bob'],hair,(v)=>hair=v),
      Text(tr('Hair color','Culoare păr')),Wrap(spacing:8,children:[for(var i=0;i<8;i++)IconButton(tooltip:'Hair ${i+1}',onPressed:busy?null:()=>setState(()=>hairColor=i),icon:Icon(hairColor==i?Icons.check_circle:Icons.circle,color:avatarPalette[i]))]),
      choices(['None','Glasses','Crown','Headphones'],accessory,(v)=>accessory=v),
    ],
    const SizedBox(height:12),Wrap(spacing:8,children:[FilledButton.icon(onPressed:busy?null:()=>export(false),icon:const Icon(Icons.save_alt),label:Text(tr('Save PNG','Salvează PNG'))),OutlinedButton.icon(onPressed:busy?null:()=>export(true),icon:const Icon(Icons.share),label:Text(tr('Share','Distribuie')))]),
    Text(tr('Emoji exports are PNG stickers, not new system keyboard characters.','Emoji-urile se exportă ca stickere PNG, nu caractere noi pentru tastatura sistemului.')),
  ]))));
}
class AvatarPainter extends CustomPainter {
  final int theme,expression,hair,accessory,skin,hairColor,seed;final bool emoji,transparent,drawFace;
  AvatarPainter({required this.theme,required this.expression,required this.hair,required this.accessory,required this.skin,required this.hairColor,required this.seed,required this.emoji,required this.transparent,required this.drawFace});
  @override void paint(Canvas canvas,Size size){canvas.save();canvas.scale(size.width/400,size.height/400);
    final accent=HSVColor.fromAHSV(1,(theme*29.0+190)%360,.65,.95).toColor();final paint=Paint();
    void oval(Rect r,Color c){canvas.drawOval(r,paint..color=c..style=PaintingStyle.fill);}
    void line(Offset a,Offset b,Color c,double width){canvas.drawLine(a,b,paint..color=c..strokeWidth=width..strokeCap=StrokeCap.round..style=PaintingStyle.stroke);}
    if(!transparent){canvas.drawRect(const Rect.fromLTWH(0,0,400,400),paint..style=PaintingStyle.fill..shader=ui.Gradient.linear(Offset.zero,const Offset(400,400),[const Color(0xFF171227),accent]));paint.shader=null;}
    final rng=math.Random(seed);for(var i=0;i<30;i++){final p=Offset(rng.nextDouble()*400,rng.nextDouble()*400);canvas.drawCircle(p,1+rng.nextDouble()*3,paint..color=accent.withValues(alpha:.5)..style=PaintingStyle.fill);}
    canvas.drawCircle(const Offset(200,200),175,paint..color=accent..style=PaintingStyle.stroke..strokeWidth=theme>=2&&theme<=7?6:2);
    if(drawFace){final tone=emoji?const Color(0xFFFFD353):avatarPalette[skin];
      if(!emoji){oval(const Rect.fromLTWH(85,290,230,180),accent);oval(const Rect.fromLTWH(174,264,52,60),tone);}
      oval(Rect.fromLTWH(emoji?65:100,emoji?65:75,emoji?270:200,emoji?270:235),tone);
      if(!emoji){final hp=Path()..moveTo(100,165)..quadraticBezierTo(75,35,202,57)..quadraticBezierTo(330,40,304,176);
        if(hair==0){hp.lineTo(275,110);hp.quadraticBezierTo(180,125,130,115);}else if(hair==1){hp.quadraticBezierTo(240,140,235,75);hp.quadraticBezierTo(175,175,100,165);}else if(hair==2){hp.lineTo(265,90);hp.lineTo(235,125);hp.lineTo(210,70);hp.lineTo(165,130);hp.lineTo(135,90);}else{hp.lineTo(320,275);hp.lineTo(275,270);hp.lineTo(270,120);hp.lineTo(130,120);hp.lineTo(128,280);hp.lineTo(85,265);}hp.close();canvas.drawPath(hp,paint..color=avatarPalette[hairColor]..style=PaintingStyle.fill);}
      final dark=const Color(0xFF291F35);
      if(expression==2){for(final x in [155.0,245.0]){final path=Path()..moveTo(x,204)..cubicTo(x-50,165,x-10,150,x,175)..cubicTo(x+10,150,x+50,165,x,204);canvas.drawPath(path,paint..color=Colors.pinkAccent..style=PaintingStyle.fill);}}
      else {oval(const Rect.fromLTWH(143,167,22,32),dark);if(expression==3)line(const Offset(232,185),const Offset(259,179),dark,6);else oval(const Rect.fromLTWH(234,167,22,32),dark);}
      if(expression==4)oval(const Rect.fromLTWH(180,225,40,50),dark);
      else{canvas.drawArc(const Rect.fromLTWH(150,195,100,75),0,math.pi,false,paint..style=PaintingStyle.stroke..strokeWidth=(expression==1 ? 15.0 : 6.0)..color=dark);}
      if(expression==5||accessory==1){for(final x in [125.0,220.0]){canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x,160,60,40),const Radius.circular(12)),paint..style=PaintingStyle.fill..color=dark);}line(const Offset(185,173),const Offset(220,173),dark,6);}
      if(accessory==2){final p=Path()..moveTo(125,90)..lineTo(115,40)..lineTo(165,65)..lineTo(200,20)..lineTo(235,65)..lineTo(285,40)..lineTo(275,90)..close();canvas.drawPath(p,paint..style=PaintingStyle.fill..color=const Color(0xFFFFD774));}
      if(accessory==3){canvas.drawArc(const Rect.fromLTWH(85,70,230,230),math.pi,math.pi,false,paint..style=PaintingStyle.stroke..strokeWidth=15..color=accent);oval(const Rect.fromLTWH(80,170,30,70),accent);oval(const Rect.fromLTWH(290,170,30,70),accent);}
      if(theme==6){line(const Offset(125,215),const Offset(150,215),accent,5);line(const Offset(250,215),const Offset(275,215),accent,5);}
    }
    if(theme>=2&&theme<=7)canvas.drawArc(const Rect.fromLTWH(40,40,320,320),-.7,2.8,false,paint..style=PaintingStyle.stroke..strokeWidth=10..color=Colors.white.withValues(alpha:.4));
    canvas.restore();
  }
  @override bool shouldRepaint(covariant AvatarPainter oldDelegate)=>true;
}
