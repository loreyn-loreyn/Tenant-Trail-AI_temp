"""Evaluate the actual category suggester and asset from a patched Flutter checkout."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from experiment import MANUAL, TOKEN, load_splits, rank


def load_holdout(path, labels):
    pairs = json.loads(path.read_text(encoding="utf-8-sig"))
    if not isinstance(pairs, list) or not pairs:
        raise ValueError("Expected a nonempty list of [label, description] pairs")
    def normalized(text):
        return " ".join(TOKEN.findall(text.lower()))
    seen = {normalized(text) for split in load_splits().values() for _, text in split}
    rows = []
    for pair in pairs:
        if not isinstance(pair, list) or len(pair) != 2:
            raise ValueError("Expected [label, description]")
        label, description = pair
        if label not in labels or not isinstance(description, str) or not description.strip():
            raise ValueError("Unknown label or empty description in holdout")
        key = normalized(description)
        if key in seen:
            raise ValueError("Repeated description within holdout or across existing splits")
        seen.add(key)
        rows.append({"expected": label, "description": description})
    if {row["expected"] for row in rows} != labels:
        raise ValueError("Holdout must cover seven categories and Manual review")
    return rows


def assess(rows, suggestions):
    if len(suggestions) != len(rows):
        raise ValueError("Incomplete evaluation")
    shown = [(r, s) for r, s in zip(rows, suggestions) if s is not None]
    manual = [s for r, s in zip(rows, suggestions) if r["expected"] == MANUAL]
    correct = sum(r["expected"] == s for r, s in shown)
    return {
        "fixture_count": len(rows), "shown": len(shown), "coverage": len(shown) / len(rows),
        "correct_when_shown": correct, "agreement_when_shown": correct / len(shown) if shown else None,
        "manual_review_fixtures": len(manual), "manual_review_deferred": manual.count(None),
        "manual_review_wrongly_shown": len(manual) - manual.count(None),
        "incorrect_suggestions": [{"description": r["description"], "expected": r["expected"], "suggested": s}
                                  for r, s in shown if r["expected"] != s],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path, help="Flutter project directory with pubspec.yaml")
    parser.add_argument("--dart", default="dart", help="Dart executable")
    parser.add_argument("--holdout", type=Path, help="Additional labeled JSON pairs; score both frozen systems")
    args = parser.parse_args()
    app = args.app.resolve()
    scorer = app / "lib/features/log_issue/data/category_suggester.dart"
    model = app / "assets/ai/repair_category_model.json"
    asset_bytes = model.read_bytes().replace(b"\r\n", b"\n")
    fitted = json.loads(asset_bytes)
    if fitted != json.loads((ROOT / "artifacts/model.json").read_bytes()):
        raise ValueError("The Flutter model differs from the exported experiment")
    rows = (load_holdout(args.holdout, set(fitted["labels"]) | {MANUAL}) if args.holdout
            else json.loads((ROOT / "artifacts/results.json").read_bytes())["predictions"])
    # Import the app source directly so the review exercises its deployed vocabulary and scoring.
    program = """
import 'dart:convert';
import 'dart:io';
import 'APP_SCORER';
void main(List<String> args) {
  final model = CategorySuggester.fromJson(File(args.single).readAsStringSync());
  final descriptions = jsonDecode(stdin.readLineSync(encoding: utf8)!) as List;
  print(jsonEncode(descriptions.cast<String>().map(model.suggest).toList()));
}
""".replace("APP_SCORER", scorer.as_uri())
    with tempfile.TemporaryDirectory() as directory:
        script = Path(directory) / "review.dart"
        script.write_text(program, encoding="utf-8")
        result = subprocess.run([args.dart, str(script), str(model)], check=True,
                                input=json.dumps([r["description"] for r in rows])+"\n",
                                capture_output=True, encoding="utf-8")
    suggestions = json.loads(result.stdout)
    app_results = assess(rows, suggestions)
    fingerprint = hashlib.sha256(asset_bytes).hexdigest()
    if args.holdout:
        ranked = [rank(fitted, r["description"]) for r in rows]
        baseline = [prediction.suggest(**fitted["policy"]) for prediction in ranked]
        model_results = assess(rows, baseline)
        categorized = [i for i, row in enumerate(rows) if row["expected"] != MANUAL]
        for metrics, decisions in [(model_results, baseline), (app_results, suggestions)]:
            metrics["categorized_count"] = len(categorized)
            metrics["coverage_on_categorized"] = sum(decisions[i] is not None for i in categorized) / len(categorized)
            metrics["wrong_on_categorized"] = sum(decisions[i] not in (None, rows[i]["expected"]) for i in categorized)
        model_results["raw_top_1_accuracy_on_categorized"] = sum(
            ranked[i].top_category == rows[i]["expected"] for i in categorized
        ) / len(categorized)
        report = {"asset_sha256": fingerprint, "model_only": model_results,
                  "app": app_results, "predictions": [
                      {**row, "model_top_category": prediction.top_category,
                       "model_suggestion": model_decision, "app_suggestion": app_decision}
                      for row, prediction, model_decision, app_decision in zip(rows, ranked, baseline, suggestions)
                  ]}
        filename = "holdout-results.json"
    else:
        report = {**app_results, "asset_sha256": fingerprint}
        filename = "app-regression.json"
    output = json.dumps(report, ensure_ascii=False, indent=2)
    (ROOT / "artifacts" / filename).write_bytes((output+"\n").encode())
    print(output)


if __name__ == "__main__":
    main()
