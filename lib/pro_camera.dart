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
      final lens = lenses.firstWhere((l) => l.lensDirection == CameraLensDirection.back, orElse: () => lenses.first);
      next = CameraController(lens, ResolutionPreset.max, enableAudio: true);
      await next.initialize();
      final limits = await Future.wait([next.getMinZoomLevel(), next.getMaxZoomLevel(), next.getMinExposureOffset(), next.getMaxExposureOffset()]);
      await next.setFlashMode(FlashMode.off);
      if (!mounted || session != generation) { await next.dispose(); return; }
      setState(() {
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
      generation++;
      final old = camera;
      setState(() { camera = null; busy = false; recording = false; countdown = 0; });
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
        dial('Zoom ×',zoom,minZoom,maxZoom,(v)=>zoom=v,(c,v)=>c.setZoomLevel(v)),
        dial('EV',ev,minEv,maxEv,(v)=>ev=v,(c,v) async { final actual=await c.setExposureOffset(v); if(mounted) setState(()=>ev=actual); }),
        Wrap(alignment:WrapAlignment.center,children:[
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
