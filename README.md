# Tenant Trail AI

**Table of Contents**

1. [Project Overview](#project-overview)
2. [Key Features](#key-features)
3. [Repair Category Classification](#repair-category-classification)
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

| Feature and screen | Method | What the user sees |
| --- | --- | --- |
| Category suggestion · Log Issue | Repair phrase rules and a trained text classifier | A category to review. In the tested examples, “broken doorknob” suggests Structural Damage and “water keeps pooling the sink” suggests Plumbing. |
| Urgency review · Log Issue | Phrase rules for hazards, loss of service and cosmetic damage | An urgency suggestion tied to the wording. For example, “no water” triggers a suggestion of **Mid** urgency. |
| Photo quality · Log Issue | Brightness and neighboring-pixel differences in a reduced image | A prompt when the image appears dark or lacks detail. |
| Similar reports · Log Issue | TF-IDF and cosine similarity on eligible open reports for the same unit | Up to three possible matches for the reporter to inspect. |
| Repair summary · Issue Details | Recorded status, schedule and timeline, with a note selected from recent entries when available | A summary of the recorded repair history. |
| Resolution time · Landlord Home | Median elapsed time from report to resolution within a repair category | A historical estimate when at least three completed cases have usable timestamps. |

## Repair Category Classification

### Training data and model

The dataset contains 140 synthetic training descriptions, with 20 examples in each of seven repair categories. It includes English and Taglish wording. A multinomial Naive Bayes classifier learns how often words occur in each category. It starts with each category's prior score and adds the learned score for every occurrence of a recognized word. Add-one smoothing keeps an unseen word–category combination from receiving zero probability. The exported model contains 470 vocabulary terms. [Labeled data](ai/data/reports.json) · [Training script](ai/experiment.py) · [Exported model](ai/artifacts/model.json)

The project selected its display thresholds using 34 separate validation descriptions. The selection gave one point to each correct suggestion and deducted two for each incorrect one. The resulting policy requires at least one recognized word and a log-score margin of 0.75 between the two highest-ranked categories. The margin measures the difference between those scores.

### Evaluation

The fixed test set contains 49 descriptions with a repair category and eight labeled for manual review. Before applying a display threshold, the statistical model ranked the expected category first on 44 of the 49 categorized descriptions (89.8%). The table evaluates the suggestions actually displayed under each scoring method.

| Measure on the same 57 descriptions | Statistical model alone | App with phrase rules and model |
| --- | ---: | ---: |
| Coverage (one category suggested / all descriptions) | 41/57 (71.9%) | 47/57 (82.5%) |
| Agreement when shown (correct / suggested) | 38/41 (92.7%) | 44/47 (93.6%) |
| Manual-review cases left without a single suggestion | 6/8 | 5/8 |

The app displayed a single category for three descriptions labeled for manual review. For example, it suggested Cleaning and Sanitation for “Something smells in the bathroom.” That wording gives a location and a symptom but leaves the source of the odor unclear. [Model evaluation](ai/artifacts/results.json) · [App evaluation and disagreements](ai/artifacts/app-regression.json)

## Workflow and Architecture

Python exports the trained model as a JSON asset. After sign-in, the Log Issue form checks the description for recognized repair phrases. A match to one category yields a suggestion. Matches to multiple categories open a list of possible categories. If no phrase matches, the Dart classifier applies the model and its display thresholds. The form updates the category when the reporter confirms a suggestion or selects a category. Category scoring runs on the device, including offline. [App scorer](tenant_trail/lib/features/log_issue/data/category_suggester.dart)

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

In the default demo mode, sign in as `tenant@tenanttrail.demo` or `landlord@tenanttrail.demo` with the demo password `password123`. In **Log Issue**, enter a description and select **Suggest category with AI**. [Demo account definitions](tenant_trail/lib/backend/data/mock/mock_store.dart)

In a PowerShell session at the repository root, run the following commands to retrain the model, update the app asset and compare the Python and Dart results.

```powershell
cd ai
python experiment.py evaluate
Copy-Item artifacts/model.json ../tenant_trail/assets/ai/repair_category_model.json
dart integration/check.dart
python integration/evaluate_app.py ../tenant_trail
```

The Dart parity check compares the statistical model's suggestions with the saved Python predictions. The app evaluation reruns the scorer with the bundled model and repair phrase rules. Flutter widget tests exercise the form's apply and cancel actions, the message directing users to select a category when the scorer defers, and the signed-out screen. [Parity check](ai/integration/check.dart) · [App evaluation script](ai/integration/evaluate_app.py) · [Widget tests](tenant_trail/test/ai_category_suggestion_test.dart)

## Project Scope and Limitations

The evaluation measures agreement with synthetic labels. Accuracy on actual tenant reports has not been measured. The Android release uses in-memory demo accounts. Live authentication and synchronization require a configured backend.

## Future Enhancements

Evaluate an independently labeled sample of consented, de-identified local reports. Measure coverage and incorrect suggestions separately for English, Taglish and ambiguous descriptions before revising the vocabulary or thresholds.

## Developers and Acknowledgements

The Tenant Trail team developed the original tenant and landlord workflows and supplied the partner repository. The AI project team added the repair assistance, training pipeline and evaluation. [Tenant Trail](https://github.com/chapsuy/Tenant-Trail/tree/main) · [Repository contributors](https://github.com/loreyn-loreyn/Tenant-Trail-AI/graphs/contributors)

## License

This repository does not specify a project-wide software license.

## References

- Manning, Raghavan and Schütze. [Naive Bayes text classification](https://nlp.stanford.edu/IR-book/html/htmledition/naive-bayes-text-classification-1.html).
- Manning, Raghavan and Schütze. [Scoring and the vector space model](https://nlp.stanford.edu/IR-book/html/htmledition/scoring-term-weighting-and-the-vector-space-model-1.html).
