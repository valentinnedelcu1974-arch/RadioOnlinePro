import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'filters.dart';
import 'settings.dart';
import 'dart:math' as math;
import 'package:sensors_plus/sensors_plus.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';

class ProCamera extends StatefulWidget {
  const ProCamera({super.key});
  @override
  State<ProCamera> createState() => _ProCameraState();
}

class _ProCameraState extends State<ProCamera> with WidgetsBindingObserver {
  bool english = true;
  String shutterProfile = 'retro', motorProfile = 'electric';
  bool zoomAudio = true;
  Future<void> cue(String name) async {
    if (!sound || recording) return;
    try { await const MethodChannel('glaw/portrait').invokeMethod<void>('cameraCue',name); } catch (_) {}
  }
  bool review = true, album = false, tactile = true, levelOverlay = false, remember = false;
  int gridCount = 3, liveLook = 0;
  Color cameraAccent = const Color(0xFF1749BC);
  late final levelEvents = accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 100));
  Future<void> savePhoto(String path) async {
    await Gal.putImage(path, album: album ? 'Glaw Photo Creator X' : null);
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final day = DateTime(now.year,now.month,now.day).toIso8601String();
    final days = prefs.getStringList('glaw.days') ?? [];
    if (!days.contains(day)) days.add(day);
    await prefs.setStringList('glaw.days',days);
    await prefs.setInt('glaw.shutter',(prefs.getInt('glaw.shutter') ?? 0)+1);
    if (!prefs.containsKey('glaw.first')) await prefs.setString('glaw.first',day.substring(0,10));
  }
  Future<void> loadPreferences() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      shutterProfile = p.getString('glaw.shutterProfile') ?? 'retro';
      motorProfile = p.getString('glaw.motorProfile') ?? 'electric';
      zoomAudio = p.getBool('glaw.zoomAudio') ?? true;
      remember = p.getBool('glaw.remember') ?? false;
      if (remember) {
        review = p.getBool('glaw.review') ?? true;
        album = p.getBool('glaw.album') ?? false;
        tactile = p.getBool('glaw.tactile') ?? true;
        sound = p.getBool('glaw.sound') ?? true;
        grid = p.getBool('glaw.grid') ?? true;
        levelOverlay = p.getBool('glaw.level') ?? false;
        gridCount = p.getInt('glaw.gridCount') ?? 3;
        liveLook = (p.getInt('glaw.look') ?? 0).clamp(0,looks.length-1);
        cameraAccent = Color(p.getInt('glaw.accent') ?? 0xFF1749BC);
      }
    });
  }
  Future<void> savePreferences() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('glaw.shutterProfile',shutterProfile);
    await p.setString('glaw.motorProfile',motorProfile);
    await p.setBool('glaw.zoomAudio',zoomAudio);
    await p.setBool('glaw.remember',remember);
    await p.setBool('glaw.review',review);
    await p.setBool('glaw.album',album);
    await p.setBool('glaw.tactile',tactile);
    await p.setBool('glaw.sound',sound);
    await p.setBool('glaw.grid',grid);
    await p.setBool('glaw.level',levelOverlay);
    await p.setInt('glaw.gridCount',gridCount);
    await p.setInt('glaw.look',liveLook);
    await p.setInt('glaw.accent',cameraAccent.toARGB32());
  }
  Future<void> studioMenu(BuildContext context) async {
    final p = await SharedPreferences.getInstance();
    if (!context.mounted || !mounted) return;
    final days = (p.getStringList('glaw.days') ?? []).map(DateTime.parse).toList()..sort();
    int best = 0, streak = 0;
    DateTime? previous;
    for (final d in days) {
      streak = previous != null && d.difference(previous).inHours >= 23 && d.difference(previous).inHours <= 25 ? streak+1 : 1;
      best = math.max(best,streak);
      previous = d;
    }
    final now = DateTime.now();
    if (previous == null || DateTime(now.year,now.month,now.day).difference(previous).inHours > 25) streak = 0;
    await showModalBottomSheet<void>(context: context,isScrollControlled:true,showDragHandle:true,builder:(sheet) => StatefulBuilder(builder:(ctx,refresh) {
      void change(VoidCallback action) { setState(action); refresh((){}); }
      Widget toggle(String label,bool value,ValueChanged<bool> fn) => SwitchListTile(title:Text(label),value:value,onChanged:(v)=>change(()=>fn(v)));
      Widget section(String title,List<Widget> children) => Card(child:ExpansionTile(title:Text(title,style:const TextStyle(fontWeight:FontWeight.bold)),children:children));
      return SafeArea(child:FractionallySizedBox(heightFactor:.88,child:ListView(padding:const EdgeInsets.all(16),children:[
        Text('Glaw Studio',style:Theme.of(ctx).textTheme.headlineMedium),
        section(tr('Personalizare','Customize'),[
          Wrap(spacing:12,children:[for(final color in [const Color(0xFF1749BC),const Color(0xFFD82436),const Color(0xFF008577),const Color(0xFF7E57C2),const Color(0xFFB8860B)]) IconButton(icon:Icon(cameraAccent==color?Icons.check_circle:Icons.circle,color:color),onPressed:()=>change(()=>cameraAccent=color))]),
        ]),
        section(tr('Stiluri în vizor','Viewfinder styles'),[
          Text(tr('Previzualizare color. Originalul este salvat integral.','Color preview. The full original is saved.')),
          for(var i=0;i<looks.length;i++) ListTile(title:Text(looks[i].name),trailing:liveLook==i?const Icon(Icons.check):null,onTap:()=>change(()=>liveLook=i)),
        ]),
        section(tr('Captură','Capture'),[
          toggle(tr('Album dedicat','Dedicated photo album'),album,(v)=>album=v),
          toggle(tr('Deschide editorul după fotografie','Open editor after photo'),review,(v)=>review=v),
          ListTile(title:Text(tr('Rezoluție maximă disponibilă','Maximum available resolution')),subtitle:Text(camera?.value.previewSize.toString() ?? '')),
        ]),
        section(tr('Comenzi','Controls'),[
          toggle(tr('Sunete','Sounds'),sound,(v)=>sound=v),
          ListTile(title:Text(tr('Sunet declanșator','Shutter sound')),trailing:DropdownButton<String>(value:shutterProfile,items:[for(final s in ['retro','flash','system']) DropdownMenuItem(value:s,child:Text(s=='retro'?'Vintage 1980':s=='flash'?'Flashbulb 1900':'System'))],onChanged:(v){if(v!=null)change(()=>shutterProfile=v);})),
          ListTile(title:Text(tr('Sunet rotație','Rotation sound')),trailing:DropdownButton<String>(value:motorProfile,items:[for(final s in ['electric','jet','off']) DropdownMenuItem(value:s,child:Text(s=='electric'?'Electric Sport':s=='jet'?'Jet turbine':tr('Oprit','Off')))],onChanged:(v){if(v!=null)change(()=>motorProfile=v);})),
          toggle(tr('Sunet obiectiv zoom','Lens zoom sound'),zoomAudio,(v)=>zoomAudio=v),
          toggle(tr('Feedback tactil','Haptic feedback'),tactile,(v)=>tactile=v),
          toggle(tr('Grilă','Grid'),grid,(v)=>grid=v),
          ListTile(title:Text(tr('Tip grilă','Grid type')),trailing:DropdownButton<int>(value:gridCount,items:[for(final n in [2,3,4]) DropdownMenuItem(value:n,child:Text('$n × $n'))],onChanged:(v){if(v!=null)change(()=>gridCount=v);})),
          toggle(tr('Nivel','Level'),levelOverlay,(v)=>levelOverlay=v),
          toggle(tr('Păstrează preferințele','Preserve preferences'),remember,(v)=>remember=v),
        ]),
        section(tr('Statistici și realizări','Stats & achievements'),[
          for(final row in [[tr('Prima fotografie','First photo'),p.getString('glaw.first') ?? '—'],[tr('Fotografii','Shutter count'),'${p.getInt('glaw.shutter') ?? 0}'],[tr('Zile cu fotografii','Photo days'),'${days.length}'],[tr('Serie curentă','Current streak'),'$streak'],[tr('Record','Best streak'),'$best']]) ListTile(title:Text(row[0]),trailing:Text(row[1])),
          if((p.getInt('glaw.shutter') ?? 0)>=1) ListTile(leading:const Icon(Icons.emoji_events),title:Text(tr('Prima fotografie','First shot'))),
          if((p.getInt('glaw.shutter') ?? 0)>=100) ListTile(leading:const Icon(Icons.emoji_events),title:const Text('100 photos')),
        ]),
        section(tr('Ghid','Guide'),[ListTile(title:Text(tr('Atinge vizorul pentru focalizare. Deschide Reglaje pentru zoom, EV și scanare.','Tap the viewfinder to focus. Open Controls for zoom, EV and scanning.')))]),
        ListTile(leading:const Icon(Icons.support_agent),title:Text(tr('Suport și confidențialitate','Support & privacy')),onTap:()=>showSettings(sheet)),
        ListTile(leading:const Icon(Icons.language),title:Text(tr('Website','Website')),onTap:()=>launchUrl(Uri.parse('https://ienergy-idata.com'),mode:LaunchMode.externalApplication)),
      ])));
    }));
    await savePreferences();
  }
  bool? nightOverride;
  bool toolsOpen = false, grid = true, sound = true;
  Future<void> shutterSound() async { if (sound) await const MethodChannel('glaw/portrait').invokeMethod<void>('cameraClick',shutterProfile); }
  String tr(String ro, String en) => english ? en : ro;
  String rhythmLabel(String value) => english ? (const {'Continuu':'Continuous','Șoc dublu':'Double impact','Rafală':'Burst','Bătăi de inimă':'Heartbeat','Șoc triplu':'Triple impact','Alternant':'Alternating','Accelerat':'Accelerating','Staccato':'Staccato','Undă':'Wave','Impuls asimetric':'Asymmetric pulse','Pro Max':'Pro Max pulse','Titan':'Titan','Turbo':'Turbo','Rezonanță':'Resonance','Dublu val':'Double wave','Impact progresiv':'Progressive impact'}[value] ?? value) : value;
  CameraController? camera;
  double zoom = 1, minZoom = 1, maxZoom = 1, ev = 0, minEv = 0, maxEv = 0;
  bool busy = false, recording = false;
  FlashMode flash = FlashMode.off;
  int delay = 0, countdown = 0, generation = 0;
  String? error;
  CameraLensDirection direction = CameraLensDirection.back;
  bool canFlip = false;

  @override
  void initState() {
    super.initState();
    english = WidgetsBinding.instance.platformDispatcher.locale.languageCode != 'ro';
    WidgetsBinding.instance.addObserver(this);
    loadPreferences();
    open();
  }

  Future<void> open() async {
    final session = ++generation;
    CameraController? next;
    try {
      final lenses = await availableCameras();
      final lens = lenses.firstWhere((l) => l.lensDirection == direction, orElse: () => lenses.first);
      next = CameraController(lens, ResolutionPreset.max, enableAudio: true);
      await next.initialize();
      final limits = await Future.wait([next.getMinZoomLevel(), next.getMaxZoomLevel(), next.getMinExposureOffset(), next.getMaxExposureOffset()]);
      if (lens.lensDirection != CameraLensDirection.front) await next.setFlashMode(FlashMode.off);
      if (!mounted || session != generation) { await next.dispose(); return; }
      setState(() {
        direction = lens.lensDirection;
        canFlip = lenses.any((l) => l.lensDirection == CameraLensDirection.front) && lenses.any((l) => l.lensDirection == CameraLensDirection.back);
        camera = next; minZoom = limits[0]; maxZoom = limits[1]; zoom = 1.0.clamp(minZoom,maxZoom).toDouble();
        minEv = limits[2]; maxEv = limits[3]; ev = 0; flash = FlashMode.off; error = null;
      });
    } catch (e) {
      await next?.dispose();
      if (mounted && session == generation) setState(() => error = e.toString());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      followSession++;
      generation++;
      final old = camera;
      setState(() { camera = null; following = false; followStatus = ''; busy = false; recording = false; countdown = 0; });
      old?.dispose();
    } else if (state == AppLifecycleState.resumed && camera == null) {
      open();
    }
  }

  @override
  void dispose() {
    generation++;
    WidgetsBinding.instance.removeObserver(this);
    camera?.dispose();
    super.dispose();
  }

  Future<void> perform(Future<void> Function(CameraController) action) async {
    final active = camera;
    if (busy || active == null) return;
    setState(() => busy = true);
    try { await action(active); } catch (e) {
      if (mounted && active == camera) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally { if (mounted && active == camera) setState(() => busy = false); }
  }

  Future<void> capture(bool video) => perform((c) async {
    if (tactile) HapticFeedback.mediumImpact();
    if (recording) {
      final movie = await c.stopVideoRecording();
      if (mounted) setState(() => recording = false);
      await Gal.putVideo(movie.path);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Video salvat în Poze','Video saved to Photos'))));
      return;
    }
    for (int i = delay; i > 0; i--) {
      if (!mounted || c != camera) return;
      setState(() => countdown = i);
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (!mounted || c != camera) return;
    setState(() => countdown = 0);
    if (video) {
      await shutterSound();
      await c.startVideoRecording();
      if (mounted && c == camera) setState(() => recording = true);
    } else {
      await shutterSound();
      final photo = await c.takePicture();
      await savePhoto(photo.path);
      if (mounted && c == camera && review) Navigator.pop(context, photo.path);
    }
  });

  String rhythm = 'Continuu';
  int pulseLevel = 100;
  int scanDirection = 0; // 0: any measured direction, 1: right, -1: left
  int scanSeconds = 20;
  int scanAngle = 360;
  bool autoVideo = false;
  bool following = false;
  String followStatus = '';
  int followSession = 0;

  Future<void> followPerson() => perform((c) async {
    final session = ++followSession;
    bool active() => mounted && camera == c && followSession == session;
    void status(String text) {
      if (active() && followStatus != text) setState(() => followStatus = text);
    }
    setState(() { following = true; followStatus = tr('Așază telefonul vertical pe o suprafață plană, departe de margine.','Place your phone upright on a flat surface, away from the edge.'); });
    final clock = Stopwatch()..start();
    var upright = false, tipping = false;
    var lastGyro = 0, lastGravity = 0;
    double yaw = 0;
    int nextPulseMs = 0;
    int? searchStart;

    var rotationSpeed = 0.0;
    bool stopIssued = false;
    void stopPulseNow() {
      if (stopIssued) return;
      stopIssued = true;
      unawaited(const MethodChannel('glaw/portrait').invokeMethod<void>('stopSearchPulse').catchError((Object _) {}));
    }
    final gravity = accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 60)).listen((e) {
      lastGravity = clock.elapsedMilliseconds;
      upright = e.y.abs() > 8 && e.x.abs() < 3.2 && e.z.abs() < 3.2;
      if (searchStart != null && !upright) stopPulseNow();
    }, onError: (Object _) { tipping = true; });
    final gyro = gyroscopeEventStream(samplingPeriod: const Duration(milliseconds: 30)).listen((e) {
      final now = clock.elapsedMicroseconds;
      final dt = (now-lastGyro)/1000000;
      if (lastGyro != 0 && dt < .2) { yaw += e.y * dt; }
      lastGyro = now;
      rotationSpeed = e.y.abs();
      if (e.x.abs() > .85 || e.z.abs() > .85) { tipping = true; stopPulseNow(); }
    }, onError: (Object _) { tipping = true; });
    Completer<CameraImage>? pending;
    Future<void> stream() => c.startImageStream((image) {
      final next = pending;
      if (next != null && !next.isCompleted) next.complete(image);
    });
    String endMessage = tr('Urmărire oprită.','Tracking stopped.');
    try {
      await stream();
      Uint8List? previousFrame;
      int motionFrames = 0;
      bool withinLimit() => searchStart == null ||
          (clock.elapsedMilliseconds - searchStart < scanSeconds * 1000 && yaw.abs() < scanAngle * math.pi / 180);
      while (active() && (searchStart != null || clock.elapsed.inSeconds < 60) && withinLimit()) {
        if (tipping) { endMessage = tr('Urmărire oprită la mișcarea telefonului.','Tracking stopped because the phone moved.'); break; }
        if (!upright || lastGyro == 0 || clock.elapsedMilliseconds-lastGravity > 500 ||
            clock.elapsedMicroseconds-lastGyro > 500000) {
          if (searchStart != null) { endMessage = tr('Poziția verticală s-a schimbat.','The phone is no longer upright.'); break; }
          status(tr('Așază telefonul vertical, în portret.','Place your phone upright in portrait orientation.'));
          await Future<void>.delayed(const Duration(milliseconds: 180));
          continue;
        }
        if (searchStart == null) { searchStart = clock.elapsedMilliseconds; yaw = 0; }
        pending = Completer<CameraImage>();
        final frame = await pending.future.timeout(const Duration(seconds: 2));
        pending = null;
        if (!active()) break;
        final plane = frame.planes.first;
        final step = (math.max(frame.width, frame.height)/320).ceil();
        final width = frame.width ~/ step, height = frame.height ~/ step;
        final gray = Uint8List(width*height);
        final bgra = frame.format.group == ImageFormatGroup.bgra8888;
        if (!bgra && frame.format.group != ImageFormatGroup.yuv420) {
          throw StateError(tr('Format de imagine incompatibil cu urmărirea.','Image format incompatible with tracking.'));
        }
        for (var y=0; y<height; y++) {
          final row = y*step*plane.bytesPerRow;
          for (var x=0; x<width; x++) {
            final i = row+x*step*(bgra ? 4 : 1);
            gray[y*width+x] = bgra ? (plane.bytes[i]+2*plane.bytes[i+1]+plane.bytes[i+2]) ~/ 4 : plane.bytes[i];
          }
        }
        final boxes = await const MethodChannel('glaw/portrait').invokeListMethod<dynamic>(
          'locatePeople', {'gray':gray, 'width':width, 'height':height});
        if (!active() || tipping || !upright) continue;
        if (!withinLimit()) break;
        if (scanDirection != 0 && yaw * scanDirection < -0.18) {
          stopPulseNow();
          endMessage = tr('Sens opus detectat. Oprit; repoziționează telefonul.','Opposite rotation detected. Stopped; reposition the phone.');
          break;
        }
        int changed = 0, sampled = 0;
        final prior = previousFrame;
        if (prior != null && prior.length == gray.length && rotationSpeed < .08) {
          for (int i = 0; i < gray.length; i += 13) {
            sampled++;
            if ((gray[i] - prior[i]).abs() > 32) changed++;
          }
        }
        previousFrame = gray;
        final fraction = sampled == 0 ? 0.0 : changed / sampled;
        motionFrames = fraction > .015 && fraction < .40 ? motionFrames + 1 : 0;
        if ((boxes?.isNotEmpty ?? false) || motionFrames >= 2) {
          await const MethodChannel('glaw/portrait').invokeMethod<void>('stopSearchPulse');
          status(autoVideo ? tr('Subiect detectat · filmare','Subject detected · recording') : tr('Subiect detectat · declanșare','Subject detected · taking photo'));
          await Future<void>.delayed(const Duration(milliseconds: 220));
          if (!active() || tipping || !upright) break;
          await c.stopImageStream();
          if (!active() || tipping || !upright) break;
          if (autoVideo) {
            await shutterSound();
            await c.startVideoRecording();
            if (mounted && camera == c) setState(() => recording = true);
            endMessage = tr('Filmarea a început. Apasă Stop pentru salvare.','Recording started. Press Stop to save.');
          } else {
            await shutterSound();
            final photo = await c.takePicture();
            await savePhoto(photo.path);
            endMessage = tr('Fotografie salvată în Poze.','Photo saved to Photos.');
          }
          break;
        }
        status(tr('Căutare · maximum $scanSeconds s sau $scanAngle°','Scanning · up to $scanSeconds s or $scanAngle°'));
        final degrees = (yaw * 180 / math.pi).round();
        status(tr('Căutare · $degrees° / $scanAngle°','Scanning · $degrees° / $scanAngle°'));
        // Reserve the entire burst before the deadline.
        if (clock.elapsedMilliseconds >= nextPulseMs && scanSeconds * 1000 - (clock.elapsedMilliseconds - searchStart) >= 1000 && upright && !tipping) {
          await const MethodChannel('glaw/portrait').invokeMethod<void>('searchPulse', {'level': pulseLevel, 'rhythm': rhythm});
          if (rotationSpeed > .08 && motorProfile != 'off') unawaited(cue(motorProfile));
          nextPulseMs = clock.elapsedMilliseconds + 1300; // bounded bursts with a settling interval
        }
        await Future<void>.delayed(const Duration(milliseconds: 45));
      }
      if (!withinLimit() && endMessage == tr('Urmărire oprită.','Tracking stopped.')) endMessage = tr('Căutare încheiată · limita atinsă.','Scan complete · limit reached.');
    } finally {
      pending = null;
      await const MethodChannel('glaw/portrait').invokeMethod<void>('stopSearchPulse');
      await gravity.cancel();
      await gyro.cancel();
      try {
        if (mounted && camera == c && c.value.isStreamingImages) await c.stopImageStream();
      } finally {
        if (mounted && camera == c) setState(() { following = false; followStatus = endMessage; });
      }
    }
  });

  Widget dial(String label, double value, double min, double max, ValueChanged<double> preview, Future<void> Function(CameraController,double) apply) {
    if (max <= min) return const SizedBox.shrink();
    return Row(children: [SizedBox(width: 92,child: Text('$label ${value.toStringAsFixed(2)}')), Expanded(child: Slider(
      value: value.clamp(min,max).toDouble(), min: min, max: max, divisions: 100,
      onChanged: busy ? null : (v) { if (tactile) HapticFeedback.selectionClick(); setState(() => preview(v)); },
      onChangeEnd: (v) { if (label.startsWith('Zoom') && zoomAudio) unawaited(cue('zoom')); perform((c) => apply(c,v)); },
    ))]);
  }

  @override
  Widget build(BuildContext context) {
    final c = camera;
    final night = nightOverride ?? WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: cameraAccent, brightness: night ? Brightness.dark : Brightness.light);
    return Theme(data: ThemeData(colorScheme: scheme, scaffoldBackgroundColor: night ? Colors.black : const Color(0xFFF9FAFF), useMaterial3: true), child: Scaffold(appBar: AppBar(title: const Text('Glaw Pro Camera'), actions: [IconButton(tooltip: 'Glaw Studio', icon: const Icon(Icons.settings), onPressed: busy || recording ? null : () => studioMenu(context)), IconButton(tooltip: 'Day / Night', icon: Icon(night ? Icons.light_mode : Icons.dark_mode), onPressed: () => setState(() => nightOverride = !night)), TextButton(onPressed: busy || recording ? null : () { setState(() { english = !english; followStatus = ''; }); }, child: Text(english ? 'RO' : 'EN'))]),body: SafeArea(child: c == null
      ? Center(child: error == null ? const CircularProgressIndicator() : Text(error!))
      : Column(children: [
        Expanded(child: Center(child: AspectRatio(aspectRatio: MediaQuery.orientationOf(context) == Orientation.portrait ? 1/c.value.aspectRatio : c.value.aspectRatio,
          child: LayoutBuilder(builder: (_,size) => GestureDetector(onTapDown: (tap) => perform((active) async {
            final point = Offset(tap.localPosition.dx / size.maxWidth,tap.localPosition.dy / size.maxHeight);
            if (tactile) HapticFeedback.selectionClick();
            if (active.value.focusPointSupported) await active.setFocusPoint(point);
            if (active.value.exposurePointSupported) await active.setExposurePoint(point);
          }),child: Stack(fit: StackFit.expand,children: [ColorFiltered(colorFilter: ColorFilter.matrix(blendedMatrix(liveLook,1)),child: CameraPreview(c)), if(grid) IgnorePointer(child: CustomPaint(painter: CameraGrid(gridCount))), if(levelOverlay) IgnorePointer(child: Center(child: StreamBuilder<AccelerometerEvent>(stream:levelEvents,builder:(_,snapshot) { final e = snapshot.data; final angle = e == null ? 0.0 : math.atan2(e.x,e.y.abs()); return Transform.rotate(angle:angle,child:Container(width:110,height:3,color:angle.abs()<.04?Colors.greenAccent:Colors.white)); }))), if(countdown > 0) Center(child: Text('$countdown',style: const TextStyle(fontSize:64,color:Colors.white)))])))))),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [IconButton(icon: Icon(grid ? Icons.grid_on : Icons.grid_off), onPressed: () => setState(() => grid = !grid)), IconButton(icon: Icon(sound ? Icons.volume_up : Icons.volume_off), onPressed: () => setState(() => sound = !sound)), FilledButton.tonalIcon(icon: Icon(toolsOpen ? Icons.expand_more : Icons.tune), label: Text(tr('Reglaje','Controls')), onPressed: () { if (tactile) HapticFeedback.selectionClick(); setState(() => toolsOpen = !toolsOpen); })]),
        if (toolsOpen) Flexible(child: SingleChildScrollView(child: Column(children: [Wrap(alignment: WrapAlignment.center, spacing: 12, children: [DropdownButton<int>(value: pulseLevel,
          items: [for (final level in [50,100,150,200,250,300,400,500,700,800,900,1000,1200,1500,2000,2500,3000,3500,4000,4500,5000, for (int level = 5500; level <= 20000; level += 500) level])
            DropdownMenuItem(value: level, child: Text(tr('Profil vibrație · $level%','Vibration profile · $level%')))],
          onChanged: busy ? null : (level) { if (level != null) setState(() => pulseLevel = level); }),
          DropdownButton<String>(value: rhythm, items: [for (final name in ['Continuu', 'Șoc dublu', 'Rafală', 'Bătăi de inimă', 'Șoc triplu', 'Alternant', 'Accelerat', 'Staccato', 'Undă', 'Impuls asimetric', 'Pro Max', 'Titan', 'Turbo', 'Rezonanță', 'Dublu val', 'Impact progresiv']) DropdownMenuItem(value: name, child: Text(tr('Ritm · $name','Rhythm · ${rhythmLabel(name)}')))], onChanged: busy ? null : (name) { if (name != null) setState(() => rhythm = name); }),
          DropdownButton<int>(value: scanDirection, items: [DropdownMenuItem(value: 0, child: Text(tr('Sens liber','Any direction'))), DropdownMenuItem(value: -1, child: Text(tr('Monitorizare stânga','Monitor left'))), DropdownMenuItem(value: 1, child: Text(tr('Monitorizare dreapta','Monitor right')))], onChanged: busy || recording ? null : (value) { if (value != null) setState(() => scanDirection = value); }),
          DropdownButton<int>(value: scanAngle, items: [for (final angle in [90,180,270,360]) DropdownMenuItem(value: angle, child: Text('$angle°'))], onChanged: busy || recording ? null : (angle) { if (angle != null) setState(() => scanAngle = angle); }),
          DropdownButton<bool>(value: autoVideo, items: [DropdownMenuItem(value: false, child: Text(tr('Foto auto','Auto photo'))), DropdownMenuItem(value: true, child: Text(tr('Video auto','Auto video')))], onChanged: busy || recording ? null : (value) { if (value != null) setState(() => autoVideo = value); }),
          DropdownButton<int>(value: scanSeconds, items: [for (final seconds in [10, 15, 20, 30, 60]) DropdownMenuItem(value: seconds, child: Text(tr('Căutare · $seconds s','Scan · $seconds s')))], onChanged: busy ? null : (seconds) { if (seconds != null) setState(() => scanSeconds = seconds); }),
        ]),
        Text(tr('Calitate maximă disponibilă','Maximum available quality')),
        Text(tr('100% = amplitudine maximă iOS. Pragurile mai mari schimbă durata până la limita impulsului, nu puterea fizică. Sensul este monitorizat, nu comandat mecanic.','100% = maximum iOS amplitude. Higher presets change burst duration up to its limit, not physical power. Direction is monitored, not mechanically driven.'), textAlign: TextAlign.center),
        if (followStatus.isNotEmpty) Text(followStatus, textAlign: TextAlign.center),
        TextButton.icon(icon: Icon(following ? Icons.stop_circle : Icons.person_search),
          label: Text(following ? tr('Oprește urmărirea','Stop tracking') : (autoVideo ? tr('Persoană sau mișcare · video automat','Person or motion · auto video') : tr('Persoană sau mișcare · foto automat','Person or motion · auto photo'))),
          onPressed: following ? () { followSession++; unawaited(const MethodChannel('glaw/portrait').invokeMethod<void>('stopSearchPulse').catchError((Object _) {})); } : (busy || recording ? null : followPerson)),
        dial('Zoom ×',zoom,minZoom,maxZoom,(v)=>zoom=v,(c,v)=>c.setZoomLevel(v)),
        dial('EV',ev,minEv,maxEv,(v)=>ev=v,(c,v) async { final actual=await c.setExposureOffset(v); if(mounted) setState(()=>ev=actual); }),
        ]))),
        if (!toolsOpen && followStatus.isNotEmpty) Text(followStatus, textAlign: TextAlign.center),
        Wrap(alignment:WrapAlignment.center,children:[
          IconButton(tooltip:tr('Schimbă camera frontală/spate','Switch front/rear camera'), icon:const Icon(Icons.flip_camera_ios), onPressed: !canFlip || busy || recording ? null : () async {
            final token = ++generation;
            setState(() { camera = null; direction = direction == CameraLensDirection.front ? CameraLensDirection.back : CameraLensDirection.front; });
            await c.dispose();
            if (mounted && generation == token) await open();
          }),
          DropdownButton<int>(value:delay,items:[for(final s in [0,3,5,10]) DropdownMenuItem(value:s,child:Text(s==0?tr('Imediat','Now'):'Timer ${s}s'))],
            onChanged: busy || recording ? null : (v){if (tactile) HapticFeedback.selectionClick(); setState(()=>delay=v!);}),
          DropdownButton<FlashMode>(value:flash,items:[for(final f in FlashMode.values) DropdownMenuItem(value:f,child:Text('Flash ${f.name}'))],
            onChanged: busy ? null : (v)=>perform((c) async {if (tactile) HapticFeedback.selectionClick();await c.setFlashMode(v!);if(mounted)setState(()=>flash=v);})),
          IconButton(tooltip:tr('Căutare prin vibrație · foto automat','Vibration scan · auto photo'),icon:const Icon(Icons.screen_rotation),onPressed:busy || recording ? null : followPerson),
          IconButton.filled(tooltip:tr('Foto','Photo'),style: IconButton.styleFrom(backgroundColor: const Color(0xFFD82436), foregroundColor: Colors.white, minimumSize: const Size(70,70)),icon:const Icon(Icons.camera_alt,size:32),onPressed:busy || recording?null:()=>capture(false)),
          IconButton(tooltip:recording?'Stop':'Video',icon:Icon(recording?Icons.stop:Icons.videocam),onPressed:busy?null:()=>capture(true)),
        ])
      ]))));
  }
}

class CameraGrid extends CustomPainter {
  final int count;
  const CameraGrid(this.count);
  @override void paint(Canvas canvas, Size size) {
    final pen = Paint()..color = const Color(0x77FFFFFF)..strokeWidth = 1;
    for (var i=1;i<count;i++) {
      final f = i/count;
      canvas.drawLine(Offset(size.width*f,0),Offset(size.width*f,size.height),pen);
      canvas.drawLine(Offset(0,size.height*f),Offset(size.width,size.height*f),pen);
    }
  }
  @override bool shouldRepaint(CameraGrid oldDelegate) => count != oldDelegate.count;
}
