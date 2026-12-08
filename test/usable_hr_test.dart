import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/emotion_reading.dart';
import 'package:meds_flutter_no_python/models/session_summary.dart';
import 'package:meds_flutter_no_python/models/detection_session.dart';

EmotionReading reading(int hr, String quality) => EmotionReading.fromJson({
      'id': 1,
      'created_at': '2026-01-01T00:00:00Z',
      'emotion': 'Neutral',
      'confidence': 90,
      'hr': hr,
      'sensor_quality': quality,
    });

void main() {
  test('only a good or held heart rate counts', () {
    expect(reading(70, 'GOOD').hasUsableHr, isTrue);
    expect(reading(70, 'HOLDING HR').hasUsableHr, isTrue);
    expect(reading(70, 'DISCONNECTED').hasUsableHr, isFalse);
    expect(reading(70, 'NO FINGER').hasUsableHr, isFalse);
    expect(reading(0, 'GOOD').hasUsableHr, isFalse);
  });

  test('stale values are saved as zero', () {
    expect(EmotionReading.storable(70, 98, 'GOOD'), (hr: 70, spo2: 98));
    expect(EmotionReading.storable(70, 98, 'BAD SIGNAL'), (hr: 0, spo2: 98));
    expect(EmotionReading.storable(70, 98, 'DISCONNECTED'), (hr: 0, spo2: 0));
    expect(EmotionReading.storable(70, 98, 'NO FINGER'), (hr: 0, spo2: 0));
  });
}
