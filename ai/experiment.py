"""Train, evaluate, and run the Tenant Trail category suggestion prototype."""

import argparse
from collections import Counter
from dataclasses import asdict, dataclass
import json
import math
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parent
DATA = ROOT / "data" / "reports.json"
MODEL = ROOT / "artifacts" / "model.json"
RESULTS = ROOT / "artifacts" / "results.json"
MANUAL = "Manual review"
TOKEN = re.compile(r"[a-z]+")
STOP_WORDS = frozenset("""
a am an and are as at be been but by can for from had has have i in is it
its me my of on or our please so that the their them there they this to
up us was we were when where which who will with would you your yung ang
ng sa na may
""".split())


@dataclass(frozen=True)
class Prediction:
    top_category: str
    log_margin: float
    known_terms: int

    def suggest(self, minimum_terms, minimum_margin):
        if self.known_terms >= minimum_terms and self.log_margin >= minimum_margin:
            return self.top_category
        return None


def words(text, stop_words):
    return [word for word in TOKEN.findall(text.lower()) if word not in stop_words]


def train(rows):
    """Fit an add-one-smoothed Multinomial Naive Bayes model."""
    counts = {}
    documents = Counter()
    for category, text in rows:
        counts.setdefault(category, Counter()).update(words(text, STOP_WORDS))
        documents[category] += 1

    labels = sorted(counts)
    vocabulary = sorted({word for terms in counts.values() for word in terms})
    totals = [sum(counts[label].values()) + len(vocabulary) for label in labels]
    return {
        "version": 1,
        "labels": labels,
        "stop_words": sorted(STOP_WORDS),
        "log_prior": [math.log(documents[label] / len(rows)) for label in labels],
        "log_likelihood": {
            word: [
                math.log((counts[label][word] + 1) / total)
                for label, total in zip(labels, totals)
            ]
            for word in vocabulary
        },
    }


def rank(model, text):
    likelihoods = model["log_likelihood"]
    terms = Counter(
        word for word in words(text, set(model["stop_words"])) if word in likelihoods
    )
    scores = model["log_prior"].copy()
    for word, count in terms.items():
        for index, likelihood in enumerate(likelihoods[word]):
            scores[index] += count * likelihood
    best, second = sorted(range(len(scores)), key=lambda i: (-scores[i], i))[:2]
    return Prediction(model["labels"][best], scores[best] - scores[second], len(terms))


def load_splits():
    dataset = json.loads(DATA.read_text(encoding="utf-8"))
    splits = {
        split: [(label, text) for label, reports in groups.items() for text in reports]
        for split, groups in dataset.items()
    }
    seen = set()
    for rows in splits.values():
        for _, text in rows:
            normalized = " ".join(TOKEN.findall(text.lower()))
            if not normalized or normalized in seen:
                # The punctuation-only validation example intentionally has no words.
                if text != "???" or normalized in seen:
                    raise ValueError(f"Empty or repeated report: {text!r}")
            seen.add(normalized)
    return splits


def validation_policy(model, validation):
    ranked = [(expected, rank(model, text)) for expected, text in validation]
    candidates = []
    for minimum_terms in (1, 2, 3):
        for minimum_margin in (0.25, 0.75, 1.25, 1.75, 2.25, 3.0):
            options = [p.suggest(minimum_terms, minimum_margin) for _, p in ranked]
            correct = sum(
                actual is not None and actual == expected
                for (expected, _), actual in zip(ranked, options)
            )
            wrong = sum(actual is not None for actual in options) - correct
            candidates.append((correct - 2 * wrong, -wrong, minimum_terms, minimum_margin))
    _, _, minimum_terms, minimum_margin = max(candidates)
    return {"minimum_terms": minimum_terms, "minimum_margin": minimum_margin}


def evaluate(model, test):
    labels = model["labels"]
    expected_labels = labels + [MANUAL]
    matrix = {actual: dict.fromkeys(expected_labels, 0) for actual in expected_labels}
    raw_matrix = {actual: dict.fromkeys(labels, 0) for actual in labels}
    predictions = []
    for expected, text in test:
        ranking = rank(model, text)
        suggestion = ranking.suggest(**model["policy"])
        matrix[expected][suggestion or MANUAL] += 1
        if expected in labels:
            raw_matrix[expected][ranking.top_category] += 1
        predictions.append({
            "description": text, "expected": expected, **asdict(ranking),
            "suggestion": suggestion,
        })

    per_category = {}
    for label in labels:
        correct = raw_matrix[label][label]
        predicted = sum(raw_matrix[actual][label] for actual in labels)
        support = sum(raw_matrix[label].values())
        per_category[label] = {
            "precision": correct / predicted if predicted else 0,
            "recall": correct / support,
            "f1": 2 * correct / (support + predicted),
            "support": support,
        }
    raw_correct = sum(raw_matrix[label][label] for label in labels)
    supported = sum(row["support"] for row in per_category.values())
    shown = sum(p["suggestion"] is not None for p in predictions)
    correct = sum(matrix[label][label] for label in labels)
    manual = matrix[MANUAL]
    return {
        "test_count": len(test),
        "supported_test_count": supported,
        "vocabulary_size": len(model["log_likelihood"]),
        "raw_top_1_correct": raw_correct,
        "raw_top_1_accuracy": raw_correct / supported,
        "majority_baseline_accuracy": max(row["support"] for row in per_category.values()) / supported,
        "macro_f1": sum(row["f1"] for row in per_category.values()) / len(labels),
        "policy": model["policy"],
        "coverage": shown / len(test),
        "suggestions_shown": shown,
        "suggestions_correct": correct,
        "accuracy_when_shown": correct / shown if shown else None,
        "manual_review_deferred": manual[MANUAL],
        "manual_review_expected": sum(manual.values()),
        "per_category": per_category,
        "confusion_with_abstention": matrix,
        "predictions": predictions,
    }


def write_json(path, payload):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes((json.dumps(payload, indent=2, ensure_ascii=False) + "\n").encode("utf-8"))


def run_experiment():
    splits = load_splits()
    model = train(splits["train"])
    model["policy"] = validation_policy(model, splits["validation"])
    results = evaluate(model, splits["test"])
    results["split_sizes"] = {name: len(rows) for name, rows in splits.items()}
    write_json(MODEL, model)
    write_json(RESULTS, results)
    print(json.dumps({
        key: value for key, value in results.items()
        if key not in {"per_category", "confusion_with_abstention", "predictions"}
    }, indent=2))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("evaluate", help="fit using train, tune on validation, score test")
    predict = commands.add_parser("predict", help="suggest a category for one description")
    predict.add_argument("description")
    args = parser.parse_args()
    if args.command == "evaluate":
        run_experiment()
    else:
        model = json.loads(MODEL.read_text(encoding="utf-8"))
        prediction = rank(model, args.description)
        print(json.dumps({"suggestion": prediction.suggest(**model["policy"]), **asdict(prediction)}))


if __name__ == "__main__":
    main()
