import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';

const screenshotMode = kDebugMode && bool.fromEnvironment('GLAW_SCREENSHOT_MODE');
const premiumRelease = bool.fromEnvironment('GLAW_PREMIUM');
const monthlyId = 'com.radioonlinepro.player.glow43.pro.monthly';
const annualId = 'com.radioonlinepro.player.glow43.pro.annual';
const _store = MethodChannel('glaw/portrait');

class PremiumGate extends StatefulWidget {
  final Widget child;
  const PremiumGate({super.key, required this.child});
  @override State<PremiumGate> createState() => _PremiumGateState();
}

class _PremiumGateState extends State<PremiumGate> with WidgetsBindingObserver {
  bool checking = true, subscribed = false, busy = false;
  String? message;
  Map<String, String> prices = {};
  Timer? timer;
  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
  }
  @override void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }
  Future<void> refresh() async {
    if (busy) return;
    if (screenshotMode) {
      if (mounted) setState(() {
        checking = false;
        subscribed = false;
        prices = {monthlyId: '5,99 lei', annualId: '59,99 lei'};
      });
      return;
    }
    try {
      final status = await _store.invokeMethod<bool>('premiumStatus') ?? false;
      if (mounted) setState(() { subscribed = status; checking = false; });
    } catch (_) {
      if (mounted) setState(() { checking = false; subscribed = false; });
    }
    if (subscribed) return;
    try {
      final output = await _store.invokeMethod<List<dynamic>>('premiumProducts') ?? [];
      final found = <String,String>{};
      for (final item in output) {
        final map = Map<String,dynamic>.from(item as Map);
        final id = map['id'];
        final price = map['price'];
        if ((id == monthlyId || id == annualId) && price is String) found[id as String] = price;
      }
      if (mounted) setState(() => prices = found);
    } catch (_) {}
  }
  Future<void> storeAction(String method, [String? id]) async {
    if (busy) return;
    setState(() { busy = true; message = null; });
    try {
      final active = await _store.invokeMethod<bool>(method, id) ?? false;
      if (mounted) setState(() { subscribed = active; message = active ? null : tr('No active subscription yet. If pending, check again later.', 'Nu există încă un abonament activ. Dacă este în procesare, verifică mai târziu.'); });
    } catch (_) {
      if (mounted) setState(() => message = tr('Store unavailable. Try again later.', 'Magazin indisponibil. Încearcă mai târziu.'));
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> redeem() async {
    if (busy) return;
    try {
      await _store.invokeMethod<void>('premiumRedeem');
    } catch (_) {
      if (mounted) setState(() => message = tr('Offer redemption is unavailable.', 'Valorificarea codului nu este disponibilă.'));
    }
  }
  @override Widget build(BuildContext context) {
    if (!premiumRelease || subscribed) return widget.child;
    return Scaffold(
      body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.camera_alt_outlined, size: 76),
          const Text('Glaw Photo Creator X Premium', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 28)),
          const SizedBox(height: 12),
          Text(tr('Professional photo and video tools, creative styles and local editing.', 'Instrumente foto și video profesionale, stiluri creative și editare locală.'), textAlign: TextAlign.center),
          const SizedBox(height: 24),
          if (checking) const Center(child: CircularProgressIndicator()),
          for (final id in [monthlyId, annualId])
            if (prices.containsKey(id)) Padding(padding: const EdgeInsets.only(bottom: 12), child: FilledButton(
              onPressed: busy ? null : () => storeAction('premiumBuy', id),
              child: Text('${prices[id]} / ${id == monthlyId ? tr('month','lună') : tr('year','an')}'))),
          if (!checking && prices.isEmpty) Text(tr('Plans are temporarily unavailable.', 'Abonamentele sunt momentan indisponibile.')),
          if (message != null) Text(message!, textAlign: TextAlign.center),
          TextButton(onPressed: busy ? null : () => storeAction('premiumRestore'), child: Text(tr('Restore purchases','Restaurează achizițiile'))),
          TextButton(onPressed: busy ? null : refresh, child: Text(tr('Check again','Verifică din nou'))),
          TextButton(onPressed: busy ? null : redeem, child: Text(tr('Redeem Apple offer code','Valorifică un cod Apple'))),
          Text(tr('Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period. Manage or cancel in your Apple Account settings.', 'Abonamentele se reînnoiesc automat dacă nu sunt anulate cu cel puțin 24 de ore înainte de terminarea perioadei. Gestionează sau anulează din setările contului Apple.')),
          Wrap(alignment: WrapAlignment.center, children: [
            TextButton(onPressed: () => launchUrl(Uri.parse(privacyUrl)), child: Text(tr('Privacy','Confidențialitate'))),
            TextButton(onPressed: () => launchUrl(Uri.parse(termsUrl)), child: Text(tr('Terms','Termeni'))),
          ]),
        ],
      )))),
    );
  }
}
