import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/avatar_studio.dart';
void main(){
 testWidgets('avatar creator starts without a photo and changes mode and theme',(tester)async{
  await tester.pumpWidget(const MaterialApp(home:AvatarStudio()));
  expect(find.byType(CustomPaint),findsWidgets);
  await tester.tap(find.text('Emoji / sticker'));await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text('Cyberpunk'),150);
  await tester.tap(find.text('Cyberpunk'));await tester.pumpAndSettle();
  await tester.drag(find.byType(ListView),const Offset(0,1500));await tester.pumpAndSettle();
  final painter=tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((w)=>w.painter).whereType<AvatarPainter>().single;
  expect(painter.emoji,isTrue);expect(painter.theme,2);expect(painter.drawFace,isTrue);
  expect(tester.takeException(),isNull);
 });
}
