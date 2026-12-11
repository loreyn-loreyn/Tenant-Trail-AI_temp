import 'package:flutter/services.dart';

import 'category_suggester.dart';

const repairCategoryModelAsset = 'assets/ai/repair_category_model.json';

Future<CategorySuggester>? _model;

Future<CategorySuggester> loadCategoryModel() => _model ??= _load();

Future<CategorySuggester> _load() async {
  try {
    return CategorySuggester.fromJson(
      await rootBundle.loadString(repairCategoryModelAsset),
    );
  } catch (_) {
    _model = null;
    rethrow;
  }
}
