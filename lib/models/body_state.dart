/// What the pulse alone can say: how worked up the body is, never an emotion.
/// '—' when there is no heart rate.
// shortcut: fixed margins (baseline + 15 as in LiveInsightRules; 65 / 90 with no
// baseline), replace with the research note's thresholds when it arrives.
String bodyState(int bpm, int? baselineBpm) {
  if (bpm <= 0) return '—';
  final base = (baselineBpm ?? 0) > 0 ? baselineBpm! : null;
  if (bpm >= (base != null ? base + 15 : 90)) return 'Alert';
  return bpm <= (base ?? 65) ? 'Relaxed' : 'Calm';
}
