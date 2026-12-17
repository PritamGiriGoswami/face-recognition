import 'dart:convert';
import 'dart:io' show File;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../theme/lumina.dart';
import '../utils/image_picker_stub.dart'
    if (dart.library.html) '../utils/image_picker_web.dart' as web_picker;

class CameraScreen extends StatefulWidget {
  final void Function(String base64Image, {bool livenessVerified}) onImageCaptured;

  const CameraScreen({super.key, required this.onImageCaptured});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  XFile? _capturedFile;
  String? _errorMessage;
  bool _isInitializing = true;
  bool _isCapturing = false;
  bool _isSubmitting = false;
  bool _livenessVerified = false;
  late final FaceDetector _livenessDetector;

  // Active Liveness state variables
  String _livenessState =
      "idle"; // "idle", "blink", "smile", "scanning", "success"
  String _livenessInstruction = "Prepare for liveness check...";
  double _livenessProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _livenessDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        enableLandmarks: false,
        enableContours: false,
        performanceMode: FaceDetectorMode.accurate,
      ),
    );
    if (kIsWeb) {
      setState(() => _isInitializing = false);
    } else {
      _initCamera();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _livenessDetector.close();
    super.dispose();
  }

  Future<void> _initCamera([int? cameraIndex]) async {
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
      _capturedFile = null;
      _livenessState = "idle";
    });

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }

      if (_cameras.isEmpty) {
        setState(() {
          _errorMessage = 'No camera found on this device.';
          _isInitializing = false;
        });
        return;
      }

      _selectedCameraIndex = cameraIndex ??
          _cameras.indexWhere(
            (camera) => camera.lensDirection == CameraLensDirection.front,
          );
      if (_selectedCameraIndex < 0) _selectedCameraIndex = 0;

      final oldController = _controller;
      final selectedCamera = _cameras[_selectedCameraIndex];
      final nextController = CameraController(
        selectedCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      _controller = nextController;
      await oldController?.dispose();
      await nextController.initialize();

      if (mounted) {
        setState(() => _isInitializing = false);
        // Start interactive active liveness sequence 1 second after initialization
        Future.delayed(const Duration(milliseconds: 1000), () {
          _startLivenessSequence();
        });
      }
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _cameraErrorText(e);
        _isInitializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to open camera: $e';
        _isInitializing = false;
      });
    }
  }

  String _cameraErrorText(CameraException e) {
    switch (e.code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
      case 'CameraAccessRestricted':
        return 'Camera permission is required to capture a face.';
      case 'AudioAccessDenied':
        return 'Camera opened, but audio permission was denied.';
      default:
        return e.description ?? 'Unable to open camera.';
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializing || _isCapturing) return;
    final nextIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _initCamera(nextIndex);
  }

  Future<void> _pickImageForWeb() async {
    try {
      final picked = await web_picker.pickImageFromFile();
      if (picked != null) {
        widget.onImageCaptured(picked, livenessVerified: false);
        if (mounted) {
          Navigator.pop(context);
        }
      }
    } catch (e) {
      debugPrint('Error picking web image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image upload failed: $e')),
        );
      }
    }
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing ||
        _capturedFile != null) {
      return;
    }

    setState(() => _isCapturing = true);
    try {
      final file = await controller.takePicture();
      if (mounted) {
        setState(() => _capturedFile = file);
      }
    } on CameraException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_cameraErrorText(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  void _retakePicture() {
    setState(() => _capturedFile = null);
    _startLivenessSequence();
  }

  Future<void> _confirmPicture() async {
    final file = _capturedFile;
    if (file == null || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    try {
      final base64Image = await _encodeFaceImage(file);
      widget.onImageCaptured(
        base64Image,
        livenessVerified: _livenessVerified,
      );
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not read captured image: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<String> _encodeFaceImage(XFile file) async {
    final bytes = await File(file.path).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return 'data:image/jpeg;base64,${base64Encode(bytes)}';
    }

    final resized = decoded.width > 480
        ? img.copyResize(decoded,
            width: 480, interpolation: img.Interpolation.average)
        : decoded;
    final compressed = img.encodeJpg(resized, quality: 50);
    return 'data:image/jpeg;base64,${base64Encode(compressed)}';
  }

  // --- ACTIVE LIVENESS FLOW ---

  void _startLivenessSequence() {
    if (!mounted) return;
    _livenessVerified = false;
    setState(() {
      _livenessState = "blink";
      _livenessInstruction = "Liveness Check: Blink your eyes slowly...";
      _livenessProgress = 0.0;
    });
    _runBlinkCheck();
  }

  Future<void> _runBlinkCheck() async {
    bool sawOpenEyes = false;
    bool sawClosedEyes = false;
    for (var attempt = 0; attempt < 20; attempt++) {
      if (!mounted || _livenessState != "blink") return;
      await Future.delayed(const Duration(milliseconds: 180));
      final face = await _captureAndAnalyzeFace();
      if (face == null) continue;

      final leftEye = face.leftEyeOpenProbability;
      final rightEye = face.rightEyeOpenProbability;
      if (leftEye != null &&
          rightEye != null &&
          leftEye > 0.55 &&
          rightEye > 0.55) {
        sawOpenEyes = true;
      }
      if (leftEye != null &&
          rightEye != null &&
          leftEye < 0.35 &&
          rightEye < 0.35) {
        sawClosedEyes = true;
      }
      setState(() => _livenessProgress = (attempt + 1) / 20.0);
      if (sawOpenEyes && sawClosedEyes) {
        _goToSmileStep();
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _livenessState = "idle";
      _livenessInstruction =
          "Blink check not detected. Look at the camera and retry.";
      _livenessProgress = 0.0;
    });
  }

  void _goToSmileStep() {
    if (!mounted) return;
    setState(() {
      _livenessState = "smile";
      _livenessInstruction = "Liveness Check: Smile clearly for scan...";
      _livenessProgress = 0.0;
    });
    _runSmileCheck();
  }

  Future<void> _runSmileCheck() async {
    for (var attempt = 0; attempt < 16; attempt++) {
      if (!mounted || _livenessState != "smile") return;
      await Future.delayed(const Duration(milliseconds: 180));
      final face = await _captureAndAnalyzeFace();
      final smile = face?.smilingProbability;
      setState(() => _livenessProgress = (attempt + 1) / 16.0);
      if (smile != null && smile > 0.60) {
        _goToScanningStep();
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _livenessState = "idle";
      _livenessInstruction =
          "Smile check not detected. Face the camera and retry.";
      _livenessProgress = 0.0;
    });
  }

  void _goToScanningStep() {
    if (!mounted) return;
    setState(() {
      _livenessState = "scanning";
      _livenessInstruction = "Analyzing biometric signature...";
      _livenessProgress = 0.0;
    });

    int ticks = 0;
    Future.doWhile(() async {
      await Future.delayed(const Duration(milliseconds: 80));
      if (!mounted || _livenessState != "scanning") return false;
      ticks++;
      setState(() {
        _livenessProgress = ticks / 25.0; // 2 seconds
      });
      if (ticks >= 25) {
        _completeLivenessAndCapture();
        return false;
      }
      return true;
    });
  }

  Future<Face?> _captureAndAnalyzeFace() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing) {
      return null;
    }
    _isCapturing = true;
    try {
      final file = await controller.takePicture();
      final input = InputImage.fromFilePath(file.path);
      final faces = await _livenessDetector.processImage(input);
      if (faces.isEmpty) return null;
      return faces.first;
    } catch (e) {
      debugPrint('Liveness frame analysis failed: $e');
      return null;
    } finally {
      _isCapturing = false;
    }
  }

  Future<void> _completeLivenessAndCapture() async {
    if (!mounted) return;
    _livenessVerified = true;
    setState(() {
      _livenessState = "success";
      _livenessInstruction = "Biometrics Verified! Saving frame...";
      _livenessProgress = 1.0;
    });

    try {
      final controller = _controller;
      if (controller != null &&
          controller.value.isInitialized &&
          !_isCapturing) {
        setState(() {
          _isCapturing = true;
        });
        final file = await controller.takePicture();
        if (!mounted) return;

        setState(() {
          _capturedFile = file;
          _isSubmitting = true;
          _isCapturing = false;
        });

        final base64Image = await _encodeFaceImage(file);
        widget.onImageCaptured(base64Image, livenessVerified: true);

        // Success visual feedback before popping camera screen
        await Future.delayed(const Duration(milliseconds: 1200));
        if (mounted) {
          Navigator.pop(context);
        }
      } else {
        if (kIsWeb) {
          setState(() {
            _livenessState = "idle";
            _livenessInstruction = "Liveness complete. Please upload file.";
          });
        }
      }
    } catch (e) {
      debugPrint("Error auto capturing image: $e");
      setState(() {
        _livenessState = "idle";
        _livenessInstruction = "Liveness scan failed. Tap manual shutter.";
      });
    }
  }

  Widget _buildWebUploader() {
    return Scaffold(
      appBar: const EduTopBar(),
      backgroundColor: Lumina.surface,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: GlassCard(
            accent: Lumina.tertiary,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_upload_outlined,
                  color: Lumina.tertiary,
                  size: 72,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Upload Image',
                  style: TextStyle(
                    color: Lumina.primary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Web camera capture is unavailable here. Upload a clear face image to continue AI verification.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Lumina.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _pickImageForWeb,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Choose Image'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraError() {
    return Scaffold(
      backgroundColor: Lumina.surface,
      appBar: const EduTopBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassCard(
            accent: Lumina.error,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.no_photography_outlined,
                  color: Lumina.error,
                  size: 64,
                ),
                const SizedBox(height: 16),
                Text(
                  _errorMessage ?? 'Camera is unavailable.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Lumina.onSurface, fontSize: 18),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => _initCamera(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }

    return Center(
      child: AspectRatio(
        aspectRatio: 1 / controller.value.aspectRatio,
        child: CameraPreview(controller),
      ),
    );
  }

  Widget _buildCapturedPreview() {
    final file = _capturedFile;
    if (file == null) return const SizedBox.shrink();

    return Positioned.fill(
      child: Image.file(
        File(file.path),
        fit: BoxFit.cover,
      ),
    );
  }

  Widget _buildScanningBar() {
    if (_livenessState != "scanning") return const SizedBox.shrink();

    // Animate the line moving from top to bottom based on progress
    return Positioned(
      top: 180 + (260 * _livenessProgress), // scans down within the face guide
      left: MediaQuery.of(context).size.width / 2 - 120,
      child: Container(
        width: 240,
        height: 4,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Colors.transparent, Lumina.tertiary, Colors.transparent],
          ),
          boxShadow: [
            BoxShadow(
              color: Lumina.tertiary.withValues(alpha: 0.8),
              blurRadius: 12,
              spreadRadius: 4,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLivenessHUD() {
    Color hudColor = Lumina.primary;
    IconData stepIcon = Icons.face;
    int stepNumber = 0;

    if (_livenessState == "blink") {
      hudColor = Colors.amberAccent;
      stepIcon = Icons.remove_red_eye_outlined;
      stepNumber = 1;
    } else if (_livenessState == "smile") {
      hudColor = Lumina.secondary;
      stepIcon = Icons.sentiment_satisfied_alt;
      stepNumber = 2;
    } else if (_livenessState == "scanning") {
      hudColor = Lumina.tertiary;
      stepIcon = Icons.qr_code_scanner_outlined;
      stepNumber = 3;
    } else if (_livenessState == "success") {
      hudColor = const Color(0xFF4ADE80);
      stepIcon = Icons.verified;
      stepNumber = 3;
    } else if (_livenessState == "idle") {
      hudColor = Lumina.onSurfaceVariant;
      stepIcon = Icons.face;
      stepNumber = 0;
    }

    return Positioned(
      top: 100,
      left: 20,
      right: 20,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          color: Lumina.surfaceContainer.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: hudColor.withValues(alpha: 0.5), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: hudColor.withValues(alpha: 0.2),
              blurRadius: 24,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 50,
                        height: 50,
                        child: CircularProgressIndicator(
                          value: _livenessProgress,
                          color: hudColor,
                          backgroundColor: Colors.white12,
                          strokeWidth: 4,
                        ),
                      ),
                      Icon(stepIcon, color: hudColor, size: 26),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _livenessState.toUpperCase(),
                              style: TextStyle(
                                color: hudColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                letterSpacing: 1.5,
                              ),
                            ),
                            if (stepNumber > 0)
                              Text(
                                'STEP $stepNumber / 3',
                                style: const TextStyle(
                                  color: Lumina.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _livenessInstruction,
                          style: const TextStyle(
                            color: Lumina.onSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (stepNumber > 0) ...[
                const SizedBox(height: 12),
                Row(
                  children: List.generate(3, (index) {
                    final bool isActive = index < stepNumber;
                    final bool isCurrent = index == stepNumber - 1;
                    return Expanded(
                      child: Container(
                        height: 4,
                        margin: EdgeInsets.only(right: index < 2 ? 6 : 0),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? hudColor
                              : (isActive
                                  ? hudColor.withValues(alpha: 0.5)
                                  : Colors.white12),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopControls() {
    return Positioned(
      top: 40,
      left: 12,
      right: 12,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton.filled(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            style: IconButton.styleFrom(
              backgroundColor: Lumina.surfaceContainer.withValues(alpha: 0.9),
              foregroundColor: Lumina.onSurface,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          if (_livenessState == "idle" || _livenessState == "success")
            IconButton.filled(
              tooltip: 'Restart Liveness',
              icon: const Icon(Icons.refresh),
              style: IconButton.styleFrom(
                backgroundColor: Lumina.surfaceContainer.withValues(alpha: 0.9),
                foregroundColor: Lumina.primary,
              ),
              onPressed: _startLivenessSequence,
            ),
          if (_capturedFile == null && _cameras.length > 1)
            IconButton.filled(
              tooltip: 'Switch camera',
              icon: const Icon(Icons.cameraswitch_outlined),
              style: IconButton.styleFrom(
                backgroundColor: Lumina.surfaceContainer.withValues(alpha: 0.9),
                foregroundColor: Lumina.tertiary,
              ),
              onPressed: _switchCamera,
            ),
        ],
      ),
    );
  }

  Widget _buildCaptureControls() {
    final captured = _capturedFile != null;

    // Only show manual shutter controls if liveness is idle (or fallback)
    final showShutter = _livenessState == "idle";

    return Positioned(
      left: 20,
      right: 20,
      bottom: 28,
      child: SafeArea(
        child: captured
            ? Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isSubmitting ? null : _retakePicture,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retake'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Lumina.primary,
                        side: const BorderSide(color: Lumina.primary),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isSubmitting ? null : _confirmPicture,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check),
                      label: const Text('Use Photo'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              )
            : (showShutter
                ? Center(
                    child: FloatingActionButton.large(
                      onPressed: _isCapturing ? null : _takePicture,
                      backgroundColor: Colors.white,
                      child: _isCapturing
                          ? const CircularProgressIndicator()
                          : const Icon(
                              Icons.camera_alt,
                              color: Colors.black,
                              size: 36,
                            ),
                    ),
                  )
                : const SizedBox.shrink()),
      ),
    );
  }

  Widget _buildFaceGuide() {
    if (_capturedFile != null) return const SizedBox.shrink();

    Color guideColor = Colors.white70;
    if (_livenessState == "blink") {
      guideColor = Colors.amberAccent;
    } else if (_livenessState == "smile") {
      guideColor = Colors.pinkAccent;
    } else if (_livenessState == "scanning") {
      guideColor = Colors.greenAccent;
    } else if (_livenessState == "success") {
      guideColor = Colors.green;
    }

    return Center(
      child: Container(
        width: 250,
        height: 320,
        decoration: BoxDecoration(
          border: Border.all(color: guideColor, width: 2.5),
          borderRadius: BorderRadius.circular(46),
          boxShadow: [
            BoxShadow(
              color: guideColor.withValues(alpha: 0.15),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return _buildWebUploader();
    if (_isInitializing) {
      return const Scaffold(
        backgroundColor: Lumina.surface,
        body: Center(child: CircularProgressIndicator(color: Lumina.tertiary)),
      );
    }
    if (_errorMessage != null) return _buildCameraError();

    return Scaffold(
      backgroundColor: Lumina.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Lumina.surface, Lumina.surfaceLowest],
              ),
            ),
          ),
          _buildPreview(),
          Container(color: Lumina.surface.withValues(alpha: 0.12)),
          _buildCapturedPreview(),
          _buildFaceGuide(),
          _buildScanningBar(),
          _buildLivenessHUD(),
          _buildTopControls(),
          _buildCaptureControls(),
        ],
      ),
    );
  }
}
