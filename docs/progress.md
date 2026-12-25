# LIFTRIQ Project Progress

## Phase 1 — Application foundation: Complete

- Added the LIFTRIQ app bootstrap and dark v0.5 design tokens.
- Added centralized `go_router` navigation with primary and secondary placeholder routes.
- Added English and Arabic ARB localization with RTL/LTR locale switching.
- Added the About route with package metadata and the developer link.
- Added focused foundation tests.

## Phase 2A — Database foundation and initial schema: Complete

### Implemented

- Added Drift/SQLite database initialization, one application-owned database instance, safe close on app teardown, schema version 1, and an explicit migration strategy.
- Enabled and verified SQLite foreign-key enforcement before normal database use.
- Implemented these tables from the approved [database design](./database-design.md):
  - `app_profile`
  - `personal_training_goals`
  - `muscle_groups`
  - `equipment`
  - `exercises`
  - `exercise_localizations`
  - `exercise_muscle_groups`
  - `exercise_equipment`
- Added data-layer DAOs for profile/goals and exercise-library data, including transactional relationship replacement.
- Exercise localization and relationship reads hide soft-deleted endpoints; transactional writes reject inactive endpoints without removing existing relationship rows.
- Added canonical lowercase UUID v4 generation and DAO validation for explicitly supplied IDs.
- Added the approved active-row partial unique indexes and exercise relationship indexes.
- Did not implement `exercise_media` or any Phase 2B features.

### Dependencies added

- Runtime: `drift` 2.31.0, `drift_flutter` 0.2.8, `uuid` 4.7.0.
- Development: `drift_dev` 2.31.0, `build_runner` 2.15.1.
- Generated Drift code with `dart run build_runner build`.

### Migrations and tests

- Schema version 1 creates the initial schema and indexes. No earlier app schema needs upgrading; unsupported future upgrade paths fail explicitly until defined.
- Added nine Phase 2A database tests for initialization/reopening, schema version, foreign keys, profile singleton and CRUD, goals and partial uniqueness, exercise/library CRUD and locale checks, composite keys and FK deletion policies, soft-delete visibility and restoration, inactive-endpoint rejection, canonical UUID validation, and transaction rollback.
- `dart format`: completed.
- `flutter analyze`: passed with no issues.
- Phase 2A `flutter test`: passed; all 14 database and existing widget tests passed.
- `flutter build apk --debug`: passed.

## Phase 2B — Training programs and scheduling: Complete

- Added `training_programs`, `program_goals`, `program_weeks`, metadata-only `workout_templates`, `program_days`, and `training_schedules`, with approved foreign keys, deletion policies, checks, and indexes.
- Added transactional `ProgramDao` validation for profile/program ownership, template compatibility, and week/day/schedule consistency. Multiple schedules on one date remain supported.
- Migrated schema v1 to v2 by creating only the six new tables; the migration test verifies existing profile and exercise data survives and foreign-key integrity passes.
- Added four focused tests for CRUD, ownership and schedule rules, tombstone uniqueness/restoration, and v1 migration.
- `dart run build_runner build`, `dart format`, and `flutter analyze`: passed; analyzer reported no issues.
- Focused database tests: passed (13). Full `flutter test`: passed (18 tests).
- `flutter build apk --debug`: passed.
- Follow-up DAO fixes preserve scheduled days when templates are deleted, block week changes for scheduled days, and validate schedule dates strictly. `flutter analyze` passed; focused database tests passed (16); full `flutter test` passed (21 tests).

### Known limitations

- The database foundation and DAOs are ready, but feature repositories and UI integration remain out of scope for Phase 2A.
- No upgrade path beyond schema v2 was defined at the end of Phase 2B; unsupported future upgrades fail explicitly rather than attempting an undefined migration.
- Android debug compilation was verified. iOS compilation was not run because this work environment is Windows-based.
- Template groups and contents, workout sessions, cardio, timers, nutrition, media storage, and backup/restore remained unimplemented at the end of Phase 2B.

## Phase 2C-1 — Template composition: Complete

- Added `template_groups`, `template_exercises`, `template_sets`, and `drop_stages`, with the approved foreign keys, soft-delete indexes, and deletion behavior.
- Extended `ProgramDao` with transactional composition management, ownership and active-reference validation, group-cardinality enforcement, and ordered active-composition reads.
- Migrated schema v2 to v3 without recreating prior tables; corrected index creation order so both v1-to-v3 and v2-to-v3 upgrades succeed.
- `dart run build_runner build`, `dart format`, and `flutter analyze`: passed; analyzer reported no issues.
- Focused database tests: passed (24). Full `flutter test`: passed (29 tests).
- `flutter build apk --debug`: passed.

### Known limitations

- Feature repositories and UI integration remain out of scope.
- No upgrade path beyond schema v3 is defined; unsupported future upgrades fail explicitly rather than attempting an undefined migration.
- Workout sessions, cardio, timers, nutrition, media storage, and backup/restore remain unimplemented.
- Android debug compilation was verified. iOS compilation was not run because this work environment is Windows-based.

## Phase 2C-2A — Workout execution: Complete

- Added exactly the approved six workout-session tables and their declared foreign keys, checks, deletion policies, and active-row/history indexes.
- Added `WorkoutDao` for profile/schedule/day/template validation, resolved template provenance, transactional template snapshots, ad-hoc sessions, lifecycle timestamps, exercise/group/set/drop-stage CRUD, ordered rest periods, and tombstone restoration.
- Template targets are copied into the approved session-set value fields; no target or actual columns were added.
- Migrated schema v3 to v4 in foreign-key dependency order. v1, v2, and v3 migration tests preserve existing profile/exercise/program data and verify foreign-key integrity.
- Added focused coverage for template/ad-hoc creation, snapshot independence, lifecycle timing, CRUD, all group cardinalities, session ownership, drop-stage rules/order, rest sequencing, soft deletion/restoration, migration, and rollback.
- `dart run build_runner build`: passed.
- `dart format`: passed for changed Dart files.
- `flutter analyze`: passed with no issues.
- Focused workout and database/migration tests: passed (33 tests).
- Full `flutter test`: passed (38 tests).
- `flutter build apk --debug`: passed.
- No dependencies were added. iOS compilation was not run because this work environment is Windows-based.

### Known limitations

- Feature repositories and UI integration remain out of scope.
- No upgrade path beyond schema v4 is defined; unsupported future upgrades fail explicitly rather than attempting an undefined migration.
- Later features remain unimplemented.

## Phase 2C-2B — Personal records: Complete

- Added only the approved `personal_records` table, its history index, and the partial source-backed uniqueness index.
- Added `ProgressDao` for CRUD, canonical-profile/source ownership validation, soft deletion/restoration, and preservation of stored PR values when source sets are tombstoned.
- Added the six approved record types. Epley estimated 1RM uses completed `weight_reps` set data and is stored as `estimated_1rm`, distinct from measured max weight. No additional formulas or schema columns were added.
- Migrated schema v4 to v5 after exercises, workout sessions, and session sets. v4 migration verifies existing profile, exercise, session, and session-set data plus foreign-key integrity.
- Focused PR and database/migration tests: passed (31 tests).
- `dart run build_runner build`, `dart format`, and `flutter analyze`: passed; analyzer reported no issues.
- Full `flutter test`: passed (47 tests).
- `flutter build apk --debug`: passed.
- No dependencies were added. iOS compilation was not run because this work environment is Windows-based.

### Known limitations

- Feature repositories and analytics dashboard/UI integration remain out of scope.
- At the end of this phase, schema v5 was the latest defined migration; unsupported future upgrades failed explicitly.
- Cardio, timers, nutrition, media, and backup/restore remain unimplemented.

## Phase 2C-2C — Body measurements: Complete

- Added only the approved `body_measurements` table, profile foreign key, and `(profile_id, measured_at)` index. Measurement values and notes remain nullable; no additional range constraints were introduced.
- Extended `ProgressDao` with CRUD, profile history ordered by measurement time, soft deletion, and restoration.
- Migrated schema v5 to v6 while preserving existing data. Migration tests verify existing PR data and foreign-key integrity, and older migration paths also pass.
- Added focused tests for nullable CRUD, history ordering, profile foreign-key enforcement, soft deletion/restoration, and v5-to-v6 migration.
- `dart run build_runner build` and `dart format`: passed.
- `flutter analyze`: passed with no issues.
- Focused progress DAO and database/migration tests: passed (34 tests).
- Full `flutter test`: passed (50 tests).
- `flutter build apk --debug`: passed.
- No dependencies were added. iOS compilation was not run because this work environment is Windows-based.

### Known limitations

- Feature repositories and progress UI integration remain out of scope.
- No upgrade path beyond schema v6 is defined; unsupported future upgrades fail explicitly rather than attempting an undefined migration.
- At the end of this phase, cardio, timers, nutrition, media, and backup/restore remained out of scope.

## Phase 2D-1 — Timers and guided cardio: Complete

- Added exactly `timer_presets`, `timer_runs`, `cardio_guided_templates`, and `cardio_guided_phases` with the approved columns, defaults, foreign keys, deletion policies, and indexes.
- Added `TimerDao` and `CardioDao` CRUD, profile/owner validation, history queries, soft deletion, and restoration. Timer configuration JSON is stored unchanged with its configuration version.
- Migrated schema v6 to v7 in dependency order. The migration preserves PR and body-measurement data, and verifies foreign-key integrity. Older migration paths were updated and pass.
- Deferred `virtual_journeys`, `journey_checkpoints`, `cardio_sessions`, `treadmill_segments`, and `audio_cue_references` until their required media dependencies are implemented.
- `dart run build_runner build` and `dart format`: passed.
- `flutter analyze`: passed with no issues.
- Focused cardio, timer, and database/migration tests: passed (31 tests).
- Full `flutter test`: passed (54 tests).
- `flutter build apk --debug`: passed.
- No dependencies were added. iOS compilation was not run because this work environment is Windows-based.

## Next step

Wait for owner review before starting the next phase.
