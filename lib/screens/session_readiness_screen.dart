import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../models/session_readiness.dart';
import '../services/baseline_emotion_probe.dart';
import '../services/baseline_history_service.dart';
import '../services/baseline_measurement_service.dart';
import '../services/device_check_service.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../services/sensor_config.dart';
import '../viewmodels/session_readiness_controller.dart';
import '../widgets/meds_bottom_bar.dart';
import '../widgets/mobile_only_screen.dart';
import '../widgets/readiness_check_card.dart';
import '../widgets/readiness_status_row.dart';
import '../widgets/ui_kit.dart';
import 'live_session_screen.dart';
import '../widgets/meds_loader.dart';
import '../services/friendly_error.dart';

const Color _accent = MedsColors.accent;

/// Pre-flight checks before a live monitoring session: camera / sensor /
/// baseline / system. On a phone the session starts by itself once everything
/// mandatory passes ([SessionReadiness.canStartSession]); warnings are asked
/// about once, and touching the screen keeps the user here.
class SessionReadinessScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  final ValueChanged<int> onOpenTab;

  /// Test seams: fake checks, and what "start the session" does.
  final SessionReadinessController? controller;
  final Future<void> Function()? onStart;

  const SessionReadinessScreen({
    super.key,
    required this.cameras,
    required this.onOpenTab,
    this.controller,
    this.onStart,
  });

  @override
  State<SessionReadinessScreen> createState() => _SessionReadinessScreenState();
}

class _SessionReadinessScreenState extends State<SessionReadinessScreen> {
  /// Web asks for the webcam here, not at startup: null until the browser
  /// answers, empty if there is no camera or access was blocked.
  List<CameraDescription>? _webCameras;
  List<CameraDescription> get _cameras =>
      kIsWeb ? (_webCameras ?? const []) : widget.cameras;

  // On web, first read once the cameras are known (see build).
  late final SessionReadinessController _c = widget.controller ??
      SessionReadinessController(
        deviceService: RealDeviceCheckService(_cameras),
        baselineService: RealBaselineMeasurementService(),
        emotionProbe: CameraEmotionProbe(_cameras),
        historyService: SupabaseBaselineHistoryService(),
      );
  bool get _hasController => !kIsWeb || (_webCameras?.isNotEmpty ?? false);
  bool _starting = false;
  bool _asking = false; // the warnings dialog is open

  /// Phone only: tap Live, quick checks, straight in. The website waits for its
  /// button, because starting there can need a tap (Bluetooth picker).
  bool _auto = !kIsWeb;
  Timer? _countdown;
  static const _autoStartDelay = Duration(seconds: 2);

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _initWeb();
      return;
    }
    _c.addListener(_watchReadiness);
    _init();
  }

  Future<void> _init() async {
    await _c.loadChoice(); // decides what gets checked
    if (!mounted) return;
    _c.runChecks();
    // Learn the user's personal resting rate so the elevated-baseline check
    // adapts to them instead of a fixed number.
    _c.loadPersonalBaseline();
    // Keep watching the sensor so finger placement is picked up live and the
    // baseline measures automatically — no manual re-check needed.
    _c.startLiveSensorDetection();
  }

  /// Counts down to the start while everything stays ready. The delay also lets
  /// a finger just detected begin its baseline before anything is decided.
  void _watchReadiness() {
    if (!_auto ||
        !_c.canStart ||
        _c.state.overall != OverallStatus.ready) {
      _countdown?.cancel();
      _countdown = null;
      return;
    }
    _countdown ??= Timer(_autoStartDelay, () {
      _countdown = null;
      final app = WidgetsBinding.instance.lifecycleState;
      // Never open the camera behind the user's back.
      if (!mounted ||
          (app != null && app != AppLifecycleState.resumed) ||
          !(ModalRoute.of(context)?.isCurrent ?? false)) {
        return;
      }
      _onStartPressed();
    });
  }

  /// Any touch means the user wants to look or change something here.
  void _stay() {
    final wasCounting = _countdown != null;
    _auto = false;
    _countdown?.cancel();
    _countdown = null;
    if (wasCounting && mounted) setState(() {});
  }

  /// The docked button sits where Live was, so an impatient second tap lands
  /// here: during the checks it must change nothing.
  void _onLiveButton() {
    if (_c.state.overall == OverallStatus.checking) return;
    if (_c.canStart) {
      _onStartPressed();
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Fix the items marked in red to start.')));
  }

  /// Browser sessions use the webcam and, if switched on, the voice check-in
  /// and the ESP32 sensor over Web Bluetooth. The sensor starts off: turning
  /// it on is the tap that opens the browser's device picker.
  Future<void> _initWeb() async {
    var cams = const <CameraDescription>[];
    try {
      cams = await availableCameras(); // shows the browser's camera prompt
    } catch (_) {/* blocked or no camera: build() explains */}
    if (!mounted) return;
    setState(() => _webCameras = cams);
    if (cams.isEmpty) return;
    _c.state.useSensor = false;
    _c.runChecks();
    _c.loadPersonalBaseline();
    _c.startLiveSensorDetection(); // idle until the sensor is switched on
  }

  @override
  void dispose() {
    _countdown?.cancel();
    if (_hasController) _c.dispose();
    super.dispose();
  }

  /// One-line elevated-baseline reason for the Start dialog — personalised to the
  /// user's own resting rate when we have their history.
  String _elevatedReasonShort(SessionReadiness s) {
    final bpm = s.baselineBpm;
    final usual = s.personalRestingBpm;
    if (usual != null && bpm != null) {
      return 'The baseline ($bpm BPM) is higher than your usual resting rate '
          '(~$usual BPM), so it may not reflect a calm baseline.';
    }
    return 'The baseline looks higher than a typical resting rate, so it may '
        'not reflect your true resting heart rate.';
  }

  /// Fuller elevated-baseline hint shown in the baseline card.
  String _elevatedHint(SessionReadiness s) {
    final bpm = s.baselineBpm;
    final usual = s.personalRestingBpm;
    if (usual != null && bpm != null) {
      return 'This reading ($bpm BPM) is higher than your usual resting rate '
          '(~$usual BPM from your last ${s.personalBaselineCount} sessions). '
          'If you\'re feeling tense, relax and breathe for a moment, then tap '
          'Measure Again — a calm baseline makes your stress detection more '
          'accurate.';
    }
    return 'This reading looks higher than a typical resting rate. If you\'re '
        'feeling tense, relax and breathe for a moment, then tap Measure Again '
        '— a calm baseline makes your stress detection more accurate.';
  }

  /// Tapped Start: poor signal and a missing baseline don't block, but the user
  /// should know readings may be less accurate, so we warn first and let them
  /// continue. If there's nothing to warn about we start straight away.
  Future<void> _onStartPressed() async {
    _stay(); // one start or one question, never again by itself
    if (_starting || _asking) return;
    final s = _c.state;
    final warnings = <String>[
      if (s.faceWarning)
        'No face was seen, so no emotion is read until your face is in view.',
      if (s.signalQualityWarning)
        'Heart-rate signal is poor, so BPM readings may be less accurate.',
      if (s.baselineWarning)
        'No baseline BPM was captured, so the session can\'t compare your '
            'heart rate against a resting baseline.',
      if (s.baselineNotCalm)
        'You didn\'t look calm during the baseline, so the resting heart rate '
            'may be too high — stress detection works best from a calm baseline.'
      else if (s.baselineLooksElevated)
        _elevatedReasonShort(s),
    ];

    if (warnings.isNotEmpty) {
      _asking = true;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.info_outline, color: MedsColors.amber),
          title: const Text('Start with warnings?'),
          content: Text(
            'You can still start the session — these are warnings only:\n\n'
            '${warnings.map((w) => '•  $w').join('\n\n')}\n\n'
            'Fix what you can, or start anyway.',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _accent),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Start anyway')),
          ],
        ),
      );
      _asking = false;
      if (proceed != true || !mounted) return;
    }
    await _start();
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    await _c.saveChoice();
    final override = widget.onStart;
    if (override != null) return override();
    // Free the readiness camera probe up front so the front camera is fully
    // released before the live session opens it — doing this ahead of the
    // startSession() network call gives the emulator's camera the whole
    // round-trip to close, avoiding the "Broken pipe" overlap.
    await _c.releaseCamera();
    _c.stopLiveSensorDetection(); // this screen now stays under the live session
    try {
      final session = await SupabaseService().startSession();
      if (!mounted) return;
      final nav = Navigator.of(context);
      final self = ModalRoute.of(context)!;
      // push, not pushReplacement: replacing completed the opener's future with
      // null straight away, so Home/History never reloaded after a session.
      final ran = await nav.push<bool>(MaterialPageRoute(
        builder: (_) => LiveSessionScreen(
          cameras: _cameras,
          session: session,
          onOpenTab: widget.onOpenTab,
          baselineBpm: _c.state.baselineBpm,
          useCamera: _c.state.useCamera,
          useSensor: _c.state.useSensor,
          useVoice: _c.state.useVoice,
        ),
      ));
      if (self.isActive) nav.removeRoute(self, ran);
    } catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not start session: ${friendlyError(e)}'),
        backgroundColor: Colors.red.shade700,
      ));
    }
  }

  void _showHelp() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Session readiness'),
        content: Text(!heartRateOn.value
            ? 'We check your camera and storage before starting. When everything '
                'is ready the session starts by itself; touch the screen to stay '
                'here. Fix any red items first.\n\nAmber items (no face seen, AI '
                'or internet offline) are warnings only — they won\'t stop you, '
                'and your AI summary is generated later.\n\nUnder Session options, '
                'choose what this session uses: face, voice or both (at least '
                'one). Only what you choose is checked. If you turn on voice '
                'recognition we also check the microphone and the voice model, '
                'and you can test the microphone by saying a few words.'
            : 'We check your camera, heart-rate sensor, a short baseline reading '
            'and storage before starting. The baseline measures automatically '
            'once your finger is on the sensor, and the camera checks you look '
            'calm so your resting heart rate is accurate. When everything is '
            'ready the session starts by itself; touch the screen to stay here. '
            'Fix any red items first.\n\nAmber items '
            '(no face seen, poor signal, an elevated or not-calm baseline, AI '
            'or internet offline) are warnings only — they won\'t stop you, and your AI '
            'summary is generated later.\n\nUnder Session options, choose what '
            'this session uses: face, heart rate, voice or any mix (at least '
            'one). Only what you choose is checked. If you turn on voice '
            'recognition we also check the microphone and the voice model, '
            'and you can test the microphone by saying a few words.'),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Got it')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb && _webCameras == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Live session')),
        body: const Center(child: MedsLoader()),
      );
    }
    if (!_hasController) {
      return MobileOnlyScreen(onOpenTab: widget.onOpenTab, noCamera: true);
    }
    return Scaffold(
      body: SafeArea(
        child: Listener(
          onPointerDown: (_) => _stay(),
          child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) {
            final s = _c.state;
            return ListView(
              // The docked Live button overlaps the body by half its height.
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 56),
              children: [
                _header(),
                const SizedBox(height: 14),
                _overallBanner(s.overall),
                if (_countdown != null) ...[
                  const SizedBox(height: 8),
                  Text('Starting… touch the screen to stay here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 13, color: MedsColors.mutedOf(context))),
                ],
                const SizedBox(height: 18),
                _optionsCard(s),
                if (s.useCamera) _cameraCard(s),
                if (s.useSensor) ...[
                  _sensorCard(s),
                  _baselineCard(s),
                ],
                if (s.useVoice) _voiceCard(s),
                _systemCard(s),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _c.runChecks,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Check Again'),
                ),
                const SizedBox(height: 10),
                Semantics(
                  identifier: 'session_start',
                  child: FilledButton.icon(
                    onPressed:
                        (_c.canStart && !_starting) ? _onStartPressed : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      disabledBackgroundColor:
                          _accent.withValues(alpha: 0.35),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: _starting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: MedsLoader(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.play_arrow),
                    label: const Text('Start Session',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                    'MEDS is for wellness monitoring and is not a medical '
                    'diagnosis.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12, color: MedsColors.mutedOf(context))),
              ],
            );
          },
          ),
        ),
      ),
      floatingActionButton: SizedBox(
        width: 58,
        height: 58,
        child: FloatingActionButton(
          onPressed: _onLiveButton,
          backgroundColor: medsNavAccent,
          foregroundColor: Colors.white,
          elevation: 3,
          shape: const CircleBorder(),
          tooltip: 'Start session',
          child: const Icon(Icons.center_focus_strong, size: 26),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: MedsBottomBar(
        index: -1, // Live flow active; no list tab highlighted
        onSelect: (i) {
          Navigator.of(context).maybePop();
          widget.onOpenTab(i);
        },
      ),
    );
  }

  Widget _header() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _roundBtn(Icons.arrow_back, 'Back', () => Navigator.of(context).maybePop()),
        Expanded(
          child: Column(
            children: [
              Text('Session Readiness',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
              SizedBox(height: 2),
              Text('Check all components before starting.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: MedsColors.mutedOf(context), fontSize: 12.5)),
            ],
          ),
        ),
        _roundBtn(Icons.help_outline, 'Help', _showHelp),
      ],
    );
  }

  Widget _roundBtn(IconData icon, String tip, VoidCallback onTap) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: softShadow(context),
      ),
      child: IconButton(
          icon: Icon(icon, color: _accent), tooltip: tip, onPressed: onTap),
    );
  }

  /// Lets the user pick what the session uses. The camera is always on (the
  /// live session is built around it); the sensor and voice are optional.
  Widget _optionsCard(SessionReadiness s) {
    Widget option(IconData icon, String title, String subtitle, bool value,
        ValueChanged<bool>? onChanged) {
      return SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        dense: true,
        activeThumbColor: _accent,
        value: value,
        onChanged: onChanged,
        secondary: Icon(icon, color: _accent, size: 22),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
        subtitle: Text(subtitle,
            style: TextStyle(fontSize: 12, color: MedsColors.mutedOf(context))),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text('Session options',
                  style:
                      TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(8, 2, 8, 4),
              child: Text(
                  'Please choose what to use for this session. '
                  'Keep at least one on.',
                  style: TextStyle(fontSize: 12, color: MedsColors.mutedOf(context))),
            ),
            // container: without it the id lands on the whole card.
            Semantics(
              container: true,
              identifier: 'face_switch',
              child: option(Icons.face_retouching_natural, 'Face recognition',
                  'Camera reads your facial emotion', s.useCamera,
                  _c.setUseCamera),
            ),
            if (heartRateOn.value)
            Semantics(
              container: true,
              identifier: 'heart_sensor_switch',
              child: option(
                  Icons.favorite,
                  'Heart-rate sensor',
                  kIsWeb
                      ? 'ESP32 over Bluetooth (Chrome or Edge)'
                      : 'ESP32 sensor + baseline reading',
                  s.useSensor,
                  _c.setUseSensor),
            ),
            option(
                Icons.mic,
                'Voice recognition',
                '"Are you OK?" voice check-in during the session',
                s.useVoice,
                _c.setUseVoice),
          ],
        ),
      ),
    );
  }

  Widget _voiceCard(SessionReadiness s) {
    return ReadinessCheckCard(
      icon: Icons.mic_none,
      title: 'Voice Recognition',
      rows: [
        ReadinessStatusRow(
          icon: Icons.mic_none,
          label: 'Microphone Permission',
          view: ReadinessView.micPermission(s.micPermission),
          actionLabel: s.micPermission == MicPermission.denied
              ? 'Allow Microphone'
              : null,
          onAction: _c.retryVoice,
        ),
        ReadinessStatusRow(
          icon: Icons.graphic_eq,
          label: 'Voice Model',
          view: ReadinessView.voiceModel(s.voiceModel),
        ),
        ReadinessStatusRow(
          icon: Icons.record_voice_over_outlined,
          label: 'Voice Test',
          view: ReadinessView.voiceTest(s.voiceTest),
          actionLabel: s.voiceTest == VoiceTest.notTested
              ? 'Test Microphone'
              : 'Test Again',
          onAction: _c.testVoice,
        ),
        _micLevelRow(s),
      ],
    );
  }

  /// Shows what the microphone hears during the voice test, so the user can
  /// tell a dead microphone from speaking too softly.
  Widget _micLevelRow(SessionReadiness s) {
    final listening = s.voiceTest == VoiceTest.listening;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Microphone Level',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: s.voiceLevel,
            minHeight: 10,
            color: _accent,
            backgroundColor: _accent.withValues(alpha: 0.14),
            semanticsLabel: 'Microphone level',
          ),
        ),
        const SizedBox(height: 6),
        Text(
          listening
              ? 'Listening: speak now. The bar should move when you talk.'
              : 'Tap Test Microphone and speak. If the bar stays empty, the '
                  'microphone is not picking you up.',
          style: TextStyle(fontSize: 12, color: MedsColors.mutedOf(context)),
        ),
      ],
    );
  }

  Widget _overallBanner(OverallStatus status) {
    final (text, color, icon) = switch (status) {
      OverallStatus.ready => ('Ready to Start', MedsColors.greenDark, Icons.check_circle),
      OverallStatus.actionRequired =>
        ('Action Required', MedsColors.amber, Icons.error_outline),
      OverallStatus.checking =>
        ('Checking Components', MedsColors.mutedOf(context), Icons.hourglass_top),
    };
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(text,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.bold, fontSize: 14.5)),
          ],
        ),
      ),
    );
  }

  // ---- Cards --------------------------------------------------------------

  Widget _cameraCard(SessionReadiness s) {
    return ReadinessCheckCard(
      icon: Icons.photo_camera_outlined,
      title: '1. Camera',
      rows: [
        ReadinessStatusRow(
          icon: Icons.person_outline,
          label: 'Camera Permission',
          view: ReadinessView.cameraPermission(s.cameraPermission),
          actionLabel: s.cameraPermission == CameraPermission.denied
              ? 'Allow Camera'
              : null,
          onAction: _c.retryCamera,
        ),
        ReadinessStatusRow(
          icon: Icons.videocam_outlined,
          label: 'Camera Connection',
          view: ReadinessView.cameraConnection(s.cameraConnection),
          actionLabel: s.cameraConnection == CameraConnection.unavailable
              ? 'Retry Camera'
              : null,
          onAction: _c.retryCamera,
        ),
        ReadinessStatusRow(
          icon: Icons.center_focus_weak,
          label: 'Face Visibility',
          view: ReadinessView.faceVisibility(s.faceVisibility),
          actionLabel: s.faceWarning && s.cameraConnected
              ? 'Look for Face'
              : null,
          onAction: _c.retryCamera,
        ),
      ],
    );
  }

  Widget _sensorCard(SessionReadiness s) {
    return ReadinessCheckCard(
      icon: Icons.monitor_heart_outlined,
      title: '2. Heart-Rate Sensor',
      rows: [
        ReadinessStatusRow(
          icon: Icons.sensors,
          label: 'ESP32 / Sensor',
          view: ReadinessView.sensorConnection(s.sensorConnection),
          actionLabel: s.sensorConnection == SensorConnection.disconnected
              ? 'Retry Connection'
              : null,
          onAction: _c.retrySensor,
        ),
        ReadinessStatusRow(
          icon: Icons.touch_app_outlined,
          label: 'Finger Detection',
          view: ReadinessView.fingerDetection(s.fingerDetection),
        ),
        ReadinessStatusRow(
          icon: Icons.signal_cellular_alt,
          label: 'Signal Quality',
          view: ReadinessView.signalQuality(s.signalQuality),
        ),
      ],
    );
  }

  Widget _systemCard(SessionReadiness s) {
    final CheckView internet = s.internet == NetStatus.online
        ? (text: 'Online', level: CheckLevel.ok, message: null)
        : (
            text: 'Offline',
            level: CheckLevel.warn,
            message: 'Internet isn\'t required — the session runs locally.'
          );
    return ReadinessCheckCard(
      icon: Icons.settings_outlined,
      // With no heart-rate device there are no cards 2 and 3.
      title: '${heartRateOn.value ? 4 : (s.useCamera ? 2 : 1)}. System',
      rows: [
        ReadinessStatusRow(
          icon: Icons.inventory_2_outlined,
          label: 'Storage / Database',
          view: ReadinessView.storage(s.storage),
        ),
        ReadinessStatusRow(
          icon: Icons.wifi,
          label: 'Internet Connection',
          view: internet,
        ),
        ReadinessStatusRow(
          icon: Icons.auto_awesome,
          label: 'AI Service',
          view: ReadinessView.aiService(s.aiService),
        ),
      ],
    );
  }

  Widget _baselineCard(SessionReadiness s) {
    final bpm = s.baselineBpm ?? s.currentBpm;
    final measuring = s.baselineStatus == BaselineStatus.measuring;
    final (statusText, color, level) = switch (s.baselineStatus) {
      BaselineStatus.notStarted => ('Not Started', MedsColors.mutedOf(context), CheckLevel.idle),
      BaselineStatus.measuring => ('Measuring', MedsColors.mutedOf(context), CheckLevel.checking),
      BaselineStatus.completed =>
        ('Completed', MedsColors.greenDark, CheckLevel.ok),
      // Non-blocking now: shown amber as a warning, not a red error.
      BaselineStatus.failed => ('Not Captured', MedsColors.amber, CheckLevel.warn),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.favorite, color: _accent, size: 20),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('3. Baseline Measurement',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15.5)),
                ),
              ],
            ),
            Divider(height: 22, color: Theme.of(context).dividerColor),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: MedsColors.pink.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.favorite, color: MedsColors.pink, size: 22),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Baseline BPM',
                              style: TextStyle(
                                  color: MedsColors.mutedOf(context), fontSize: 12)),
                          Text.rich(TextSpan(
                            text: bpm != null ? '$bpm' : '--',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold),
                            children: [
                              TextSpan(
                                  text: ' BPM',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.normal,
                                      color: MedsColors.mutedOf(context))),
                            ],
                          )),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(statusText,
                    style: TextStyle(
                        color: color, fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(width: 8),
                if (level == CheckLevel.checking)
                  const SizedBox(
                      width: 20,
                      height: 20,
                      child: MedsLoader(strokeWidth: 2))
                else if (level == CheckLevel.ok)
                  const Icon(Icons.check_circle, color: MedsColors.greenDark)
                else if (level == CheckLevel.warn)
                  const Icon(Icons.warning_amber_rounded, color: MedsColors.amber)
                else if (level == CheckLevel.error)
                  const Icon(Icons.error, color: MedsColors.red),
              ],
            ),
            if (s.personalRestingBpm != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.person_outline,
                      size: 14, color: MedsColors.mutedOf(context)),
                  const SizedBox(width: 6),
                  Text(
                    'Your usual resting: ~${s.personalRestingBpm} BPM '
                    '(${s.personalBaselineCount} sessions)',
                    style: TextStyle(fontSize: 12, color: MedsColors.mutedOf(context)),
                  ),
                ],
              ),
            ],
            if (measuring) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: s.baselineProgress,
                  minHeight: 6,
                  color: _accent,
                  backgroundColor: _accent.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.self_improvement, size: 15, color: MedsColors.mutedOf(context)),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Relax, breathe slowly and stay still — we\'re capturing '
                      'your resting heart rate.',
                      style: TextStyle(fontSize: 12, color: MedsColors.mutedOf(context)),
                    ),
                  ),
                ],
              ),
            ],
            if (s.baselineStatus == BaselineStatus.failed) ...[
              const SizedBox(height: 10),
              Text(
                'Couldn\'t capture a baseline this time — this is optional and '
                'won\'t block you. For a baseline, keep your finger still on the '
                'sensor and tap Measure Again.',
                style: TextStyle(fontSize: 12, color: MedsColors.textOf(context, MedsColors.amber)),
              ),
            ],
            if (s.baselineNotCalm || s.baselineLooksElevated) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: MedsColors.amber.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: MedsColors.amber.withValues(alpha: 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.tips_and_updates_outlined,
                        size: 16, color: MedsColors.amber),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.baselineNotCalm
                            ? 'You didn\'t look very calm just now, so this resting '
                                'reading may be too high. Relax and breathe for a '
                                'moment, then tap Measure Again — a calm baseline '
                                'makes your stress detection more accurate.'
                            : _elevatedHint(s),
                        style: const TextStyle(
                            fontSize: 12, color: MedsColors.amber),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: measuring ? null : _c.measureBaseline,
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: const Icon(Icons.timeline),
                label: Text(s.baselineStatus == BaselineStatus.completed
                    ? 'Measure Again'
                    : 'Measure Baseline'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
