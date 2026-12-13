class EmotionReading {
  final int id;
  final DateTime createdAt;
  final String emotion;
  final double confidence;
  final int hr;
  final int spo2;
  final String sensorQuality;
  final String? userId;
  final String? sessionId;

  /// Saved and shown when no emotion was measured (heart rate only).
  static const noEmotion = '—';

  /// False for such readings: leave them out of every emotion share.
  bool get hasEmotion => emotion != noEmotion;

  const EmotionReading({
    required this.id,
    required this.createdAt,
    required this.emotion,
    required this.confidence,
    required this.hr,
    required this.spo2,
    required this.sensorQuality,
    this.userId,
    this.sessionId,
  });

  /// The one rule for whether a stored heart rate is a real measurement.
  bool get hasUsableHr => hr > 0 && _hrQualities.contains(sensorQuality);

  static const _hrQualities = {'GOOD', 'HOLDING HR'};

  /// What to save: values left over from an earlier reading become 0.
  static ({int hr, int spo2}) storable(int hr, int spo2, String quality) => (
        hr: _hrQualities.contains(quality) ? hr : 0,
        spo2: quality == 'DISCONNECTED' || quality == 'NO FINGER' ? 0 : spo2,
      );

  factory EmotionReading.fromJson(Map<String, dynamic> json) {
    return EmotionReading(
      id: json['id'] as int,
      createdAt: DateTime.parse(json['created_at'] as String),
      emotion: json['emotion'] as String? ?? noEmotion,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
      hr: json['hr'] as int? ?? 0,
      spo2: json['spo2'] as int? ?? 0,
      sensorQuality: json['sensor_quality'] as String? ?? 'WAITING',
      userId: json['user_id'] as String?,
      sessionId: json['session_id'] as String?,
    );
  }
}
