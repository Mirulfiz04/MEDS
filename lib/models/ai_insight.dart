/// An AI-generated emotional-wellness insight for one user, built from their
/// emotion + heart-rate readings by [AiService].
class AiInsight {
  /// A short, warm summary of how the user has been feeling.
  final String emotionalSummary;

  /// Overall stress level: Low | Moderate | Elevated | High.
  final String stressLevel;

  /// How the user's emotional / physiological state appears to be changing.
  final String trendAnalysis;

  /// The one thing to try, shown up front.
  final String suggestion;

  /// Other short tips.
  final List<String> recommendations;

  const AiInsight({
    required this.emotionalSummary,
    required this.stressLevel,
    required this.trendAnalysis,
    required this.recommendations,
    this.suggestion = '',
  });

  /// The tips other than [suggestion].
  List<String> get moreTips =>
      recommendations.where((r) => r != suggestion).toList();

  /// [suggestion] first, then the rest.
  List<String> get allTips =>
      [if (suggestion.isNotEmpty) suggestion, ...moreTips];

  factory AiInsight.fromJson(Map<String, dynamic> json) {
    final tips = (json['recommendations'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    return AiInsight(
      emotionalSummary: json['emotionalSummary'] as String? ?? '',
      stressLevel: json['stressLevel'] as String? ?? 'Moderate',
      trendAnalysis: json['trendAnalysis'] as String? ?? '',
      // Insights stored before `suggestion` existed lead with their first tip.
      suggestion:
          json['suggestion'] as String? ?? (tips.isEmpty ? '' : tips.first),
      recommendations: tips,
    );
  }

  Map<String, dynamic> toJson() => {
        'emotionalSummary': emotionalSummary,
        'stressLevel': stressLevel,
        'trendAnalysis': trendAnalysis,
        'suggestion': suggestion,
        'recommendations': recommendations,
      };
}
