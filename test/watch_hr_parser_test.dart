import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/sensor_reading.dart';
import 'package:meds_flutter_no_python/services/sensor_filter.dart';
import 'package:meds_flutter_no_python/services/watch_hr_service.dart';

void main() {
  test('8-bit heart rate', () {
    final m = parseHrMeasurement([0x00, 72])!;
    expect(m.bpm, 72);
    expect(m.contact, isNull);
    expect(m.rrMs, isEmpty);
  });

  test('16-bit heart rate', () {
    expect(parseHrMeasurement([0x01, 0x2C, 0x01])!.bpm, 300);
  });

  test('contact bits', () {
    expect(parseHrMeasurement([0x06, 70])!.contact, isTrue);
    expect(parseHrMeasurement([0x04, 70])!.contact, isFalse);
  });

  test('RR intervals, with and without energy expended', () {
    // 1024 units = 1000 ms, 512 units = 500 ms.
    final m = parseHrMeasurement([0x10, 60, 0x00, 0x04, 0x00, 0x02])!;
    expect(m.rrMs, [1000, 500]);
    final e = parseHrMeasurement([0x18, 60, 0xFF, 0x00, 0x00, 0x04])!;
    expect(e.rrMs, [1000]);
  });

  test('malformed frames return null', () {
    expect(parseHrMeasurement([]), isNull);
    expect(parseHrMeasurement([0x01, 0x40]), isNull);
  });

  test('watch readings pass SensorFilter as GOOD, SpO2 unavailable', () {
    final filter = SensorFilter();
    final out = filter.process(watchToRawReading(parseHrMeasurement([0x06, 72])!));
    expect(out.hr, 72);
    expect(out.sensorQuality, 'GOOD');
    expect(out.spo2, 0);
    final off = filter.process(watchToRawReading(parseHrMeasurement([0x04, 0])!));
    expect(off.sensorQuality, 'NO FINGER');
  });

  // Not watch-specific: every ESP32 firmware status (PROTOCOL.md §5.1).
  test('ESP32 firmware statuses map to NO FINGER / BAD SIGNAL', () {
    String q(String status) => SensorFilter()
        .process(RawSensorReading(
            hr: 72, hrValid: 1, spo2: 98, spo2Valid: 1, ir: 1, red: 1,
            algoHr: 0, instantHr: 0, rateCount: 0, status: status))
        .sensorQuality;
    for (final s in ['no_finger', 'waiting_finger', 'finger_lost_calibration']) {
      expect(q(s), 'NO FINGER', reason: s);
    }
    for (final s in ['saturated', 'sensor_error']) {
      expect(q(s), 'BAD SIGNAL', reason: s);
    }
    expect(q('measuring'), 'GOOD');
  });
}
