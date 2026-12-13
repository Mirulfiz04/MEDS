import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/services/ble_sensor_service.dart';

void main() {
  bool match(String platform, String adv, [String? saved]) =>
      BleSensorService.isOurSensor(platform, adv, 'AA:BB', saved);

  test('matches by name or saved id only', () {
    expect(match('MEDS_ESP32', ''), isTrue);
    expect(match('', 'MEDS_ESP32'), isTrue);
    expect(match('', '', 'AA:BB'), isTrue);
    expect(match('SmartBulb', 'SmartBulb'), isFalse);
    expect(match('', '', 'CC:DD'), isFalse);
  });
}
