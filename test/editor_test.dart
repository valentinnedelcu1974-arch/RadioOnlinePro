import 'package:flutter_test/flutter_test.dart';
import 'package:glowup/filters.dart';
import 'package:glowup/main.dart';
void main() {
 test('intensity blends without changing alpha',() {
  expect(blendedMatrix(1,0),identityMatrix);
  expect(blendedMatrix(1,1),looks[1].matrix);
  expect(blendedMatrix(1,.5)[0],closeTo(.95,.001));
  for(var i=0;i<looks.length;i++) {expect(blendedMatrix(i,1).sublist(15),[0,0,0,1,0]);}
 });
 test('preset export ratios preserve requested use cases',() {
  expect(creatorPresets.map((p)=>p.id).toSet().length,3);
  expect(creatorPresets[0].ratio,9/16);expect(creatorPresets[1].ratio,1);
 });
 testWidgets('offline editor launches without AI purchases or uploads',(tester) async {
  await tester.pumpWidget(const Glow43App(onboarded:true));await tester.pumpAndSettle();
  expect(find.text('Glaw Photo Creator X'),findsOneWidget);expect(find.text('Creator'),findsOneWidget);
  expect(find.text('Generate with AI'),findsNothing);expect(find.text('Glow43 Pro'),findsNothing);
 });
 testWidgets('onboarding tells users local tools are free',(tester) async {
  await tester.pumpWidget(const Glow43App());await tester.pumpAndSettle();
  expect(find.textContaining('Local filters and export are free'),findsOneWidget);
 });
}
