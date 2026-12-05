import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'premium.dart';
Future<bool> isOnboarded() async => (await SharedPreferences.getInstance()).getBool('glow43.onboarded')??false;
class OnboardingPage extends StatelessWidget {
 final void Function(BuildContext) onDone;
 const OnboardingPage({super.key,required this.onDone});
 @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(
  padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
   const Icon(Icons.auto_awesome,size:80,color:Color(0xFFCF67FA)),const SizedBox(height:24),
   const Text('Glaw Photo Creator X',style:TextStyle(fontSize:40,fontWeight:FontWeight.bold)),const SizedBox(height:16),
   Text(tr('Make your photos ready to share.', 'Pregătește fotografiile pentru distribuire.'),textAlign:TextAlign.center,style:const TextStyle(fontSize:24)),
   const SizedBox(height:20),
   Text(tr('Choose a photo. Pick Creator, Small shop or Profile. Adjust a look, compare before/after and export in your chosen format.',
     'Alege o fotografie. Selectează Creator, Mic magazin sau Profil. Ajustează stilul, compară înainte/după și exportă în formatul ales.'),textAlign:TextAlign.center),
   const SizedBox(height:16),
   Text(premiumRelease ? tr('Your subscription unlocks local filters and export. Local tools never upload photos.', 'Abonamentul deblochează filtrele locale și exportul. Instrumentele locale nu încarcă fotografii.') : tr('Local filters and export are free and work without an account. Nothing is uploaded by the local tools.',
    'Filtrele locale și exportul sunt gratuite și funcționează fără cont. Instrumentele locale nu încarcă fotografii.'),textAlign:TextAlign.center),
   const SizedBox(height:28),
   FilledButton(onPressed:() async {final prefs=await SharedPreferences.getInstance();await prefs.setBool('glow43.onboarded',true);
    if(context.mounted) onDone(context);},child:Text(tr('Start creating','Începe să creezi'))),
  ])))));
}
