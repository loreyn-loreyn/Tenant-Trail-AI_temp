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
11. [References](#references)

## Project Overview

### The original application

Tenant Trail is a Flutter application for documenting maintenance issues in rental properties. Its role-based workflow gives tenants and landlords a shared repair record. The original application supports a local demo backend and a Supabase cloud configuration. [Original Tenant Trail repository](https://github.com/chapsuy/Tenant-Trail/tree/main)

1. A landlord sets up a rental unit and can invite a tenant to join it.
2. A tenant or landlord creates a maintenance report for a unit, chooses a category and urgency, and can attach photos.
3. The landlord can propose a repair visit and update the issue's status. The tenant can follow the timeline and respond to scheduling proposals.
4. Issue Details keeps the status, schedule, notes, and photo evidence together.

The primary users are **tenants** who need to report problems and follow progress and **landlords** who review requests and coordinate repairs.

### What the AI project adds

The original form relies on the reporter to select a category and urgency. The AI project adds help at that point and uses existing repair records to support later review. These features are integrated into the signed-in workflow.

| Original workflow | AI project contribution |
| --- | --- |
| Users enter a description and select a category and urgency. | The form can suggest a category with a text classifier and repair phrase rules. Separate rules suggest urgency from the wording. |
| Users attach evidence and review issues in the timeline. | The form can flag a dark or low-detail photo and surface similar open reports for the same unit. |
| Users read the issue history and landlords review repairs from their home screen. | Issue Details summarizes the recorded information. Landlord Home can show a historical median time to resolution by category. |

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

### Model and training data

The classifier recommends one of seven repair categories: Appliances, Cleaning and Sanitation, Electrical, Pest Control, Plumbing, Structural Damage, and Water Leakage. The training set contains 140 synthetic descriptions, with 20 examples per category and examples in English and Taglish. The validation and test sets contain 34 and 57 separate descriptions, respectively. [Labeled data](ai/data/reports.json)

The project uses multinomial Naive Bayes because short text can be represented as word counts and the resulting model can be stored in a compact JSON asset. McCallum and Nigam (1998) describe the multinomial model's use of token frequencies for text classification. [McCallum and Nigam (1998)](https://cdn.aaai.org/Workshops/1998/WS-98-05/WS98-05-007.pdf)

### How the algorithm works

1. **Prepare the text.** Lowercase the description, extract alphabetic tokens, remove common words such as `the` and `ang`, and count the remaining tokens that occur in the training vocabulary. The exported vocabulary contains 470 terms.
2. **Estimate the parameters.** Each category prior is its share of the training set. For a word in the vocabulary, its likelihood in a category is the word's count in that category plus one, divided by the category's total token count plus the vocabulary size. This add-one smoothing gives a nonzero likelihood to vocabulary words absent from a particular category's training examples.
3. **Rank the categories.** Start with the log of each prior. For every recognized word, add its log likelihood multiplied by its count in the new description. The highest score gives the first-ranked category. Naive Bayes treats tokens as conditionally independent given the category, so this scoring step uses word counts and ignores their order.
4. **Decide whether to suggest.** On the validation set, each correct suggestion earned one point and each incorrect suggestion cost two. The selected policy requires at least one recognized word and a difference of at least 0.75 between the highest and second-highest log scores. This difference is a ranking margin.

For example, the statistical model recognized two terms in “The shower flow has dropped to a tiny stream.” Plumbing ranked first with a margin of 0.87, which passed the display threshold. This example comes from the fixed test set. [Training and scoring code](ai/experiment.py) · [Model asset](ai/artifacts/model.json) · [Per-description results](ai/artifacts/results.json)

### Evaluation

The fixed test set contains 49 descriptions with a repair category and eight labeled for manual review. Before applying a display threshold, the statistical model ranked the expected category first on 44 of the 49 categorized descriptions (89.8%). The table evaluates the suggestions actually displayed under each scoring method.

| Measure on the same 57 descriptions | Statistical model alone | App with phrase rules and model |
| --- | ---: | ---: |
| Coverage (one category suggested / all descriptions) | 41/57 (71.9%) | 47/57 (82.5%) |
| Agreement when shown (correct / suggested) | 38/41 (92.7%) | 44/47 (93.6%) |
| Manual-review cases left without a single suggestion | 6/8 | 5/8 |

The app displayed a single category for three descriptions labeled for manual review. For example, it suggested Cleaning and Sanitation for “Something smells in the bathroom.” That wording gives a location and a symptom but leaves the source of the odor unclear. [Model evaluation](ai/artifacts/results.json) · [App evaluation and disagreements](ai/artifacts/app-regression.json)

## Workflow and Architecture

The training script runs in Python and exports the vocabulary, log scores, and display thresholds. The Flutter app bundles the exported JSON. After sign-in, Dart scores the current description on the device. The issue repository handles ordinary submissions separately from scoring. [App scorer](tenant_trail/lib/features/log_issue/data/category_suggester.dart) · [Report form](tenant_trail/lib/features/log_issue/widgets/log_issue_form.dart)

```mermaid
flowchart TD
    subgraph Train["Model training and evaluation"]
        data["Labeled synthetic descriptions"] --> fit["Fit multinomial Naive Bayes on training data"]
        fit --> tune["Choose display thresholds on validation data"]
        tune --> test["Evaluate the fixed test set"]
        tune --> asset["Export JSON model bundled with Flutter"]
    end

    subgraph Run["Signed-in repair reporting"]
        user["Tenant or landlord enters a description"] --> clues{"How many categories match the phrase rules?"}
        clues -->|One| suggest["Show a category for confirmation"]
        clues -->|Several| choices["Show the matching categories"]
        clues -->|None| score["Score recognized words in Dart"]
        score --> enough{"Vocabulary and margin thresholds met?"}
        enough -->|Yes| suggest
        enough -->|No| manual["Keep manual category selection available"]
        suggest --> form["Reporter reviews and completes the form"]
        choices --> form
        manual --> form
        form --> submit["Submit through the configured issue repository"]
    end

    asset --> score
```

The similar-reports feature operates separately from the classifier. It retrieves eligible issues for the same unit and ranks their text using term frequency–inverse document frequency (TF-IDF) and cosine similarity. TF-IDF gives more weight to terms that are less common across candidate reports. Cosine similarity compares the direction of the resulting text vectors. The app presents up to three matches for the reporter to inspect. [Manning, Raghavan, and Schütze (2008), chapter 6](https://nlp.stanford.edu/IR-book/pdf/irbookonlinereading.pdf#page=161) · [Similarity implementation](tenant_trail/lib/features/log_issue/data/similar_reports.dart)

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

The project covers signed-in assistance for recording and reviewing rental repairs. The reporter reviews the category and urgency before submitting the issue. The following limits apply to the current implementation.

- **Evaluation.** The 57-report test set is synthetic. The app agreed with the expected category on 44 of the 47 reports for which it displayed one suggestion. It displayed a single category on three of eight cases labeled for manual review. Performance on actual tenant reports and adoption by tenants or landlords remain unmeasured. [App evaluation](ai/artifacts/app-regression.json)
- **Language and ambiguity.** The scoring model depends on a fixed vocabulary. Regional wording, misspellings, negation, and descriptions that combine multiple problems can affect the result. Phrase rules can also match wording whose meaning depends on context.
- **Other repair aids.** Urgency cues come from text patterns. Photo checks measure brightness and local image detail. Similar-report search is bounded to four pages of up to 25 accessible timeline entries each. The resolution estimate summarizes completed cases with usable timestamps and describes historical elapsed time. [Urgency rules](tenant_trail/lib/features/log_issue/data/repair_urgency.dart) · [Photo checks](tenant_trail/lib/features/log_issue/data/evidence_quality.dart) · [Similar-report search](tenant_trail/lib/features/log_issue/data/similar_reports.dart) · [Resolution estimate](tenant_trail/lib/features/home/landlord/resolution_estimates.dart)
- **Connectivity.** Category inference uses a bundled model and can run on the device after sign-in with or without an internet connection. Live authentication, fetching remote reports, and syncing changes depend on the configured backend. The Android demo release uses in-memory data. [App configuration](tenant_trail/lib/backend/config/app_config.dart)

## Future Enhancements

Evaluate an independently labeled sample of consented, de-identified local reports. Measure coverage and incorrect suggestions separately for English, Taglish and ambiguous descriptions before revising the vocabulary or thresholds.

## Developers and Acknowledgements

The Tenant Trail team developed the original tenant and landlord workflows and supplied the partner repository. The AI project team added the repair assistance, training pipeline and evaluation. [Tenant Trail](https://github.com/chapsuy/Tenant-Trail/tree/main) · [Repository contributors](https://github.com/loreyn-loreyn/Tenant-Trail-AI/graphs/contributors)

## References

- McCallum, A., and Nigam, K. (1998). *A Comparison of Event Models for Naive Bayes Text Classification*. AAAI-98 Workshop on Learning for Text Categorization. [Paper](https://cdn.aaai.org/Workshops/1998/WS-98-05/WS98-05-007.pdf)
- Manning, C. D., Raghavan, P., and Schütze, H. (2008). *Introduction to Information Retrieval*. Cambridge University Press. [Text classification and Naive Bayes](https://nlp.stanford.edu/IR-book/pdf/irbookonlinereading.pdf#page=293) · [Vector space scoring and cosine similarity](https://nlp.stanford.edu/IR-book/pdf/irbookonlinereading.pdf#page=161)
