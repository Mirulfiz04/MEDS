// Replays scripted sensor JSON through the real parser and filter: no hardware needed.
// A new failure case is a new entry in test/fixtures/heart_rate_replay.json.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/sensor_reading.dart';
import 'package:meds_flutter_no_python/services/sensor_filter.dart';

void main() {
  final fixture = jsonDecode(
          File('test/fixtures/heart_rate_replay.json').readAsStringSync())
      as Map<String, dynamic>;

  for (final scenario in fixture['scenarios'] as List) {
    test(scenario['name'] as String, () {
      final filter = SensorFilter();
      late ProcessedSensorReading out;
      for (final frame in scenario['play'] as List) {
        out = filter.process(RawSensorReading.fromJson(
            fixture['frames'][frame] as Map<String, dynamic>));
      }

      expect({
        'hr': out.hr,
        'spo2': out.spo2,
        'quality': out.sensorQuality,
        'hrQuality': out.hrQuality,
      }, scenario['expect']);
    });
  }
}
