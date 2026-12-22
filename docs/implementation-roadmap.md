# LIFTRIQ — Phased Implementation Roadmap

## Rule
Implement one phase at a time. Each phase must build, analyze, and test before the next phase begins. Avoid generating the entire application in one change.

## Phase 0 — Repository audit and decisions
- Check Flutter and Dart versions, platform setup, git status, existing tests, and existing assets.
- Confirm `main` is clean; create a feature branch such as `feature/liftriq-foundation`.
- Add engineering instructions and architecture records.
- Do not upgrade SDK or delete platform folders.

**Exit criteria:** documented baseline, clean working tree or clearly recorded pre-existing changes, agreed dependency plan.

## Phase 1 — App foundation and design system
- Rename visible app title/metadata to LIFTRIQ where appropriate.
- Set up app bootstrap, centralized routing, localization, and dependency composition.
- Build centralized design tokens and reusable components matching approved v0.5 direction.
- Implement the bottom navigation/shell and empty-but-real feature entry points.
- Add About page with version and Ahmad Zian Ali developer link.
- Add unit/widget tests for theme, routing, localization, About link action.

**Exit criteria:** Android and iOS compile; home shell navigates; Arabic RTL and English LTR work; no feature uses scattered color constants.

## Phase 2 — Local persistence foundation
- Add Drift + SQLite and the first schema/migration.
- Add UUID/time/tombstone conventions and database initialization.
- Add repository contract and implementation pattern for a small pilot entity.
- Add database tests, migration tests, and transaction tests.

**Exit criteria:** data survives restart; schema migration tests pass; UI does not access DAOs directly.

## Phase 3 — Exercise library
- Exercise categories, muscles, equipment, custom exercise CRUD, media references, search/filter.
- Seed only verified starter exercise data; keep seed data versioned and separate from user-created records.

**Exit criteria:** exercises can be browsed and custom exercises persist offline.

## Phase 4 — Training programs and schedule
- Program templates, weeks, training days, rest days, exercise prescriptions, target sets/reps/weight, reusable templates.

**Exit criteria:** a multi-week program can be created, edited, scheduled, and loaded into a workout session.

## Phase 5 — Workout session engine
- Start/resume/finish sessions, set logging, warm-up/drop/failure types, RPE/RIR, notes, dynamic add/remove sets, supersets/trisets/giant sets, last-session values, interrupted-session recovery, rest timer and stopwatch.

**Exit criteria:** session changes auto-save; session history is accurate; unit and widget tests cover calculations and editing.

## Phase 6 — Timers and training tools
- Manual/automatic rest timers, warm-up timer, interval/Tabata, plate calculator, warm-up calculator, audio/haptic completion.
- Review lifecycle/background behavior on Android and iOS.

**Exit criteria:** timers remain correct across app lifecycle transitions and request permissions only when needed.

## Phase 7 — Cardio and treadmill companion
- Cardio session logging, treadmill duration/distance/incline/speed, guided intervals, configurable prompts, visual journeys and boredom-reduction experiences.
- Keep controls large, minimal, and safe; avoid requiring the user to interact while walking.

**Exit criteria:** complete treadmill session can be started, paused, resumed, finished, and reviewed offline.

## Phase 8 — Progress and body tracking
- PRs, estimated 1RM where agreed, volume, weekly muscle-set analysis, trends, body measurements, progress photos, adherence, reports, plateau heuristics.
- Explain analytics assumptions and avoid presenting estimates as measured facts.

**Exit criteria:** metrics can be traced to source records and have tests with known sample data.

## Phase 9 — Nutrition and recovery
- Calories/macros/meal log, protein target, water, sleep, fatigue and soreness notes if retained in scope.

**Exit criteria:** logs and summaries persist offline and can be exported.

## Phase 10 — Backup, restore, export, and device authentication
- Versioned encrypted backup, manifest, media bundling, merge/replace, conflict report, CSV export, recovery snapshot, biometric/device-credential gate where supported.
- Test corrupt archive, wrong password, older schema, duplicate UUID, conflict timestamps, tombstones, missing media, and rollback.

**Exit criteria:** backup can be restored on a clean second device and merge behavior matches policy.

## Phase 11 — Hardening and release preparation
- Accessibility, performance, large dataset/media tests, localization audit, app icon/splash/native metadata, privacy review, crash/error handling, release builds.

**Exit criteria:** all tests pass, analyze clean, Android/iOS release builds succeed, and backup/restore has been tested end-to-end.
