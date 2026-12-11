import 'dart:convert';

import 'repair_text_signals.dart';

/// Repair vocabulary backed by the fitted Naive Bayes model.
class CategorySuggester {
  CategorySuggester._(
    this._labels,
    this._stopWords,
    this._logPrior,
    this._logLikelihood,
    this._minimumTerms,
    this._minimumMargin,
  );

  factory CategorySuggester.fromJson(String json) {
    final model = jsonDecode(json) as Map<String, dynamic>;
    if (model['version'] != 1) {
      throw const FormatException('Unsupported category model version.');
    }
    List<double> doubles(Object? value) =>
        (value as List).map((entry) => (entry as num).toDouble()).toList();

    final policy = model['policy'] as Map<String, dynamic>;
    return CategorySuggester._(
      List<String>.from(model['labels'] as List),
      Set<String>.from(model['stop_words'] as List),
      doubles(model['log_prior']),
      (model['log_likelihood'] as Map<String, dynamic>).map(
        (word, value) => MapEntry(word, doubles(value)),
      ),
      policy['minimum_terms'] as int,
      (policy['minimum_margin'] as num).toDouble(),
    );
  }

  static final _token = RegExp(r'[a-z]+');
  final List<String> _labels;
  final Set<String> _stopWords;
  final List<double> _logPrior;
  final Map<String, List<double>> _logLikelihood;
  final int _minimumTerms;
  final double _minimumMargin;

  /// Returns null when the form should leave category selection to the user.
  String? suggest(String description) {
    final clues = repairCategoryClues(description);
    if (clues.isNotEmpty) return clues.length == 1 ? clues.single : null;

    final counts = <String, int>{};
    for (final match in _token.allMatches(normalizeRepairText(description))) {
      final word = match[0]!;
      if (!_stopWords.contains(word) && _logLikelihood.containsKey(word)) {
        counts.update(word, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    if (counts.length < _minimumTerms) return null;

    final scores = [..._logPrior];
    for (final entry in counts.entries) {
      final likelihoods = _logLikelihood[entry.key]!;
      for (var index = 0; index < scores.length; index++) {
        scores[index] += likelihoods[index] * entry.value;
      }
    }
    final order = List<int>.generate(scores.length, (index) => index);
    order.sort((a, b) {
      final scoreOrder = scores[b].compareTo(scores[a]);
      return scoreOrder == 0 ? a.compareTo(b) : scoreOrder;
    });
    final best = order[0];
    if (scores[best] - scores[order[1]] < _minimumMargin) return null;
    return _labels[best];
  }
}
