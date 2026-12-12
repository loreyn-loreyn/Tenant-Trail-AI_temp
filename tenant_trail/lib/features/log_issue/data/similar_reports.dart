import 'dart:math' as math;

import '../../../backend/models/enums.dart';
import '../../../backend/models/issue.dart';
import '../../../backend/repositories/issue_repository.dart';
import 'repair_text_signals.dart';

final _words = RegExp(r'[a-z]+');
const _stopWords = {
  'a',
  'an',
  'and',
  'are',
  'at',
  'been',
  'by',
  'for',
  'from',
  'has',
  'have',
  'i',
  'in',
  'is',
  'it',
  'keep',
  'keeps',
  'my',
  'of',
  'on',
  'our',
  'please',
  'the',
  'to',
  'under',
  'was',
  'when',
  'with',
  'yung',
  'ang',
  'ng',
  'sa',
  'may',
};
const _normalized = {
  'cr': 'bathroom',
  'banyo': 'bathroom',
  'kusina': 'kitchen',
  'sala': 'livingroom',
  'kwarto': 'bedroom',
  'burst': 'leak',
  'dripping': 'leak',
  'drips': 'leak',
  'leaking': 'leak',
  'leaked': 'leak',
  'leaks': 'leak',
  'pipes': 'pipe',
  'pooling': 'leak',
  'puddle': 'leak',
  'puddles': 'leak',
  'seeping': 'leak',
  'tumutulo': 'leak',
  'faucets': 'tap',
  'faucet': 'tap',
  'outlet': 'socket',
  'outlets': 'socket',
  'sockets': 'socket',
  'clogged': 'clog',
  'clogging': 'clog',
  'blocked': 'clog',
  'blockage': 'clog',
  'barado': 'clog',
  'lababo': 'sink',
};

Map<String, int> _termCounts(String text) {
  final drainsBackUp = repairCategoryClues(text).contains('Plumbing');
  final terms = <String, int>{};
  final normalized = normalizeRepairText(text).replaceAll(
    RegExp(r'\bliving[\s-]+room\b'),
    'livingroom',
  );
  for (final match in _words.allMatches(normalized)) {
    final word = match[0]!;
    if (_stopWords.contains(word)) continue;
    final term = word == 'pooling' && drainsBackUp
        ? 'clog'
        : _normalized[word] ?? word;
    terms.update(term, (n) => n + 1, ifAbsent: () => 1);
  }
  return terms;
}

List<Issue> rankSimilarReports({
  required String description,
  required String unitId,
  required Iterable<Issue> reports,
}) {
  final query = _termCounts(description);
  if (query.length < 2) return const [];
  final documents = {
    for (final issue in reports)
      if (issue.unitId == unitId &&
          !issue.isDraft &&
          issue.status != IssueStatus.resolved &&
          issue.status != IssueStatus.declined)
        issue: _termCounts(
          issue.description.trim().isEmpty ? issue.title : issue.description,
        ),
  };
  final frequency = <String, int>{};
  for (final document in documents.values) {
    for (final word in document.keys) {
      frequency.update(word, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  double weight(String word, int count) =>
      (1 + math.log(count)) *
      (1 + math.log((documents.length + 1) / ((frequency[word] ?? 0) + 1)));
  double norm(Map<String, int> terms) => math.sqrt(
    terms.entries.fold<double>(0, (sum, term) {
      final value = weight(term.key, term.value);
      return sum + value * value;
    }),
  );

  final queryNorm = norm(query);
  const roomNames = {
    'kitchen', 'bathroom', 'bedroom', 'livingroom', 'laundry', 'balcony', 'hallway',
  };
  final queryRooms = query.keys.where(roomNames.contains).toSet();
  final matches = <({Issue issue, double score})>[];
  for (final entry in documents.entries) {
    final document = entry.value;
    final candidateRooms = document.keys.where(roomNames.contains);
    if (queryRooms.isNotEmpty && candidateRooms.isNotEmpty &&
        !candidateRooms.any(queryRooms.contains)) {
      continue;
    }
    final distinctDrainageSymptoms =
        (query.containsKey('clog') &&
            !query.containsKey('leak') &&
            document.containsKey('leak') &&
            !document.containsKey('clog')) ||
        (query.containsKey('leak') &&
            !query.containsKey('clog') &&
            document.containsKey('clog') &&
            !document.containsKey('leak'));
    if (distinctDrainageSymptoms) continue;
    final shared = query.keys.where(entry.value.containsKey).toList();
    if (shared.length < 2) continue;
    final dot = shared.fold<double>(
      0,
      (sum, word) =>
          sum + weight(word, query[word]!) * weight(word, entry.value[word]!),
    );
    final score = dot / (queryNorm * norm(entry.value));
    if (score >= 0.28) matches.add((issue: entry.key, score: score));
  }
  matches.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore == 0
        ? b.issue.createdAt.compareTo(a.issue.createdAt)
        : byScore;
  });
  return [for (final match in matches.take(3)) match.issue];
}

Future<List<Issue>> findSimilarOpenReports(
  IssueRepository repository, {
  required String unitId,
  required String description,
}) async {
  // Use the already authorized timeline and bound searches on large accounts.
  const pageSize = 25;
  final reports = <String, Issue>{};
  for (var page = 0; page < 4; page++) {
    final batch = await repository.listTimelineIssues(
      page: page,
      pageSize: pageSize,
    );
    for (final issue in batch) {
      if (issue.unitId == unitId) reports[issue.id] = issue;
    }
    if (batch.length < pageSize) break;
  }
  return rankSimilarReports(
    description: description,
    unitId: unitId,
    reports: reports.values,
  );
}
