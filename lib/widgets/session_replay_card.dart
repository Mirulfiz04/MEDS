import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/emotion_reading.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Position of [t] along the session, 0..1.
double _fraction(DateTime t, DateTime start, DateTime end) {
  final span = end.difference(start).inMicroseconds;
  if (span <= 0) return 0;
  return (t.difference(start).inMicroseconds / span).clamp(0.0, 1.0);
}

/// Index of the reading closest in time to [fraction] (0..1) of the session.
int nearestReadingIndex(List<EmotionReading> readings, DateTime start,
    DateTime end, double fraction) {
  var best = 0;
  var bestDist = double.infinity;
  for (var i = 0; i < readings.length; i++) {
    final d = (_fraction(readings[i].createdAt, start, end) - fraction).abs();
    if (d < bestDist) {
      best = i;
      bestDist = d;
    }
  }
  return best;
}

/// Replay of a finished session from its saved readings: a strip coloured by
/// emotion over the session length, a slider that snaps to the nearest
/// reading, and that reading's details.
class SessionReplayCard extends StatefulWidget {
  final List<EmotionReading> readings;
  final DateTime start;
  final DateTime? end;

  const SessionReplayCard(
      {super.key, required this.readings, required this.start, this.end});

  @override
  State<SessionReplayCard> createState() => _SessionReplayCardState();
}

class _SessionReplayCardState extends State<SessionReplayCard> {
  int _index = 0;

  late List<EmotionReading> _rs;
  late DateTime _from, _to;

  void _derive() {
    _rs = [...widget.readings]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    _from = widget.start;
    _to = widget.end ?? widget.start;
    if (_rs.isNotEmpty) {
      if (_rs.first.createdAt.isBefore(_from)) _from = _rs.first.createdAt;
      if (_rs.last.createdAt.isAfter(_to)) _to = _rs.last.createdAt;
    }
    if (_index >= _rs.length) _index = _rs.isEmpty ? 0 : _rs.length - 1;
  }

  @override
  void initState() {
    super.initState();
    _derive();
  }

  @override
  void didUpdateWidget(SessionReplayCard old) {
    super.didUpdateWidget(old);
    _derive();
  }

  double _pos(int i) => _fraction(_rs[i].createdAt, _from, _to);

  void _seek(double fraction) =>
      setState(() => _index = nearestReadingIndex(_rs, _from, _to, fraction));

  @override
  Widget build(BuildContext context) {
    final muted = MedsColors.mutedOf(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.history_toggle_off, color: MedsColors.accent, size: 18),
            SizedBox(width: 8),
            Text('Session Replay',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ]),
          const SizedBox(height: 12),
          if (_rs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                  child: Text('No readings to replay',
                      style: TextStyle(color: muted))),
            )
          else ...[
            // Inset by the slider thumb's radius so the marker lines up with it.
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _strip()),
            if (_rs.length > 1)
              SliderTheme(
                data: SliderTheme.of(context)
                    .copyWith(overlayShape: SliderComponentShape.noOverlay),
                child: Slider(
                  value: _pos(_index),
                  onChanged: _seek,
                  activeColor: MedsColors.accent,
                ),
              )
            else
              const SizedBox(height: 12),
            const SizedBox(height: 8),
            _details(context, _rs[_index]),
          ],
        ],
      ),
    );
  }

  Widget _strip() {
    return LayoutBuilder(builder: (context, c) {
      return GestureDetector(
        key: const Key('replay_strip'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) =>
            _seek((d.localPosition.dx / c.maxWidth).clamp(0.0, 1.0)),
        child: SizedBox(
          height: 28,
          width: double.infinity,
          child: CustomPaint(
            painter: _StripPainter(
              colors: [for (final r in _rs) MedsColors.emotion(r.emotion)],
              positions: [for (var i = 0; i < _rs.length; i++) _pos(i)],
              selected: _pos(_index),
              marker: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      );
    });
  }

  Widget _details(BuildContext context, EmotionReading r) {
    final muted = MedsColors.mutedOf(context);
    final secs = r.createdAt.difference(widget.start).inSeconds.clamp(0, 1 << 30);
    final time = '${DateFormat('h:mm:ss a').format(r.createdAt.toLocal())}'
        ' · ${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')} in';
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Expanded(
                child:
                    Text(label, style: TextStyle(color: muted, fontSize: 13))),
            Text(value,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        r.hasEmotion
            ? '${MedsColors.emoji(r.emotion)} ${r.emotion}'
            : 'No emotion measured',
        style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: MedsColors.emotion(r.emotion)),
      ),
      row('Time', time),
      row('Confidence', '${r.confidence.round()}%'),
      row('Heart rate', r.hasUsableHr ? '${r.hr} BPM' : 'Not available'),
      row('Sensor quality', r.sensorQuality),
    ]);
  }
}

class _StripPainter extends CustomPainter {
  final List<Color> colors;
  final List<double> positions;
  final double selected;
  final Color marker;

  _StripPainter({
    required this.colors,
    required this.positions,
    required this.selected,
    required this.marker,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)));
    // Each reading owns the stretch up to the midpoint of its neighbours.
    for (var i = 0; i < colors.length; i++) {
      final left = i == 0 ? 0.0 : (positions[i - 1] + positions[i]) / 2;
      final right =
          i == colors.length - 1 ? 1.0 : (positions[i] + positions[i + 1]) / 2;
      canvas.drawRect(
          Rect.fromLTRB(left * size.width, 0, right * size.width, size.height),
          Paint()..color = colors[i]);
    }
    final x = (selected * size.width).clamp(1.5, size.width - 1.5);
    canvas.drawRect(
        Rect.fromCenter(
            center: Offset(x, size.height / 2), width: 3, height: size.height),
        Paint()..color = marker);
  }

  @override
  bool shouldRepaint(_StripPainter o) => true;
}
