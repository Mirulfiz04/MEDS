/// Heart-rate change from the resting baseline that counts as a change at all.
/// Hand-picked, not validated. Shared with EmotionFusion.
const alertDelta = 5, relaxedDelta = -4;

/// What the pulse alone can say: how worked up the body is, never an emotion.
/// '—' without a heart rate or a resting baseline to compare it with.
String bodyState(int bpm, int? baselineBpm) {
  if (bpm <= 0 || (baselineBpm ?? 0) <= 0) return '—';
  final delta = bpm - baselineBpm!;
  if (delta >= alertDelta) return 'Alert';
  return delta <= relaxedDelta ? 'Relaxed' : 'Calm';
}
