<!-- SPDX-License-Identifier: GPL-3.0-only -->

# Coach architecture

GymPro is a fork of GymMane that adds a training and nutrition coach. The
coach is built as independent modules that sit beside the existing app instead
of inside it, so that each module can be switched off, the coaching logic can
be tested without the app, and changes from upstream GymMane keep merging
cleanly.

This document describes the architecture as built. The
[status table](#status) at the end says what exists. How to merge
upstream changes is covered in [UPSTREAM.md](UPSTREAM.md).

## Principles

1. **The packages are pure.** They use no Flutter, do no file or network I/O,
   never read the clock and never use randomness. Anything that depends on the
   date or time is passed in as a parameter (`today`, `now`), so the same input
   always produces the same output.
2. **The packages contain no exercise catalog.** The host app passes exercises
   in, so the packages work with any catalog.
3. **Only the adapter layer imports the packages.** `lib/coach/` translates
   between GymMane's types and the packages' types. Screens, widgets and state
   classes never import a coach package.
4. **Existing GymMane files are touched only at the listed seams.** Each seam
   is a change of one to three lines marked `// coach-seam`, and the full list
   is the [seams table](#seams) below. Everything else lives in new files.
5. **Every module has its own switch.** With all switches off, the app behaves
   exactly like upstream GymMane.

## Layers

```
┌──────────────────────── Flutter app (existing GymMane code) ────────────────────────┐
│  screens/  widgets/          state/*.dart (FitState mixins)                          │
│      │                            │   ▲                                              │
│      │  reads `fit.coach…`        │   │ coach seams: no-op virtual methods on        │
│      ▼                            ▼   │ FitCore, overridden by CoachState            │
│  lib/coach/ui/            lib/state/coach_state.dart ── persists one key: "coach"    │
│                                   │                                                  │
│                           lib/coach/  (adapters, host models, autonomy policy)       │
└───────────────────────────────────┼──────────────────────────────────────────────────┘
                                    │ the ONLY place that imports package:coach_*
        ┌───────────────┬───────────┴────────┬──────────────────┬──────────────────┐
        ▼               ▼                    ▼                  ▼                  │
 coach_nutrition   coach_recovery ──► coach_training ──► coach_progression         │
        │               │                    │                  │                  │
        └───────────────┴────────────────────┴──────────────────┴──► coach_kernel ◄┘
                       (pure Dart: no Flutter, no dart:io, no DateTime.now)
```

There are three layers:

- **Packages** hold the coaching rules. They know nothing about GymMane.
- **The adapter layer** (`lib/coach/`) converts GymMane objects into package
  values and package results back into GymMane objects.
- **The state mixin** (`CoachState`) connects the adapter layer to the app's
  state. `FitCore` declares a small set of coach methods that do nothing.
  `CoachState` overrides them. Existing code asks the seam first and falls
  back to its own logic when the seam has no answer, which is always the case
  when the module's switch is off.

## Packages

The packages live under `packages/` and follow the same convention as the
existing `packages/sync`: a path dependency, `publish_to: 'none'`, and their
own tests run with `dart test`.

| Package | Owns | Depends on |
|---|---|---|
| `coach_kernel` | Shared vocabulary: ids and enums, value types with JSON, date and rounding helpers, rule registry, all numeric constants, estimated one-rep max, set counting | nothing |
| `coach_progression` | Rep and effort prescription per exercise type, next-session and next-set load suggestions, training-status inference, warm-up ramp | kernel |
| `coach_training` | Block generation: split choice, volume targets, day placement, exercise selection, set distribution, strength phases, sport trims, carry-over of user edits, one-off session generator | kernel, progression |
| `coach_recovery` | Weekly review, fatigue flags, plateau detection, plan proposals, proposal validation and application (plan diffs) | kernel, progression, training |
| `coach_nutrition` | Calorie and macro targets, weigh-in trend, nutrition review | kernel |
| `coach_planner` | Plan design from the user's answers: training status from logs, answer and years, weekly volume from the time budget, split choice from a catalog of splits, rep variation, with the reasons and alternatives | kernel, progression, training |
| `coach_testkit` (dev only) | Fixture loader and JSON diff used by the five packages' tests | nothing |

Dependency rules:

- Dependencies point one way only, as in the table. There are no cycles, and
  a package never depends on a package that depends on it.
- `coach_kernel` depends on nothing. Every other coach package depends on it.
- `coach_nutrition` shares only the kernel with the training packages.
- `coach_testkit` is a dev dependency of the other coach packages. The app does not
  depend on it and it is not shipped.
- No package depends on Flutter or on the app.
- The packages contain no exercise catalog. The host passes exercises in as
  `ExerciseDef` values.

## Host integration

Everything the app adds for the coach is in `lib/coach/` and one state mixin.

```
lib/coach/
  coach.dart                  barrel; the only coach file screens and state import
  facade.dart                 CoachFacade: GymMane types in, GymMane or Coach* types out
  model/coach_data.dart       everything persisted under the "coach" key
  model/coach_profile.dart    goal, status, days, minutes, priority, lifestyle, plan-design answers
  model/coach_targets.dart    host values the progression module answers with (CoachRx, CoachSessionTarget, …)
  model/coach_choices.dart    host enums the screens can name (CoachGoal, CoachStatus, CoachBlockKind), CoachAnswers
  model/coach_plan.dart       host values of the plan module (CoachPlanInputs, CoachBuiltPlan, CoachOpeningSet, …)
  adapters/muscle_map.dart    16 coach muscles <-> 14 GymMane muscles
  adapters/equipment_map.dart GymMane equipment names -> coach equipment
  adapters/catalog_adapter.dart  Exercise -> ExerciseDef (uses coach_meta)
  adapters/history_adapter.dart  LoggedSession -> kernel LoggedSet
  adapters/exposure_adapter.dart LoggedSession -> one exercise's ExerciseHistory (exposures per session)
  adapters/category_adapter.dart Exercise -> coach Category (annotated, else a guess)
  adapters/block_input_adapter.dart  app state -> BlockInput (profile, place, logs, weight step)
  adapters/planner_input_adapter.dart  app state -> PlannerProfile (answers, body data, place's tags, logs)
  adapters/plan_writer.dart   BlockPlan -> Routine + weeklyPlan
  adapters/review_brief_adapter.dart  app state -> WeeklyReviewBrief (the AI weekly review's week)
  review/                     the AI weekly review, pure Dart: brief, prompt, reply parser, suggestion checks, store
  data/coach_meta.dart        generated: coaching attributes per GymMane exercise id
  policy/autonomy.dart        which proposals apply silently / with undo / on request
  ui/                         onboarding pages, why-sheet, proposal card, settings section
lib/state/coach_state.dart    `part of 'fit_state.dart'`: mixin CoachState
dev/coach_meta_gen.dart       regenerates data/coach_meta.dart
test/coach/                   host-side tests
docs/coach/                   ARCHITECTURE.md, UPSTREAM.md, BASELINE.md
```

### Naming rule for the boundary

The packages and GymMane both define types called `LoggedSet`, and helpers
such as `daysBetween`. Package symbols must therefore never be visible inside
`fit_state.dart` and its parts. The rule has three parts:

- `lib/coach/coach.dart` exports host-side symbols only, using explicit `show`
  lists. Every exported symbol is prefixed `Coach` (or `coach` for functions).
- Package types stay behind `CoachFacade`. The state mixin hands it GymMane
  objects (`LoggedSession`, `Exercise`, `Profile`, `Routine`) and gets back
  GymMane objects or `Coach*` values.
- Only files under `lib/coach/adapters/`, `lib/coach/facade.dart` and
  `lib/coach/model/` import `package:coach_*`.

## Modules and switches

| Module switch | Needs | User-visible effect when on |
|---|---|---|
| `progression` | nothing | Any exercise set to progression kind "Auto" gets coach load and rep targets, a first-set correction, and a reason line. Works on the user's own routines. |
| `plan` | `progression` | A generated block appears as routines in a "Coach" group with a weekly schedule; quick workouts target lagging muscles. |
| `recovery` | `plan` | Weekly review runs from logged data; deloads, swaps and volume changes arrive as proposals. Calendar deloads are superseded. |
| `nutrition` | nothing | Suggested calorie and macro goals come from the coach; weigh-in trend proposes adjustments. Manually set goals always win. |
| `review` | nothing | The AI weekly review: copy a prompt with the week's data to an AI of the user's choice, paste its reply back, save it; its suggestions arrive as proposals that always ask. With no stored on/off it is on while any other module is on (so existing coach users get it and all-off stays upstream); a stored on/off wins. |

Switches live in `coach.on` inside the persisted state. An absent `coach` key
means all switches are off. That is the state of every existing GymMane
backup, so restoring an upstream backup changes nothing.

## Seams

A seam is an edit to a file that already exists in GymMane. This table is the
complete list. Each edit is one to three lines and carries the comment
`// coach-seam`. A test, `test/coach/seam_audit_test.dart`, counts the markers
per file against this table, so an unplanned touch point fails CI.

If a change needs to touch an existing file that is not listed here, either
move the code into `lib/coach/` or add a row to this table in the same change.

| File | Seam | Status |
|---|---|---|
| `pubspec.yaml` | six path dependencies (`coach_planner` added with the smart planner) | done |
| `lib/state/fit_core.dart` | block of no-op virtual methods (`coachNextPlan`, `coachOpeningSets`, `coachDefaultPicks`, `coachFocusMuscles`, `coachSetLogged`, `coachWarmupSets`, `coachTargetLabel`, `coachWhy`, `coachWeeklySetTarget`, `coachDeloadWeek`, `coachNutritionGoals`, `coachRestGoals`, `coachTick`, `coachLighten`, `coachShapeSession`, `coachMuscleSetsThisWeek`, `coachSportDay`) | done |
| `lib/state/fit_state.dart` | import of `lib/coach/coach.dart`, `part`, mixin in the `with` list, one line each in `loadFromStore`, `toJson`, `applyBackup`, `resetAllData`; `coachTick()` at the end of `loadFromStore` | done |
| `packages/sync/lib/sync.dart` | `coach` merges atomically (newest wins) | done |
| `lib/models/progression.dart` | `ProgressKind.auto` appended at the end of the enum | done |
| `lib/state/workout_state.dart` | `_nextPlan`, `toggleSet`, `nextWhy` and `_warmupFor` each ask the seam first; `_nextPlan` lets Auto fall back to Linear while the progression module is off; `_openingSetsRaw` asks the seam first (handing it the planned sets, by which the coach knows the routine); `startFocusWorkout` and `_defaultPicks` ask the seam first; `finishSession` calls `coachTick()` after a workout is saved; `_beginSession` lets the coach shape a coach routine's workout (`coachShapeSession`) and `_lighten` asks the seam first (`coachLighten`) | done |
| `lib/widgets/progression_sheet.dart` | "Auto" option: its name, its hint, offered only while the progression module is on (or already chosen), and choosing it stores the coach's rep range | done |
| `lib/screens/session_screen.dart` | import of the barrel; `build` hands the coach's one-shot requests (first-set correction toast with Undo, the effort question) to `coachSessionPrompts`; the coach's target line (`CoachTargetLine`, which opens the why-sheet) right under `_nextRow`; on the workout summary, the soreness row (`CoachSorenessRow`) under the check-in card | done |
| `lib/screens/onboarding_screen.dart` | import of the barrel; the coach's pages (`coachOnboardingPageCount`, four since the smart planner) appended to the `PageView` list, numbered from `_last - coachOnboardingPageCount + 1`; the page count; `_finish` hands the answers to `coachFinishOnboarding` | done |
| `lib/screens/home_screen.dart` | import of the barrel; the block and its week in the hero card's subtitle; "Why this plan" under it (`CoachPlanWhy`); the coach's slot (`CoachHomeSlot`: proposals, notes, hints, the soreness row) under the day's card in the phone layout, and as a card of the desktop layout's flow after the day's card while it has something to show (`coachShowsHomeSlot`); the week ahead (`CoachWeekAhead`: the routines planned for the next six days, or the next rotation steps) right after the slot, in both layouts, while anything is planned ahead; in the week strip, a ball on a day with a logged sport session, on the done color once the day has come (four lines); "Train anyway" on a rotation's rest day opens the start sheet too while sport sessions can be logged | done |
| `lib/screens/nutrition/cards.dart` | the hero card's Training day / Rest day label also shows while the coach's rest-day goals apply | done |
| `lib/services/report_content.dart` | the report's rest-day goals line also shows the coach's rest-day goals | done |
| `lib/screens/start_sheet.dart` | import of the barrel; "Log a sport session" (`CoachLogSportOption`) after the start options | done |
| `lib/widgets/day_off_sheet.dart` | import of the barrel; the "Sport session" line (`coachDayOffSportItems`) after "I trained" | done |
| `lib/screens/progress_screen.dart` | import of the barrel; in the day sheet, "Rest day" only without a logged sport session (two lines), and the logged sport sessions (`CoachDaySports`) above "Log a workout"; while Nutrition holds the library's tab, the exercise library's way in: on wide screens a barbell button (`CoachLibraryButton`) before the header's pill, on phones a row (`CoachLibraryRow`) under the title, where the header has no room for it; the weekly review card (`CoachWeeklyReviewCard`) after the hero row, in the wide card list while the review module is on and in the phone list (drawing nothing while it is off) | done |
| `lib/screens/exercises_screen.dart` | import of the barrel; while the library was opened on top of another page (route stack not empty), a back arrow (`CoachLibraryBack`) left of the title, and the title moves right by `coachLibraryBackRoom` | done |
| `lib/screens/train_screen.dart` | import of the barrel; the quick-workout length chips (`CoachQuickMinutes`) above the review list | done |
| `lib/state/settings_state.dart` | `deloadWeek` asks the seam first; `homeOrderShown` leaves out the Nutrition card, so Home, its order sheet and its preview never show it: Nutrition is in the bar while it is on and nowhere while it is off (two lines) | done |
| `lib/state/stats_state.dart` | `muscleSetsThisWeek` asks `coachMuscleSetsThisWeek` first; `muscleHeatThisWeek` asks `coachWeeklySetTarget` per muscle before the app's own per-muscle goal (`_heat`); `daysDoneThisWeek` also counts a day with a logged sport session (`coachSportDay`) | done |
| `lib/services/home_widget_bridge.dart` | the widget's week marks a day with a logged sport session done (`coachSportDay`) | done |
| `lib/state/nutrition_state.dart` | `suggestedGoals` asks the seam first; `goalsFor` takes the coach's rest-day goals (`coachRestGoals`) when the user has none; `isTrainingDay` also counts a day with a logged sport session (`coachSportDay`); `setNutritionBeta(false)` while Nutrition is open goes Home; `goNutrition` empties the route stack, so every way in (bar, sidebar, widget, supplements link, a shared food or meal plan) opens Nutrition as the tab | done |
| `lib/screens/nutrition_screen.dart`, `lib/screens/nutrition/settings.dart` | import of the barrel (for its part `nutrition/settings.dart`); the coach's goals card (`CoachGoalsCard`) under the goals sheet's title; Nutrition is always a tab: the header has no back arrow and the phone list leaves room for the bar | done |
| `lib/widgets/ui_kit.dart` | `ScreenHeader.onBack` is nullable; null draws no back arrow (every upstream caller passes one) | done |
| `lib/screens/settings_screen.dart` | "Coach" category: import of the barrel, the category, its title, its place in the Home group, its section | done |
| `lib/screens/about_screen.dart`, `README.md` | credit line, fork links | done |
| `lib/app/gymmane_app.dart`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/res/xml/shortcuts.xml`, `ios/Runner/Info.plist`; unmarked: `ios/Runner.xcodeproj/project.pbxproj`, `fastlane/metadata/android/*/title.txt`, `web/index.html`, `web/manifest.json` | app identity (name and application id); `gymmane_app.dart` takes the name from `coachAppName` (import of the barrel) | done |
| `lib/app/app_shell.dart` | import of the barrel; the wide-screen sidebar shows `coachAppName`; the bar's fourth tab comes from `coachSlotTab()` (Nutrition while it is on, else Exercises): `_routes`, `_go` and the slot's item (three lines); the sidebar's main list is a getter whose third entry is that tab (two lines), and the small list holds Exercises in Nutrition's place while Nutrition is on | done |
| `lib/state/fit_core.dart` (navigation) | `showNav` also holds for Nutrition, and not for the exercise library opened on top of Progress | done |
| `lib/state/fit_state.dart` (navigation) | `handleBack`: the library opened on top of another page goes back to it (upstream always opens the library as a tab, so it never gets there) | done |
| `android/app/src/main/kotlin/com/gymmane/app/NfcBridge.kt`, `android/app/src/main/AndroidManifest.xml` | app identity: NFC tags are written as `gympro://today`; the NFC alias and `isToday` also accept upstream's `gymmane://today`, so tags written before keep working | done |
| `android/app/src/main/kotlin/com/gymmane/app/ThemedWidget.kt`, `android/app/src/main/kotlin/com/gymmane/app/TodayWidgetProvider.kt` | GymPro product change (not a module): `bindThemedImage`/`bindThemedBitmaps` take an optional `route`, put in the tap's intent as `OPEN_EXTRA` (request code from the route); the Today widget passes `today`, so a tap opens the Today sheet, or steps back into a running workout, through upstream's existing `today` route. The other widgets pass nothing and open the app as before | done |
| `ios/Runner/*.lproj/InfoPlist.strings` | app identity: each permission text that names the app says GymPro (one marker per such line; the audit counts them per file) | done |
| `lib/l10n/app_en.arb`, `test/pending_translation_keys.txt` | new strings, added as each module needs them | in use (the credit, Settings › Coach, the modules) |
| `.github/workflows/coach-ci.yml` | new file, not a seam: analyzer, app tests and package tests on the `coach` branch | done |

Notes on the table:

- The files `lib/l10n/app_localizations*.dart` are generated from the ARB
  files by `flutter gen-l10n` and are committed. They change whenever a string
  is added. They are regenerated, never edited by hand, so they are not seams.
- `test/coach/seam_audit_test.dart` counts the literal text `coach-seam` per
  file (`// coach-seam` in Dart and Kotlin, `# coach-seam` in YAML, an XML
  comment in XML) and compares it with a map of expected counts. Files that
  cannot carry a comment (`README.md`, `lib/l10n/app_en.arb`,
  `test/pending_translation_keys.txt`) are exempt by path, as are the
  generated `lib/l10n/app_localizations*.dart`.

## Persisted state

All coach data is stored under one key, `coach`, in the existing state blob.

```jsonc
"coach": {
  "v": 1,
  "on": { "progression": true, "plan": true, "recovery": true, "nutrition": false },
  "profile": { "goal": "lean_gain", "status": "intermediate", "days": [1,2,4,5], "minutes": 60,
               "priority": "lifting", "lifestyle": "lightly_active", "maxLiftDays": null,
               /* written only when set: */ "smartPlan": true, "style": "upper_lower",
               "sessionPref": "fewer_longer", "years": "one_to_three", "focus": ["glutes"],
               "strengthLifts": ["squat", "bench"], "knownLifts": { "squat": 140 }, "cardio": 2 },
  "sports": [],  "injuries": [],  "disliked": [],
  "sportLogs": [ { "id": "2026-11-26#1", "day": "2026-11-26", "sportId": "football", "intensity": "match", "minutes": 90 } ],
  "soreness": { "2026-11-12": { "hamstrings": "sore" } },
  "block": { /* BlockPlan.toJson(): kind, startsOn, weeks, splitKey, targets, weeklyTargets, sessions, selections */ },
  "routineIds": { "upper_a": "r1731…", "lower_a": "r1731…" },
  "proposals": [ { "id": "…", "kind": "standard_deload", "state": "pending|applied|dismissed", "payload": {}, "undo": {} } ],
  "review": { "lastWeekStart": "2026-11-09", "previousYesCount": 0, "checks": { "2026-11-02": 0, "2026-11-09": 2 } },
  "nutrition": { "phase": "gain", "multiplier": 1.65, "kcal": 2990, "lastAdjustOn": null }
}
```

| Key | Holds |
|---|---|
| `v` | Version of this shape |
| `on` | The module switches. `review` is written only once the user has switched it; absent, it follows the other modules |
| `profile` | The user's coaching profile: goal, training status, training days, session length, priority, lifestyle. A `smartPlan` profile also holds the plan-design answers (style, session preference, years of training, up to two focus muscles, strength lifts, known one-rep maxes, cardio sessions a week); its plan comes from the planner. Those keys are written only when set, so a profile from before the planner reads and writes back unchanged, and an older build keeps them through `extra`. A value that can't be read falls back to its default |
| `sports`, `injuries`, `disliked` | Lists the block generator takes into account |
| `sportLogs` | Sport sessions logged for one day, outside the weekly sports. Read entry by entry: one that cannot be read is dropped |
| `soreness` | Soreness reports, by date and muscle |
| `block` | The current generated block, as written by `BlockPlan.toJson()` |
| `routineIds` | The GymMane routine each block session was written to |
| `proposals` | Proposals with their state and the data needed to undo them |
| `weeklyReviews` | Saved AI weekly reviews, one per week (oldest first, the last 26 kept): week, saved day, summary, the three lists, the ids of the proposals the review added and the suggestions not applied with the reason. Its proposals carry `source: "weekly_review"` and always ask |
| `review` | Bookkeeping for the weekly and weigh-in reviews (`checks`: each week's recovery "yes" count, the last 12 weeks), the "Ask me before any change" switch, accumulated target adjustments, the week whose review card was put aside (`reviewCardDismissed`) |
| `nutrition` | The picked nutrition phase and the weigh-in review's adjustments (see [Weigh-in review](#weigh-in-review)) |

Rules for this key:

- An absent key means the coach is off. Existing backups and upstream backups
  have no `coach` key and load unchanged.
- The key is read and written at four places in `FitState` (`loadFromStore`,
  `toJson`, `applyBackup`, `resetAllData`), each a seam.
- In folder sync the whole `coach` value merges atomically: the newest copy
  wins and the two sides are never mixed field by field.
- Reading the key never fails. A part the app cannot read counts as absent,
  and its stored value is kept and written back unchanged until the app
  replaces it. Keys the app does not know (at the top level, in `on` and in
  `profile`) are kept the same way, so data written by a newer version
  survives a round trip through an older one.
- A module whose prerequisite is off counts as off, whatever was stored.
  Switching a module off also switches off the modules that need it.
- The key is left out entirely while the coach holds nothing and every
  switch is off.

## Progression module

With the `progression` switch on, the progression sheet offers a sixth kind,
"Auto". Choosing it stores the rep range the coach prescribes for the
exercise's category (the middle of the category's range). From then on, for
that exercise:

| Where | What the coach does | Through |
|---|---|---|
| NEXT line, opening sets, exercise card | Load and reps for the next session, from the exercise's logged history (deload sessions left out); a changed load is put on the exercise's weight stack or load step | `coachNextPlan` in `_nextPlan` |
| Ticking the first working set | Once per exercise of a workout: a set outside the rep range moves the load of the remaining undone sets by about 4 % per rep; the workout screen shows the app's toast with Undo | `coachSetLogged` in `toggleSet`, `coachSessionPrompts` |
| Same moment | When that set has no effort, the workout screen's effort picker opens once; skipping means "on target" | same |
| Under the NEXT line | The rep and effort range; tapping it opens the why-sheet with the plain-words summary of every rule behind the numbers | `coachTargetLabel`, `CoachTargetLine` |
| NEXT line reason | The coach's reason replaces the stock one | `coachWhy` in `nextWhy` |
| Warm-ups of a compound | The coach's ramp (50, 70 and 85 % of the working load, from 40 kg up) replaces the stock one wherever the app adds warm-ups | `coachWarmupSets` in `_warmupFor` |

The coach leaves timed, cardio, body-weight-only and assisted exercises to the
stock rules, and does nothing when the exercise's progression is switched off.
With the switch off, an Auto exercise progresses like Linear and the sheet no
longer offers Auto for other exercises.

The state cannot open UI, so the first-set correction and the effort question
are queued by `CoachState` and taken by the workout screen in `build`
(`coachSessionPrompts`), which shows them after the frame. Requests belong to
the workout they were made in.

The exercise's category is the annotated one for an exercise with coaching
attributes (`coach_meta`); for any other exercise it is guessed by
`coachCategoryFor` (`lib/coach/adapters/category_adapter.dart`)
from its equipment, primary muscle and name.

## Plan module

With the `plan` switch on (it needs `progression`), the coach builds a training
block and writes it into the app as ordinary routines with a weekly schedule.

### The questions

Four answers lead to a plan: the goal, the experience (training status), the
days and session length, and the place. Onboarding asks them in its own pages:
the stock weekly-goal page gives the days per week (spread over the week:
3 → Monday, Wednesday, Friday), the stock place page gives the equipment, and
two coach pages, added after the stock pages, ask the goal and the experience
with the session length (`lib/coach/ui/onboarding_pages.dart`). "Just log
workouts" on the goal page ends onboarding with every coach module off.
Finishing with a goal stores the profile (`CoachProfile.answered`, from the
host enums `CoachGoal` and `CoachStatus`), switches on `progression` and `plan`
(not `recovery`, not `nutrition`) and builds the plan.

Settings › Coach › "Build me a plan" asks the same questions in one sheet, with
the training days, prefilled from the logs (`CoachFacade.prefill`): the status
the logs show once there are eight weeks of them (the kernel's status
inference, anchored on the main lifts and each session's first exercise), and
the weekdays trained on most over the last eight weeks, as many as the user
trains a week on average. Someone with imported history answers at most the
goal.

### The generator's input

`coachBlockInput` (`lib/coach/adapters/block_input_adapter.dart`) builds the
kernel's `BlockInput`:

| Input | Taken from |
|---|---|
| Goal, status, days, minutes, priority, lifting-day limit | the coaching profile; days default to the weekly goal spread over the week |
| Equipment | the active place (`gearHere`; all equipment without a place) |
| Increments | the coach's defaults per equipment, with the app's weight step for the barbell |
| Exercises | `coachPlanLibrary` (annotated, not archived) |
| History | the strength sets of the last 26 weeks (`coachSets`), weeks since the last session, and the average weekly sets per tracked muscle over the last four weeks (worked out here with the kernel's set counting: the packages have no helper for it) |
| Sports, injuries, dislikes | `coach.sports`, `coach.injuries`, `coach.disliked` |
| Rep variation, specialization | within the session; none |

Exercise ids in the block are the app's ids, as in the logged sets the history
adapter produces; the coach's slugs are used only inside the packages.

### Routines and the weekly plan

`CoachState.coachBuildPlan` writes the block (`lib/coach/adapters/plan_writer.dart`):

- one routine per session template, in the group "Coach", named after the
  template; its exercises and planned sets are the template's first session in
  the block, a main lift's top single and its back-off sets being one exercise;
  the rest per exercise from the block;
- every exercise of the block set to progression kind Auto, with the rep range
  of its working sets;
- the weekly plan from the block's day placement. A weekly plan holding any
  routine of the user's own is first saved as a plan of its own
  (`savePlanAs`); a plan of coach routines only is replaced. Rotation is
  switched off, since the coach plans by weekday;
- the block in `coach.block`, the template → routine map in `coach.routineIds`.

A second build updates the same routines (they are recreated only if the user
deleted them); routines of templates the new block no longer has are deleted.
The user's own routines are never changed.

### Opening sets

When a coach routine starts while the module is on, `_openingSetsRaw` asks
`coachOpeningSets` first. The coach finds the routine by its planned sets for
the exercise (`Routine.plan[id]`, the very list the routine start hands over),
then the block's session of that template for today (today's own, else the
nearest one of the block's current week), and opens with that session's set
count and reps: intro weeks (75 % of the sets), rep variation and strength
phases follow the calendar. Loads are worked out when the workout starts, from
the logs (`suggestNextSession`, or the strength estimate for top singles and
back-off sets), and put on the exercise's stack or step. Exercises the coach
leaves to the stock rules (body weight only, assisted, timed, progression
switched off) keep the stock reps and loads with the block's set count. With
the module off a coach routine opens like any routine.

### Edits survive

`CoachState.coachRegenerate` compares each coach routine's exercises with the
block: an exercise swapped in the routine editor becomes the block's selection
for that slot, one removed with nothing in its place goes to `coach.disliked`.
The block is then generated again with those selections as the previous
block's (so they rank first), keeping its kind and weeks, and the new sessions
go through the training package's carry-over, so a session already done (a
workout of its routine logged on its date) is not planned again. A swap to an
exercise without coaching attributes cannot carry over: the plan library holds
annotated exercises only.

### Home and quick workouts

On the Home card a coach routine's subtitle names the block and its week
("Muscle building · Week 2 of 6"), and "Why this plan" opens the block's
explanations, warnings and rule summaries, in the packages' English.

On the train screen, while the module is on, the quick workout comes from the
training package's session generator: the focus suggested by "Start workout"
on a day without a routine is the muscles furthest behind this week's targets
of the block, and the body-map flow's default picks are the generator's picks
for the chosen muscles (sore and painful muscles skipped, muscles trained hard
in the last 48 hours last). Length chips (20, 30, 45, 60 minutes) above the
list pick the session length; the session opens with the generated sets.

## Recovery module

With the `recovery` switch on (it needs `plan`), the coach reviews each week from what was logged and turns what
it finds into proposals.

### Check-ins

The coach's daily check-ins (`CoachState.coachCheckins`, `lib/coach/adapters/checkin_adapter.dart`) are built
from data the app already has; no daily form is added:

| Signal | Taken from |
|---|---|
| Sleep hours | Health Connect's sleep for the day |
| Energy (1–5) | the energy rating after the day's last rated workout |
| Stress | not collected: always empty |
| Soreness | `coach.soreness` (the soreness sheet) |
| Bodyweight | the day's last weigh-in |

A source with nothing for a day is empty, never zero, and a day with no signal at all has no check-in. The sleep
rating after a workout is a 1–5 quality score, not hours, so the coach does not read it.

### Soreness and pain

The soreness sheet (`lib/coach/ui/soreness_sheet.dart`) lists the coach's muscles the app can show (the shoulder
as front, side and rear delts) with "Sore" and "Pain" for today. A report is stored under `coach.soreness` by day
and by the coach's muscle name, and reports older than 28 days are dropped at the next change. The sheet opens
from a row on the workout summary, from Settings › Coach and from the Home card (both while the module is on).
The app's body map is drawn for the app's 14 muscles and cannot tell the delts apart, so the sheet uses a list.

### Weekly review

`CoachState.coachTick()` runs at the end of loading and after a workout is saved; there is no background service.
With the module on and a block, it runs the weekly review once a week has passed since `coach.review.lastWeekStart`:
the week looked at is the one before, or on a Sunday the week ending that day (the recovery package's
`reviewWeekFor`). The very first run only sets `lastWeekStart`. Dates come from `coachClock`, so tests move time.

The review's input (`lib/coach/adapters/review_adapter.dart`) is built from the app's state:

| WeeklyState field | Taken from |
|---|---|
| `checkins` | `coachCheckins()`, the last five weeks |
| `sessionsThisWeek`, `nextWeekSessions` | the block's sessions in the reviewed week and the next, numbered `s<i>` (exercises `s<i>.e<j>`); done when a workout of its routine was logged on its date, skipped when the block says so |
| `sets` | the strength sets of the last 26 weeks, each with the effort floor its day's block session planned (`plannedRirMin`) |
| `exercises`, `mainLiftExerciseIds` | every exercise (`coachExercises`); the main lifts among them |
| `block` | the block's kind, start and weeks; its id is `block-<startsOn>`; there is no strength test date |
| `status`, `goal`, `availableDays` | the coaching profile |
| `statusHistory`, `previousYesCount` | `coach.review.lastInference`, `coach.review.previousYesCount` |
| `nutritionPhase` | the picked phase, else the goal's |
| `injuries`, `dislikedExerciseIds`, `equipment`, `targets` | `coach.injuries`, `coach.disliked`, the place's equipment, the block's targets for today's week |

The review runs `weeklyReview`, then `planReview` with its yes-count, then `detectPlateaus` (sleep from the last
seven check-ins, exposures per week from the block's current week). Each proposal is stored in `coach.proposals`
as `{id, kind, state: pending, createdOn, title, rationale, ruleIds, payload, appliesFrom, expiresOn}`, unless one
with the same `proposalKey` is pending or was dismissed in the last 28 days. Pending proposals past their
`expiresOn` are put aside (`dismissed`). `coach.review` keeps `lastWeekStart`, `previousYesCount` and
`lastInference`. `test/coach/recovery_review_test.dart` seeds the weekly-review fixtures into the app's records
(logged workouts, Health Connect sleep, energy ratings, soreness, a block) and checks that the tick stores the
fixtures' proposal kinds and payloads; the cases the app cannot hold (stress, answer overrides, a test date,
planned effort inside the reviewed weeks) are listed by the test.

### Deloads

While the module is on, the coach decides the deload weeks: `deloadWeek` asks `coachDeloadWeek` first, which is
true in the week of an applied `standard_deload` (or a plateau proposal's deload step) and false otherwise, so the
calendar's deloads are superseded. With the module off the calendar decides, as upstream. In the coach's deload
week `_lighten` asks `coachLighten` first: every exercise keeps its loads and drops to its sets × (1 − the
proposal's cut, 0.4 by default), rounded half up, at least one. A coach routine whose block session is a deload
session already opens with the cut sets (applying the deload wrote them into the block), so it is not cut again.
In the week of an applied targeted deload, a coach routine's workout leaves out the exercises the proposal removes
(`coachShapeSession`); the block holds the reduced sets of the others.

### Sports and injuries

Two sheets (`lib/coach/ui/recovery_sheets.dart`), reachable from Settings › Coach and from a hint in the Home slot
(shown while the plan module is on and nothing is entered, until dismissed; `coach.review.hintDone`):

- Sports: pick one of the coach's seven sports (names in the packages' English), the weekdays, how hard (light,
  moderate, hard, match) and the length. It is stored in `coach.sports` with the sport's load figures from the
  training package's catalog (`SPORT_SEEDS`), which the block generator and the calorie target read.
- Injuries: pick an area (the soreness sheet's list) and niggle, pain or injury; "Healed" marks one resolved. It is
  stored in `coach.injuries`. A pain tag on the same area on two days in fourteen raises an `injury_adjust`
  proposal from the weekly review instead.

Either change generates the plan again while the plan module is on (`coachRegenerate`). Onboarding now offers
the "Support my sport" goal too.

Sport sessions on a given day (`lib/coach/ui/sport_log.dart`): a game on a rest day, a match moved to another
day. The sport sheet logs one for a date (sport, how hard, length; the user's own sports come first, with their
usual intensity and length) and removes the ones logged that day. It opens from the start sheet ("Train anyway",
and "Log a workout" on a past day), from the week strip's day sheet (any day, future ones included) and from the
day summary, which lists them. They are stored in `coach.sportLogs` and shown as a ball in the week strip. A day with one counts toward the weekly goal
once it has come (`coachSportDay`: the Home ring, the progress screen, the home widget, the watch), once however
many sessions it holds and not twice with a workout. Only the count changes: the day is not "done" for the day's
plan, so a routine planned for it still waits. They do not change the plan; quick workouts on the day before, the
day itself and the day after put the muscles the sport works last, as for a weekly sport on a near weekday. All of
it shows while any coach module is on.

### Volume targets

The app measures every muscle against one weekly target (12 sets, scaled by days). While the module is on and there
is a block, the muscle map's week view (`muscleHeatThisWeek`, which also drives its list of bars) measures each
muscle against the block's target for the current week (`coachWeeklySetTarget`; the app's shoulders get the three
delts' targets added up, a muscle with no coach target keeps the app's), and this week's sets are counted the
coach's way (`coachMuscleSetsThisWeek`: the kernel's fractional rule, Monday to today). The other views (several
weeks, "behind" muscles, the share card and the home widget) keep the app's single target: they have no muscle at
the point where the target is worked out, or span more than the block's week.

### Proposals: apply, undo, the Home card

Every proposal kind has a tier (`coachTierFor` in `lib/coach/policy/autonomy.dart`, the table under
[Autonomy tiers](#autonomy-tiers)). A proposal of the "applied with Undo" tier is applied by the tick as soon as
it is made; an "ask first" proposal waits. "Ask me before any change" in Settings › Coach (kept under
`coach.review.askFirst`) moves every proposal to ask first.

Applying (`CoachState.applyCoachProposal`) first checks the payload with the recovery package's
`ProposalPayload.parse`; an invalid one is put aside, never applied. Then it takes the undo snapshot and applies
the package's `PlanDiff` (`applyProposal` over the block's sessions):

| Diff part | What changes |
|---|---|
| `settings.trainingStatus` | the coaching profile's status |
| `injury` | an injury of `coach.injuries` updated, or a new active one recorded |
| `nutrition` | `coach.nutrition`: `kcalOffset` (calories off the coach's own target), `multiplier`, `lastAdjustOn`, `initialAdjustDone` (the package's `nextAdjustState`) |
| `exerciseUpdates`, `exerciseDeletes`, `sessionUpdates` | the block's sessions; a swapped exercise is also swapped in its coach routine and set to Auto |
| `regenerate` | the plan is generated again as in "Edits survive" (`targetAdjustments` add up under `coach.review.targetAdjustments` and reach every later block; a block transition generates a new block of the proposal's kind from its start day) |

The record then becomes `applied`, with `appliedOn`, the diff's `summary`, the deload week it sets up (`deload`)
and the undo snapshot (`undo`): the coach's data without its proposals, the coach routines with their places in
the list, every progression rule, the weekly plan, its extras and the rotation, and the record as it was. Undo
(`undoCoachProposal`) puts all of it back exactly, so the proposal is pending again; routines the regeneration
created go. The snapshot is dropped seven days after applying. The user's saved plans are not in it, by design:
no proposal edits a saved plan; the only way one is touched is when a regeneration first saves a weekly plan that
holds routines of the user's own as a plan of its own, and that copy left behind after an undo is harmless.
"Not now" (`dismissCoachProposal`) puts a pending proposal aside.

The Home card (`lib/coach/ui/proposal_card.dart`) lists the pending proposals with Apply and Not now and the ones
applied in the last seven days with Undo, newest first; titles and reasons are the packages' English.

## Nutrition module

With the `nutrition` switch on, the app's suggested calorie and macro goals
come from the coach. The module needs no plan and no onboarding: the switch
alone is enough.

| Input | Taken from |
|---|---|
| Bodyweight | the latest weigh-in, else the profile's weight (the app's own `nutritionWeightKg`) |
| Sex | the profile's sex (`male`, `female`; anything else counts as unspecified) |
| Training status | the coaching profile, else novice |
| Phase | the phase the user picked (`coach.nutrition.phase`), else the one that follows from the coaching goal, else maintain |
| Activity band | the profile's activity multiplier, by rank (below) |
| Sports | `coach.sports` |
| Body fat, target rate, logged sport efforts, calorie override | left at the coach's defaults |

The two activity scales are not comparable number for number (the app
multiplies a resting rate built from age and height, the coach one built from
bodyweight only), so only their order is used. The app's four choices, lowest
first, map to the coach's four bands in order: Sedentary (1.2) to sedentary,
Light (1.375) to lightly active, Moderate (1.55) to active, Active (1.725) to
very active. Any other value takes the band of the nearer choice (a tie goes to
the more active one), so anything below Sedentary is sedentary and anything
above Active is very active. The choices are listed in
`lib/coach/adapters/nutrition_adapter.dart`; a test checks them against the
profile screen.

`coachNutritionGoals` answers `suggestedGoals` with the coach's calories,
protein, fat and carbs. Water, fibre, sugar, sodium and glass size are the
app's own suggestion, worked out by the stock code path (the seam stands aside
while `CoachState` asks for it). Goals the user has set by hand always win:
`activeGoals` only asks for the suggestion when none are set.

**Training days and rest days (N-CHO-02).** While the coach sets the goals, the week splits into training days and
rest days (`coach_nutrition`'s `splitByDayType`): each training day gets 20 % of the daily carbs on top, the rest days
give the same amount up between them, protein and fat stay the same, so the week keeps the daily target's
calories (give or take the rounding to 5 g). Rest days never drop below the carb minimum; the shift shrinks to fit.
The number of training days is the weekdays with a routine in the weekly schedule (in a rotation, which has no
weekdays, the coach block's days) or a weekly sport; with none, or with seven, there is no split.
`coachNutritionGoals` then answers with a training day's numbers (so `activeGoals` is a training day, as upstream's
are when rest-day goals are set) and `coachRestGoals` with a rest day's, which `goalsFor` takes when the user has
no rest-day goals of their own. A day is a training day as upstream decides (a logged workout, or today's planned
session) or when it has a logged sport session. The hero card's Training day / Rest day label shows while either
rest-day goals apply, the report lists the rest-day goals, and the coach's card shows "Training day … · Rest
day …".

### Weigh-in review

`coachTick()` also runs the weigh-in review once per ISO week while the nutrition module is on and the coach's
goals are in force (`coach.review.nutritionWeek`): the nutrition package's `nutritionReview` over the weekly
averages of the app's weigh-ins, for the targets in force. A week needs at least three weigh-ins, one on a
weekend; when last week had fewer, nothing is proposed and the package's note shows on the Home card
(`coach.review.nutritionNote`). A `calorie_adjust` or `multiplier_adjust` proposal goes through the recovery
module's pipeline (de-duplicated, stored, always "ask first"). The module keeps, under `coach.nutrition`:

| Key | Holds |
|---|---|
| `phase` | the phase the user picked |
| `phaseFor`, `phaseStartedOn` | the phase in force when the review last looked, and the day it started; a new phase (picked, or from a new goal) starts the cadence over |
| `multiplier` | the activity factor, after an accepted `multiplier_adjust` |
| `kcalOffset` | calories added to (or taken from) the coach's own target, after an accepted `calorie_adjust`; the target still follows the bodyweight |
| `lastAdjustOn`, `initialAdjustDone` | the adjustment cadence (the package's `nextAdjustState`) |
| `targetRatePct` | a target rate of the user's own, when set; otherwise the coach's default for the phase |

`CoachFacade.nutritionTargets` reads `multiplier`, `kcalOffset` and `targetRatePct`, so the coach's goals follow an
accepted proposal at once, and undo puts them back.

While the coach supplies the goals in force (module on, no goals of the
user's own), the goals sheet shows the coach's card (`CoachGoalsCard`): "Set
by coach", a reason that opens a sheet with the phase, the bodyweight and
upkeep the targets rest on, the coach's warnings and the plain-words summary of
every rule behind them, and a phase picker (gain, maintain, lose). A picked
phase is stored under `coach.nutrition.phase` and replaces the one that follows
from the coaching goal. Editing any goal in the sheet makes the goals the
user's own. The card then says so and offers "Use coach's goals", noting that
this replaces all of the user's own goals, water and sodium included. That
action (`CoachState.useCoachGoals`) puts the goals back as a fresh install has
them and clears the "set by hand" flag, so the coach's goals are in force
again, rest days included (rest-day goals are dropped too). It writes the existing fields from
`CoachState`, so it needs no seam.

## Plan design (`coach_planner`)

`decidePlan(PlannerProfile)` turns the user's answers into a `PlannerDecision`
for the block generator. It works in five steps:

1. **Status.** The logs set the level when they show one. Otherwise the
   user's answer counts, except that "advanced" with fewer than three years of
   training is planned as intermediate. Without an answer the years decide.
2. **Days.** Every picked day is a lifting day, at most six. A user who prefers
   fewer, longer sessions may get up to two days fewer.
3. **Volume.** Weekly lifting time sets a tier of sets per muscle (`T-PLN-02`).
   Status places the start within the tier and caps it. Age, the goal, sport
   priority and sports lower it. Focus muscles get extra sets (intermediate) or
   a specialisation (advanced). Sport trims, accepted adjustments, the floor
   and the caps work as in `computeTargets`. With no focus and the same base,
   the targets equal the generator's (`budget_test.dart`).
4. **Split.** Every split in `PLANNER_SPLITS` for that day count is estimated
   (`estimateWeek`: sets per slot, extra exercises, trimming, minutes) and
   scored (`scoreSplit`).
   - Hard limits rule a split out: status, goal, main lifts at least 1.5×
     a week for strength, unfillable slots, unmet targets, frequency for the
     volume, about 11 sets per muscle per session, session length.
   - Weighted terms rank the rest: style, status fit, frequency, focus, time
     use, leg-day recovery and sports, variety, keeping the current split.
   - When nothing fits, every target except the focus muscles drops one set
     per round. Each round costs a little score, and three more rounds are
     tried past the first fit, so a preferred style can win at a set less.
5. **Rep variation.** Novices vary reps within the session. Intermediates
   vary between A and B days when most muscles get both. Advanced lifters
   vary from week to week.

The decision carries the split, targets (null for strength, whose phases set
volume), rep variation, specialisation, strength lifts and estimate seeds, the
explanations and warnings with their rule IDs, and up to three alternatives.
The planner's own session templates (more full-body days, second push and pull
days, muscle-group days, two- and three-lift strength days) live in
`PLANNER_TEMPLATES`, beside the generator's `TEMPLATES`.

### The generator follows the design

`blockDesignFor(decision)` turns the decision into a `BlockDesign` (in
`coach_training`), and `generateBlock(input, design: …)` builds that plan:

- The split's templates are the lifting days. There is no day-count search and
  no `chooseSplit`. Templates beyond `TEMPLATES` travel in the design, and
  placement and `moveWarnings` read their regions from it.
- The estimated week is the starting week: the same template slots at the same
  sets, plus the estimate's extra exercises. Main-lift slots still follow the
  block kind. Then `distribute` adjusts towards the targets as usual.
- The design's targets replace `computeTargets` (null for strength keeps the
  phases' volume). The time check still trims when a week overruns.
- Focus muscles' exercises go first in their sessions, after main-lift work.
- A session that runs long pairs isolation exercises for different muscles as
  supersets (`T-PLN-08`) until it fits, before the time check cuts sets. A
  pair's rounds take one rest, the longer of the two. The planner's estimate
  pairs the same way, so split scoring sees the time saved. The block marks
  the first of a pair with `PlannedExercise.supersetWithNext`.
- The design's explanations and warnings replace the generator's notes on
  volume and on the split.
- A design the input can't follow (more sessions than available days, an
  unknown template, a week that doesn't match the split) is ignored.

The seam is a named argument rather than fields on `BlockInput`, because
`BlockInput` lives in `coach_kernel`, which can't depend on the training types.
Without a design the output is unchanged: every `generateBlock` fixture stays
byte-identical, and no superset is ever set. Over 180 answer combinations (three
goals, three levels, 2–6 days, 30–90 min), week 1 fits the session length in
141 cases with the design against 108 without; the rest carry a time warning.
The generator never had to cut the planner's targets further
(`coach_planner/test/design_test.dart`).

### The questions and the preview

Onboarding has four coach pages: the goal; the level, years of training and
session length; "Shape your plan" (style, fewer/longer or more/shorter
sessions, up to two focus muscles, pain areas, and for the strength goal the
main lifts and a recent set per lift, turned into an estimated max); then the
plan preview before Start. Everything on the shape page starts on "Pick for
me" or empty, so tapping straight through still works. Muscle-group days are
offered only to advanced lifters. Focus muscles and pain areas are chips of
the coach's muscle names, as in the injury sheet, not the body map: the map
has one "shoulders" area where the plan needs front, side and rear delts.

Settings › Coach › Build me a plan asks the same questions in one sheet,
prefilled from the profile, the active injuries and the logs, then shows the
same preview before building. The preview (`CoachFacade.preview`) decides the
plan without building it: split, the week as the block would place it, sets per
muscle, up to three reasons, warnings and the other options. Picking an option
stores its split on the profile (`splitKey`), and a build keeps it while it
fits; changing any answer clears the pick. Pain areas become niggles; an area
deselected in the sheet heals its active injury.

### In the app

A profile built from the answers (`coachApplyAnswers`: onboarding and Settings ›
Coach › Build me a plan) is a `smartPlan` profile. For it, `CoachFacade`
asks the designer first: `coachPlannerProfile` (the answers, age, sex, height,
latest weight, activity, the place's equipment and the slot tags its exercises
can fill, sports, injuries, accepted volume changes, the level the logs show)
goes to `decidePlan`, and the block input takes the decision's rep variation,
specialisation, strength lifts, lifting days and known maxes, while the design
carries the split, the starting week and the volume.

- **Build** (a new block): the choice is free, and the current block's split
  gets the keep bonus.
- **Regenerate a running block**: `decidePlan(splitKey: …)` keeps the block's
  split while it still fits the answers, so the week doesn't change shape
  mid-block. The design carries the planner's base volume, which the next
  block starts from.
- **Transition or a finished block**: the choice is free, starting from the old
  block's volume.
- A profile from before the planner (no `smartPlan`) keeps the generator's own
  split choice, regenerations included, until the user builds the plan again.

Supersets reach GymMane as chained exercises (`Routine.chained`), and routine
names come from the planner's templates as well as the generator's.

### Goal extras

- **Fatigue into the next block** (`T-PLN-09`, heuristic). Each weekly review
  stores its "yes" count under `coach.review.checks`. A new block from a
  transition gets the counts of the ending block's weeks
  (`PlannerProfile.recoveryChecks`); when two or more of the last four weeks
  had a deload-level count, `weeklyBudget` starts the new block 2 sets per
  muscle lower than the old one (never below the minimum). A single flagged
  week changes nothing: its deload proposal already covered it. Builds and
  regenerations of a running block ignore the checks.
- **Daily steps** (`N-ACT-01`). For fat loss and recomposition,
  `dailyStepTarget` aims for the usual count + 2,500 (fat loss) or the usual
  count (recomposition), at least 7,000, and never more than half again the
  usual count at once. The usual count is the average of the days with steps
  in the 14 days before today, once there are 7 of them; without it the target
  is 7,000.
- **Cardio** (`N-ACT-02`). For the same goals the shape page asks for 0–3
  low-impact sessions a week (profile `cardio`). `placeCardio` puts them on days
  without lifting or a hard sport session, never the day before a lower-body
  day (or a leg-heavy sport day), preferably not the day before a full-body
  day, spread over the week, and leaves one day fully free. The days follow the
  block's schedule, so they're worked out when shown, not stored.
- Both show on the week-ahead card on Home (a steps line, with today's count
  when steps are tracked, and "Easy cardio" on the rest days that have it) and
  the cardio days on the plan preview's week strip.

## AI weekly review (`review` module)

The user has an AI of their choice look over a week. The app builds the prompt,
the user pastes it into the AI and pastes the reply back; nothing leaves the
phone otherwise.

| Step | Where |
|---|---|
| The week | `coachReviewWeek`: the last full week by the app's `weekStartDay`, or the week ending today on its last day; "Last 7 days" is the switch |
| The brief | `adapters/review_brief_adapter.dart` → `review/review_brief.dart`: every workout with every set, every food entry by day (days with nothing logged included), water, supplements, fasts, logged and weekly sports, weigh-ins and the 4-week trend, the coach profile, block and targets (training and rest day), this week's and last week's totals with sets per muscle against the block's targets, the exercises the user can do at their gyms |
| The prompt | `review/review_prompt.dart`: plain English text, one line per set and per food entry, the rules (the four kinds, the allowed exercise ids and muscle names, the engine's step limits, no weight or rep targets, at most 5 suggestions) and the strict JSON reply format with a valid example. No clock: the same week gives the same prompt |
| The reply | `review/review_reply.dart`: the JSON object found in a fenced block or bare text; a cut-off object is `truncated`, anything else unreadable `malformed`, and the sheet offers "Copy fix" (a sentence asking for the JSON only) |
| The checks | `review/review_suggestions.dart`: a swap needs an exercise of the block and one the user can do; a volume change a tracked muscle, at most `VOLUME.plateauAddSets` sets and a result within `VOLUME.minEffective`–`VOLUME.ceiling`; a calorie change the coach setting the goals, at most the largest `NUTRITION.adjust` step and no lower than resting needs × 1.1 and the macro minimums (`CoachFacade.kcalFloor`); a deload none running or coming next week. Plan coaching off rejects swaps, volume and deloads. Each accepted suggestion is a proposal record of an existing kind (`exercise_swap`, `volume_change`, `calorie_adjust`, `standard_deload`, `targeted_deload`) that passes `CoachFacade.validProposal`, expiring at the end of the coming week; the others are kept as text with the reason ("Not applied: …") |
| Saving | `coachSaveReview`: the accepted proposals go through `_coachAddProposals` (duplicates and recently dismissed ones skipped as for the coach's own) and wait on Home with Apply / Not now; the review is stored under `coach.weeklyReviews` (see [Persisted state](#persisted-state)), one per week, saving again replaces it after a confirm |
| The UI | `ui/weekly_review_sheet.dart` (Ask: week, privacy note, Copy prompt, Share as a file, past reviews; Paste: reply, review, Save; a past review opens read-only with its proposals' states), `ui/weekly_review_card.dart` (the Progress card; the Home card on the week's last day until reviewed or put aside, `coach.review.reviewCardDismissed`) |

With the module off there is no card, no Home card and no prompt.

## Muscle and equipment mapping

The packages use 16 muscles and their own equipment names. GymMane uses 14
muscles and its own equipment names. The adapters in `lib/coach/adapters/`
translate in both directions.

### Coach muscle to GymMane muscle

| Coach muscle | GymMane muscle |
|---|---|
| `chest` | chest |
| `back` | back |
| `front_delts`, `side_delts`, `rear_delts` | shoulders |
| `biceps` | biceps |
| `triceps` | triceps |
| `quads` | quads |
| `hamstrings` | hamstrings |
| `glutes` | glutes |
| `calves` | calves |
| `abs` | abdomen |
| `forearms` | forearm |
| `traps` | trapezius |
| `erectors` | lowerback |
| `adductors` | not shown (untracked; it has no weekly target) |

### GymMane muscle to coach muscle

The reverse of the table above, with two additions:

| GymMane muscle | Coach muscle |
|---|---|
| obliques | `abs` |
| shoulders | resolved per exercise, see below |

How `shoulders` is resolved for one exercise:

| Condition | Coach muscle |
|---|---|
| The exercise is annotated in `coach_meta` | the annotated muscle |
| The name contains "press" | `front_delts` |
| The name contains "rear", "reverse" or "face pull" | `rear_delts` |
| Anything else | `side_delts` |

### GymMane equipment to coach equipment

| GymMane equipment | Coach equipment |
|---|---|
| Barbell | `barbell` |
| Dumbbell | `dumbbell` |
| Kettlebell | `dumbbell` |
| Machine | `machine` |
| Cable | `cable` |
| Bodyweight, Weighted, Rings | `bodyweight` |
| Band | `band` |
| Other | none (such exercises are never plan-eligible) |

The coach equipment `sled` has no GymMane equivalent and is never used.

## Exercise attributes

Exercise selection needs attributes the app's catalog does not have: movement
pattern, category, coach muscles with their roles, slot tags, long-length bias,
axial load, lower-body impact, unilateral, main-lift key, substitutions and a
load step. They live in `lib/coach/data/coach_meta.dart`, a generated,
import-free `const Map<String, CoachMeta>` keyed by the app's exercise id.
`dev/coach_meta_gen.dart` builds it from the coach's exercise annotations (the
kernel's exercise fixture) and the app's catalog:

| Step | Result |
|---|---|
| Exact name match | 22 |
| Close match (word sets without parentheses, plurals and the equipment word; or an alias of the app exercise) | 22 |
| Manual table in the generator | 28 |
| Merged into another entry (one app exercise, one winner: the main lift, then the most common) | 3 (`low-bar-squat`, `safety-bar-squat`, `single-arm-cable-pulldown`) |
| Dropped, no app equivalent and no template slot needs them | 2 (`backwards-sled-drag`, `tibialis-raise`) |
| Annotations of the app's own, each copying an annotated exercise | 12 |

That gives 81 annotated exercises. The app's own annotations exist because the
annotated exercises leave template slots empty with dumbbells only, or with
bodyweight and bands only (leg extension, lateral raise, a second row, a second
biceps and triceps exercise, ...). They never carry a main-lift key and rank
after every annotated exercise. Substitutions are stored as app ids and turned
into the coach's slugs by the adapter. Equipment is not stored: it always comes
from the app's exercise through the equipment table above, so the `sled` is
never used.

`lib/coach/adapters/catalog_adapter.dart` turns the app's exercises into the
kernel's `ExerciseDef`. The kernel has no "plan eligible" flag, so the adapter
has two entry points:

| Function | Holds | Used for |
|---|---|---|
| `coachPlanLibrary(all, archived:)` | annotated exercises that are not archived | the library given to `generateBlock` and `generateSession`: the generator only picks annotated exercises |
| `coachExercises(all)` | every exercise, archived and the user's own included | logged sets, weekly volume, swap options |

Exercises without annotations get derived attributes: category from
`coachCategoryFor`, muscles from the muscle table, equipment from the equipment
table, pattern guessed from the name and category, slot tags from the training
package's `deriveSlotTags`, and the lowest popularity. The user's own exercises
take this path and are marked `custom`.
`test/coach/catalog_adapter_test.dart` checks that `generateBlock` over the plan
library fills every template slot for each equipment preset and 2 to 6 lifting
days.

## Autonomy tiers

The coach changes some things by itself and asks before others. The tier of a
change decides which. `lib/coach/policy/autonomy.dart` holds this policy.

| Change | Tier |
|---|---|
| Next-session load and reps; first-set correction; moving a missed session to the next free day | Silent (always visible in the session, never a prompt) |
| `intro_week`, `standard_deload`, `targeted_deload`, `exercise_swap`, `plan_regenerate`, `block_transition` | Applied, shown with Undo for seven days |
| `volume_change`, `plateau_action`, `status_change`, `injury_adjust`, `calorie_adjust`, `multiplier_adjust` | Ask first |

The setting "Ask me before any change" in Settings › Coach moves the middle
tier to "ask first".

Proposals made from an AI weekly review (`source: "weekly_review"`) always ask,
whatever their kind's tier: `_coachAddProposals` never applies them by itself.

## Translations

GymPro launches in English only. Every string the coach adds (the keys starting
with `coach`, plus `sectionCoach` and `basedOnGymMane`) is in
`lib/l10n/app_en.arb` and nowhere else, and each is listed in
`test/pending_translation_keys.txt`. The generated localisations give every
other language the English text for those keys, so the coach's screens work in
all of the app's languages, with the coach's own words in English beside the
translated app. Rule summaries, proposal titles and reasons and "why" texts
come from the packages in English.

Translators pick the coach's strings up through the pending-keys file, as they
do upstream's: a key translated into every language leaves the file.
`test/i18n_test.dart` fails on a key that is missing from a language and not
pending. `test/coach/translations_test.dart` checks that every coach key is
pending, scans `lib/coach/ui` for hard-coded English with the same rule
`test/i18n_test.dart` applies to the app's screens, and renders Settings ›
Coach, the coach's onboarding pages, the proposal card and the nutrition card in
German and Japanese.

## Status

| Part | Location | Status |
|---|---|---|
| `coach_kernel` | `packages/coach_kernel` | done, parity-proven (`coach-parity-v1`) |
| `coach_progression` | `packages/coach_progression` | done, parity-proven (`coach-parity-v1`) |
| `coach_training` | `packages/coach_training` | done, parity-proven (`coach-parity-v1`) |
| `coach_recovery` | `packages/coach_recovery` | done, parity-proven (`coach-parity-v1`) |
| `coach_nutrition` | `packages/coach_nutrition` | done, parity-proven (`coach-parity-v1`) |
| `coach_testkit` | `packages/coach_testkit` | done (dev only) |
| `coach_planner` | `packages/coach_planner` | done: profile, budget (with the fatigue carry), split catalog, week estimate with supersets, scoring, `decidePlan` (with a kept split), `blockDesignFor` (the generator follows it), goal extras (steps, cardio days); the app uses it for smart-plan profiles |
| Adapter layer | `lib/coach/` | done: muscle, equipment, history, exposure, category, catalog, block-input, planner-input and plan-writer adapters, persisted model, review and check-in adapters, the autonomy policy, progression, plan, recovery and nutrition entry points of `CoachFacade` |
| `CoachState` mixin | `lib/state/coach_state.dart` | module switches and persistence; progression module (Phase 3); plan module (Phase 4); recovery module (Phase 5); nutrition goals, phase and weigh-in review (Phase 6); training/rest-day goals and the AI weekly review (v1.4.0) |

| Release hardening | `test/coach/` | upstream v2.3.0 merged; an upstream backup restores with the coach off (`upgrade_test.dart`); timings on a three-year history (`performance_test.dart`, numbers in [BASELINE.md](BASELINE.md)); English-only strings (`translations_test.dart`) |
| v1.4.0 | `lib/coach/`, seams | done: Nutrition tab in the bar while the Beta toggle is on, the exercise library from Progress, training-day and rest-day carbs (N-CHO-02), the Today widget opens today's workout, identity left-overs, the AI weekly review |
| Smart planner | `packages/coach_planner`, `lib/coach/` | done, released in gympro-v1.2.0 (decisions, the planner package, the generator follows the design, supersets, the app uses it for profiles built from the answers, the plan questions and preview in onboarding and Settings, goal extras: steps, cardio and fatigue into the next block) |

Besides the modules there are the attribution credit in the About screen and
README, the CI workflow for the `coach` branch, the upstream baseline in
[BASELINE.md](BASELINE.md), and these documents. The Status column of the
[seams table](#seams) tracks the seams one by one.

## Decisions

### 2026-11-25 · Smart planner, phase 0

Today the split follows almost only from days per week and session length,
so most onboardings end in an Upper/Lower plan. The smart planner chooses the
split, volume, rep variation and focus from all the onboarding answers. The
owner took these decisions before work started:

| # | Question | Decision |
|---|---|---|
| 1 | May the engine packages change? | Yes. The packages are no longer frozen; they are edited like any other code. `coach_training` gets optional `split` and `targets` overrides on `BlockInput`. When they are null the output is unchanged, so the existing fixtures stay green. The new planning rules go in a new pure package, `coach_planner`, which depends on kernel, progression and training. |
| 2 | Which training days does the plan use? | All the days the user picks. The generator no longer looks for the fewest days that fit. It drops a day only when the user prefers fewer, longer sessions or a day can't hold useful work. |
| 3 | How does onboarding change? | A new optional page, "Shape your plan" (training style, fewer/longer or more/shorter sessions, focus muscles, pain areas, main lifts for the strength goal). Every question defaults to "Pick for me". A plan preview comes before Start, with the main reasons for the plan and the alternatives. Settings › Coach › "Build me a plan" uses the same questions and preview. `coachOnboardingPageCount` goes from 2 to 3, so no new seam is needed. |
| 4 | What happens to existing users? | Their current block stays as it is until they tap "Rebuild my plan". Nothing is regenerated on update. |
