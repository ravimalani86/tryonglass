import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:image_picker/image_picker.dart';
import '../models/glasses.dart';
import '../services/face_tracking.dart';
import '../services/ar_fit.dart';
import '../services/favorites.dart';
import '../services/photo_service.dart';
import '../widgets/adjustment_panel.dart';
import '../widgets/color_studio.dart';
import '../services/frame_colors.dart';
import '../widgets/frame_picker.dart';
import '../widgets/theme.dart';
import '../widgets/tryon_view.dart';
import 'photo_screen.dart';
import 'preview_screen.dart';

class LiveScreen extends StatefulWidget {
  final FrameCategory? initialCategory;
  final GlassesFrame? initialFrame;
  const LiveScreen({super.key, this.initialCategory, this.initialFrame});
  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _tracking = FaceTracking();
  List<CameraDescription> _cameras = [];
  CameraController? _camera;
  CameraLensDirection _lens = CameraLensDirection.front;
  late GlassesFrame _selected = FrameColors.instance.apply(
      widget.initialFrame ??
          frames.firstWhere((f) => f.category == widget.initialCategory,
              orElse: () => frames.first));
  Adjustment _adjustment = const Adjustment();
  final _pose = ValueNotifier<FacePose?>(null);
  final _filter = AdaptivePoseTracker();
  final _clock = Stopwatch()..start();
  late final Ticker _ticker;
  Duration _lastPaint = Duration.zero;
  Duration _lastDetection = const Duration(seconds: -1);
  int _detectionIntervalMs = 75;
  Size? _streamSize;
  bool _opening = false,
      _busy = false,
      _detecting = false,
      _expanded = false,
      _suspended = false;
  int _generation = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker((_) {
      final now = _clock.elapsed;
      if (_camera == null ||
          _busy ||
          _suspended ||
          now - _lastPaint < const Duration(milliseconds: 32)) return;
      _lastPaint = now;
      final previous = _pose.value;
      final next = _filter.sample(now);
      if (!identical(previous, next)) _pose.value = next;
    })
      ..start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openCamera());
  }

  Future<void> _openCamera() async {
    if (!mounted || _opening || _suspended || _camera != null) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    final generation = ++_generation;
    CameraController? next;
    try {
      if (_cameras.isEmpty) _cameras = await availableCameras();
      if (_cameras.isEmpty) throw StateError('No camera is available.');
      final description = _cameras.firstWhere(
        (camera) => camera.lensDirection == _lens,
        orElse: () => _cameras.first,
      );
      _lens = description.lensDirection;
      // Prefer HD 720p preview and tracking. Retry lower resolution or
      // YUV420 if a device cannot initialize or stream the preferred format.
      Object? lastError;
      for (final preset in [ResolutionPreset.high, ResolutionPreset.medium]) {
        for (final format in [ImageFormatGroup.nv21, ImageFormatGroup.yuv420]) {
          if (!mounted || generation != _generation || _suspended) return;
          next = CameraController(description, preset,
              enableAudio: false, imageFormatGroup: format);
          try {
            await next.initialize();
            await next.lockCaptureOrientation(DeviceOrientation.portraitUp);
            if (!mounted || generation != _generation || _suspended) {
              await next.dispose();
              return;
            }
            try {
              await next.setFocusMode(FocusMode.auto);
            } catch (_) {}
            try {
              await next.setExposureMode(ExposureMode.auto);
            } catch (_) {}
            final current = next;
            await current.startImageStream(
                (frame) => _onFrame(frame, current, generation));
            if (!mounted || generation != _generation || _suspended) {
              await current.dispose();
              return;
            }
            _camera = current;
            next = null;
            break;
          } catch (e) {
            lastError = e;
            try {
              await next?.dispose();
            } catch (_) {}
            next = null;
            if (e is CameraException && e.code.startsWith('CameraAccess'))
              rethrow;
          }
        }
        if (_camera != null) break;
      }
      if (_camera == null)
        throw lastError ?? StateError('Camera initialization failed.');
      if (mounted && generation == _generation) setState(() {});
    } catch (e) {
      await next?.dispose();
      if (generation == _generation) {
        final old = _camera;
        _camera = null;
        try {
          await old?.dispose();
        } catch (_) {}
        if (mounted)
          setState(() {
            _error = e is CameraException && e.code.startsWith('CameraAccess')
                ? 'Camera permission is required. Allow access in Android Settings.'
                : 'Camera is not available. Please try again.';
          });
      }
    } finally {
      if (mounted) {
        setState(() => _opening = false);
        if (generation != _generation &&
            !_suspended &&
            !_busy &&
            _camera == null) {
          unawaited(_openCamera());
        }
      }
    }
  }

  Future<void> _onFrame(
      CameraImage image, CameraController controller, int generation) async {
    if (!mounted ||
        _detecting ||
        _busy ||
        _suspended ||
        generation != _generation) return;
    final now = _clock.elapsed;
    if ((now - _lastDetection).inMilliseconds < _detectionIntervalMs) return;
    _lastDetection = now;
    _detecting = true;
    try {
      final frame = FaceTracking.inputFromCamera(
        image,
        controller.description,
        controller.value.lockedCaptureOrientation ??
            DeviceOrientation.portraitUp,
      );
      if (frame == null) return;
      final found = await _tracking.detect(frame.image, frame.size,
          mirror: frame.mirror, luminance: frame.luminance);
      if (!mounted || generation != _generation || _busy) return;
      final finished = _clock.elapsed;
      // Drop frames while detection is busy; reduce detector duty cycle
      // automatically on slower phones.
      _detectionIntervalMs =
          ((finished - now).inMilliseconds * 1.25).round().clamp(70, 180);
      if (_streamSize != frame.size) {
        _filter.reset();
        setState(() => _streamSize = frame.size);
      }
      _filter.observe(found, finished);
    } catch (e) {
      debugPrint('Face tracking: $e');
    } finally {
      _detecting = false;
    }
  }

  Future<void> _closeCamera({bool notify = true}) async {
    _generation++;
    final old = _camera;
    _camera = null;
    _filter.reset();
    _pose.value = null;
    _lastDetection = const Duration(seconds: -1);
    _detectionIntervalMs = 75;
    _streamSize = null;
    if (notify && mounted) setState(() {});
    if (old != null) {
      try {
        if (old.value.isStreamingImages) await old.stopImageStream();
      } catch (_) {}
      try {
        await old.dispose();
      } catch (_) {}
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _suspended = true;
      unawaited(_closeCamera());
    } else if (state == AppLifecycleState.resumed) {
      _suspended = false;
      if (!_busy) unawaited(_openCamera());
    }
  }

  Future<void> _flip() async {
    if (_busy || _opening) return;
    final target = _lens == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    if (!_cameras.any((c) => c.lensDirection == target)) {
      message(context, 'The other camera is not available.');
      return;
    }
    setState(() => _lens = target);
    await _closeCamera();
    await _openCamera();
  }

  Future<void> _capture() async {
    final current = _camera;
    if (_busy || _opening || current == null || !current.value.isInitialized)
      return;
    setState(() => _busy = true);
    try {
      final mirror =
          current.description.lensDirection == CameraLensDirection.front;
      if (current.value.isStreamingImages) await current.stopImageStream();
      final image = await current.takePicture();
      final photo = await PhotoService.prepare(image.path, mirror: mirror);
      await _closeCamera();
      if (!mounted) return;
      final goHome = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => PreviewScreen(
            photo: photo, frame: _selected, adjustment: _adjustment),
      ));
      if (goHome == true && mounted) {
        Navigator.pop(context, true);
        return;
      }
    } catch (_) {
      if (mounted)
        message(context, 'Could not capture your photo. Please try again.');
      await _closeCamera();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (ModalRoute.of(context)?.isCurrent == true) await _openCamera();
      }
    }
  }

  Future<void> _choosePhoto() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _closeCamera();
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        maxHeight: 2400,
      );
      if (file != null && mounted) {
        final home = await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) => PhotoScreen(path: file.path, initialFrame: _selected),
        ));
        if (home == true && mounted) {
          Navigator.pop(context, true);
          return;
        }
      }
    } catch (_) {
      if (mounted) message(context, 'Could not open your gallery.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (ModalRoute.of(context)?.isCurrent == true) await _openCamera();
      }
    }
  }

  Future<void> _adjust() => showAdjustment(
        context,
        _adjustment,
        (next) {
          if (mounted) setState(() => _adjustment = next);
        },
      );

  Future<void> _colors() async {
    final result = await showColorStudio(context, _selected);
    if (result != null && mounted) setState(() => _selected = result);
  }

  Widget _cameraView() {
    final controller = _camera;
    if (_error != null) {
      return Center(
          child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.no_photography_outlined, size: 54, color: blue),
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _openCamera, child: const Text('Retry')),
          TextButton(
              onPressed: _choosePhoto, child: const Text('Try from Photo')),
        ]),
      ));
    }
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    final raw = controller.value.previewSize!;
    final previewSize = Size(raw.height, raw.width);
    final size = _streamSize ?? previewSize;
    return TryOnView(
      image: RepaintBoundary(child: CameraPreview(controller)),
      sourceSize: size,
      previewSize: previewSize,
      pose: null,
      livePose: _pose,
      frame: _selected,
      adjustment: _adjustment,
      fit: BoxFit.cover,
      foreground: Stack(children: [
        if (!_busy)
          ValueListenableBuilder<FacePose?>(
              valueListenable: _pose,
              builder: (_, pose, __) => pose != null
                  ? const SizedBox.shrink()
                  : const Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                          padding: EdgeInsets.only(top: 13),
                          child: _CameraHint()))),
        Positioned(
          right: 11,
          bottom: 14,
          child: Column(children: [
            _RoundTool(
                icon: _expanded ? Icons.fullscreen_exit : Icons.fullscreen,
                tooltip: 'Expand camera',
                onTap: () => setState(() => _expanded = !_expanded)),
            const SizedBox(height: 9),
            _RoundTool(
                icon: Icons.cameraswitch_outlined,
                tooltip: 'Switch camera',
                onTap: _busy ? null : _flip),
            const SizedBox(height: 9),
            _RoundTool(
                icon: Icons.tune,
                tooltip: 'Adjust glasses',
                onTap: _busy ? null : _adjust),
            const SizedBox(height: 9),
            _RoundTool(
                icon: Icons.palette_outlined,
                tooltip: 'Customize colors',
                onTap: _busy ? null : _colors),
          ]),
        ),
        if (_busy)
          const Positioned.fill(
              child: ColoredBox(
            color: Color(0x44000000),
            child:
                Center(child: CircularProgressIndicator(color: Colors.white)),
          )),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Live 3D Try-On'),
          actions: [
            IconButton(
                tooltip: 'Switch camera',
                onPressed: _busy ? null : _flip,
                icon: const Icon(Icons.cameraswitch_outlined)),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
                child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(18)),
              child: ColoredBox(
                  color: const Color(0xFFDCE6F2), child: _cameraView()),
            )),
            if (!_expanded) ...[
              const SizedBox(height: 10),
              FramePicker(
                  selected: _selected,
                  initialCategory: widget.initialCategory,
                  onSelect: (frame) => setState(
                      () => _selected = FrameColors.instance.apply(frame))),
              const SizedBox(height: 7),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 6, 26, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _RoundTool(
                      icon: Icons.image_outlined,
                      tooltip: 'Choose photo',
                      onTap: _busy ? null : _choosePhoto),
                  Semantics(
                    button: true,
                    label: 'Capture photo',
                    child: GestureDetector(
                      onTap: _busy || _opening || _camera == null
                          ? null
                          : _capture,
                      child: Container(
                        width: 75,
                        height: 75,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: blue, width: 2.5)),
                        child: DecoratedBox(
                            decoration: BoxDecoration(
                          color: _busy || _opening || _camera == null
                              ? const Color(0xFFAEC8E9)
                              : blue,
                          shape: BoxShape.circle,
                        )),
                      ),
                    ),
                  ),
                  ListenableBuilder(
                      listenable: Favorites.instance,
                      builder: (_, __) => _RoundTool(
                            icon: Favorites.instance.contains(_selected.id)
                                ? Icons.star
                                : Icons.star_border,
                            tooltip: 'Favorite glasses',
                            onTap: () =>
                                Favorites.instance.toggle(_selected.id),
                          )),
                ],
              ),
            ),
          ]),
        ),
      );
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    unawaited(_closeCamera(notify: false));
    _pose.dispose();
    unawaited(_tracking.close());
    super.dispose();
  }
}

class _CameraHint extends StatelessWidget {
  const _CameraHint();
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: const Color(0xB5000000),
            borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text('Position your face in the camera',
              style: TextStyle(color: Colors.white, fontSize: 13)),
        ),
      );
}

class _RoundTool extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  const _RoundTool(
      {required this.icon, required this.tooltip, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          icon: Icon(icon, color: onTap == null ? Colors.grey : ink),
          iconSize: 25,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        ),
      );
}
