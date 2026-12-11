import '../models/repair_issue.dart';
import 'repair_text_signals.dart';

final _immediateHazard = RegExp(
  r'\b(spark(?:s|ed|ing)?|burning smell|smells? burnt|amoy sunog|smoke(?! (alarm|detector))|gas leak|flood\w*|electrical shock|ceiling (is )?collaps\w*|exposed (live )?wir\w*)\b',
);
final _lossOfService = RegExp(
  r'\b(no (water|power|electricity)|walang (tubig|kuryente)|(won.t|will not) (flush|close|lock|drain)|blocked drain|baradong (lababo|inidoro))\b',
);
final _cosmetic = RegExp(
  r'\b(cosmetic|paint scuff\w*|small scratch\w*|chipped paint)\b',
);
final _negatedHazard = RegExp(
  r'\b(no|not|never|without)\s+(?:sign of\s+)?(sparks?|sparking|smoke|flood\w*|burning smell|gas leak)\b',
);

typedef UrgencySuggestion = ({IssueUrgencyChoice level, String cue});

UrgencySuggestion? repairUrgencySuggestion(String description) {
  final text = normalizeRepairText(description).replaceAll(_negatedHazard, '');
  if (_immediateHazard.firstMatch(text) case final match?) {
    return (level: IssueUrgencyChoice.high, cue: match[0]!);
  }
  if (_lossOfService.firstMatch(text) case final match?) {
    return (level: IssueUrgencyChoice.mid, cue: match[0]!);
  }
  if (_cosmetic.firstMatch(text) case final match?) {
    return (level: IssueUrgencyChoice.low, cue: match[0]!);
  }
  return null;
}
