import 'dart:io';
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
import 'pro_adjustments.dart';
import 'studio_painters.dart';
import 'studio_presets.dart';

class ProStudio extends StatefulWidget {
  final File source;
  const ProStudio({super.key,required this.source});
  @override State<ProStudio> createState()=>_ProStudioState();
}
class _ProStudioState extends State<ProStudio> {
  static const channel=MethodChannel('glaw/portrait');
  final capture=GlobalKey();
  final zoom=TransformationController();
  Uint8List? source,person,edited;
  List<Map<String,dynamic>> faces=[];
  bool loading=true,rendering=false,saving=false,before=false;
  String? error;
  double ratio=1;
  int section=0,turns=0;
  bool mirror=false;
  String backdrop='Original',colorTarget='Lips';
  File? backdropPhoto;
  Color light=const Color(0xFFDA21FF),background=const Color(0xFFB8B3CF);
  double lightPower=0,foundationPower=0,lipPower=0,shadowPower=0,blushPower=0,offsetX=0,offsetY=0;
  Color foundation=foundationColors[2],lips=makeupColors[0],shadow=makeupColors[6],blush=makeupColors[2];
  final adjustments=Map<String,double>.from(adjustmentDefaults);
  bool get locked=>loading||rendering||saving;
  int revision=0;
  @override void initState() {super.initState();analyze();}
  @override void dispose() {revision++;zoom.dispose();super.dispose();}
  void notice(String s) {if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
  Future<void> analyze() async {
    try {
      final result=await channel.invokeMapMethod<String,dynamic>('analyze',{'path':widget.source.path});
      if(result==null) throw StateError('No result');
      final data=result['photo'] as Uint8List;
      final codec=await ui.instantiateImageCodec(data);
      final frame=await codec.getNextFrame();
      final aspect=frame.image.width/frame.image.height;
      frame.image.dispose();codec.dispose();
      if(!mounted) return;
      setState(() {source=data;edited=data;person=result['person'] as Uint8List?;ratio=aspect;
        faces=(result['faces'] as List? ?? []).map((f)=>Map<String,dynamic>.from(f as Map)).toList();loading=false;});
    } catch (_) {
      if(mounted) setState(() {loading=false;error=tr('Local analysis failed. Return and choose another photo.','Analiza locală a eșuat. Revino și alege altă fotografie.');});
    }
  }
  Future<void> applyAdjustments() async {
    if(source==null) return;
    final current=++revision;
    final bytes=backdrop=='Original'?source!:person??source!;
    setState(()=>rendering=true);
    try {
      final output=await compute(adjustPortrait,<String,Object>{'bytes':bytes,'settings':Map<String,double>.from(adjustments)});
      if(mounted && revision==current) setState(()=>edited=output);
    } catch (_) {notice(tr('Adjustment failed. Try resetting the controls.','Reglarea a eșuat. Încearcă resetarea controalelor.'));}
    finally {if(mounted&&revision==current) setState(()=>rendering=false);}
  }
  Future<void> chooseBackdrop(String value) async {
    if(locked) return;
    if(value!='Original'&&person==null) {notice(tr('Person selection is unavailable for this photo. Try a clear portrait.','Selecția persoanei nu este disponibilă. Încearcă un portret clar.'));return;}
    if(value=='Gallery') {
      setState(()=>saving=true);
      try {
        final file=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:1800,maxHeight:1800);
        if(file==null||!mounted) return;
        setState(()=>backdropPhoto=File(file.path));
      } catch (_) {notice(tr('Could not open the background photo.','Nu am putut deschide fotografia de fundal.'));return;}
      finally {if(mounted) setState(()=>saving=false);}
    }
    if(!mounted) return;
    setState(()=>backdrop=value);await applyAdjustments();
  }
  Future<File> export() async {
    await WidgetsBinding.instance.endOfFrame;
    final render=capture.currentContext?.findRenderObject();
    if(render is! RenderRepaintBoundary) throw StateError('Preview not ready');
    final image=await render.toImage(pixelRatio:1080/render.size.width);
    try {
      final bytes=await image.toByteData(format:ui.ImageByteFormat.png);
      if(bytes==null) throw StateError('Export failed');
      final dir=await getTemporaryDirectory();
      return await File('${dir.path}/glaw_studio_${DateTime.now().microsecondsSinceEpoch}.png').writeAsBytes(bytes.buffer.asUint8List());
    } finally {image.dispose();}
  }
  Future<void> output(String action) async {
    if(locked||edited==null) return;
    // Compare is a viewing aid; export always includes the edited result.
    setState(() {saving=true;before=false;});
    try {
      final file=await export();
      if(!mounted) return;
      if(action=='done') {Navigator.pop(context,file);return;}
      if(action=='save') {await Gal.putImage(file.path);notice(tr('Saved to Photos.','Salvat în Poze.'));}
      else {
        final box=context.findRenderObject() as RenderBox;
        await Share.shareXFiles([XFile(file.path)],sharePositionOrigin:box.localToGlobal(Offset.zero)&box.size);
      }
    } catch (_) {notice(tr('Export failed. Check Photos permissions.','Exportul a eșuat. Verifică permisiunea Poze.'));}
    finally {if(mounted) setState(()=>saving=false);}
  }
  Color get selectedColor=>switch(colorTarget) {'Foundation'=>foundation,'Eyes'=>shadow,'Blush'=>blush,'Light'=>light,'Background'=>background,_=>lips};
  void setColor(Color value)=>setState(() {switch(colorTarget) {
    case 'Foundation':foundation=value;foundationPower=foundationPower==0 ? 0.4:foundationPower;break;
    case 'Eyes':shadow=value;shadowPower=shadowPower==0 ? 0.5:shadowPower;break;
    case 'Blush':blush=value;blushPower=blushPower==0 ? 0.4:blushPower;break;
    case 'Light':light=value;lightPower=lightPower==0 ? 0.2:lightPower;break;
    case 'Background':background=value;break;
    default:lips=value;lipPower=lipPower==0 ? 0.55:lipPower;
  }});
  Widget control(String title,double value,double min,double max,ValueChanged<double> update,{bool process=false})=>Row(children:[
    SizedBox(width:103,child:Text(title,style:const TextStyle(fontSize:12))),
    Expanded(child:Slider(value:value.clamp(min,max),min:min,max:max,onChanged:locked?null:(v)=>setState(()=>update(v)),onChangeEnd:process?(_)=>applyAdjustments():null)),
    SizedBox(width:38,child:Text(value.toStringAsFixed(2),style:const TextStyle(fontSize:11))),
  ]);
  Widget colorPicker() {
    final c=selectedColor;
    return Column(children:[
      Wrap(spacing:8,runSpacing:8,children:[for(final color in colorTarget=='Foundation'?foundationColors:makeupColors)
        InkWell(onTap:locked?null:()=>setColor(color),child:Container(width:30,height:30,decoration:BoxDecoration(color:color,shape:BoxShape.circle,border:Border.all(color:c==color?Colors.white:Colors.white24,width:2))))]),
      Text(tr('Custom RGB color · every shade','Culoare RGB personalizată · orice nuanță')),
      for(final item in [('R',c.r),('G',c.g),('B',c.b)]) control(item.$1,item.$2,0,1,(v) {
        // setColor also activates a minimal visible amount when choosing a shade.
        final next=Color.from(alpha:1,red:item.$1=='R'?v:c.r,green:item.$1=='G'?v:c.g,blue:item.$1=='B'?v:c.b);
        switch(colorTarget) {case 'Foundation':foundation=next;break;case 'Eyes':shadow=next;break;case 'Blush':blush=next;break;case 'Light':light=next;break;case 'Background':background=next;break;default:lips=next;}
      }),
      Text('#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}',style:const TextStyle(fontFeatures:[ui.FontFeature.tabularFigures()])),
    ]);
  }
  Widget photoCanvas() {
    final painting=AspectRatio(aspectRatio:ratio,child:Stack(fit:StackFit.expand,children:[
      if(before) Image.memory(source!,fit:BoxFit.fill,gaplessPlayback:true)
      else ...[
        if(backdrop!='Original')
          if(backdrop=='Gallery'&&backdropPhoto!=null) Image.file(backdropPhoto!,fit:BoxFit.cover)
          else CustomPaint(painter:BackdropPainter(backdrop,background)),
        Image.memory(edited!,fit:BoxFit.fill,gaplessPlayback:true),
        if(faces.isNotEmpty) CustomPaint(painter:MakeupPainter(faces:faces,foundation:foundation,lips:lips,shadow:shadow,blush:blush,
          foundationPower:foundationPower,lipPower:lipPower,shadowPower:shadowPower,blushPower:blushPower,offsetX:offsetX,offsetY:offsetY)),
        if(lightPower>0) ColoredBox(color:light.withValues(alpha:lightPower)),
      ],
    ]));
    return RepaintBoundary(key:capture,child:ColoredBox(color:const Color(0xFF171220),child:Stack(children:[
      Transform.flip(flipX:mirror,child:RotatedBox(quarterTurns:turns,child:painting)),
      Positioned(right:8,bottom:8,child:Container(color:Colors.black54,padding:const EdgeInsets.all(4),child:const Text('Glaw Photo Creator X',style:TextStyle(fontSize:10,color:Colors.white)))),
    ])));
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(tr('Beauty & Pro Studio','Beauty & Studio Pro'),style:const TextStyle(fontSize:17)),actions:[
      IconButton(tooltip:tr('Save to Photos','Salvează în Poze'),onPressed:locked||edited==null?null:()=>output('save'),icon:const Icon(Icons.save_alt)),
      IconButton(tooltip:tr('Share photo','Distribuie poza'),onPressed:locked||edited==null?null:()=>output('share'),icon:const Icon(Icons.ios_share)),
    ]),
    body:SafeArea(child:loading?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const CircularProgressIndicator(),const SizedBox(height:16),Text(tr('Selecting face and person on iPhone…','Selectez fața și persoana pe iPhone…'))])):
      error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(error!))):
      ListView(padding:const EdgeInsets.all(16),children:[
        SizedBox(height:390,child:ClipRRect(borderRadius:BorderRadius.circular(20),child:InteractiveViewer(transformationController:zoom,minScale:1,maxScale:6,child:Center(child:photoCanvas())))),
        const SizedBox(height:8),
        Wrap(spacing:8,children:[
          FilterChip(label:Text(before?tr('Before','Înainte'):tr('After','După')),selected:before,onSelected:locked?null:(v)=>setState(()=>before=v)),
          ActionChip(label:Text(tr('Reset zoom','Reset zoom')),onPressed:()=>zoom.value=Matrix4.identity()),
          ActionChip(label:Text(tr('Rotate 90°','Rotește 90°')),onPressed:locked?null:()=>setState(()=>turns=(turns+1)%4)),
          ActionChip(label:Text(tr('Mirror','Oglindă')),onPressed:locked?null:()=>setState(()=>mirror=!mirror)),
        ]),
        Text(tr('Pinch to zoom up to 6×. Zoom is for inspection; the full composition is exported.','Mărește cu două degete până la 6×. Zoomul este pentru verificare; se exportă compoziția întreagă.'),style:const TextStyle(fontSize:11,color:Colors.white60)),
        const SizedBox(height:12),
        Wrap(spacing:8,children:[for(final item in [(0,tr('Makeup','Machiaj')),(1,tr('Lights','Lumini')),(2,tr('Adjust','Reglaje')),(3,tr('Backgrounds','Fundaluri'))]) ChoiceChip(label:Text(item.$2),selected:section==item.$1,onSelected:locked?null:(_)=>setState(() {section=item.$1;if(section==0&&!['Lips','Eyes','Blush','Foundation'].contains(colorTarget)) colorTarget='Lips';if(section==1) colorTarget='Light';if(section==3) colorTarget='Background';}))]),
        const Divider(),
        if(section==0)...[
          Text(faces.isEmpty?tr('No face detected. Choose a clear, front-facing portrait for makeup.','Nu a fost detectată o față. Alege un portret clar, din față, pentru machiaj.'):tr('${faces.length} face(s) detected. Cosmetic preview; real makeup can look different.','${faces.length} fețe detectate. Simulare cosmetică; machiajul real poate arăta diferit.')),
          if(faces.isNotEmpty)...[
            Wrap(spacing:8,children:[for(final item in [('Lips',tr('Lips','Buze')),('Eyes',tr('Eyeshadow','Fard pleoape')),('Blush',tr('Blush','Fard obraz')),('Foundation',tr('Foundation','Fond de ten'))]) ChoiceChip(label:Text(item.$2),selected:colorTarget==item.$1,onSelected:locked?null:(_)=>setState(()=>colorTarget=item.$1))]),
            colorPicker(),
            control(tr('Foundation','Fond de ten'),foundationPower,0,1,(v)=>foundationPower=v),
            control(tr('Lipstick','Ruj'),lipPower,0,1,(v)=>lipPower=v),
            control(tr('Eyeshadow','Fard pleoape'),shadowPower,0,1,(v)=>shadowPower=v),
            control(tr('Blush','Obraji'),blushPower,0,1,(v)=>blushPower=v),
            control(tr('Align X','Aliniere X'),offsetX,-.08,.08,(v)=>offsetX=v),control(tr('Align Y','Aliniere Y'),offsetY,-.08,.08,(v)=>offsetY=v),
            TextButton(onPressed:locked?null:()=>setState(() {foundationPower=0;lipPower=0;shadowPower=0;blushPower=0;offsetX=0;offsetY=0;}),child:Text(tr('Remove makeup','Șterge machiajul'))),
          ],
        ],
        if(section==1)...[
          Text(tr('Color atmospheres inspired by scenes and planets.','Atmosfere cromatice inspirate de scene și planete.')),
          Wrap(spacing:6,children:[for(final p in lightPresets) ActionChip(avatar:CircleAvatar(backgroundColor:p.color,radius:7),label:Text(p.name),onPressed:locked?null:()=>setState(() {light=p.color;lightPower=p.strength;colorTarget='Light';}))]),
          control(tr('Light strength','Intensitate'),lightPower,0,.65,(v)=>lightPower=v),
          TextButton(onPressed:()=>setState(()=>colorTarget='Light'),child:Text(tr('Custom light RGB','Lumină RGB personalizată'))),
          if(colorTarget=='Light') colorPicker(),
        ],
        if(section==2)...[
          for(final item in [('exposure',tr('Exposure EV','Expunere EV'),-2.0,2.0),('brightness',tr('Brightness','Luminozitate'),-1.0,1.0),('contrast',tr('Contrast','Contrast'),.2,2.0),('saturation',tr('Saturation','Saturație'),0.0,2.0),('warmth',tr('Warmth','Temperatură'),-1.0,1.0),('tint',tr('Tint','Tentă'),-1.0,1.0),('shadows',tr('Shadows','Umbre'),-1.0,1.0),('highlights',tr('Highlights','Zone luminoase'),-1.0,1.0),('gamma','Gamma',.3,2.5),('sharpness',tr('Sharpness','Claritate'),0.0,1.0),('vignette',tr('Vignette','Vignetare'),0.0,1.0)])
            control(item.$2,adjustments[item.$1]!,item.$3,item.$4,(v)=>adjustments[item.$1]=v,process:true),
          TextButton(onPressed:locked?null:() {setState(()=>adjustments.addAll(adjustmentDefaults));applyAdjustments();},child:Text(tr('Reset adjustments','Resetează reglajele'))),
        ],
        if(section==3)...[
          Text(tr('Local person cutout. Edges, hair and transparent objects may need a different photo.','Decupare locală a persoanei. Marginile, părul și obiectele transparente pot necesita altă fotografie.')),
          Text(tr('Built-in backgrounds are original illustrations, not location photographs. Use Gallery for a real vacation photo.','Fundalurile incluse sunt ilustrații originale, nu fotografii ale locațiilor. Folosește Galeria pentru o fotografie reală de vacanță.')),
          Wrap(spacing:6,children:[for(final name in backgroundNames) ChoiceChip(label:Text(name),selected:backdrop==name,onSelected:locked?null:(_)=>chooseBackdrop(name))]),
          if(backdrop=='Solid'||backdrop=='Studio')...[
            TextButton(onPressed:()=>setState(()=>colorTarget='Background'),child:Text(tr('Background RGB','Culoare fundal RGB'))),
            if(colorTarget=='Background') colorPicker(),
          ],
        ],
        if(rendering||saving) const Padding(padding:EdgeInsets.all(12),child:LinearProgressIndicator()),
        const SizedBox(height:12),
        FilledButton.icon(onPressed:locked?null:()=>output('done'),icon:const Icon(Icons.check),label:Text(tr('Use this edit','Folosește această editare'))),
        const SizedBox(height:16),
      ])),
  );
}
