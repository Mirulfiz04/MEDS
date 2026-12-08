import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/sensor_reading.dart';
import 'package:meds_flutter_no_python/services/sensor_filter.dart';

RawSensorReading frame(int hr,
        {int hrValid = 1, int algoHr = 0, int ir = 100000, int red = 95000, String status = 'measuring'}) =>
    RawSensorReading.fromJson({
      'status': status,
      'hr': hr,
      'hr_valid': hrValid,
      'spo2': 98,
      'spo2_valid': 1,
      'ir': ir,
      'red': red,
      'algo_hr': algoHr,
    });

ProcessedSensorReading play(SensorFilter filter, RawSensorReading raw, int times) {
  late ProcessedSensorReading out;
  for (var i = 0; i < times; i++) {
    out = filter.process(raw);
  }
  return out;
}

void main() {
  test('a high heart rate from the start is shown once it holds', () {
    final filter = SensorFilter();
    expect(play(filter, frame(135), 4).hr, 0);
    final out = play(filter, frame(135), 1);
    expect(out.hr, 135);
    expect(out.sensorQuality, 'GOOD');
  });

  test('a high backup reading is not halved without history', () {
    expect(play(SensorFilter(), frame(0, hrValid: 0, algoHr: 130), 5).hr, 130);
  });

  test('a rise past 120 is followed, not dropped', () {
    final filter = SensorFilter();
    play(filter, frame(110), 5);
    expect(play(filter, frame(124), 10).hr, 124);
  });

  test('a lasting change is believed after a few readings', () {
    final filter = SensorFilter();
    play(filter, frame(72), 5);
    expect(play(filter, frame(100), 4).hr, 72);
    expect(play(filter, frame(100), 1).hr, 100);
  });

  test('a new pulse after lifting the finger is not halved onto the old one', () {
    final filter = SensorFilter();
    play(filter, frame(70), 5);
    filter.process(frame(0, hrValid: 0, status: 'no_finger'));
    expect(play(filter, frame(140), 5).hr, 140);
  });

  test('a source with only BPM is accepted', () {
    expect(play(SensorFilter(), frame(72, ir: 0, red: 0), 1).hr, 72);
  });

  test('no light and no valid main reading is still rejected', () {
    final raw = frame(0, hrValid: 0, algoHr: 80, ir: 0, red: 0);
    expect(play(SensorFilter(), raw, 6).hr, 0);
  });
}
