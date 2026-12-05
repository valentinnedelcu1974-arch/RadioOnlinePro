import 'dart:async';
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
    WidgetsBinding.instance.addObserver(this);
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
    HapticFeedback.mediumImpact();
    if (recording) {
      final movie = await c.stopVideoRecording();
      if (mounted) setState(() => recording = false);
      await Gal.putVideo(movie.path);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Video salvat în Poze')));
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
      await c.startVideoRecording();
      if (mounted && c == camera) setState(() => recording = true);
    } else {
      final photo = await c.takePicture();
      await Gal.putImage(photo.path);
      if (mounted && c == camera) Navigator.pop(context, photo.path);
    }
  });

  Future<void> pivot() async {
    bool turned = false;
    await perform((c) async {
      final clock = Stopwatch()..start();
      var previous = 0;
      var angle = 0.0;
      var unsafeTilt = false;
      final sensor = gyroscopeEventStream(samplingPeriod: const Duration(milliseconds: 20)).listen((event) {
        final now = clock.elapsedMicroseconds;
        final dt = (now - previous) / 1000000;
        if (previous > 0 && dt < 0.12) angle += event.y * dt;
        previous = now;
        if (event.x.abs() > 0.7 || event.z.abs() > 0.7) unsafeTilt = true;
      }, onError: (Object _) { unsafeTilt = true; });
      try {
        for (var i = 0; i < 12 && angle.abs() < 0.09; i++) {
          if (!mounted || c != camera || unsafeTilt) return;
          await HapticFeedback.heavyImpact();
          await Future<void>.delayed(const Duration(milliseconds: 125));
        }
        turned = !unsafeTilt && angle.abs() >= 0.09;
        if (mounted && c == camera && !turned) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rotație insuficientă. Captura automată a fost oprită.')));
        }
        await Future<void>.delayed(const Duration(milliseconds: 350));
        turned = turned && !unsafeTilt && mounted && c == camera;
      } finally { await sensor.cancel(); }
    });
    if (turned && mounted) await capture(false);
  }


  bool following = false;
  String followStatus = '';
  int followSession = 0;

  Future<void> followPerson() => perform((c) async {
    final session = ++followSession;
    bool active() => mounted && camera == c && followSession == session;
    void status(String text) {
      if (active() && followStatus != text) setState(() => followStatus = text);
    }
    setState(() { following = true; followStatus = 'Așază telefonul vertical pe o suprafață plană, departe de margine.'; });
    final clock = Stopwatch()..start();
    var upright = false, tipping = false;
    var yaw = 0.0, lastGyro = 0, lastGravity = 0;
    double travel = 0;
    int? searchStart;
    double searchOrigin = 0;
    var rotationSpeed = 0.0;
    final gravity = accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 60)).listen((e) {
      lastGravity = clock.elapsedMilliseconds;
      upright = e.y.abs() > 8 && e.x.abs() < 3.2 && e.z.abs() < 3.2;
    }, onError: (Object _) { tipping = true; });
    final gyro = gyroscopeEventStream(samplingPeriod: const Duration(milliseconds: 30)).listen((e) {
      final now = clock.elapsedMicroseconds;
      final dt = (now-lastGyro)/1000000;
      if (lastGyro != 0 && dt < .2) { yaw += e.y * dt; travel += (e.y * dt).abs(); }
      lastGyro = now;
      rotationSpeed = e.y.abs();
      if (e.x.abs() > .85 || e.z.abs() > .85) tipping = true;
    }, onError: (Object _) { tipping = true; });
    Completer<CameraImage>? pending;
    Future<void> stream() => c.startImageStream((image) {
      final next = pending;
      if (next != null && !next.isCompleted) next.complete(image);
    });
    String endMessage = 'Urmărire oprită.';
    try {
      await stream();
      Offset? target;
      var centered = 0, pulses = 0, missed = 0, saved = 0, lastShot = -5000;
      double? firstYaw, previousError;
      while (active() && clock.elapsed.inSeconds < 60 && saved < 10) {
        if (tipping) { endMessage = 'Urmărire oprită la mișcarea telefonului.'; break; }
        if (!upright || lastGyro == 0 || clock.elapsedMilliseconds-lastGravity > 500 ||
            clock.elapsedMicroseconds-lastGyro > 500000) {
          if (pulses > 0) { endMessage = 'Poziția verticală s-a schimbat.'; break; }
          status('Așază telefonul vertical, în portret.');
          await Future<void>.delayed(const Duration(milliseconds: 180));
          continue;
        }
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
          throw StateError('Format de imagine incompatibil cu urmărirea.');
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
        final previous = target;
        Offset? best;
        var score = double.infinity;
        for (final box in boxes ?? const []) {
          final point = Offset((box[0] as num).toDouble(), (box[1] as num).toDouble());
          final cost = previous == null ? -(box[2] as num).toDouble() : (point-previous).distance;
          if (cost < score && (previous == null || cost < .32)) { best = point; score = cost; }
        }
        if (best == null) {
          centered = 0;
          if (searchStart == null) { searchStart = clock.elapsedMilliseconds; searchOrigin = travel; }
          if (clock.elapsedMilliseconds - searchStart >= 10000 || travel-searchOrigin >= 2*math.pi) {
            endMessage = 'Căutare terminată · 10 secunde sau o rotație completă.'; break;
          }
          if (++missed >= 8) { target = null; firstYaw = null; previousError = null; pulses = 0; }
          status('Caut persoana · până la 10 s sau 360°');
          await HapticFeedback.heavyImpact();
        } else {
          searchStart = null;
          target = best;
          missed = 0;
          final offset = (best.dx-.5).abs();
          if (offset > .14) {
            centered = 0;
            if ((pulses >= 4 && firstYaw != null && (yaw-firstYaw).abs() < .018) ||
                (previousError != null && offset > previousError+.10) || pulses >= 12) {
              endMessage = 'Vibrațiile nu centrează persoana pe această suprafață.';
              break;
            }
            firstYaw ??= yaw;
            previousError ??= offset;
            status('Persoană detectată · încerc rotația prin vibrații.');
            await HapticFeedback.heavyImpact();
            pulses++;
          } else {
            pulses = 0; firstYaw = null; previousError = null;
            centered = rotationSpeed < .12 ? centered+1 : 0;
            status('Persoană în cadru · fotografii salvate: $saved');
            if (centered >= 3 && clock.elapsedMilliseconds-lastShot >= 5000) {
              await c.stopImageStream();
              if (!active() || tipping || !upright) break;
              final photo = await c.takePicture();
              await Gal.putImage(photo.path);
              saved++;
              centered = 0; lastShot = clock.elapsedMilliseconds;
              if (!active() || saved >= 10) break;
              await stream();
            }
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      if (saved > 0) endMessage += ' Fotografii salvate: $saved.';
    } finally {
      pending = null;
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
      onChanged: busy ? null : (v) { HapticFeedback.selectionClick(); setState(() => preview(v)); },
      onChangeEnd: (v) => perform((c) => apply(c,v)),
    ))]);
  }

  @override
  Widget build(BuildContext context) {
    final c = camera;
    return Scaffold(appBar: AppBar(title: const Text('Glaw Pro Camera')),body: SafeArea(child: c == null
      ? Center(child: error == null ? const CircularProgressIndicator() : Text(error!))
      : Column(children: [
        Expanded(child: Center(child: AspectRatio(aspectRatio: MediaQuery.orientationOf(context) == Orientation.portrait ? 1/c.value.aspectRatio : c.value.aspectRatio,
          child: LayoutBuilder(builder: (_,size) => GestureDetector(onTapDown: (tap) => perform((active) async {
            final point = Offset(tap.localPosition.dx / size.maxWidth,tap.localPosition.dy / size.maxHeight);
            HapticFeedback.selectionClick();
            if (active.value.focusPointSupported) await active.setFocusPoint(point);
            if (active.value.exposurePointSupported) await active.setExposurePoint(point);
          }),child: Stack(fit: StackFit.expand,children: [CameraPreview(c),if(countdown > 0) Center(child: Text('$countdown',style: const TextStyle(fontSize:64,color:Colors.white)))])))))),
        if (followStatus.isNotEmpty) Text(followStatus, textAlign: TextAlign.center),
        TextButton.icon(icon: Icon(following ? Icons.stop_circle : Icons.person_search),
          label: Text(following ? 'Oprește urmărirea' : 'Urmărește persoana · foto automat'),
          onPressed: following ? () { followSession++; } : (busy || recording ? null : followPerson)),
        dial('Zoom ×',zoom,minZoom,maxZoom,(v)=>zoom=v,(c,v)=>c.setZoomLevel(v)),
        dial('EV',ev,minEv,maxEv,(v)=>ev=v,(c,v) async { final actual=await c.setExposureOffset(v); if(mounted) setState(()=>ev=actual); }),
        Wrap(alignment:WrapAlignment.center,children:[
          IconButton(tooltip:'Schimbă camera frontală/spate', icon:const Icon(Icons.flip_camera_ios), onPressed: !canFlip || busy || recording ? null : () async {
            final token = ++generation;
            setState(() { camera = null; direction = direction == CameraLensDirection.front ? CameraLensDirection.back : CameraLensDirection.front; });
            await c.dispose();
            if (mounted && generation == token) await open();
          }),
          DropdownButton<int>(value:delay,items:[for(final s in [0,3,5,10]) DropdownMenuItem(value:s,child:Text(s==0?'Imediat':'Timer ${s}s'))],
            onChanged: busy || recording ? null : (v){HapticFeedback.selectionClick(); setState(()=>delay=v!);}),
          DropdownButton<FlashMode>(value:flash,items:[for(final f in FlashMode.values) DropdownMenuItem(value:f,child:Text('Flash ${f.name}'))],
            onChanged: busy ? null : (v)=>perform((c) async {HapticFeedback.selectionClick();await c.setFlashMode(v!);if(mounted)setState(()=>flash=v);})),
          IconButton(tooltip:'Pivot experimental · portret · foto la 5°',icon:const Icon(Icons.screen_rotation),onPressed:busy || recording ? null : pivot),
          IconButton(tooltip:'Foto',icon:const Icon(Icons.camera_alt),onPressed:busy || recording?null:()=>capture(false)),
          IconButton(tooltip:recording?'Stop':'Video',icon:Icon(recording?Icons.stop:Icons.videocam),onPressed:busy?null:()=>capture(true)),
        ])
      ])));
  }
}
