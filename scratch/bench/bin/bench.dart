// Throwaway: times the REAL lib/ Dart code and dumps inputs+outputs as the oracle.
import 'dart:io';
import '../../../lib/models/sensor_reading.dart';
import '../../../lib/models/emotion_reading.dart';
import '../../../lib/models/detection_session.dart';
import '../../../lib/models/insights_data.dart';
import '../../../lib/services/sensor_filter.dart';
import '../../../lib/services/insights_calculator.dart';

int seed = 12345;
int rnd(int n) { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return (seed >> 8) % n; }

void main(List<String> a) {
  final outDir = a.isEmpty ? '.' : a[0];
  const n = 200000;
  // ---- sensor stream ----
  final raws = <RawSensorReading>[];
  int base = 72;
  for (var i = 0; i < n; i++) {
    if (rnd(50) == 0) base = 55 + rnd(50);
    int hr = base + rnd(7) - 3;
    int valid = 1;
    final r = rnd(100);
    if (r < 5) { hr = 0; valid = 0; }
    else if (r < 8) { hr = hr * 2; }
    else if (r < 10) { hr = rnd(200); }
    final ir = 50000 + rnd(3000) + (rnd(40) == 0 ? 30000 : 0);
    final red = 40000 + rnd(2000) + (rnd(60) == 0 ? 20000 : 0);
    final noFinger = rnd(80) == 0;
    raws.add(RawSensorReading(
      hr: hr, hrValid: valid, spo2: 80 + rnd(21), spo2Valid: rnd(10) < 9 ? 1 : 0,
      ir: noFinger ? 0 : ir, red: noFinger ? 0 : red,
      algoHr: rnd(4) == 0 ? 0 : base + rnd(9) - 4, instantHr: rnd(3) == 0 ? 0 : base + rnd(15) - 7,
      rateCount: rnd(5), status: noFinger ? 'no_finger' : 'measuring'));
  }
  final sIn = StringBuffer();
  for (final r in raws) {
    sIn.writeln('${r.hr},${r.hrValid},${r.spo2},${r.spo2Valid},${r.ir},${r.red},${r.algoHr},${r.instantHr},${r.rateCount},${r.status}');
  }
  File('$outDir/sensor_in.csv').writeAsStringSync(sIn.toString());
  for (var rep = 0; rep < 3; rep++) { // warm JIT, then time
    final f = SensorFilter();
    final sw = Stopwatch()..start();
    var sink = 0;
    for (final r in raws) { sink += f.process(r).hr; }
    sw.stop();
    print('dart SensorFilter rep$rep: ${raws.length} readings in ${sw.elapsedMicroseconds / 1000} ms '
        '(${sw.elapsedMicroseconds / raws.length} us/reading) sink=$sink');
  }
  final f = SensorFilter();
  final sOut = StringBuffer();
  for (final r in raws) {
    final p = f.process(r);
    sOut.writeln('${p.hr},${p.spo2},${p.sensorQuality},${p.hrSource},${p.hrQuality},${p.sourceHr},${p.fixedHr}');
  }
  File('$outDir/sensor_dart_out.csv').writeAsStringSync(sOut.toString());

  // ---- insights: 20k readings, 400 sessions over ~60 days ----
  const emos = ['Angry','Disgust','Fear','Happy','Sad','Surprise','Neutral'];
  final start0 = DateTime(2026, 1, 1, 8);
  final sessions = <DetectionSession>[];
  final readings = <EmotionReading>[];
  final iIn = StringBuffer();
  for (var s = 0; s < 400; s++) {
    final st = start0.add(Duration(hours: rnd(24 * 59), minutes: rnd(60)));
    sessions.add(DetectionSession(sessionId: 's$s', userId: 'u', startTime: st, status: rnd(10) == 0 ? 'active' : 'completed'));
    iIn.writeln('S,s$s,${st.millisecondsSinceEpoch},${sessions.last.status}');
    for (var k = 0; k < 50; k++) {
      final id = s * 50 + k;
      final e = emos[rnd(7)]; final c = (rnd(1000) / 10); final hr = rnd(8) == 0 ? 0 : 55 + rnd(50);
      final q = ['GOOD','HOLDING HR','BAD SIGNAL','NO FINGER'][rnd(4)];
      readings.add(EmotionReading(id: id, createdAt: st, emotion: e, confidence: c, hr: hr, spo2: 97, sensorQuality: q, sessionId: 's$s'));
      iIn.writeln('R,s$s,$e,$c,$hr,$q');
    }
  }
  final start = start0, end = start0.add(const Duration(days: 60));
  final prevStart = start.subtract(const Duration(days: 60)), prevEnd = start;
  iIn.writeln('W,${start.millisecondsSinceEpoch},${end.millisecondsSinceEpoch},${prevStart.millisecondsSinceEpoch},${prevEnd.millisecondsSinceEpoch}');
  File('$outDir/insights_in.csv').writeAsStringSync(iIn.toString());
  InsightsData? d;
  for (var rep = 0; rep < 5; rep++) {
    final sw = Stopwatch()..start();
    d = InsightsCalculator.compute(sessions: sessions, readings: readings, start: start, end: end, prevStart: prevStart, prevEnd: prevEnd);
    sw.stop();
    print('dart InsightsCalculator rep$rep: ${readings.length} readings in ${sw.elapsedMicroseconds / 1000} ms');
  }
  final dist = d!.distribution.map((e) => '${e.emotion}:${e.count}').join(' ');
  File('$outDir/insights_dart_out.txt').writeAsStringSync(
      '${d.validSessions} ${d.totalValidDetections} ${d.avgBpm} ${d.bpmDeltaPct} ${d.stressIndicator} ${d.stressDeltaPct} ${d.dominantEmotion} $dist\n');
}
