/// The one set of stress levels, for user and admin screens alike.
/// [share] is the part (0..1) of face readings that are Angry, Fear, Sad or
/// Disgust. AI estimates are shown as context and never set a level.
String stressLevelOf(double share) => share < 0.25
    ? 'Low'
    : share < 0.5
        ? 'Moderate'
        : 'Elevated';

/// The same level from the 1–5 index behind the Home and Insights trends.
String stressLevelOfIndex(double index) => stressLevelOf((index - 1) / 4);

/// Chart axis label at the index where each level starts; empty elsewhere.
String stressAxisLabel(int index) =>
    const {1: 'Low', 2: 'Mod', 3: 'Elev'}[index] ?? '';
