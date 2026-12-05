import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';

const premiumRelease = bool.fromEnvironment('GLAW_PREMIUM');
const offlineOwner = bool.fromEnvironment('GLAW_OFFLINE_OWNER');
const ownerEndpoint = String.fromEnvironment('GLAW_OWNER_AUTH_URL');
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
  DateTime? ownerUntil;
  String? message;
  Map<String, String> prices = {};
  Timer? timer;
  bool get owner => ownerUntil?.isAfter(DateTime.now()) ?? false;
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
    try {
      final status = await _store.invokeMethod<bool>('premiumStatus') ?? false;
      if (mounted) setState(() { subscribed = status; checking = false; });
    } catch (_) {
      if (mounted) setState(() { checking = false; subscribed = false; });
    }
    if (subscribed || owner) return;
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
  Future<void> ownerLogin() async {
    final address = Uri.tryParse(ownerEndpoint);
    if (!offlineOwner && (address == null || address.scheme != 'https' || address.host.isEmpty || address.userInfo.isNotEmpty)) {
      setState(() => message = tr('Owner sign-in is not configured.', 'Autentificarea administratorului nu este configurată.'));
      return;
    }
    final username = TextEditingController(), password = TextEditingController();
    try {
      final credentials = await showDialog<List<String>>(context: context, builder: (ctx) => AlertDialog(
        title: Text(tr('Owner sign-in', 'Autentificare administrator')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: username, autocorrect: false, decoration: InputDecoration(labelText: tr('Username', 'Utilizator'))),
          TextField(controller: password, obscureText: true, autocorrect: false, enableSuggestions: false, decoration: InputDecoration(labelText: tr('Password', 'Parolă'))),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel', 'Anulează'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, [username.text.trim(), password.text]), child: Text(tr('Sign in', 'Autentificare')))]
      ));
      if (credentials == null || !mounted) return;
      if (credentials.any((value) => value.isEmpty || value.length > 256)) return;
      setState(() { busy = true; message = null; });
      if (offlineOwner) {
        final active = await _store.invokeMethod<bool>('premiumOwnerUnlock', credentials) ?? false;
        if (!active) await Future<void>.delayed(const Duration(seconds: 1));
        if (mounted) setState(() {
          ownerUntil = active ? DateTime.now().add(const Duration(hours: 8)) : null;
          message = active ? null : tr('Owner sign-in failed.', 'Autentificarea a eșuat.');
        });
        return;
      }
      final client = http.Client();
      try {
        final request = http.Request('POST', address!)..followRedirects = false
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode({'username': credentials[0], 'password': credentials[1]});
        final response = await http.Response.fromStream(await client.send(request)).timeout(const Duration(seconds: 15));
        final data = response.statusCode == 200 ? jsonDecode(response.body) : null;
        final expires = data is Map && data['expires'] is String ? DateTime.tryParse(data['expires'] as String) : null;
        final now = DateTime.now();
        if (mounted) setState(() {
          ownerUntil = data is Map && data['owner'] == true && expires != null && expires.isAfter(now) && expires.isBefore(now.add(const Duration(hours: 9))) ? expires : null;
          message = owner ? null : tr('Owner sign-in failed.', 'Autentificarea a eșuat.');
        });
      } finally { client.close(); }
    } catch (_) { if (mounted) setState(() => message = tr('Owner sign-in unavailable.', 'Autentificarea nu este disponibilă.')); }
    finally { username.dispose(); password.dispose(); if (mounted) setState(() => busy = false); }
  }
  @override Widget build(BuildContext context) {
    if (!premiumRelease || subscribed || owner) return widget.child;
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
          TextButton(onPressed: busy ? null : ownerLogin, child: Text(tr('Owner sign-in','Autentificare administrator'))),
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
