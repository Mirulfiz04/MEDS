import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/sensor_reading.dart';
import 'package:meds_flutter_no_python/services/sensor_filter.dart';

/// A frame with healthy-looking numbers: the firmware can leave old values in
/// frames whose status says there is no usable reading.
RawSensorReading frame(String status, {int hr = 72, int spo2 = 98}) =>
    RawSensorReading.fromJson({
      'status': status,
      'hr': hr,
      'hr_valid': 1,
      'spo2': spo2,
      'spo2_valid': 1,
      'ir': 100000,
      'red': 95000,
    });

void main() {
  const expected = {
    'no_finger': 'NO FINGER',
    'waiting_finger': 'NO FINGER',
    'finger_lost_calibration': 'NO FINGER',
    'saturated': 'BAD SIGNAL',
    'sensor_error': 'BAD SIGNAL',
  };

  expected.forEach((status, quality) {
    test('$status shows $quality and takes no new values', () {
      final filter = SensorFilter();

      final first = filter.process(frame(status));
      expect(first.sensorQuality, quality);
      expect(first.hr, 0);
      expect(first.spo2, 0);

      filter.process(frame('measuring'));
      final after = filter.process(frame(status, hr: 80, spo2: 90));
      expect(after.sensorQuality, quality);
      expect(after.hr, 72);
      expect(after.spo2, 98);
    });
  });
}
