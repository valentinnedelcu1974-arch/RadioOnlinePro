import 'pro_camera.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'creative_effects.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_service.dart';
import 'config.dart';
import 'filters.dart';
import 'onboarding.dart';
import 'paywall.dart';
import 'premium.dart';
import 'settings.dart';
import 'pro_studio.dart';
import 'avatar_studio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setAppLanguage(ui.PlatformDispatcher.instance.locale.languageCode);
  try { await initPurchases(); } catch (_) { /* Editor remains available offline. */ }
  runApp(Glow43App(onboarded:await isOnboarded()));
}
class Glow43App extends StatelessWidget {
  final bool onboarded;
  const Glow43App({super.key,this.onboarded=false});
  @override Widget build(BuildContext context) => MaterialApp(
    title:appName, debugShowCheckedModeBanner:false,
    theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xFF1749BC),brightness:Brightness.light),scaffoldBackgroundColor:const Color(0xFFF9FAFF),useMaterial3:true),
    darkTheme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xFFCF67FA),brightness:Brightness.dark),
      scaffoldBackgroundColor:Colors.black,useMaterial3:true),
    home:screenshotMode && const String.fromEnvironment('GLAW_SCREEN') == 'avatar' ? const AvatarStudio() : screenshotMode && const String.fromEnvironment('GLAW_SCREEN') == 'editor' ? const EditorPage() : premiumRelease ? _PremiumHome(onboarded:onboarded) : onboarded?const EditorPage():OnboardingPage(onDone:(ctx)=>Navigator.of(ctx).pushReplacement(
      MaterialPageRoute<void>(builder:(_)=>const EditorPage()))));
}
class _PremiumHome extends StatefulWidget {
  final bool onboarded;
  const _PremiumHome({required this.onboarded});
  @override State<_PremiumHome> createState() => _PremiumHomeState();
}
class _PremiumHomeState extends State<_PremiumHome> {
  late bool onboarded = widget.onboarded;
  @override Widget build(BuildContext context) => PremiumGate(child: onboarded
    ? const EditorPage()
    : OnboardingPage(onDone: (_) => setState(() => onboarded = true)));
}
class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override State<EditorPage> createState()=>_EditorPageState();
}
class _EditorPageState extends State<EditorPage> {
  final picker=ImagePicker();
  final boundary=GlobalKey();
  File? image, original;
  bool compare=false, busy=false, aiBusy=false, generated=false, artEdited=false;
  int look=0, preset=0;
  double intensity=1;
  String aiStyle='anime';
  bool get locked=>busy||aiBusy;
  bool get canCompare=>image!=null && (look!=0 && intensity>0 || generated || artEdited);
  void toast(String value) {if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(value)));}
  Future<void> pick(ImageSource source) async {
    try {
      final path = source == ImageSource.camera
          ? await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const ProCamera()))
          : (await picker.pickImage(source:source,maxWidth:1600,maxHeight:1600,imageQuality:85))?.path;
      final selected = path == null ? null : File(path);
      if(selected==null || !mounted) return;
      final file=File(selected.path);
      // Decode before replacing the current image, so corrupt/unsupported files do not crash the editor.
      final codec=await ui.instantiateImageCodec(await file.readAsBytes());
      codec.dispose();
      if(!mounted) return;
      setState(() {image=file;original=file;generated=false;artEdited=false;compare=false;});
    } catch (_) { toast(tr('Could not open the photo. Check camera or photo access in Settings.', 'Fotografia nu a putut fi deschisă. Verifică accesul la Cameră sau Poze din Setări.')); }
  }
  Future<File> export() async {
    await WidgetsBinding.instance.endOfFrame;
    if(!mounted) throw StateError('Editor closed');
    final render=boundary.currentContext?.findRenderObject();
    if(render is! RenderRepaintBoundary || render.size.width<=0) throw StateError('Photo is not ready');
    final output=await render.toImage(pixelRatio:1080/render.size.width);
    try {
      final data=await output.toByteData(format:ui.ImageByteFormat.png);
      if(data==null) throw StateError('Export failed');
      final dir=await getTemporaryDirectory();
      return await File('${dir.path}/glow43_${DateTime.now().microsecondsSinceEpoch}.png').writeAsBytes(data.buffer.asUint8List());
    } finally {output.dispose();}
  }
  Future<void> output(bool share) async {
    setState(()=>busy=true);
    try {
      final file=await export();
      if(!mounted) return;
      if(share) {
        final render=context.findRenderObject() as RenderBox;
        await Share.shareXFiles([XFile(file.path)],text:generated?'AI image · Made with Glaw Photo Creator X':'Made with Glaw Photo Creator X',
          sharePositionOrigin:render.localToGlobal(Offset.zero)&render.size);
      } else {await Gal.putImage(file.path);toast(tr('Saved to Photos.', 'Salvat în Poze.'));}
    } catch (_) {toast(tr('Export failed. Please try again and check Photos permissions.', 'Exportul a eșuat. Încearcă din nou și verifică permisiunea Poze.'));}
    finally {if(mounted) setState(()=>busy=false);}
  }
  Future<void> saveRecipe() async {
    final prefs=await SharedPreferences.getInstance();
    await prefs.setInt('recipe.preset',preset);
    await prefs.setInt('recipe.look',look);
    await prefs.setDouble('recipe.intensity',intensity);
    toast(tr('Style saved. No photo was stored.', 'Stil salvat. Fotografia nu a fost stocată.'));
  }
  Future<void> loadRecipe() async {
    final prefs=await SharedPreferences.getInstance();
    if(!prefs.containsKey('recipe.look')) {toast(tr('Save a style first.', 'Salvează mai întâi un stil.'));return;}
    if(mounted) setState(() {
      preset=(prefs.getInt('recipe.preset')??0).clamp(0,creatorPresets.length-1);
      look=(prefs.getInt('recipe.look')??0).clamp(0,looks.length-1);
      intensity=(prefs.getDouble('recipe.intensity')??1).clamp(0,1);
    });
  }
  Future<void> generate() async {
    final consent=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(tr('Send this photo to AI?', 'Trimiți fotografia către AI?')),
      content:Text(tr('Only the selected photo and style will be sent through our Cloudflare service to OpenAI to create a new image. This uses one Pro generation on success. Do not upload other people’s photos without permission. Local filters do not upload photos. AI images can contain mistakes.',
        'Doar fotografia selectată și stilul vor fi trimise prin serviciul nostru Cloudflare către OpenAI pentru a crea o imagine nouă. La succes se consumă o generare Pro. Nu încărca fotografiile altor persoane fără acord. Filtrele locale nu încarcă fotografii. Imaginile AI pot conține erori.')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(tr('Cancel','Anulează'))),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(tr('Send & generate','Trimite și generează')))]));
    if(consent!=true || !mounted) return;
    setState(()=>aiBusy=true);
    try {
      final result=await generateAi(original!,aiStyle);
      if(mounted) setState(() {image=result;generated=true;look=0;compare=true;});
    } on LimitException {if(mounted) await showPaywall(context);}
    catch (_) {toast(tr('AI is unavailable. Your original photo is unchanged.', 'AI nu este disponibil. Fotografia originală a rămas neschimbată.'));}
    finally {if(mounted) setState(()=>aiBusy=false);}
  }
  Future<void> localArt(String mode) async {
    if (original == null || locked) return;
    setState(() => busy=true);
    try {
      final bytes=await compute(renderArt, <String,Object>{'bytes':await original!.readAsBytes(), 'mode':mode});
      final dir=await getTemporaryDirectory();
      final file=await File('${dir.path}/glow43_art_${DateTime.now().microsecondsSinceEpoch}.png').writeAsBytes(bytes);
      if(mounted) setState(() {image=file;look=0;artEdited=true;generated=false;compare=false;});
    } catch (_) {toast(tr('Art effect failed. Your original is safe.', 'Efectul nu a reușit. Originalul este păstrat.'));}
    finally {if(mounted) setState(() => busy=false);}
  }
  Future<void> motion(String mode) async {
    if (image == null || locked) return;
    setState(() => busy=true);
    File? file;
    try {
      final still=await export();
      final bytes=await compute(renderMotion,<String,Object>{'bytes':await still.readAsBytes(),'mode':mode});
      final dir=await getTemporaryDirectory();
      file=await File('${dir.path}/glow43_motion_${DateTime.now().microsecondsSinceEpoch}.gif').writeAsBytes(bytes);
      if(!mounted) return;
      final share=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title:Text(tr('Your motion poster','Posterul tău animat')),
        content:Column(mainAxisSize:MainAxisSize.min,children:[
          SizedBox(height:280,child:Image.memory(bytes,gaplessPlayback:true)),
          Text(tr('Looping GIF · 480 px wide. Photo movement, not facial animation.', 'GIF în buclă · lățime 480 px. Mișcarea fotografiei, fără animarea feței.')),
        ]),actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Close','Închide'))),
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(tr('Save GIF','Salvează GIF'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(tr('Share GIF','Distribuie GIF'))),
        ]));
      if(share==null || !mounted) return;
      if(share) {
        final box=context.findRenderObject() as RenderBox;
        await Share.shareXFiles([XFile(file.path,mimeType:'image/gif')],
          sharePositionOrigin:box.localToGlobal(Offset.zero)&box.size);
      } else {await Gal.putImage(file.path);toast(tr('GIF saved to Photos.', 'GIF salvat în Poze.'));}
    } catch (_) {toast(tr('Animation export failed. Please try again.', 'Exportul animației a eșuat. Încearcă din nou.'));}
    finally {if(mounted) setState(()=>busy=false);}
  }
  Widget photo(File file,{bool filtered=false}) => ColorFiltered(
    colorFilter:ColorFilter.matrix(filtered?blendedMatrix(look,intensity):identityMatrix),
    child:Image.file(file,fit:BoxFit.cover,width:double.infinity,height:double.infinity,
      errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined))));
  Widget label(String text)=>Positioned(top:12,left:12,child:Container(
    padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),
    decoration:BoxDecoration(color:Colors.black.withValues(alpha:.65),borderRadius:BorderRadius.circular(20)),
    child:Text(text,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:12))));
  Widget preview()=>LayoutBuilder(builder:(ctx,box)=>Center(child:AspectRatio(
    aspectRatio:creatorPresets[preset].ratio,
    child:RepaintBoundary(key:boundary,child:ColoredBox(color:const Color(0xFF171220),child:Stack(fit:StackFit.expand,children:[
      if(compare && canCompare) Column(children:[
        Expanded(child:Stack(fit:StackFit.expand,children:[photo(original!),label(tr('BEFORE','ÎNAINTE'))])),
        const SizedBox(height:3),
        Expanded(child:Stack(fit:StackFit.expand,children:[photo(image!,filtered:true),label(tr('AFTER','DUPĂ'))])),
      ]) else photo(image!,filtered:true),
      Positioned(right:12,bottom:12,child:Container(padding:const EdgeInsets.all(6),
        color:Colors.black54,child:Text(generated?'Glaw Photo Creator X · AI':'Glaw Photo Creator X',style:const TextStyle(fontWeight:FontWeight.bold)))),
    ]))))));
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Glaw Photo Creator X',style:TextStyle(fontWeight:FontWeight.w800,fontSize:19)),actions:[
      IconButton(tooltip:tr('Settings','Setări'),onPressed:locked?null:()=>showSettings(context),icon:const Icon(Icons.tune))]),
    body:SafeArea(child:ListView(padding:const EdgeInsets.fromLTRB(16,4,16,24),children:[
      Text(tr('One photo. Your signature style.', 'O fotografie. Stilul tău.'),style:Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height:6),
      Text(premiumRelease ? tr('Premium studio • local filters • private export', 'Studio Premium • filtre locale • export privat') : tr('Local filters • no account • free export', 'Filtre locale • fără cont • export gratuit'),style:TextStyle(color:Theme.of(context).colorScheme.onSurfaceVariant)),
      const SizedBox(height:16),
      SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
        for(var i=0;i<creatorPresets.length;i++) Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(
          label:Text(tr(creatorPresets[i].title,creatorPresets[i].titleRo)),selected:preset==i,
          onSelected:locked?null:(_)=>setState(() {preset=i;look=creatorPresets[i].look;intensity=1;}))),
      ])),
      const SizedBox(height:10),
      Text(tr(creatorPresets[preset].detail,creatorPresets[preset].detailRo)),
      const SizedBox(height:12),
      Container(height:380,clipBehavior:Clip.antiAlias,decoration:BoxDecoration(
        color:const Color(0xFF22182F),borderRadius:BorderRadius.circular(24)),
        child:image==null?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
          const Icon(Icons.add_photo_alternate_outlined,size:64),const SizedBox(height:16),
          Text(tr('Choose your first photo','Alege prima fotografie')),
          const SizedBox(height:6),Text(tr('Photos stay on your phone with local tools.', 'Cu instrumentele locale, pozele rămân pe telefon.'),textAlign:TextAlign.center),
        ])):preview()),
      const SizedBox(height:12),
      Wrap(spacing:8,runSpacing:8,children:[
        OutlinedButton.icon(onPressed:locked?null:()=>pick(ImageSource.gallery),icon:const Icon(Icons.photo_library_outlined),label:Text(tr('Photos','Poze'))),
        OutlinedButton.icon(onPressed:locked?null:()=>pick(ImageSource.camera),icon:const Icon(Icons.camera_alt_outlined),label:Text(tr('Camera','Cameră'))),
        OutlinedButton.icon(onPressed:locked||!canCompare?null:()=>setState(()=>compare=!compare),
          icon:Icon(compare?Icons.view_agenda:Icons.compare),label:Text(tr('Before / After','Înainte / După'))),
      ]),
      const SizedBox(height:8),
      SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
        for(var i=0;i<looks.length;i++) Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(looks[i].name),
          selected:look==i,onSelected:locked?null:(_)=>setState(()=>look=i))),
      ])),
      Row(children:[Text(tr('Intensity','Intensitate')),Expanded(child:Slider(value:intensity,
        onChanged:locked?null:(value)=>setState(()=>intensity=value))),Text('${(intensity*100).round()}%')]),
      Wrap(spacing:8,children:[TextButton.icon(onPressed:locked?null:saveRecipe,icon:const Icon(Icons.bookmark_add_outlined),label:Text(tr('Save style','Salvează stilul'))),
        TextButton.icon(onPressed:locked?null:loadRecipe,icon:const Icon(Icons.bookmark_outline),label:Text(tr('Load style','Încarcă stilul')))]),
      const Divider(),
      FilledButton.icon(onPressed:locked?null:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>AvatarStudio(initialPhoto:image))),icon:const Icon(Icons.emoji_emotions_outlined),label:Text(tr('Emoji & Avatar Studio','Studio Emoji & Avatare'))),
      Text(tr('12 themes · manual creator · surprise generator · photo stickers','12 teme · creator manual · generator automat · stickere din poze')),
      const Divider(),
      FilledButton.icon(onPressed:locked||image==null?null:() async {
        final file=await Navigator.of(context).push<File>(MaterialPageRoute(builder:(_)=>ProStudio(source:image!)));
        if(file!=null&&mounted) setState(() {image=file;look=0;intensity=1;artEdited=true;generated=false;compare=false;});
      },icon:const Icon(Icons.face_retouching_natural),label:Text(tr('Beauty • Lights • Pro Studio','Machiaj • Lumini • Studio Pro'))),
      Text(tr('Makeup, any RGB shade, lighting, backgrounds and professional adjustments.','Machiaj, orice nuanță RGB, lumini, fundaluri și reglaje foto.')),
      const Divider(),
      Text(tr('Art lab · on your iPhone','Atelier de artă · pe iPhone'),style:Theme.of(context).textTheme.titleMedium),
      Text(tr('Original comic, pop art and pencil effects. No upload.', 'Efecte originale de benzi desenate, pop art și creion. Fără încărcare online.')),
      Wrap(spacing:8,children:[
        for(final e in {'comic':tr('Comic portrait','Portret comic'),'pop':'Pop Art','sketch':tr('Pencil sketch','Desen în creion')}.entries)
          ActionChip(label:Text(e.value),onPressed:locked||image==null?null:()=>localArt(e.key)),
        ActionChip(label:Text(tr('Reset photo','Revino la original')),onPressed:locked||image==null?null:()=>setState(() {image=original;look=0;generated=false;artEdited=false;compare=false;})),
      ]),
      const SizedBox(height:12),
      Text(tr('Motion studio','Studio de animație'),style:Theme.of(context).textTheme.titleMedium),
      Text(tr('Turn your current edit into a looping motion poster. Works offline.', 'Transformă fotografia editată într-un poster animat în buclă. Funcționează offline.')),
      Wrap(spacing:8,children:[for(final e in {'pulse':tr('Pulse','Puls'),'drift':tr('Drift','Plutire'),'orbit':tr('Orbit','Orbită')}.entries)
        ActionChip(avatar:const Icon(Icons.motion_photos_on,size:18),label:Text(e.value),onPressed:locked||image==null?null:()=>motion(e.key))]),
      if(!cloudEnabled) Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(tr(
        'AI portraits and a younger adult appearance require the cloud service, which is not connected in this preview. Local art effects do not change age or generate famous characters.',
        'Portretele AI și aspectul de adult mai tânăr necesită serviciul cloud, neconectat în acest preview. Efectele locale nu schimbă vârsta și nu generează personaje celebre.'),style:const TextStyle(color:Colors.white60))),
      if(cloudEnabled)...[
        const Divider(),Text(tr('AI transformations · Pro','Transformări AI · Pro'),style:Theme.of(context).textTheme.titleMedium),
        Wrap(spacing:8,children:[for(final style in aiStyles.entries) ChoiceChip(label:Text(style.value),selected:aiStyle==style.key,
          onSelected:locked?null:(_)=>setState(()=>aiStyle=style.key))]),
        FilledButton.tonalIcon(onPressed:locked||image==null?null:generate,icon:const Icon(Icons.auto_awesome),
          label:Text(aiBusy?tr('Creating…','Se creează…'):tr('Generate with AI','Generează cu AI'))),
      ],
      const SizedBox(height:12),
      Wrap(spacing:8,runSpacing:8,children:[
        FilledButton.icon(onPressed:locked||image==null?null:()=>output(false),icon:const Icon(Icons.download_outlined),label:Text(tr('Save','Salvează'))),
        FilledButton.icon(onPressed:locked||image==null?null:()=>output(true),icon:const Icon(Icons.ios_share),label:Text(tr('Share','Distribuie'))),
      ]),
      if(busy||aiBusy) const Padding(padding:EdgeInsets.all(12),child:LinearProgressIndicator()),
      const SizedBox(height:10),
      Text(tr('Export is 1080 px wide. Share using any compatible app, including TikTok. Glaw Photo Creator X is independent and is not affiliated with TikTok.',
        'Export la lățimea de 1080 px. Distribuie în orice aplicație compatibilă, inclusiv TikTok. Glaw Photo Creator X este independentă și nu este afiliată TikTok.'),style:const TextStyle(color:Colors.white54,fontSize:12)),
    ])));
}
