const _textVariants = {
  'à': 'a',
  'á': 'a',
  'è': 'e',
  'é': 'e',
  'ì': 'i',
  'í': 'i',
  'ò': 'o',
  'ó': 'o',
  'ù': 'u',
  'ú': 'u',
  '’': "'",
};
final _variantPattern = RegExp('[${_textVariants.keys.join()}]');

String normalizeRepairText(String description) => description
    .toLowerCase()
    .replaceAllMapped(_variantPattern, (match) => _textVariants[match[0]]!);

final _categoryCues = <String, RegExp>{
  'Structural Damage': RegExp(
    r'\b(door\s*(knobs?|handles?|locks?)|locksets?|hinges?|latches?|deadbolts?|door frames?|doors? (won.t|will not) (open|close|lock)|broken window|window frames?|railings?|handrails?|floorboards?|floor (flex\w*|buckl\w*|sag\w*)|loose tiles?|sagging ceiling|bowing ceiling|cracked (wall|ceiling|concrete|tile)|cracks? (in|across) (the )?(wall|ceiling|floor)|bitak|nabiyak)\b',
  ),
  'Electrical': RegExp(
    r'\b(circuit breakers?|breakers? trip\w*|tripp\w* breakers?|power outage|no (power|electricity)|exposed wir\w*|loose wir\w*|short circuit|wall outlets?|electrical outlets?|outlets? (is |are )?spark\w*|sockets?|light switches?|flicker\w* lights?|walang kuryente|kumukutitap)\b',
  ),
  'Appliances': RegExp(
    r'\b(fridge|refrigerators?|freezers?|washing machines?|washers?|dryers?|dishwashers?|microwaves?|ovens?|stoves?|burners?|air\s*con(?:ditioners?)?|air conditioning)\b',
  ),
  'Pest Control': RegExp(
    r'\b(cockroaches?|roach(?:es)?|rats?|rodents?|mice|mouse|termites?|ants?|bed\s*bugs?|wasp nest|mosquitoes?|ipis|daga|anay|langgam|surot)\b',
  ),
  'Cleaning and Sanitation': RegExp(
    r'\b(garbage|trash|rubbish|litter|unsanitary|feces|food waste|vomit|dirty (hallway|lobby|common area|restroom)|basura|marumi)\b',
  ),
};

final _fixture = RegExp(
  r'\b(sink|basin|drain|tub|shower|toilet|faucet|tap|pipe|hose|lababo|gripo|inidoro)\w*\b',
);
final _drainage = RegExp(
  r'\b(clog\w*|block\w*|back(?:s|ed|ing)? up|won.t (drain|flush|turn on|turn off)|not drain\w*|slow(?:ly)? drain\w*|drain\w* slow(?:ly)?|overflow\w*|low (water )?pressure|no water|flush handle|running toilet|toilet keeps running|barado|mahina|walang tubig)\b',
);
final _moisture = RegExp(
  r'\b(leak\w*|drip\w*|water|puddle\w*|pool\w*|seep\w*|tumutulo\w*|tagas|tubig)\b',
);
final _leakLocation = RegExp(
  r'\b(under(?:neath)? (the )?(?:(?:kitchen|bathroom|laundry|utility|vanity) )?(sink|basin|cabinet)|on (the )?floor|from (the )?(ceiling|roof|wall)|through (the )?(ceiling|roof|window|wall)|ceiling|roof|rain\w*|kisame|umuulan)\b',
);
final _escapingWater = RegExp(
  r'\b(leak\w*|drip\w*|seep\w*|tumutulo\w*|tagas)\b',
);
final _pooledSink = RegExp(r'\b(pool\w*|stand\w*|collect\w*|naiipon)\b');

/// Literal clues cover short reports and vocabulary missing from training.
Set<String> repairCategoryClues(String description) {
  final text = normalizeRepairText(description);
  final categories = {
    for (final entry in _categoryCues.entries)
      if (entry.value.hasMatch(text)) entry.key,
  };
  if (_moisture.hasMatch(text) && _leakLocation.hasMatch(text)) {
    categories.add('Water Leakage');
  } else if (_fixture.hasMatch(text)) {
    if (_drainage.hasMatch(text) || _pooledSink.hasMatch(text)) {
      categories.add('Plumbing');
    } else if (_escapingWater.hasMatch(text)) {
      categories.add('Water Leakage');
    }
  }
  return categories;
}
