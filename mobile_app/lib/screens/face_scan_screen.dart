import 'dart:async';

import 'package:flutter/material.dart';

import '../models/current_user.dart';
import '../services/attendance_service.dart';
import '../theme/glass_theme.dart';
import '../theme/tesla_theme.dart';
import 'attendance_history_screen.dart';
import 'camera_screen.dart';

enum ScanPhase {
  idle,
  scanning,
  faceDetected,
  matching,
  faceMatched,
  alreadyMarked,
  checkedOut,
  faceNotRecognized,
  error,
}

class FaceScanScreen extends StatefulWidget {
  final CurrentUser user;

  const FaceScanScreen({super.key, required this.user});

  @override
  State<FaceScanScreen> createState() => _FaceScanScreenState();
}

class _FaceScanScreenState extends State<FaceScanScreen> {
  ScanPhase _phase = ScanPhase.idle;
  bool _processing = false;
  bool _checkingOut = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _startScan() async {
    if (_processing) return;
    _checkingOut = false;
    await _runScan();
  }

  Future<void> _startCheckOut() async {
    if (_processing) return;
    _checkingOut = true;
    await _runScan();
  }

  Future<void> _runScan() async {
    setState(() {
      _processing = true;
      _phase = ScanPhase.scanning;
      _error = null;
      _result = null;
    });

    String? image;
    try {
      image = await _captureFromCamera();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _phase = ScanPhase.error;
        _error = 'Camera unavailable: $e';
      });
      return;
    }

    if (image == null) {
      // User cancelled the camera (e.g. permission denied screen, or back).
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Camera was not available or permission was denied. '
              'Please allow camera access and try again.',
            ),
          ),
        );
        setState(() {
          _processing = false;
          _phase = ScanPhase.idle;
        });
      }
      return;
    }

    await _verifyFace(image);
  }

  /// Opens the existing (working) camera screen and waits for the captured,
  /// base64-encoded face photo. Returns `null` if the user did not capture.
  Future<String?> _captureFromCamera() {
    final completer = Completer<String?>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CameraScreen(
          onImageCaptured: (base64, {livenessVerified = false}) {
            if (!completer.isCompleted) completer.complete(base64);
          },
        ),
      ),
    ).then((_) {
      if (!completer.isCompleted) completer.complete(null);
    });
    return completer.future;
  }

  Future<void> _verifyFace(String base64Image) async {
    try {
      if (!mounted) return;
      setState(() {
        _phase = ScanPhase.scanning;
        _error = null;
      });

      // Step 1: Detect a face and extract its biometric signature.
      final embeddings =
          await AttendanceService.extractFaceEmbeddings(base64Image);
      if (embeddings == null) {
        if (!mounted) return;
        setState(() {
          _processing = false;
          _phase = ScanPhase.faceNotRecognized;
          _error = 'No face detected in the captured image.';
        });
        return;
      }

      if (!mounted) return;
      setState(() => _phase = ScanPhase.faceDetected);

      // Small visual beat so the user sees the "Face Detected" state.
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;

      setState(() => _phase = ScanPhase.matching);

      // Step 2: Compare with registered faces and mark attendance (or check
      // the user out when this scan was started from the Check-Out action).
      final result = _checkingOut
          ? await AttendanceService.checkOutByFace(embeddings)
          : await AttendanceService.markAttendance(embeddings,
              snapshotBase64: base64Image);

      if (!mounted) return;
      setState(() {
        _processing = false;
        _result = result;
        if (_checkingOut) {
          _phase = ScanPhase.checkedOut;
        } else {
          _phase = result['alreadyMarked'] == true
              ? ScanPhase.alreadyMarked
              : ScanPhase.faceMatched;
        }
      });
    } catch (e) {
      if (!mounted) return;
      final err = e.toString().toLowerCase();
      final notRecognized = err.contains('not recognized') ||
          err.contains('no face') ||
          err.contains('not found');
      setState(() {
        _processing = false;
        if (notRecognized) {
          _phase = ScanPhase.faceNotRecognized;
          _error = 'Your face could not be recognized. Make sure your face '
              'is clearly visible and that you are registered.';
        } else {
          _phase = ScanPhase.error;
          _error = _friendlyError(e.toString());
        }
      });
    }
  }

  String _friendlyError(String raw) {
    var msg = raw.replaceFirst('Exception', '').replaceAll(':', '');
    msg = msg.replaceFirst('Check-in failed', '');
    msg = msg.trim();
    if (msg.isEmpty) return 'Something went wrong. Please try again.';
    return msg;
  }

  Color get _accentColor {
    final scheme = Theme.of(context).colorScheme;
    switch (_phase) {
      case ScanPhase.faceDetected:
        return TeslaTheme.late;
      case ScanPhase.matching:
        return scheme.primary;
      case ScanPhase.faceMatched:
      case ScanPhase.alreadyMarked:
        return TeslaTheme.success;
      case ScanPhase.checkedOut:
        return const Color(0xFF60A5FA);
      case ScanPhase.faceNotRecognized:
      case ScanPhase.error:
        return scheme.error;
      default:
        return scheme.onSurface;
    }
  }

  IconData get _phaseIcon {
    switch (_phase) {
      case ScanPhase.scanning:
        return Icons.qr_code_scanner_outlined;
      case ScanPhase.faceDetected:
        return Icons.face_retouching_natural;
      case ScanPhase.matching:
        return Icons.fingerprint;
      case ScanPhase.faceMatched:
        return Icons.verified_outlined;
      case ScanPhase.alreadyMarked:
        return Icons.check_circle_outline;
      case ScanPhase.checkedOut:
        return Icons.logout;
      case ScanPhase.faceNotRecognized:
        return Icons.no_photography_outlined;
      case ScanPhase.error:
        return Icons.error_outline;
      default:
        return Icons.face_outlined;
    }
  }

  String get _phaseTitle {
    switch (_phase) {
      case ScanPhase.idle:
        return 'Ready to Scan';
      case ScanPhase.scanning:
        return 'Scanning...';
      case ScanPhase.faceDetected:
        return 'Face Detected';
      case ScanPhase.matching:
        return 'Matching';
      case ScanPhase.faceMatched:
        return 'Face Matched';
      case ScanPhase.alreadyMarked:
        return 'Attendance Already Marked';
      case ScanPhase.checkedOut:
        return 'Checked Out';
      case ScanPhase.faceNotRecognized:
        return 'Face Not Recognized';
      case ScanPhase.error:
        return 'Verification Failed';
    }
  }

  String get _phaseDescription {
    switch (_phase) {
      case ScanPhase.idle:
        return 'Tap "Start Face Scan" and look directly at the camera.';
      case ScanPhase.scanning:
        return 'Looking for your face in the captured image...';
      case ScanPhase.faceDetected:
        return 'Face detected. Extracting biometric signature...';
      case ScanPhase.matching:
        return 'Comparing with registered face data...';
      case ScanPhase.faceMatched:
      case ScanPhase.alreadyMarked:
        return 'Your attendance has been recorded successfully.';
      case ScanPhase.checkedOut:
        return 'You have checked out for today. Safe journey!';
      case ScanPhase.faceNotRecognized:
        return _error ??
            'We could not match your face. Please try again with better '
                'lighting and keep your face centred.';
      case ScanPhase.error:
        return _error ?? 'Something went wrong. Please try again.';
    }
  }

  bool get _isProcessing => _processing;

  /// Whether a Check-Out action should be offered on the current screen.
  bool get _canCheckOut {
    if (_checkingOut || _phase == ScanPhase.checkedOut) return false;
    if (_phase == ScanPhase.faceMatched) return true;
    if (_phase == ScanPhase.alreadyMarked) {
      final status = _result?['status']?.toString() ?? 'Present';
      return status != 'Checked Out';
    }
    return false;
  }

  Future<void> _openHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AttendanceHistoryScreen(user: widget.user),
      ),
    );
  }

  bool get _isScanningLive =>
      _isProcessing &&
      (_phase == ScanPhase.scanning ||
          _phase == ScanPhase.faceDetected ||
          _phase == ScanPhase.matching);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Face Scan'),
      ),
      body: GlassBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              // ---- Live status panel with scanning animation ----
              _ScanStatusPanel(
                accent: _accentColor,
                icon: _phaseIcon,
                title: _phaseTitle.toUpperCase(),
                description: _phaseDescription,
                live: _isScanningLive,
              ),
              const SizedBox(height: 20),

              // ---- Success / already-marked detail card ----
              if (_phase == ScanPhase.faceMatched ||
                  _phase == ScanPhase.alreadyMarked) ...[
                GlassCard(
                  blur: false,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _DetailRow(
                        icon: Icons.person_outline,
                        label: 'Name',
                        value: _result?['name'] == null
                            ? '—'
                            : (_result!['name'] as String).toString(),
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Date',
                        value: (_result?['date'] ?? '—').toString(),
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(
                        icon: Icons.schedule_outlined,
                        label: 'Time',
                        value: (_result?['time'] ?? '—').toString(),
                      ),
                      if ((_result?['check_out_time'] ?? '')
                          .toString()
                          .trim()
                          .isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _DetailRow(
                          icon: Icons.logout,
                          label: 'Check-out',
                          value: (_result?['check_out_time'] ?? '—')
                              .toString(),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _DetailRow(
                        icon: Icons.verified_user_outlined,
                        label: 'Recognition',
                        value:
                            (_result?['recognitionResult'] ?? 'Face Matched')
                                .toString(),
                      ),
                      if (_result?['confidence'] != null) ...[
                        const SizedBox(height: 12),
                        _DetailRow(
                          icon: Icons.analytics_outlined,
                          label: 'Confidence',
                          value:
                              '${(_result!['confidence'] as num).toStringAsFixed(2)} / 1.00',
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TeslaButton(
                  onPressed: _openHistory,
                  isSecondary: true,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.history_outlined, size: 20),
                      SizedBox(width: 8),
                      Text('View Attendance History'),
                    ],
                  ),
                ),
                if (_canCheckOut) ...[
                  const SizedBox(height: 12),
                  TeslaButton(
                    onPressed: _processing ? null : _startCheckOut,
                    isSecondary: true,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.logout, size: 20),
                        SizedBox(width: 8),
                        Text('Check Out Now'),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
              ],

              // ---- Primary scan button ----
              const SizedBox(height: 8),
              TeslaButton(
                onPressed: _isProcessing ? null : _startScan,
                isLoading: _isProcessing,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _isProcessing
                          ? Icons.hourglass_top
                          : Icons.face_outlined,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(_isProcessing
                        ? 'Face Scan in Progress...'
                        : 'Start Face Scan'),
                  ],
                ),
              ),
              if (_phase == ScanPhase.faceNotRecognized ||
                  _phase == ScanPhase.error) ...[
                const SizedBox(height: 12),
                Text(
                  'Not your face? Ensure you are the registered user and that '
                  'your photo was captured during registration.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// Modern status panel with a face frame, phase icon and an animated
/// scanning sweep while a scan is in progress.
class _ScanStatusPanel extends StatelessWidget {
  final Color accent;
  final IconData icon;
  final String title;
  final String description;
  final bool live;

  const _ScanStatusPanel({
    required this.accent,
    required this.icon,
    required this.title,
    required this.description,
    required this.live,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      borderColor: accent.withValues(alpha: live ? 0.7 : 0.3),
      child: Column(
        children: [
          SizedBox(
            height: 148,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Corner brackets (face frame)
                for (final align in [
                  Alignment.topLeft,
                  Alignment.topRight,
                  Alignment.bottomLeft,
                  Alignment.bottomRight,
                ])
                  Align(
                    alignment: align,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          border: _cornerBorder(align, accent),
                        ),
                      ),
                    ),
                  ),
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.10),
                    border: Border.all(
                        color: accent.withValues(alpha: 0.45), width: 1.5),
                  ),
                  child: Center(
                    child: live
                        ? SizedBox(
                            width: 44,
                            height: 44,
                            child: CircularProgressIndicator(
                              color: accent,
                              strokeWidth: 3,
                            ),
                          )
                        : Icon(icon, color: accent, size: 42),
                  ),
                ),
                if (live) _ScanSweep(color: accent),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 14,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Border _cornerBorder(Alignment alignment, Color color) {
    final side = BorderSide(color: color, width: 3);
    final top = alignment.y < 0;
    final left = alignment.x < 0;
    return Border(
      top: top ? side : BorderSide.none,
      bottom: !top ? side : BorderSide.none,
      left: left ? side : BorderSide.none,
      right: !left ? side : BorderSide.none,
    );
  }
}

/// A vertical scanning beam that sweeps up and down while scanning.
class _ScanSweep extends StatefulWidget {
  final Color color;

  const _ScanSweep({required this.color});

  @override
  State<_ScanSweep> createState() => _ScanSweepState();
}

class _ScanSweepState extends State<_ScanSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            return Align(
              alignment: Alignment(0, -1 + (t * 2)),
              child: Container(
                width: 140,
                height: 3,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  gradient: LinearGradient(
                    colors: [
                      widget.color.withValues(alpha: 0),
                      widget.color,
                      widget.color.withValues(alpha: 0),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withValues(alpha: 0.35),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, color: scheme.primary, size: 18),
        const SizedBox(width: 12),
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}