# Tenant Trail AI

Tenant Trail helps tenants report maintenance problems and landlords track repairs. This project integrates on-device repair assistance into the existing Flutter application. Tenants and landlords sign in before accessing these tools. [Partner application](https://github.com/chapsuy/Tenant-Trail/tree/main)

## Repair workflow

| Screen | What the user can do |
| --- | --- |
| Log Issue | Enter a description and review a suggested category. For example, "broken doorknob" suggests Structural Damage and "water keeps pooling the sink" suggests Plumbing. The reporter chooses the final category. |
| Log Issue | Review urgency cues, check a photo for brightness and detail, and compare open reports from the same unit before filing another report. Similarity uses TF-IDF and cosine scoring. |
| Issue Details | Read a summary drawn from the recorded status, schedule and timeline. |
| Landlord Home | See median time to resolution when a category has at least three usable completed cases. |

Category inference uses a bundled model and works with or without an internet connection after sign-in. Cloud authentication and synchronization depend on the backend. The default demo uses in-memory data.

## Classification and evaluation

Repair phrase rules handle familiar descriptions. A multinomial Naive Bayes classifier scores the remaining wording using learned word frequencies, add-one smoothing and category priors. Validation selects the minimum vocabulary evidence and score margin needed to show a suggestion. The interface allows manual selection when the wording is ambiguous.

The [dataset](ai/data/reports.json) contains 140 synthetic training reports, 20 per category, including English and Taglish descriptions. A separate 34 reports set the display thresholds. The same 57 test reports were used for both versions, including eight labeled for manual review.

| Test measure | Previous version | Current version |
| --- | ---: | ---: |
| Model ranked the expected category first | 45/49 | 44/49 |
| App displayed a single suggestion | 37/57 | 47/57 |
| Correct among displayed app suggestions | 36/37 (97.3%) | 44/47 (93.6%) |
| Correct app suggestions across all reports | 36/57 | 44/57 |

The update produced eight additional correct suggestions and two additional incorrect suggestions. All three current disagreements were on manual-review cases. Performance on real tenant reports remains unmeasured. [Model evaluation](ai/artifacts/results.json) ? [App evaluation and disagreements](ai/artifacts/app-regression.json)

## Run and reproduce

From the repository root, use a configured Flutter SDK to run the app.

```sh
cd tenant_trail
flutter pub get
flutter test
flutter run
```

From the repository root, the following commands train the model, test Dart scoring against Python and evaluate the deployed app scorer. After changing training data, copy the new model into the app before the last check.

```powershell
cd ai
python experiment.py evaluate
Copy-Item artifacts/model.json ../tenant_trail/assets/ai/repair_category_model.json
dart integration/check.dart
python integration/evaluate_app.py ../tenant_trail
```

[Android release](https://github.com/loreyn-loreyn/Tenant-Trail-AI/releases/tag/v1.2.0) ? [Presentation](presentation.mp4)

## References

- Manning, Raghavan and Sch?tze. [Naive Bayes text classification](https://nlp.stanford.edu/IR-book/html/htmledition/naive-bayes-text-classification-1.html).
- Manning, Raghavan and Sch?tze. [Scoring and the vector space model](https://nlp.stanford.edu/IR-book/html/htmledition/scoring-term-weighting-and-the-vector-space-model-1.html).
