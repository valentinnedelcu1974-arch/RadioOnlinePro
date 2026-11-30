import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';
import 'paywall.dart';
Future<void> showSettings(BuildContext context)=>showModalBottomSheet<void>(context:context,showDragHandle:true,
 builder:(sheet)=>SafeArea(child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
  if(purchasesEnabled) ListTile(leading:const Icon(Icons.workspace_premium_outlined),title:const Text('Glaw Photo Creator X Pro'),
    subtitle:Text(tr('20 AI transformations per subscription month','20 de transformări AI pe lună de abonament')),
    onTap:() async {Navigator.pop(sheet);await showPaywall(context);}),
  ListTile(leading:const Icon(Icons.privacy_tip_outlined),title:Text(tr('Privacy policy','Confidențialitate')),
    onTap:()=>launchUrl(Uri.parse(privacyUrl),mode:LaunchMode.externalApplication)),
  ListTile(leading:const Icon(Icons.description_outlined),title:Text(tr('Terms of use','Termeni de utilizare')),
    onTap:()=>launchUrl(Uri.parse(termsUrl),mode:LaunchMode.externalApplication)),
  ListTile(leading:const Icon(Icons.mail_outline),title:Text(tr('Contact & support','Contact și suport')),subtitle:const Text(supportEmail),
    onTap:()=>launchUrl(Uri(scheme:'mailto',path:supportEmail,queryParameters:{'subject':'Glaw Photo Creator X support'}))),
  ListTile(leading:const Icon(Icons.delete_outline),title:Text(tr('Delete saved style','Șterge stilul salvat')),
    onTap:() async {final prefs=await SharedPreferences.getInstance();for(final key in ['recipe.preset','recipe.look','recipe.intensity']) {await prefs.remove(key);}
      if(sheet.mounted) Navigator.pop(sheet);}),
  Padding(padding:const EdgeInsets.all(20),child:Text(tr('Local editing never uploads your photos. AI, when available, requires a separate explicit confirmation before each upload.',
    'Editarea locală nu încarcă fotografiile. AI, când este disponibil, cere o confirmare explicită înaintea fiecărei încărcări.'),textAlign:TextAlign.center)),
 ]))));
