<p align="center">
  <img src="tenant_trail/assets/branding/logo.png" alt="Tenant Trail logo" width="110">
</p>

<h1 align="center">Tenant Trail · AI</h1>
<h3 align="center">On-device repair assistance for a tenant–landlord maintenance app:<br>category suggestion, urgency review, photo checks, similar-report search and repair-time estimates</h3>

<div align="center">

![Flutter](https://img.shields.io/badge/Flutter-App-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-On--device%20inference-0175C2?style=flat-square&logo=dart&logoColor=white)
![Python](https://img.shields.io/badge/Python-Training%20%26%20evaluation-3776AB?style=flat-square&logo=python&logoColor=white)
![Supabase](https://img.shields.io/badge/Backend-Supabase-3FCF8E?style=flat-square&logo=supabase&logoColor=white)
![Android](https://img.shields.io/badge/Release-Android%20v1.2.0-3DDC84?style=flat-square&logo=android&logoColor=white)

</div>

**Tenant Trail** is a Flutter app where tenants and landlords keep a shared record of rental repairs. This repository is the **AI final project** built on top of it. It adds help at the moments where the original app relied entirely on the user: choosing a category and urgency, attaching usable evidence, spotting a report that already exists, and judging how long repairs usually take.

The core is a **multinomial Naive Bayes** text classifier written from scratch in Python, exported as JSON and scored **in Dart on the phone**. Around it sit a **TF-IDF / cosine-similarity** search for similar open reports and a small set of transparent rules. The reporter always reviews a suggestion before it is applied.

> [!NOTE]
> The classifier is trained and evaluated on **synthetic** repair descriptions written by the team in English and Taglish. The results describe pipeline behavior on that test set. Accuracy on actual tenant reports remains unmeasured. See [Limitations](#12-limitations).

| | |
|---|---|
| **Course** | Artificial Intelligence |
| **Partner project** | [Tenant Trail](https://github.com/chapsuy/Tenant-Trail/tree/9cec75d512c8157de3f85738c91881614bb8871b) (Flutter and Supabase; base: `main` at `9cec75d5`) |
| **Android release** | [v1.2.0](https://github.com/loreyn-loreyn/Tenant-Trail-AI/releases/tag/v1.2.0) (demo mode, in-memory data) |
| **Video presentation** | [Presentation](presentation.mp4) |

---

## Contents

1. [Summary](#1-summary)
2. [Background: the Tenant Trail app](#2-background-the-tenant-trail-app)
3. [Problem and motivation](#3-problem-and-motivation)
4. [AI features at a glance](#4-ai-features-at-a-glance)
5. [Multinomial Naive Bayes repair-category classifier](#5-multinomial-naive-bayes-repair-category-classifier)
6. [Similar-report search using TF-IDF and cosine similarity](#6-similar-report-search-using-tf-idf-and-cosine-similarity)
7. [Supporting repair aids](#7-supporting-repair-aids)
8. [Implementation and integration](#8-implementation-and-integration)
9. [Results](#9-results)
10. [Testing and verification](#10-testing-and-verification)
11. [How to run](#11-how-to-run)
12. [Limitations](#12-limitations)
13. [Future enhancements](#13-future-enhancements)
14. [Project structure](#14-project-structure)
15. [Team and acknowledgements](#15-team-and-acknowledgements)
16. [References](#16-references)

---

## 1. Summary

| | |
|---|---|
| **Main algorithm** | Multinomial Naive Bayes with add-one smoothing, plus repair phrase rules, deciding whether to suggest one of 7 categories or leave the choice to the user |
| **Data** | 231 synthetic English/Taglish descriptions: 140 train · 34 validation · 57 test |
| **Model size** | 470-word vocabulary, one JSON asset bundled with the app |
| **Runs** | On the device after sign-in; category scoring uses the bundled model locally |
| **App regression** | The app displayed 47 suggestions across 57 cases. Of these, 45 matched and two were manual-review cases. The phrase rules were developed with visibility into this set. |
| **Similar-report retrieval** | TF-IDF + cosine similarity over open reports for the same unit, returning up to 3 possible duplicates |
| **Also added** | Urgency review, photo quality check, repair summary, median repair time per category |

---

## 2. Background: the Tenant Trail app

Tenant Trail is a Flutter application for documenting maintenance issues in rental properties. Its role-based workflow gives tenants and landlords one shared repair record, backed by an in-memory demo store or Supabase. The AI integration uses the partner’s pinned `main` version. See [How to run](#11-how-to-run) for setup.

1. A **landlord** registers a rental unit through Add New Unit and invites a tenant with a six-digit code.
2. A **tenant or landlord** logs a maintenance report for a unit, chooses a category and an urgency, and can attach photos.
3. The landlord proposes a repair visit and updates the status. The tenant follows the timeline and responds to scheduling proposals.
4. **Issue Details** keeps the status trail, schedule, notes and photo evidence together. A resolved record can be exported as a PDF.

The base app includes email and Google sign-in, password recovery through the `tenanttrail://reset-password` deep link in cloud mode, Terms of Service and Privacy Policy screens, and profile photo selection for both roles.

**Primary users:** tenants who report problems and follow progress, and landlords who review requests and coordinate repairs.

### What the AI project adds

| Original workflow | AI project contribution |
|---|---|
| Users type a description, then pick a category and urgency themselves. | The form can **suggest a category** (classifier + phrase rules) and **suggest an urgency** from cue words. The user confirms or ignores each suggestion. |
| Users attach photos and browse the timeline. | The form can **flag a dark or low-detail photo** and **surface similar open reports** for the same unit before a duplicate is filed. |
| Users read the issue history; landlords review repairs from the home screen. | Issue Details has a one-tap **repair summary**. Landlord Home can show the **median time to resolution** per category. |

---

## 3. Problem and motivation

1. **Choosing a category is a guess for many tenants.** A tenant knows that "water keeps pooling in the sink", not whether that is Plumbing or Water Leakage. Incorrect categories can make reports harder to review and compare.
   → This is a **short-text classification** problem. The description already carries the signal, so a classifier can read it, *as long as it knows when not to guess*.
2. **Urgency and evidence quality are inconsistent.** "No water" and "small paint scuff" can arrive with the same urgency, and a dark photo can obscure the reported damage.
   → Transparent cue rules and a simple image measurement can prompt the reporter without deciding for them.
3. **The same problem gets reported twice.** Two people in one unit can each report the same leak.
   → This is an **information-retrieval** problem: rank existing open reports by textual similarity and let the reporter inspect them.
4. **Landlords lack a reference point for repair times.** The history is in the app but not summarized.
   → A median over completed cases gives a robust, explainable estimate.

---

## 4. AI features at a glance

Category suggestion uses the project’s only trained model. The other features use retrieval, phrase rules, image statistics, selection from recorded events and notes, or a historical median.

| Feature | Where in the app | Method | What the user sees |
|---|---|---|---|
| **Category suggestion** | Log Issue → **Suggest category with AI** | Phrase rules, then multinomial Naive Bayes with a log-score margin | One category to apply or cancel; a short list when rules match multiple categories; or *"No AI suggestion. Choose a category manually."* |
| **Urgency review** | Log Issue → **Review urgency** | Cue-phrase rules with negation handling | *"Suggested urgency: Mid. Your description mentions 'no water'."* A High chosen by the user is never lowered. |
| **Photo quality** | Log Issue, after attaching a photo | Brightness and neighbouring-pixel differences on a ≤128 px preview | A prompt that the photo looks very dark or has little visible detail |
| **Similar reports** | Log Issue → **Check similar reports** | TF-IDF weighting + cosine similarity on open reports for the same unit | Up to 3 possible matches to open and inspect |
| **Repair summary** | Issue Details → **Summary** | Recorded status, schedule and history, plus one quoted recent note chosen by action words | A short dialog of what is recorded, without generated text |
| **Repair time estimate** | Landlord Home → **Repair time estimates** | Median elapsed time for each category with at least three usable cases among the 12 most recently updated resolved reports | E.g. *"2 d 4 hr (5 completed)"*, or *"more history needed"* below 3 cases |

Examples from the test suite: *"broken doorknob"* → Structural Damage, *"water keeps pooling the sink"* → Plumbing, *"water pooling under the sink"* → Water Leakage, *"Barado yung lababo"* → Plumbing, *"May daga sa ilalim ng kitchen sink"* → Pest Control, *"Need help ASAP."* → no suggestion.

---

## 5. Multinomial Naive Bayes repair-category classifier

### 5.1 Why multinomial Naive Bayes?

- **Short text, little data.** Repair descriptions are one or two sentences, and the labelled set is small. Multinomial Naive Bayes is a standard approach for classifying text using counts of word occurrences. [McCallum and Nigam (1998)](https://cdn.aaai.org/Workshops/1998/WS-98-05/WS98-05-007.pdf)
- **Interpretable.** Every score is a sum of per-word log-probabilities, so a suggestion can be traced to the words that caused it.
- **Portable.** The fitted model is a table of numbers. It ships as one JSON file and is scored with a few lines of Dart, with no ML runtime on the phone.
- **Supports a display threshold.** The app uses the gap between the two highest log scores to decide when to offer the top category.

### 5.2 Dataset

[`ai/data/reports.json`](ai/data/reports.json) holds **231** synthetic repair descriptions written by the team in English and Taglish, in fixed splits:

| Split | Per category (×7) | Manual review | Total | Used for |
|---|---:|---:|---:|---|
| Train | 20 | 0 | **140** | Fitting word counts and priors |
| Validation | 4 | 6 | **34** | Choosing the suggestion thresholds |
| Test | 7 each, except 8 Structural Damage | 7 | **57** | Held-out model evaluation and app regression |

**Categories:** Appliances, Cleaning and Sanitation, Electrical, Pest Control, Plumbing, Structural Damage, Water Leakage (the app's own dropdown).
**Manual review** marks descriptions where no single category should be suggested: requests that are not repairs ("I need a copy of my lease"), vague ones ("Need help ASAP."), and ones naming two problems ("The breaker trips and rainwater is dripping from the roof").

The loader checks for duplicate descriptions across the splits after normalization. It explicitly allows the punctuation-only validation example used to test abstention.

### 5.3 How it works

**Tokenizer.** Lowercase, keep alphabetic runs `[a-z]+`, and drop a small English + Filipino stop-word list (`the, my, please, yung, ang, ng, sa, na, may, …`). The app also folds accented vowels (`walàng` → `walang`) before tokenizing.

**Training** (add-one / Laplace smoothing over vocabulary *V*, |*V*| = 470):

```
P(c)     = (# training descriptions in c) / (# training descriptions)
P(w | c) = (count(w, c) + 1) / (Σ_w' count(w', c) + |V|)
```

**Scoring** in log space, counting only words in the vocabulary:

```
score(c) = log P(c) + Σ_w  n(w) · log P(w | c)        n(w) = times w appears
margin   = score(best) − score(second best)
```

Naive Bayes assumes words are independent given the category, so word order is ignored.

**Decision policy.** Suggest the top category only if

```
known_terms ≥ 1   and   margin ≥ 0.75
```

These thresholds were chosen on the **validation** set. Every combination of `known_terms ∈ {1, 2, 3}` and `margin ∈ {0.25, 0.75, 1.25, 1.75, 2.25, 3.0}` was scored as **+1 per correct suggestion, −2 per wrong suggestion, 0 for staying quiet**, so a wrong suggestion costs twice what a correct one earns.

**Worked example** (test set): *"The shower flow has dropped to a tiny stream."* has 2 known words. Plumbing ranks first with a margin of **0.87 ≥ 0.75**, so Plumbing is suggested.

### 5.4 Phrase rules in front of the model

The app checks repair phrase rules ([`repair_text_signals.dart`](tenant_trail/lib/features/log_issue/data/repair_text_signals.dart)) **before** the model. Rules cover short expressions such as `doorknob`, `breaker trips`, `walang kuryente`, `ipis`, and `basura`, as well as combinations of fixtures and symptoms (`sink` + `clog` → Plumbing; water + `ceiling`/`under the sink` → Water Leakage).

```mermaid
flowchart TD
    D["Description"] --> R{"How many categories<br/>match the phrase rules?"}
    R -->|exactly one| S["Suggest that category"]
    R -->|two or more| C["Ask: which issue are you reporting?<br/>(matching categories + Choose manually)"]
    R -->|none| NB["Naive Bayes score in Dart"]
    NB --> T{"known_terms ≥ 1<br/>and margin ≥ 0.75?"}
    T -->|yes| S
    T -->|no| M["No suggestion: choose manually"]
    S --> A["Apply category / Cancel"]
```

---

## 6. Similar-report search using TF-IDF and cosine similarity

**Goal:** before a report is submitted, show existing **open** reports for the **same unit** that may describe the same problem ([`similar_reports.dart`](tenant_trail/lib/features/log_issue/data/similar_reports.dart)).

**Candidates.** Up to 4 pages × 25 entries of the user's own timeline (the same records they are already allowed to see), keeping issues for the selected unit that are not drafts and not Resolved or Declined.

**Term normalization.** The search retains room terms and maps aliases such as `kusina` to kitchen, `cr` and `banyo` to bathroom, `sala` to living room and `kwarto` to bedroom. Other variants are merged: `leaking/drips/puddle/tumutulo → leak`, `faucet → tap`, `outlet → socket`, `blocked/barado → clog`, `lababo → sink`.

**Weighting and similarity** over the *N* candidate reports:

```
w(t, d)   = (1 + ln tf(t, d)) · (1 + ln((N + 1) / (df(t) + 1)))
sim(q, d) = Σ_shared w(t, q)·w(t, d)  /  (‖q‖ · ‖d‖)
```

Terms that appear in fewer candidate reports get more weight; cosine similarity compares the direction of the two vectors, and normalizes by their lengths. [Manning et al. (2008), chapter 6](https://nlp.stanford.edu/IR-book/pdf/irbookonlinereading.pdf#page=161)

**Rules on top of the score:**

| Rule | Why |
|---|---|
| The new description needs ≥ 2 distinct terms, and a candidate must share ≥ 2 terms | One shared word ("sink") is not evidence of the same problem |
| Skip a candidate if one side says *clog* and the other *leak* (and not both) | A blocked sink and a leaking sink are different repairs |
| Skip a candidate when both descriptions name rooms and have no room in common | A sink leak in the kitchen and one in the bathroom can be distinct. A description with no named room remains eligible. |
| Keep scores ≥ 0.28, sort by score (newer first on ties), return the top 3 | Few, inspectable suggestions |

---

## 7. Supporting repair aids

The reporter confirms any urgency change and decides whether to keep a flagged photo. The summary and estimate display information from existing records.

**Urgency review** ([`repair_urgency.dart`](tenant_trail/lib/features/log_issue/data/repair_urgency.dart)). Phrases are checked in order:

| Suggests | Example cues (English and Tagalog) |
|---|---|
| **High** | sparks, burning smell, *amoy sunog*, smoke (not "smoke alarm/detector"), gas leak, flood, electrical shock, ceiling collapse, exposed wires |
| **Mid** | no water / no power, *walang tubig / kuryente*, won't flush / close / lock / drain, blocked drain |
| **Low** | cosmetic, paint scuff, small scratch, chipped paint |

The rules recognize a gas smell, electric shock, fire and a ceiling that fell or caved in. They distinguish flooding from a floodlight, fire from fire safety equipment, and loss of water from a phrase such as “no water leak.” Negated hazards such as “no gas smell,” “no fire” and “no shock” are removed first, so *"No sparks. The light flickers."* gives no suggestion. If the user already chose High, a lower suggestion is not offered.

**Photo quality** ([`evidence_quality.dart`](tenant_trail/lib/features/log_issue/data/evidence_quality.dart)). The photo is decoded to a preview whose longest side is at most 128 px and converted to a brightness value using the BT.709 coefficients `Y = 0.2126R + 0.7152G + 0.0722B`. [ITU-R BT.709-6](https://www.itu.int/dms_pubrec/itu-r/rec/bt/R-REC-BT.709-6-201506-I!!PDF-E.pdf#page=6)

```
dark        if  mean(Y) < 45  and  share of pixels with Y < 60 > 80%
low detail  if  mean absolute horizontal and vertical neighbor difference < 2.4
```

If the preview cannot be decoded, the form skips the quality prompt and continues through its usual photo flow.

**Repair summary** ([`repair_summary.dart`](tenant_trail/lib/features/issue_details/utils/repair_summary.dart)). Shows the current status, the latest history event and, while the issue is open, the schedule. It then quotes one original note: of the 5 most recent notes, the newest containing an action word (*booked, scheduled, ordered, replaced, repaired, fixed, inspected, confirmed, waiting, tomorrow, …*), otherwise the newest note. The summary only selects text; it does not generate any.

**Repair time estimate** ([`resolution_estimates.dart`](tenant_trail/lib/features/home/landlord/resolution_estimates.dart)). Uses up to 12 resolved issues, ordered by their last update time. For each, elapsed time runs from the first *Reported* event to the last *Resolved* event; issues with a missing or out-of-order timestamp are skipped. The **median** per category is shown once a category has **at least 3** cases. The median is used because one unusually slow repair would distort a mean.

---

## 8. Implementation and integration

### 8.1 Architecture

```mermaid
flowchart LR
    subgraph Offline["Offline · Python (ai/)"]
        DS[("reports.json<br/>231 descriptions")] --> EXP["experiment.py<br/>train · tune · evaluate"]
        EXP --> RES["artifacts/results.json"]
        EXP --> MJ[("artifacts/model.json")]
    end
    MJ -- copied to --> AS[("tenant_trail/assets/ai/<br/>repair_category_model.json")]
    subgraph App["Tenant Trail · on-device (Dart)"]
        AS --> LD["category_model_asset.dart<br/>loads once"]
        LD --> CS["CategorySuggester<br/>rules → Naive Bayes"]
        CS --> F["Log Issue form"]
        U["repair_urgency.dart"] --> F
        Q["evidence_quality.dart"] --> F
        SR["similar_reports.dart"] --> F
        REPO[("Issue repository<br/>mock or Supabase")] --> SR
        REPO --> SUM["Issue Details · Summary"]
        REPO --> EST["Landlord Home · estimates"]
    end
    MJ -. parity .-> CHK["integration/check.dart"]
    AS -. regression .-> EVA["integration/evaluate_app.py"]
```

The issue repository supplies records for similarity search, summaries, and estimates. The form applies category and urgency suggestions after user confirmation and submits the completed report through the configured repository.

### 8.2 File map (everything added for the AI project)

| Path | Purpose |
|---|---|
| [`ai/data/reports.json`](ai/data/reports.json) | Labelled descriptions and fixed splits |
| [`ai/experiment.py`](ai/experiment.py) | Naive Bayes training, threshold selection, evaluation, export; `predict` CLI |
| [`ai/artifacts/model.json`](ai/artifacts/model.json) | Exported model (vocabulary, log priors, log likelihoods, policy) |
| [`ai/artifacts/results.json`](ai/artifacts/results.json) | Test metrics, confusion matrix, per-description predictions |
| [`ai/artifacts/app-regression.json`](ai/artifacts/app-regression.json) | Results of the app's scorer (rules + model) on the same test set |
| [`ai/integration/check.dart`](ai/integration/check.dart), [`category_suggester.dart`](ai/integration/category_suggester.dart) | Python ↔ Dart parity check for the statistical model |
| [`ai/integration/evaluate_app.py`](ai/integration/evaluate_app.py) | Runs the app's own Dart scorer and bundled asset on the test set |
| [`tenant_trail/assets/ai/repair_category_model.json`](tenant_trail/assets/ai/repair_category_model.json) | Model bundled with the app (identical to `model.json`) |
| [`tenant_trail/lib/features/log_issue/data/`](tenant_trail/lib/features/log_issue/data/) | `category_suggester.dart`, `category_model_asset.dart`, `repair_text_signals.dart`, `repair_urgency.dart`, `evidence_quality.dart`, `similar_reports.dart` |
| [`log_issue_form.dart`](tenant_trail/lib/features/log_issue/widgets/log_issue_form.dart) | **Integration:** the three Log Issue buttons, dialogs and photo prompt |
| [`issue_details_screen.dart`](tenant_trail/lib/features/issue_details/issue_details_screen.dart), [`repair_summary.dart`](tenant_trail/lib/features/issue_details/utils/repair_summary.dart) | **Integration:** Summary dialog |
| [`landlord_home_screen.dart`](tenant_trail/lib/features/home/landlord/landlord_home_screen.dart), [`resolution_estimates.dart`](tenant_trail/lib/features/home/landlord/resolution_estimates.dart) | **Integration:** Repair time estimates dialog |
| [`test/ai_category_suggestion_test.dart`](tenant_trail/test/ai_category_suggestion_test.dart), [`test/repair_assistance_test.dart`](tenant_trail/test/repair_assistance_test.dart) | AI unit and widget tests |

### 8.3 On-device processing and privacy

- Category, urgency and photo checks run entirely on the device. Nothing extra is sent to a server for them.
- Similar-report search and repair-time estimates read only records the signed-in user can already see through the normal repository (Row-Level Security applies in cloud mode).
- Report-assistance buttons appear on the signed-in report form. The summary is in Issue Details, and repair-time estimates are on Landlord Home. A widget test checks that the sign-in screen exposes no repair AI actions.
- If the model asset fails to load, the form says AI suggestions are unavailable and manual selection keeps working.

---

## 9. Results

The model was trained on the training split and its display policy was chosen on validation. The model-only column below is the held-out result on team-authored descriptions. The app column measures regression on the same descriptions: some test wording was visible during phrase-rule development, and some examples also appear in the Flutter tests. The app figure is therefore optimistic as an estimate for new reports. [Model results](ai/artifacts/results.json) · [App regression](ai/artifacts/app-regression.json)

### 9.1 Statistical model and app on the same 57 descriptions

| Measure | Model only (held out) | App with phrase rules (known regression set) |
|---|---:|---:|
| Coverage across all descriptions | 41/57 (71.9%) | 47/57 (82.5%) |
| Matched labels among displayed suggestions | 38/41 (92.7%) | 45/47 (95.7%) |
| Wrong category on 50 categorized descriptions | 1 | 0 |
| Single suggestions on 7 manual-review descriptions | 2 | 2 |
| Categorized descriptions left to the reporter | 11/50 | 5/50 |

Before applying its display threshold, the model ranked the correct category first on **44 of 50 (88.0%)** categorized cases. Macro-F1 was **0.875**, and the most frequent test class represented **16.0%** of categorized cases.

**Additional synthetic evaluation.** The 24 synthetic English and Taglish cases were prepared with prior knowledge of the phrase rules and test examples. The labels were fixed before scoring. This is a non-blind behavioral check. The model alone matched 14 of 14 suggestions across 24 cases. The app matched 15 of 17 suggestions and gave a category to one of three manual-review cases. Independent evaluation on human-authored reports remains outstanding. [Examples](ai/data/holdout.json) · [Results](ai/artifacts/holdout-results.json)

### 9.2 Per-category results (model's top-ranked category, before threshold)

| Category | Precision | Recall | F1 | Test support |
|---|---:|---:|---:|---:|
| Appliances | 0.875 | 1.000 | 0.933 | 7 |
| Cleaning and Sanitation | 0.875 | 1.000 | 0.933 | 7 |
| Electrical | 0.875 | 1.000 | 0.933 | 7 |
| Pest Control | 1.000 | 0.857 | 0.923 | 7 |
| Plumbing | 0.875 | 1.000 | 0.933 | 7 |
| Structural Damage | 1.000 | 0.500 | 0.667 | 8 |
| Water Leakage | 0.750 | 0.857 | 0.800 | 7 |

Structural Damage is the weakest class for the model alone. Several of its test descriptions rely on words absent from the 470-word training vocabulary (`guardrail`, `bowing`, `flexes`, `bitak`, `sahig`), so the remaining words point elsewhere: *"The guardrail on the landing moves when leaned on."* ranked Cleaning and Sanitation with one known word, and *"The bathroom ceiling has started bowing"* ranked Electrical. Both stayed below the margin, so no suggestion was shown. In the app, the phrase rules catch two of these (`floor flexes` and `bitak` → Structural Damage); adding training examples or rules for the others is listed under future work.

### 9.3 Error analysis

**Model alone, wrong category (1):** *"The bedroom floor flexes under my weight."* → Water Leakage (expected Structural Damage, margin 1.13). The phrase rule `floor (flex…)` catches it in the app.

**App suggestions on manual-review descriptions (2)**

| Description | App suggested | Why it is a judgement call |
|---|---|---|
| "Something smells in the bathroom." | Cleaning and Sanitation | Names a place and a symptom, not the source |
| "The door buzzer stopped working after someone moved out." | Electrical | Plausibly electrical, but labelled for review |

“Basag ang doorknob.” has the corrected reference label Structural Damage. The app matched it through the doorknob rule. The model alone recognized zero vocabulary terms and deferred.

Every app mismatch is a case where it spoke when the label said "let the user choose". None assigned a wrong category to a clearly categorized report.

---

## 10. Testing and verification

| Check | How | What it verifies |
|---|---|---|
| **Python ↔ Dart parity** | `dart ai/integration/check.dart` | The Dart scorer gives the same suggestion as Python on all 57 test descriptions, and stays quiet on blank and punctuation-only input |
| **App regression** | `python ai/integration/evaluate_app.py tenant_trail` | Refuses to run if the bundled asset differs from `model.json`, then scores the test set with the app's own `category_suggester.dart` (rules + model) and writes `app-regression.json` |
| **Category examples** | `repair_assistance_test.dart` | Short, colloquial and Taglish phrases map to the expected category; vague or two-problem text gives no single suggestion |
| **Urgency** | `repair_assistance_test.dart` | High / Mid / Low cues, negations ("No sparks"), "smoke alarm" not treated as smoke |
| **Similar reports** | `repair_assistance_test.dart` | Other units, drafts and closed tickets are excluded |
| **Summary and estimates** | `repair_assistance_test.dart` | The summary quotes a recent action note unchanged; estimates use status events and skip missing timestamps |
| **Form behaviour** | `ai_category_suggestion_test.dart` | A suggestion needs confirmation (apply / cancel); uncertain reports show the manual message; a possible duplicate opens the existing report and its summary; the sign-in screen exposes no AI actions |

Run the full app suite with `flutter test` from `tenant_trail/`. 

---

## 11. How to run

**Requirements.** The locked dependencies require Flutter ≥3.47.0 and Dart ≥3.14.0 and <4.0.0. [SDK constraints](tenant_trail/pubspec.lock). The app was tested with Flutter 3.50.3. Training and evaluation use Python 3 with the standard library. [Flutter SDK archive](https://docs.flutter.dev/install/archive) · [App package configuration](tenant_trail/pubspec.yaml)

### 11.1 Try the app (demo mode, no setup)

```bash
cd tenant_trail
flutter pub get
flutter run
```

Sign in as `tenant@tenanttrail.demo` or `landlord@tenanttrail.demo` (password `password123`). Open **Log Issue**, type a description such as *"Barado yung lababo"* and tap **Suggest category with AI**, **Review urgency** or **Check similar reports**. Cloud mode uses a configured Supabase project and the `BACKEND_MODE=cloud`, `SUPABASE_URL`, and `SUPABASE_ANON_KEY` Dart defines. [Backend configuration](tenant_trail/lib/backend/config/app_config.dart) The [earlier Android demo release](https://github.com/loreyn-loreyn/Tenant-Trail-AI/releases/tag/v1.2.0) predates this integration update.

### 11.2 Retrain, update the app and verify

**PowerShell (Windows):**

```powershell
cd ai
python experiment.py evaluate
Copy-Item artifacts/model.json ../tenant_trail/assets/ai/repair_category_model.json
dart integration/check.dart
python integration/evaluate_app.py ../tenant_trail
```

**bash (macOS / Linux):**

```bash
cd ai
python3 experiment.py evaluate
cp artifacts/model.json ../tenant_trail/assets/ai/repair_category_model.json
dart integration/check.dart
python3 integration/evaluate_app.py ../tenant_trail
```

`experiment.py evaluate` rewrites `artifacts/model.json` and `artifacts/results.json` and prints the summary metrics. `evaluate_app.py` needs `dart` on the PATH (or `--dart <path>`).

**Additional synthetic evaluation.** From `ai/`, use the supplied `data/holdout.json` as an array of `[label, description]` pairs covering all seven categories and Manual review. The evaluator uses the frozen model and app rules and writes both sets of metrics to `artifacts/holdout-results.json`.

```bash
python integration/evaluate_app.py ../tenant_trail --holdout data/holdout.json
```

**Score a single description:**

```bash
cd ai
python experiment.py predict "The shower flow has dropped to a tiny stream."
# {"suggestion": "Plumbing", "top_category": "Plumbing", "log_margin": 0.869..., "known_terms": 2}
```

This uses the statistical model only. The app applies the phrase rules first (section 5.4).

**Add training data.** Add labeled examples to the `train` split, rerun the export and verification commands, and rebuild the app. Keep the fixed test set separate when comparing versions.

> [!TIP]
> The evaluator computes SHA-256 from the bundled asset bytes after normalizing CRLF to LF. It checks the parsed asset against the exported model before scoring.

---

## 12. Limitations

- **Synthetic evaluation.** The 57 test descriptions were written by the team. Performance on real tenant reports, and whether tenants and landlords find the suggestions useful, are unmeasured.
- **Small, fixed vocabulary.** The 140 synthetic training descriptions include seven in Tagalog or Taglish and no deliberately misspelled examples. The model knows 470 words. For example, “toliet is cloged” yields no category suggestion. Regional wording, misspellings, negation ("not leaking anymore") and descriptions that combine several problems can change or suppress the result. Phrase rules can match words whose meaning depends on context.
- **Manual-review cases.** The app made a single suggestion on 2 of 7 descriptions labelled for review. The user still confirms, but a confident-looking suggestion can anchor a choice.
- **Rule-based aids are only as good as their lists.** Urgency cues and photo thresholds are hand-set; a well-lit photo of the wrong thing passes the photo check.
- **Bounded search.** Similar-report search looks at up to 100 recent timeline entries; older open reports for the same unit are not considered.
- **Estimates describe the past.** Repair-time medians summarize up to 12 resolved issues ordered by last update time. They describe historical elapsed times for each category.
- **Connectivity.** Category, urgency and photo checks work offline after sign-in. Sign-in, fetching reports and syncing depend on the configured backend. The Android release uses in-memory demo data.

---

## 13. Future enhancements

- **Evaluate on real reports:** an independently labelled sample of consented, de-identified local reports, with coverage and wrong-suggestion rates measured separately for English, Taglish and ambiguous text, before changing the vocabulary or thresholds.
- **Learn from confirmations:** log (with consent) whether the user applied, changed or cancelled a suggestion, and retrain on that feedback.
- **Handle multi-problem reports:** offer to split a report that names two problems into two issues.
- **Compare models:** logistic regression or character n-grams (more robust to misspellings) once more data exists.
- **Widen the Structural Damage vocabulary** (guardrails, bowing ceilings, lifting floor tiles), the weakest class in testing.
- **Calibrate the photo check** on real evidence photos, and add blur detection.

---

## 14. Project structure

```text
Tenant-Trail-AI/
├── README.md                           ← this documentation (AI final project)
├── presentation.mp4                    ← video presentation
├── ai/                                 ← training and evaluation (Python, standard library only)
│   ├── experiment.py                   ← train · tune · evaluate · export · predict
│   ├── data/reports.json               ← 231 labelled descriptions, fixed splits
│   ├── data/holdout.json               ← synthetic, non-blind evaluation examples
│   ├── artifacts/
│   │   ├── model.json                  ← exported model
│   │   ├── results.json                ← test metrics + per-description predictions
│   │   ├── holdout-results.json        ← results on the additional synthetic examples
│   │   └── app-regression.json         ← app scorer (rules + model) on the test set
│   └── integration/
│       ├── check.dart                  ← Python ↔ Dart parity
│       ├── category_suggester.dart     ← statistical scorer used by the parity check
│       └── evaluate_app.py             ← runs the app's scorer and asset
└── tenant_trail/                       ← pinned partner Flutter app with additive integrations
    ├── assets/ai/repair_category_model.json
    ├── lib/features/log_issue/data/    ← category, urgency, photo, similarity logic
    ├── lib/features/issue_details/     ← Summary dialog
    ├── lib/features/home/landlord/     ← repair time estimates
    ├── supabase/migrations/            ← database schema, 0000–0005
    └── test/                           ← includes ai_category_suggestion_test.dart, repair_assistance_test.dart
```

---

## 15. Team and acknowledgements

### Group members

| Name | GitHub |
|---|---|
| Sophia Loureine M. Bulanadi | [@loreyn-loreyn](https://github.com/loreyn-loreyn) |
| Kriztel C. Garcia | [@AintKiel](https://github.com/AintKiel) |
| Richard Crue Torres | [@RichardCrue](https://github.com/RichardCrue) |
| Michaella P. Balagtas | [@CIMALLEAH](https://github.com/CIMALLEAH) |

### Acknowledgements

The **Tenant Trail team** developed the original tenant and landlord workflows ([chapsuy/Tenant-Trail](https://github.com/chapsuy/Tenant-Trail/tree/9cec75d512c8157de3f85738c91881614bb8871b)). See also the [repository contributors](https://github.com/loreyn-loreyn/Tenant-Trail-AI/graphs/contributors).

---

## 16. References

1. McCallum, A., & Nigam, K. (1998). A comparison of event models for Naive Bayes text classification. *AAAI-98 Workshop on Learning for Text Categorization*. https://cdn.aaai.org/Workshops/1998/WS-98-05/WS98-05-007.pdf
2. Manning, C. D., Raghavan, P., & Schütze, H. (2008). *Introduction to Information Retrieval*. Cambridge University Press. [Ch. 13: Text classification and Naive Bayes](https://nlp.stanford.edu/IR-book/pdf/irbookonlinereading.pdf#page=293) · [Ch. 6: Scoring, term weighting and the vector space model](https://nlp.stanford.edu/IR-book/pdf/irbookonlinereading.pdf#page=161)
3. Russell, S., & Norvig, P. (2020). *Artificial Intelligence: A Modern Approach* (4th ed.). Pearson. [Chapter 12, section 12.6, Naive Bayes Models](https://aima.cs.berkeley.edu/contents.html)
4. ITU-R. (2015). *Recommendation BT.709-6*, section 3.2. [Derivation of the luma signal coefficients](https://www.itu.int/dms_pubrec/itu-r/rec/bt/R-REC-BT.709-6-201506-I!!PDF-E.pdf#page=6)
5. Flutter documentation, https://docs.flutter.dev · Riverpod documentation, https://riverpod.dev
6. Tenant Trail partner application. https://github.com/chapsuy/Tenant-Trail/tree/9cec75d512c8157de3f85738c91881614bb8871b
