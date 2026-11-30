import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:glowup/pro_studio.dart';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel=MethodChannel('glaw/portrait');
  tearDown(()=>TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,null));
  testWidgets('studio opens an analyzed photo and explains missing face selection',(tester) async {
    final photo=img.encodePng(img.Image(width:32,height:40));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async {
      expect(call.method,'analyze');return {'photo':photo,'faces':[]};
    });
    // The engine image decoder needs the real async zone, not the test clock.
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home:ProStudio(source:File('/unused/local-test.png'))));
      for(var attempt=0;attempt<100 && find.byType(InteractiveViewer).evaluate().isEmpty;attempt++) {
        await Future<void>.delayed(const Duration(milliseconds:20));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('Beauty & Pro Studio'),findsOneWidget);
    expect(find.byType(InteractiveViewer),findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('No face detected'),200);
    expect(find.textContaining('No face detected'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
  testWidgets('native analysis failure gives a recoverable message',(tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async {throw PlatformException(code:'PHOTO_ANALYSIS');});
    await tester.pumpWidget(MaterialApp(home:ProStudio(source:File('/unused/local-test.png'))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Local analysis failed'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
}
