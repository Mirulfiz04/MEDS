// Pure helpers for the web emotion classifier, kept out of
// emotion_classifier_web.dart (browser-only imports) so they can be unit tested.

/// `assets/labels.txt` lines ("happy", or "3 happy") to display labels,
/// matching the mobile classifier's cleaning.
List<String> parseEmotionLabels(String raw) =>
    raw.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).map((l) {
      final parts = l.split(' ');
      var label = parts.length >= 2 && int.tryParse(parts.first) != null
          ? parts.sublist(1).join(' ').trim()
          : l;
      if (label.toLowerCase() == 'suprise') label = 'surprise';
      return label[0].toUpperCase() + label.substring(1).toLowerCase();
    }).toList();

/// The model ends in softmax; this only guards against NaN/negative values.
List<double> normaliseProbabilities(List<double> raw) {
  final v = raw.map((e) => e.isFinite && e > 0 ? e : 0.0).toList();
  final total = v.fold<double>(0, (a, b) => a + b);
  return total > 0 ? v.map((e) => e / total).toList() : const [];
}
