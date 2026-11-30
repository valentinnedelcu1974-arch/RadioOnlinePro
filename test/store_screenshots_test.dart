import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/main.dart';
void main(){
 testWidgets('capture real avatar UI for store listing',(tester)async{
  debugDefaultTargetPlatformOverride=TargetPlatform.iOS;
  addTearDown(()=>debugDefaultTargetPlatformOverride=null);
  tester.view.physicalSize=const Size(1179,2556);
  tester.view.devicePixelRatio=3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.runAsync(()async{
   final root=Platform.environment['FLUTTER_ROOT']!;
   final files=Directory('$root/bin/cache/artifacts/material_fonts').listSync(recursive:true).whereType<File>().where((f)=>f.path.endsWith('Roboto-Regular.ttf')).toList();
   if(files.isEmpty)throw StateError('Roboto font unavailable');
   for(final family in ['Roboto','.SF UI Text','.SF UI Display','.AppleSystemUIFont']){
    final loader=FontLoader(family);loader.addFont(files.first.readAsBytes().then((b)=>ByteData.sublistView(b)));await loader.load();
   }
   final icons=FontLoader('MaterialIcons');icons.addFont(File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes().then((b)=>ByteData.sublistView(b)));await icons.load();
  });
  final key=GlobalKey();
  await tester.pumpWidget(Builder(builder:(context){
   final app=const Glow43App(onboarded:true).build(context) as MaterialApp;
   final theme=app.theme!;
   return RepaintBoundary(key:key,child:MaterialApp(debugShowCheckedModeBanner:false,
    theme:theme.copyWith(textTheme:theme.textTheme.apply(fontFamily:'Roboto'),primaryTextTheme:theme.primaryTextTheme.apply(fontFamily:'Roboto')),home:app.home));
  }));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text('Emoji & Avatar Studio'),150,scrollable:find.byWidgetPredicate((w)=>w is Scrollable && w.axisDirection==AxisDirection.down));
  await tester.tap(find.text('Emoji & Avatar Studio'));await tester.pumpAndSettle();
  Future<void> shot(String name)async{
   await tester.pump();
   final boundary=key.currentContext!.findRenderObject() as RenderRepaintBoundary;
   final image=await tester.runAsync(()=>boundary.toImage(pixelRatio:3));
   final bytes=await tester.runAsync(()=>image!.toByteData(format:ui.ImageByteFormat.png));image!.dispose();
   await tester.runAsync(()async{await Directory('store-screenshots').create(recursive:true);await File('store-screenshots/$name.png').writeAsBytes(bytes!.buffer.asUint8List());});
  }
  await shot('Glaw-Avatar-Studio');
  await tester.tap(find.text('Emoji / sticker'));await tester.pumpAndSettle();
  await shot('Glaw-Emoji-Studio');
  expect(tester.takeException(),isNull);
 });
}
