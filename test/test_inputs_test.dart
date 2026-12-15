import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/services/sensor_filter.dart';
import 'package:meds_flutter_no_python/services/test_inputs.dart';

// Test-only input injection (#10, #11, #12).
void main() {
  test('off without the define, and never on in a release build', () {
    // `flutter test` passes no MEDS_TEST_INPUTS, so everything is off.
    expect(testInputsOn, isFalse);
    expect(nextTestFace(), isNull);
    expect(ScriptedSensorService.fromDefine, isNull);
  });

  test('scripted heart rate goes through the real filter; a status word is a frame', () async {
    final s = ScriptedSensorService('70,72,no_finger');
    final f = SensorFilter();
    final a = f.process(await s.fetchReading());
    expect(a.hr, 70);
    expect(a.sensorQuality, 'GOOD');
    f.process(await s.fetchReading());
    final c = f.process(await s.fetchReading());
    expect(c.sensorQuality, 'NO FINGER');
    // The last step repeats.
    expect((await s.fetchReading()).status, 'no_finger');
  });
}
