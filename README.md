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

| Screen | What the user can do |
| --- | --- |
| Log Issue | Enter a description and review a suggested category. For example, "broken doorknob" suggests Structural Damage and "water keeps pooling the sink" suggests Plumbing. The reporter chooses the final category. |
| Log Issue | Review urgency cues, check a photo for brightness and detail, and compare open reports from the same unit before filing another report. Similarity uses TF-IDF and cosine scoring. |
| Issue Details | Read a summary drawn from the recorded status, schedule and timeline. |
| Landlord Home | See the median time from report to resolution for categories with at least three completed cases with valid timestamps. |

## Repair Category Classification

### Training data and model

The dataset contains 140 synthetic training descriptions, with 20 examples in each of seven repair categories. It includes English and Taglish wording. A multinomial Naive Bayes classifier learns how often words occur in each category. On 34 separate validation descriptions, the selected display rule required at least one recognized word and a log-score margin of 0.75 between the two highest-ranked categories. [Labeled data](ai/data/reports.json) · [Training script](ai/experiment.py)

### Evaluation

The fixed test set contains 49 descriptions with a category label and eight marked for manual review. The model alone ranked the expected category first for **44 of 49** labeled descriptions. The app combines the model with repair phrase rules. Across all 57 descriptions, it displayed **47** single-category suggestions, of which **44 matched** the expected label (93.6%). All three disagreements were cases marked for manual review. [Model results](ai/artifacts/results.json) · [App results and disagreements](ai/artifacts/app-regression.json)

## Workflow and Architecture

Python exports the trained model as a JSON asset. After sign-in, the Log Issue form checks the description for recognized repair phrases. A match to one category yields a suggestion. Matches to multiple categories leave the choice to the reporter. If no phrase matches, the Dart classifier applies the model and its display thresholds. Category scoring runs on the device, including offline. [App scorer](tenant_trail/lib/features/log_issue/data/category_suggester.dart)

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

In a PowerShell session at the repository root, run the following commands to retrain the model, update the app asset and compare the Python and Dart results.

```powershell
cd ai
python experiment.py evaluate
Copy-Item artifacts/model.json ../tenant_trail/assets/ai/repair_category_model.json
dart integration/check.dart
python integration/evaluate_app.py ../tenant_trail
```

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
