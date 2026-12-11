"""Evaluate the actual category suggester and asset from a patched Flutter checkout."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path, help="Flutter project directory with pubspec.yaml")
    parser.add_argument("--dart", default="dart", help="Dart executable")
    args = parser.parse_args()
    app = args.app.resolve()
    scorer = app / "lib/features/log_issue/data/category_suggester.dart"
    model = app / "assets/ai/repair_category_model.json"
    if json.loads(model.read_bytes()) != json.loads((ROOT / "artifacts/model.json").read_bytes()):
        raise ValueError("The Flutter model differs from the exported experiment")
    rows = json.loads((ROOT / "artifacts/results.json").read_bytes())["predictions"]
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
    if len(suggestions) != len(rows):
        raise ValueError("Incomplete Flutter results")
    shown = [(r, s) for r, s in zip(rows, suggestions) if s is not None]
    manual = [s for r, s in zip(rows, suggestions) if r["expected"] == "Manual review"]
    report = {
        "fixture_count": len(rows), "shown": len(shown),
        "correct_when_shown": sum(r["expected"] == s for r, s in shown),
        "manual_review_fixtures": len(manual), "manual_review_deferred": manual.count(None),
        "asset_sha256": hashlib.sha256(model.read_bytes()).hexdigest(),
        "incorrect_suggestions": [{"description": r["description"], "expected": r["expected"], "suggested": s}
                                  for r, s in shown if r["expected"] != s],
    }
    output = json.dumps(report, ensure_ascii=False, indent=2)
    (ROOT / "artifacts/app-regression.json").write_bytes((output+"\n").encode())
    print(output)


if __name__ == "__main__":
    main()
