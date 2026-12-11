# Tenant Trail AI

**Table of Contents**

1. [Project Overview](#project-overview)
2. [Key Features](#key-features)
3. [Machine Learning Implementation for Repair Category Suggestions](#machine-learning-implementation-for-repair-category-suggestions)
   - [1. Problem framing and model choice](#1-problem-framing-and-model-choice)
   - [2. Data and labels](#2-data-and-labels)
   - [3. Features](#3-features)
   - [4. Training and tuning](#4-training-and-tuning)
   - [5. Evaluation results](#5-evaluation-results)
   - [6. Deployment to Dart and app integration](#6-deployment-to-dart-and-app-integration)
   - [7. Testing](#7-testing)
4. [Workflow and Architecture](#workflow-and-architecture)
5. [Technology Stack](#technology-stack)
6. [Repository Structure](#repository-structure)
7. [Installation and Setup](#installation-and-setup)
8. [Project Scope and Limitations](#project-scope-and-limitations)
9. [Future Enhancements](#future-enhancements)
10. [Developers and Acknowledgements](#developers-and-acknowledgements)
11. [License](#license)
12. [References](#references)

## Project Overview

Tenant Trail helps tenants report maintenance problems and landlords track repairs. This project integrates on-device repair assistance into the existing Flutter application. Tenants and landlords sign in before accessing these tools.

[Android release](https://github.com/loreyn-loreyn/Tenant-Trail-AI/releases/tag/v1.2.0) · [Presentation](presentation.mp4)

## Key Features

| Screen | What the user can do |
| --- | --- |
| Log Issue | Enter a description and review a suggested category. For example, "broken doorknob" suggests Structural Damage and "water keeps pooling the sink" suggests Plumbing. The reporter chooses the final category. |
| Log Issue | Review urgency cues, check a photo for brightness and detail, and compare open reports from the same unit before filing another report. Similarity uses TF-IDF and cosine scoring. |
| Issue Details | Read a summary drawn from the recorded status, schedule and timeline. |
| Landlord Home | See median time to resolution when a category has at least three usable completed cases. |

## Machine Learning Implementation for Repair Category Suggestions

### 1. Problem framing and model choice

A tenant describes a symptom in everyday language. The classifier ranks seven repair categories so the tenant can review a suggestion before submitting the report. Multinomial Naive Bayes fits this task because a small table of learned word scores can run directly on a phone.

### 2. Data and labels

The [dataset](ai/data/reports.json) contains 140 synthetic training reports, 20 per category, including English and Taglish descriptions. A separate 34 reports set the display thresholds. The same 57 test reports were used for both versions, including eight labeled for manual review. The categories are Appliances, Cleaning and Sanitation, Electrical, Pest Control, Plumbing, Structural Damage and Water Leakage.

### 3. Features

The model lowercases the description, extracts alphabetic tokens and removes common English and Filipino words. It counts occurrences of words in its training vocabulary. Word frequency affects each category score, while the number of distinct known words helps decide whether to display the result.

### 4. Training and tuning

Training estimates category priors from report counts and word likelihoods with add-one smoothing. On the validation split, each correct suggestion earns one point and each incorrect suggestion costs two. The selected policy requires at least one known term and a log-score margin of 0.75 over the runner-up. [Training and evaluation script](ai/experiment.py)

### 5. Evaluation results

| Test measure | Previous version | Current version |
| --- | ---: | ---: |
| Model ranked the expected category first | 45/49 | 44/49 |
| App displayed a single suggestion | 37/57 | 47/57 |
| Correct among displayed app suggestions | 36/37 (97.3%) | 44/47 (93.6%) |
| Correct app suggestions across all reports | 36/57 | 44/57 |

The update produced eight additional correct suggestions and two additional incorrect suggestions. All three current disagreements were on manual-review cases. Performance on real tenant reports remains unmeasured. [Model evaluation](ai/artifacts/results.json) · [App evaluation and disagreements](ai/artifacts/app-regression.json)

### 6. Deployment to Dart and app integration

Python exports the vocabulary, log scores and thresholds as JSON. In Log Issue, the Dart scorer checks repair phrases first. A unique category clue yields a suggestion, competing clues defer single-category selection, and text without a clue goes to the statistical model. The reporter can apply the result or choose manually. [Deployed scorer](tenant_trail/lib/features/log_issue/data/category_suggester.dart)

### 7. Testing

The parity check compares the standalone Dart model with Python on all 57 test descriptions. A separate replay exercises the app scorer with its phrase rules and bundled asset. Flutter widget tests cover the signed-out screen, both repair examples above, unclear input, and accepting or cancelling a suggestion. [Model parity check](ai/integration/check.dart) · [App replay](ai/integration/evaluate_app.py) · [Widget tests](tenant_trail/test/ai_category_suggestion_test.dart)

## Workflow and Architecture

The training pipeline runs outside the app. Its exported JSON travels with the Flutter assets. At runtime, the signed-in report form passes the description to the local scorer and returns the result to the same form for confirmation.

Category inference uses a bundled model and works with or without an internet connection after sign-in. Cloud authentication and synchronization depend on the backend. The default demo uses in-memory data.

## Technology Stack

Python handles training and evaluation. Dart implements inference, Flutter renders the repair screens, and Riverpod connects those screens to application state. The app supports an in-memory demo backend and a configurable Supabase backend.

## Repository Structure

| Path | Contents |
| --- | --- |
| [ai/data](ai/data/) | Labeled descriptions and fixed dataset splits |
| [ai/artifacts](ai/artifacts/) | Exported model and evaluation reports |
| [ai/integration](ai/integration/) | Dart parity and app regression checks |
| [tenant_trail/lib/features](tenant_trail/lib/features/) | Repair reporting, issue details and landlord screens |
| [tenant_trail/assets/ai](tenant_trail/assets/ai/) | Model loaded by the app |

## Installation and Setup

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

## Project Scope and Limitations

The labeled examples are synthetic and span seven categories. An unfamiliar phrase or a description involving multiple repairs may produce an incorrect suggestion. The reporter retains the final decision. The release uses demo accounts, and its evaluation does not establish accuracy on live tenant submissions.

## Future Enhancements

Evaluate an independently labeled sample of consented, de-identified local reports. Measure coverage and incorrect suggestions separately for English, Taglish and ambiguous descriptions before revising the vocabulary or thresholds.

## Developers and Acknowledgements

The Tenant Trail team developed the original tenant and landlord workflows and supplied the partner repository. The AI project team added the repair assistance, training pipeline and evaluation. [Tenant Trail](https://github.com/chapsuy/Tenant-Trail/tree/main) · [Repository contributors](https://github.com/loreyn-loreyn/Tenant-Trail-AI/graphs/contributors)

## License

This repository does not specify a project-wide software license.

## References

- Manning, Raghavan and Schütze. [Naive Bayes text classification](https://nlp.stanford.edu/IR-book/html/htmledition/naive-bayes-text-classification-1.html).
- Manning, Raghavan and Schütze. [Scoring and the vector space model](https://nlp.stanford.edu/IR-book/html/htmledition/scoring-term-weighting-and-the-vector-space-model-1.html).
