import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';

Future<void> initPurchases() async {
  if (purchasesEnabled) await Purchases.configure(PurchasesConfiguration(revenueCatKey));
}
Future<void> showPaywall(BuildContext context) async {
  if (!purchasesEnabled) return;
  Offering? offering;
  try { offering = (await Purchases.getOfferings()).current; } catch (_) {}
  if (!context.mounted) return;
  await showModalBottomSheet<void>(context: context, isScrollControlled:true, showDragHandle:true,
    builder: (_) => _Paywall(offering:offering));
}
class _Paywall extends StatefulWidget {
  final Offering? offering;
  const _Paywall({this.offering});
  @override State<_Paywall> createState() => _PaywallState();
}
class _PaywallState extends State<_Paywall> {
  bool busy = false;
  String? message;
  Future<void> buy(Package package) async {
    setState(() {busy=true; message=null;});
    try {
      final info = await Purchases.purchasePackage(package);
      if (!mounted) return;
      if (info.entitlements.active.containsKey('pro')) { Navigator.pop(context); return; }
      setState(() => message=tr('Your purchase is processing. Please restore shortly.', 'Achiziția se procesează. Încearcă restaurarea în câteva momente.'));
    } catch (error) { if(mounted) setState(() => message=tr('Purchase failed: $error', 'Achiziția a eșuat: $error')); }
    finally { if(mounted) setState(() => busy=false); }
  }
  Future<void> restore() async {
    setState(() => busy=true);
    try {
      final info=await Purchases.restorePurchases();
      if(mounted) setState(() => message=info.entitlements.active.containsKey('pro')
        ? tr('Pro restored.', 'Pro a fost restaurat.')
        : tr('No active Pro subscription found.', 'Nu a fost găsit un abonament Pro activ.'));
    } catch (_) { if(mounted) setState(() => message=tr('Restore failed. Please try again.', 'Restaurarea a eșuat. Încearcă din nou.')); }
    finally { if(mounted) setState(() => busy=false); }
  }
  @override Widget build(BuildContext context) => SafeArea(child: SingleChildScrollView(
    padding:const EdgeInsets.all(24), child: Column(mainAxisSize:MainAxisSize.min, children:[
      const Text('Glaw Photo Creator X Pro',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
      const SizedBox(height:12),
      Text(tr('Up to 20 AI transformations each subscription month. Local photo tools remain free.',
        'Până la 20 de transformări AI în fiecare lună de abonament. Instrumentele foto locale rămân gratuite.')),
      const SizedBox(height:16),
      if(widget.offering?.availablePackages.isEmpty ?? true)
        Text(tr('Purchases are temporarily unavailable.', 'Achizițiile nu sunt disponibile momentan.')),
      for(final p in (widget.offering?.availablePackages ?? <Package>[]).where((p) => p.packageType == PackageType.monthly || p.packageType == PackageType.annual))
        Padding(padding:const EdgeInsets.only(bottom:8), child:SizedBox(width:double.infinity, child:FilledButton(
          onPressed:busy?null:()=>buy(p),
          child:Text('${p.storeProduct.title} — ${p.storeProduct.priceString} / ${p.packageType == PackageType.annual ? tr('year', 'an') : tr('month', 'lună')}')))),
      if(message!=null) Padding(padding:const EdgeInsets.all(8),child:Text(message!)),
      TextButton(onPressed:busy?null:restore,child:Text(tr('Restore purchases','Restaurează achizițiile'))),
      Text(tr('Payment is charged to your Apple Account. Renews automatically unless cancelled at least 24 hours before the period ends. Manage or cancel in App Store subscriptions. Unused monthly generations do not roll over.',
        'Plata se face prin contul Apple. Reînnoire automată dacă nu anulezi cu cel puțin 24 de ore înainte de sfârșitul perioadei. Gestionează sau anulează din abonamentele App Store. Generările lunare neutilizate nu se reportează.'),style:const TextStyle(fontSize:12)),
      Wrap(alignment:WrapAlignment.center,children:[
        TextButton(onPressed:()=>launchUrl(Uri.parse(privacyUrl)), child:Text(tr('Privacy','Confidențialitate'))),
        TextButton(onPressed:()=>launchUrl(Uri.parse(termsUrl)), child:Text(tr('Terms','Termeni'))),
      ]),
    ])));
}
