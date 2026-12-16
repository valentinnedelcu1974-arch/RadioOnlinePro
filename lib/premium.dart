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
  bool refreshing = false, subscribed = false, busy = false;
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
    if (busy || refreshing) return;
    if (screenshotMode) {
      setState(() {
        prices = {monthlyId: '5,99 lei', annualId: '59,99 lei'};
      });
      return;
    }

    setState(() => refreshing = true);
    try {
      try {
        final active = await _store.invokeMethod<bool>('premiumStatus');
        if (!mounted) return;
        setState(() => subscribed = active ?? false);
      } on PlatformException catch (error) {
        debugPrint('Glaw StoreKit entitlement error: ${error.code}');
      } on MissingPluginException {
        debugPrint('Glaw StoreKit channel unavailable');
      }
      if (!mounted || subscribed) return;

      final found = <String, String>{};
      for (final delay in [Duration.zero, const Duration(seconds: 1), const Duration(seconds: 3)]) {
        if (delay != Duration.zero) await Future<void>.delayed(delay);
        if (!mounted) return;
        try {
          final products = await _store.invokeListMethod<Map<Object?, Object?>>('premiumProducts');
          for (final product in products ?? const <Map<Object?, Object?>>[]) {
            final id = product['id'];
            final price = product['price'];
            if (id is String && (id == monthlyId || id == annualId) && price is String) {
              found[id] = price;
            }
          }
        } on PlatformException catch (error) {
          debugPrint('Glaw StoreKit catalog error: ${error.code}');
        } on MissingPluginException {
          debugPrint('Glaw StoreKit channel unavailable');
          break;
        }
        if (!mounted) return;
        if (found.isNotEmpty) setState(() => prices = {...found});
        if (found.length == 2) break;
      }
      if (mounted) setState(() => prices = found);
      if (found.length < 2) debugPrint('Glaw StoreKit catalog returned ${found.length}/2 plans');
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }
  Future<void> storeAction(String method, [String? id]) async {
    if (busy || refreshing) return;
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
          if (refreshing && prices.isEmpty) const Center(child: CircularProgressIndicator()),
          for (final id in [monthlyId, annualId])
            if (prices.containsKey(id)) Padding(padding: const EdgeInsets.only(bottom: 12), child: FilledButton(
              onPressed: busy || refreshing ? null : () => storeAction('premiumBuy', id),
              child: Text('${prices[id]} / ${id == monthlyId ? tr('month','lună') : tr('year','an')}'))),
          if (!refreshing && prices.length < 2) Text(tr('Apple did not load all subscription plans. Tap Try again to reload them.', 'Apple nu a încărcat toate abonamentele. Apasă Încearcă din nou pentru a le reîncărca.')),
          if (message != null) Text(message!, textAlign: TextAlign.center),
          TextButton(onPressed: busy || refreshing ? null : () => storeAction('premiumRestore'), child: Text(tr('Restore purchases','Restaurează achizițiile'))),
          TextButton(onPressed: busy || refreshing ? null : refresh, child: Text(tr('Try again','Încearcă din nou'))),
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
