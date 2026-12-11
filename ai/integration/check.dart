import 'dart:convert';
import 'dart:io';

import 'category_suggester.dart';

void main() {
  String read(String path) =>
      File.fromUri(Platform.script.resolve('../artifacts/$path'))
          .readAsStringSync();

  final model = CategorySuggester.fromJson(read('model.json'));
  final result = jsonDecode(read('results.json')) as Map<String, dynamic>;
  final rows = result['predictions'] as List;
  for (final row in rows.cast<Map<String, dynamic>>()) {
    final text = row['description'] as String;
    final expected = row['suggestion'];
    final actual = model.suggest(text);
    if (actual != expected) {
      throw StateError(
        'Python and Dart disagree for "$text": $expected vs $actual.',
      );
    }
  }
  if (model.suggest('') != null || model.suggest('!?') != null) {
    throw StateError('Empty and punctuation-only inputs must defer.');
  }
  stdout.writeln(
    'Dart matched Python on ${rows.length} reports and deferred on blank inputs.',
  );
}
